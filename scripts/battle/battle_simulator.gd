class_name BattleSimulator
extends RefCounted
## Time-based auto-battle (GDD §7.6). Pure logic: no nodes, no animation.
## Call step() repeatedly (the battle screen does this every frame, more often when sped up),
## or simulate() to run a whole battle at once. retreat() ends the battle immediately.
##
## Timeline: military advisors try their stratagems on the first tick; guns fire one volley at GUN_TIME (artillery
## on every row; musketeers then march to the front row); archers fire at FIRST_ARROW_TIME and then every
## reload_time; melee lines clash at CONTACT_TIME with a one-off charge, then fight continuously.
## Spearmen shrug off part of a charge and hit cavalry harder (charge_resist); crossbows ignore part of
## the target's armor (armor_pierce) (GDD §8, M13).
## Casualties use attack / (attack + defense), so stats compare as ratios and never hit zero.
## Same seed + same armies (+ same retreat time) = same result.
##
## M20c (GDD §45c): only the front row fights in melee; the rows behind wait (still under arrows)
## and charge when they step up. A side may swap two neighbouring rows (swap_rows: SWAP_TIME on
## the move, dealing SWAP_PENALTY of their damage, then SWAP_COOLDOWN) and send its cavalry from
## the rows behind round the enemy (flank: FLANK_TIME later they charge the enemy's rear row and
## fight it to the end; that row fights back and its archers stop shooting). A unit out of melee for
## REST_DELAY gets REST_MORALE back each second, up to its starting morale. Sides other than
## `player_side` are played by the AI (_ai_orders).

const TICK := 0.1
const SNAPSHOT_INTERVAL := 0.5
const GUN_TIME := 0.5
const FIRST_ARROW_TIME := 1.5
const CONTACT_TIME := 3.0
const TIME_LIMIT := 120.0

# Each factor is multiplied by attack / (attack + defense), which is 0.5 when the stats are equal.
## Casualties caused per engaged soldier per second.
const MELEE_RATE := 0.035
## Casualties caused per soldier by the one-off charge.
const CHARGE_FACTOR := 0.12
## Casualties caused per archer per volley.
const ARROW_FACTOR := 0.15
## Casualties caused per gunner by the single gun volley.
const GUN_FACTOR := 0.4
## Morale lost each time a unit loses another 25% of its starting soldiers.
const MORALE_LOSS_PER_QUARTER := 3.0
## Each hit is scaled by a random factor in [1 - VARIANCE, 1 + VARIANCE].
const VARIANCE := 0.1
const SWAP_TIME := 2.0
const SWAP_COOLDOWN := 15.0
const SWAP_PENALTY := 0.5
const FLANK_TIME := 5.0
const REST_DELAY := 3.0
const REST_MORALE := 0.5
## The AI thinks every AI_INTERVAL seconds: it swaps its front row out once that row is below
## AI_TIRED of its morale (or soldiers) and fresher melee units wait behind; it flanks once the
## enemy's rear is not guarded by spears (average charge_resist under AI_FLANK_RESIST).
const AI_INTERVAL := 1.0
const AI_TIRED := 0.5
const AI_FRESH := 0.8
const AI_FLANK_RESIST := 0.3
## General skills (M20d): the AI waits this long after contact before a striking skill, uses
## Đột kích once the first charge is this far behind, and Kiên thủ / Cổ vũ when the front (or the
## army's morale) is below AI_SKILL_LOW.
const AI_SKILL_DELAY := 1.0
const AI_RECHARGE_DELAY := 6.0
const AI_SKILL_LOW := 0.55
## M20e (GDD §46.3): the tree and passives shorten swaps and flank rides down to these; a skill
## used twice (Vô song) waits SKILL_GAP between uses; Uy chấn never takes morale below
## MIN_START_MORALE.
const MIN_SWAP_COOLDOWN := 3.0
const MIN_FLANK_TIME := 1.0
const SKILL_GAP := 10.0
const MIN_START_MORALE := 1.0

var record: BattleRecord
var time := 0.0
var finished := false
## The side the player commands (no AI for it); BattleRecord.NO_SIDE = the AI plays both.
var player_side := BattleRecord.NO_SIDE
## A side whose general's skill nobody uses (the player skipped the battle, M20d).
var skills_off := BattleRecord.NO_SIDE

var _sides: Array[BattleSide] = []
var _rng := RandomNumberGenerator.new()
var _ticks := 0
## _hits[side][unit_index] = Array of [source Unit, casualties] collected during one tick.
var _hits: Array = []
## Battle time each side may next swap rows.
var _swap_ready: Array[float] = [0.0, 0.0]
## Timed skill bonuses to take back: [end time, unit, &"attack" / &"defense", amount].
var _skill_ends: Array = []
## Battle time each side may next use its skill (Vô song's second use, M20e).
var _skill_ready: Array[float] = [0.0, 0.0]


func _init(attacker: BattleSide, defender: BattleSide, seed_value: int) -> void:
	_sides = [attacker, defender]
	_rng.seed = seed_value
	record = BattleRecord.new(attacker, defender)
	for side in _sides:
		for unit in side.units:
			unit.next_volley_at = FIRST_ARROW_TIME
	_snapshot()
	if attacker.alive_total() == 0 or defender.alive_total() == 0:
		var winner := BattleRecord.ATTACKER if defender.alive_total() == 0 else BattleRecord.DEFENDER
		_finish(winner, BattleRecord.EndReason.NO_ARMY)


## Runs a whole battle with nobody retreating.
static func simulate(attacker: BattleSide, defender: BattleSide, seed_value: int) -> BattleRecord:
	var simulator := BattleSimulator.new(attacker, defender, seed_value)
	while not simulator.finished:
		simulator.step()
	return simulator.record


## Advances the battle by one TICK.
func step() -> void:
	if finished:
		return
	_hits = [[], []]
	for s in 2:
		for unit in _sides[s].units:
			_hits[s].append([])
	if _ticks == 0:
		for s in 2:
			_use_stratagems(s)
		# Uy chấn (M20e): the enemy enters the field shaken.
		for s in 2:
			var drop := _sides[s].enemy_morale_drop
			if drop > 0.0:
				for unit in _sides[1 - s].units:
					if not unit.data.steadfast:
						unit.morale = maxf(MIN_START_MORALE, unit.morale - drop)
		# Resting brings morale back to where the battle began, stratagems included (M20c).
		for side in _sides:
			for unit in side.units:
				unit.start_morale = unit.morale
	_end_skills()
	for s in 2:
		_advance_moves(s)
		if s != player_side and _ticks % roundi(AI_INTERVAL / TICK) == 0:
			_ai_orders(s)
			if s != skills_off:
				_ai_skill(s)
	for s in 2:
		_fire_guns(s)
		_fire_arrows(s)
		_fight_melee(s)
	for s in 2:
		for i in _sides[s].units.size():
			_apply_hits(_sides[s].units[i], _hits[s][i])
	for s in 2:
		for i in _sides[s].units.size():
			_rest(s, _sides[s].units[i])
			_update_morale(s, i)
		_check_general(s)
	time += TICK
	_ticks += 1
	if _ticks % roundi(SNAPSHOT_INTERVAL / TICK) == 0:
		_snapshot()
	_check_end()


## The given side gives up: it loses, and its unbroken units escape (GDD §7.6).
func retreat(side: int) -> void:
	if finished:
		return
	record.retreated_side = side
	record.events.append({"time": time, "type": &"retreat", "side": side, "unit": -1})
	_finish(1 - side, BattleRecord.EndReason.RETREAT)


func is_melee_started() -> bool:
	return time >= CONTACT_TIME


## A ranged unit stops shooting once its row is the front line in melee, or enemy riders are
## among its row at the rear.
func _is_in_melee(side: int, unit: BattleSide.Unit) -> bool:
	if not is_melee_started():
		return false
	return unit.row == _sides[side].front_row() or (unit.row == _sides[side].rear_row() and _flankers_engaged(1 - side))


# --- Orders (M20c) -------------------------------------------------------------------------

## Whether `side` may swap rows now (its cooldown is over and nobody is still moving).
func can_swap(side: int) -> bool:
	if finished or time + 0.0001 < _swap_ready[side]:
		return false
	for unit in _sides[side].units:
		if unit.is_moving():
			return false
	return true


## Seconds until `side` may swap rows again (0 = now).
func swap_wait(side: int) -> float:
	return maxf(0.0, _swap_ready[side] - time)


## The active units of `side` in row `a` go to row `b` and those in `b` to `a`, arriving SWAP_TIME
## later. False when it cannot swap now or neither row has anyone.
func swap_rows(side: int, a: int, b: int) -> bool:
	if not can_swap(side):
		return false
	var moved := false
	for unit in _sides[side].units:
		if unit.is_active() and not unit.is_flanking() and (unit.row == a or unit.row == b):
			unit.move_to = b if unit.row == a else a
			unit.move_done = time + _sides[side].swap_time
			moved = true
	if moved:
		_swap_ready[side] = time + maxf(MIN_SWAP_COOLDOWN, SWAP_COOLDOWN - _sides[side].swap_cooldown_cut)
		record.events.append({"time": time, "type": &"swap", "side": side, "unit": -1, "rows": [a, b]})
	return moved


## Units that can ride round now: active melee cavalry behind the front row, not yet sent.
func flankers(side: int) -> Array[int]:
	var result: Array[int] = []
	if finished:
		return result
	for i in _sides[side].units.size():
		var unit := _sides[side].units[i]
		if unit.is_active() and unit.data.is_cavalry and not unit.data.is_ranged() and not unit.has_flanked \
				and not unit.is_moving() and unit.row != UnitData.Row.FRONT and not unit.is_general_guard:
			result.append(i)
	return result


## Sends every unit of flankers(side) round the enemy; returns how many went.
func flank(side: int) -> int:
	var sent := flankers(side)
	for i in sent:
		var unit := _sides[side].units[i]
		unit.has_flanked = true
		unit.flank_at = maxf(time, CONTACT_TIME) + maxf(MIN_FLANK_TIME, FLANK_TIME - _sides[side].flank_time_cut)
		record.events.append({"time": time, "type": &"flank", "side": side, "unit": i})
	return sent.size()


# --- General skills (M20d) ------------------------------------------------------------------

## The side's general skill (GeneralSkill, &"" = none).
func skill_of(side: int) -> StringName:
	return _sides[side].skill


## Whether `side` may use its general's skill now: it has one, has uses left (SKILL_GAP after the
## last), the battle runs and the bodyguard still stands.
func can_use_skill(side: int) -> bool:
	var battle_side := _sides[side]
	if finished or _ticks == 0 or battle_side.skill == &"" or battle_side.skill_used or battle_side.general_fallen:
		return false
	if time + 0.0001 < _skill_ready[side]:
		return false
	return _guard(side) != null


## Uses the side's general skill (GeneralSkill); event "skill". False when it cannot now.
func use_skill(side: int) -> bool:
	if not can_use_skill(side):
		return false
	var battle_side := _sides[side]
	var amount := battle_side.skill_power
	battle_side.skill_count += 1
	battle_side.skill_used = battle_side.skill_count >= battle_side.skill_uses
	_skill_ready[side] = time + SKILL_GAP
	# Khích tướng (M20e): the army cheers its general on.
	if battle_side.skill_morale > 0.0:
		for unit in battle_side.units:
			if unit.is_active():
				unit.morale += battle_side.skill_morale
	match battle_side.skill:
		GeneralSkill.BLOOD:
			var front := battle_side.front_row()
			for unit in battle_side.units:
				if unit.is_active() and not unit.is_flanking() and unit.row == front and not unit.data.is_ranged():
					_timed_bonus(unit, &"attack", amount, GeneralSkill.BLOOD_TIME)
		GeneralSkill.CHARGE:
			for unit in battle_side.units:
				if unit.is_active() and (unit.is_general_guard or (unit.data.is_cavalry and not unit.data.is_ranged())):
					unit.has_charged = false
					unit.flank_charged = false
					unit.skill_charge = amount
		GeneralSkill.HOLD:
			for unit in battle_side.units:
				if unit.is_active():
					_timed_bonus(unit, &"defense", amount, GeneralSkill.HOLD_TIME)
					unit.hold_until = time + GeneralSkill.HOLD_TIME
		GeneralSkill.SWEEP:
			_guard(side).sweep_until = time + amount
		GeneralSkill.TERROR:
			var enemy := _sides[1 - side]
			var front := enemy.front_row()
			for unit in enemy.units:
				if unit.is_active() and not unit.is_flanking() and unit.row == front and not unit.data.steadfast:
					unit.morale -= amount
		GeneralSkill.RALLY:
			for unit in battle_side.units:
				if unit.is_active():
					unit.morale += amount
	record.events.append({"time": time, "type": &"skill", "side": side, "unit": -1, "skill": battle_side.skill})
	return true


func _guard(side: int) -> BattleSide.Unit:
	for unit in _sides[side].units:
		if unit.is_general_guard and unit.is_active():
			return unit
	return null


func _timed_bonus(unit: BattleSide.Unit, stat: StringName, amount: float, seconds: float) -> void:
	if stat == &"attack":
		unit.attack_mult += amount
	else:
		unit.defense_mult += amount
	_skill_ends.append([time + seconds, unit, stat, amount])


func _end_skills() -> void:
	for i in range(_skill_ends.size() - 1, -1, -1):
		var entry: Array = _skill_ends[i]
		if time + 0.0001 < entry[0]:
			continue
		var unit: BattleSide.Unit = entry[1]
		if entry[2] == &"attack":
			unit.attack_mult -= entry[3]
		else:
			unit.defense_mult -= entry[3]
		_skill_ends.remove_at(i)


## The AI uses its general's skill when it pays: striking skills once the lines have met, Đột
## kích after the first charge, Kiên thủ when the front wavers, Cổ vũ when morale runs low.
func _ai_skill(s: int) -> void:
	if not is_melee_started() or not can_use_skill(s):
		return
	var side := _sides[s]
	var engaged := time >= CONTACT_TIME + AI_SKILL_DELAY
	var use := false
	match side.skill:
		GeneralSkill.BLOOD, GeneralSkill.TERROR:
			use = engaged
		GeneralSkill.SWEEP:
			use = engaged and _guard(s).row == side.front_row()
		GeneralSkill.CHARGE:
			use = time >= CONTACT_TIME + AI_RECHARGE_DELAY
		GeneralSkill.HOLD:
			var front := _row_condition(s, side.front_row(), false)
			use = front >= 0.0 and front < AI_SKILL_LOW
		GeneralSkill.RALLY:
			var total := 0.0
			var count := 0
			for unit in side.units:
				if unit.is_active() and unit.start_morale > 0.0:
					total += unit.morale / unit.start_morale
					count += 1
			use = count > 0 and total / count < AI_SKILL_LOW
	if use:
		use_skill(s)


func _flankers_engaged(side: int) -> bool:
	for unit in _sides[side].units:
		if unit.is_active() and unit.is_flanking() and time + 0.0001 >= unit.flank_at:
			return true
	return false


func _advance_moves(s: int) -> void:
	# Riders gone round come back into the line once it is gone, or nobody could reach them.
	if _sides[s].front_row() == -1:
		for unit in _sides[s].units:
			unit.flank_at = -1.0
	for unit in _sides[s].units:
		if unit.is_moving() and time + 0.0001 >= unit.move_done:
			unit.row = unit.move_to as UnitData.Row
			unit.move_to = BattleSide.NO_ROW
			# Stepping up to the front brings a fresh charge.
			if unit.row == UnitData.Row.FRONT:
				unit.has_charged = false


## Out of melee for REST_DELAY: morale comes back (not for broken units; Hồi khí: faster).
func _rest(s: int, unit: BattleSide.Unit) -> void:
	if unit.is_active() and time - unit.last_melee >= REST_DELAY and unit.morale < unit.start_morale:
		unit.morale = minf(unit.start_morale, unit.morale + REST_MORALE * _sides[s].rest_mult * TICK)


func _ai_orders(s: int) -> void:
	if not is_melee_started():
		return
	var side := _sides[s]
	var front := side.front_row()
	if front >= 0 and front < UnitData.Row.BACK and can_swap(s):
		var tired := _row_condition(s, front, false)
		var fresh := _row_condition(s, front + 1, true)
		if tired >= 0.0 and tired < AI_TIRED and fresh >= AI_FRESH:
			swap_rows(s, front, front + 1)
	if time >= CONTACT_TIME + AI_INTERVAL * 2 and not flankers(s).is_empty():
		var enemy := _sides[1 - s]
		var rear := enemy.rear_row()
		var resist := 0.0
		var count := 0
		for unit in enemy.units:
			if unit.is_active() and not unit.is_flanking() and unit.row == rear:
				resist += unit.data.charge_resist
				count += 1
		if count > 0 and resist / count < AI_FLANK_RESIST:
			flank(s)


## The worst of morale and soldiers left (as shares of the start) over the active units of `row`,
## averaged; only melee units when `melee_only`. -1 when the row is empty.
func _row_condition(s: int, row: int, melee_only: bool) -> float:
	var total := 0.0
	var count := 0
	for unit in _sides[s].units:
		if not unit.is_active() or unit.is_flanking() or unit.row != row or (melee_only and unit.data.is_ranged()):
			continue
		var morale_share := unit.morale / unit.start_morale if unit.start_morale > 0.0 else 1.0
		total += minf(morale_share, float(unit.alive()) / unit.start_soldiers)
		count += 1
	return total / count if count > 0 else -1.0


## Each stratagem of the side's advisor works with Advisors.stratagem_chance (GDD §8, M11f).
## Only the ones that work are recorded (event "stratagem" with "stratagem" = its id).
func _use_stratagems(s: int) -> void:
	var side := _sides[s]
	for stratagem in side.stratagems:
		if _rng.randf() >= Advisors.stratagem_chance(side.strategy) + side.stratagem_bonus:
			continue
		var targets := _stratagem_targets(s, stratagem)
		if targets.is_empty():
			continue
		var points := side.strategy
		var on_enemy := not stratagem.target in [StratagemData.Target.OWN_ALL, StratagemData.Target.OWN_FRONT]
		for unit in targets:
			var loss := stratagem.soldier_loss_base + stratagem.soldier_loss_per_point * points
			unit.soldiers = maxf(0.0, unit.soldiers * (1.0 - loss))
			if not (on_enemy and unit.data.steadfast):  # Tĩnh tâm (M16f)
				unit.morale += stratagem.morale_base + stratagem.morale_per_point * points
			unit.attack_mult += stratagem.attack_base + stratagem.attack_per_point * points
			unit.defense_mult += stratagem.defense_base + stratagem.defense_per_point * points
			unit.range_mult = maxf(0.1, unit.range_mult + stratagem.range_base + stratagem.range_per_point * points)
		record.events.append({"time": time, "type": &"stratagem", "side": s, "unit": -1,
				"stratagem": stratagem.stratagem_id})


func _stratagem_targets(s: int, stratagem: StratagemData) -> Array[BattleSide.Unit]:
	var enemy := _sides[1 - s].active_units()
	var own := _sides[s].active_units()
	match stratagem.target:
		StratagemData.Target.ENEMY_LARGEST:
			var largest: Array[BattleSide.Unit] = []
			for unit in enemy:
				if largest.is_empty() or unit.alive() > largest[0].alive():
					largest = [unit]
			return largest
		StratagemData.Target.ENEMY_RANGED:
			return enemy.filter(func(u: BattleSide.Unit) -> bool: return u.data.is_ranged())
		StratagemData.Target.OWN_ALL:
			return own
		StratagemData.Target.OWN_FRONT:
			var front := _sides[s].front_row()
			return own.filter(func(u: BattleSide.Unit) -> bool: return u.row == front)
	return enemy


func _fire_guns(s: int) -> void:
	if time < GUN_TIME:
		return
	for i in _sides[s].units.size():
		var unit := _sides[s].units[i]
		if unit.is_active() and unit.data.attack_kind == UnitData.AttackKind.GUN and not unit.has_fired:
			unit.has_fired = true
			_ranged_attack(s, unit, GUN_FACTOR, unit.data.volley_all_rows)
			record.events.append({"time": time, "type": &"gun_volley", "side": s, "unit": i,
					"all_rows": unit.data.volley_all_rows})
			if unit.data.melee_after_volley:
				unit.row = UnitData.Row.FRONT


func _fire_arrows(s: int) -> void:
	for i in _sides[s].units.size():
		var unit := _sides[s].units[i]
		if not unit.is_active() or unit.data.attack_kind != UnitData.AttackKind.BOW:
			continue
		if time + 0.0001 < unit.next_volley_at or _is_in_melee(s, unit):
			continue
		unit.next_volley_at += unit.data.reload_time
		_ranged_attack(s, unit, ARROW_FACTOR, true)
		unit.volleys += 1
		record.events.append({"time": time, "type": &"arrow_volley", "side": s, "unit": i})
		if unit.has_closed_in():  # horse archers ride in after their last volley (M16f)
			unit.row = UnitData.Row.FRONT


## Arrows rain on every row; bullets hit the front row. Damage within a row is split by soldiers.
func _ranged_attack(s: int, source: BattleSide.Unit, factor: float, spread_over_rows: bool) -> void:
	var targets := _pick_targets(1 - s, spread_over_rows)
	for target_index in targets:
		var target := _sides[1 - s].units[target_index]
		var armor := target.data.armor * target.defense_mult * (1.0 - minf(0.9, source.data.armor_pierce + source.pierce_bonus))
		var ratio := _ratio(source.range_attack(), armor)
		_hit(1 - s, target_index, source, source.alive() * source.data.damage_per_soldier * ratio * factor * targets[target_index])


## Only the front row fights the enemy's front row (M20c; ranged units there too). Riders that went
## round fight the enemy's rear row, and that row fights them back.
func _fight_melee(s: int) -> void:
	if not is_melee_started():
		return
	var side := _sides[s]
	var front := side.front_row()
	var rear := side.rear_row()
	var front_targets := _target_info(1 - s, _pick_targets(1 - s, false))
	var rear_targets := {}
	var flanker_targets := {}
	for i in side.units.size():
		var unit := side.units[i]
		if not unit.is_active():
			continue
		var targets: Dictionary
		if unit.is_flanking():
			if time + 0.0001 < unit.flank_at:
				continue
			if rear_targets.is_empty():
				rear_targets = _target_info(1 - s, _pick_rear_targets(1 - s))
			targets = rear_targets
		elif unit.row == front:
			targets = front_targets
			# Hoành tảo: every front-row enemy takes the bodyguard's full blow (M20d).
			if time < unit.sweep_until and not targets.is_empty():
				targets = targets.duplicate()
				targets.shares = []
				for t in targets.ids.size():
					targets.shares.append(1.0)
		elif unit.row == rear and _flankers_engaged(1 - s):
			if flanker_targets.is_empty():
				flanker_targets = _target_info(1 - s, _pick_flankers(1 - s))
			targets = flanker_targets
		else:
			continue
		if targets.is_empty():
			continue
		_strike(s, i, unit, targets)


## The numbers of a set of targets once per tick, not per attacker (M19b: the nations' battles are
## many): {"ids", "shares", "defenses", "cavalry", "resists"}; empty when there are none.
func _target_info(side: int, targets: Dictionary) -> Dictionary:
	if targets.is_empty():
		return {}
	var info := {"ids": targets.keys(), "shares": [], "defenses": [], "cavalry": [], "resists": []}
	for target_index in info.ids:
		var target := _sides[side].units[target_index]
		info.shares.append(targets[target_index])
		info.defenses.append(target.melee_defense())
		info.cavalry.append(target.data.is_cavalry)
		info.resists.append(target.data.charge_resist)
	return info


## One unit's melee for a tick against `targets` (_target_info), with its charge the first time.
func _strike(s: int, i: int, unit: BattleSide.Unit, targets: Dictionary) -> void:
	var flanking := unit.is_flanking()
	var charging := not (unit.flank_charged if flanking else unit.has_charged)
	if flanking:
		unit.flank_charged = true
	else:
		unit.has_charged = true
	if charging:
		record.events.append({"time": time, "type": &"charge", "side": s, "unit": i})
	unit.last_melee = time
	var alive := unit.alive() * (SWAP_PENALTY if unit.is_moving() else 1.0)
	var base_attack := unit.melee_attack()
	var pierce := 1.0 - unit.defense_pierce
	var charge_attack := unit.data.charge_attack * unit.charge_mult
	if charging and flanking:
		charge_attack *= 1.0 + _sides[s].flank_charge_bonus
	if charging and unit.skill_charge > 0.0:
		charge_attack *= 1.0 + unit.skill_charge
		unit.skill_charge = 0.0
	var per_soldier := unit.data.damage_per_soldier
	var ids: Array = targets.ids
	for t in ids.size():
		var defense: float = targets.defenses[t] * pierce
		var attack := base_attack
		if targets.cavalry[t]:
			attack *= 1.0 + unit.data.charge_resist
		var casualties := alive * _ratio(attack, defense) * MELEE_RATE * TICK
		if charging:
			casualties += alive * _ratio(charge_attack, defense) * CHARGE_FACTOR * (1.0 - targets.resists[t])
		_sides[1 - s].units[ids[t]].last_melee = time
		_hit(1 - s, ids[t], unit, casualties * per_soldier * targets.shares[t])


## The enemy's rear row, for riders that went round: {unit_index: share} by soldiers.
func _pick_rear_targets(side: int) -> Dictionary:
	return _share_out(side, func(unit: BattleSide.Unit) -> bool:
		return not unit.is_flanking() and unit.row == _sides[side].rear_row())


## The riders of `side` fighting in the other side's rear.
func _pick_flankers(side: int) -> Dictionary:
	return _share_out(side, func(unit: BattleSide.Unit) -> bool:
		return unit.is_flanking() and time + 0.0001 >= unit.flank_at)


func _share_out(side: int, wanted: Callable) -> Dictionary:
	var picked: Array[int] = []
	var total := 0
	for i in _sides[side].units.size():
		var unit := _sides[side].units[i]
		if unit.is_active() and wanted.call(unit):
			picked.append(i)
			total += unit.alive()
	var result := {}
	for i in picked:
		result[i] = float(_sides[side].units[i].alive()) / total
	return result


## Returns {unit_index: share}, shares summing to 1, over the enemy's active units.
func _pick_targets(side: int, all_rows: bool) -> Dictionary:
	var front := _sides[side].front_row()
	var rows := {}
	for i in _sides[side].units.size():
		var unit := _sides[side].units[i]
		# Riders gone round are out of the line (M20c).
		if unit.is_active() and not unit.is_flanking() and (all_rows or unit.row == front):
			if not rows.has(unit.row):
				rows[unit.row] = []
			rows[unit.row].append(i)
	var result := {}
	for row in rows:
		var row_alive := 0
		for i in rows[row]:
			row_alive += _sides[side].units[i].alive()
		for i in rows[row]:
			result[i] = float(_sides[side].units[i].alive()) / row_alive / rows.size()
	return result


func _ratio(attack: float, defense: float) -> float:
	var total := attack + defense
	return attack / total if total > 0.0 else 0.0


func _hit(side: int, unit_index: int, source: BattleSide.Unit, casualties: float) -> void:
	if casualties > 0.0:
		_hits[side][unit_index].append([source, casualties * _rng.randf_range(1.0 - VARIANCE, 1.0 + VARIANCE)])


## Casualties beyond the target's remaining soldiers are not credited as kills. A target with
## hit_points above 1 needs that many casualties per soldier.
func _apply_hits(target: BattleSide.Unit, unit_hits: Array) -> void:
	var total := 0.0
	for hit in unit_hits:
		total += hit[1]
	if total <= 0.0:
		return
	var killed := total / target.data.hit_points
	var effective := minf(1.0, target.soldiers / killed)
	for hit in unit_hits:
		hit[0].kills += hit[1] / target.data.hit_points * effective
	target.soldiers = maxf(0.0, target.soldiers - killed)


func _update_morale(s: int, i: int) -> void:
	var unit := _sides[s].units[i]
	if unit.broken:
		return
	var quarters_lost := floori(4.0 * unit.lost() / unit.start_soldiers)
	if quarters_lost > unit.morale_steps:
		# Kiên thủ (M20d): losses cost no morale while it lasts.
		if time >= unit.hold_until:
			unit.morale -= (quarters_lost - unit.morale_steps) * MORALE_LOSS_PER_QUARTER
		unit.morale_steps = quarters_lost
	if unit.alive() > 0 and unit.morale <= 0.0 and not unit.unbreakable:
		unit.broken = true
		record.events.append({"time": time, "type": &"broken", "side": s, "unit": i})


## The commander falls once their bodyguard breaks or dies: every other unit of the side loses
## Generals.FALL_MORALE_LOSS morale (GDD §8, M11d); steadfast units (Tĩnh tâm, M16f) lose none.
func _check_general(s: int) -> void:
	var side := _sides[s]
	if side.general_fallen:
		return
	for i in side.units.size():
		var unit := side.units[i]
		if unit.is_general_guard and (unit.broken or unit.alive() == 0):
			side.general_fallen = true
			record.events.append({"time": time, "type": &"general_fallen", "side": s, "unit": i})
			for other in side.units:
				if other != unit and other.is_active() and not other.data.steadfast:
					other.morale -= Generals.FALL_MORALE_LOSS * side.fall_loss_mult
			return


func _check_end() -> void:
	var out := [not _sides[0].has_active(), not _sides[1].has_active()]
	if out[0] or out[1]:
		var winner: int
		if out[0] and out[1]:
			winner = _better_side()
		else:
			winner = BattleRecord.DEFENDER if out[0] else BattleRecord.ATTACKER
		_finish(winner, BattleRecord.EndReason.ALL_BROKEN)
	elif time >= TIME_LIMIT - 0.0001:
		# An attacker that has not won when time runs out has failed: the defender holds.
		_finish(BattleRecord.DEFENDER, BattleRecord.EndReason.TIME_LIMIT)


## Both sides broke at once: the higher fraction of soldiers left wins; ties go to the defender.
func _better_side() -> int:
	if _sides[0].fraction_alive() > _sides[1].fraction_alive():
		return BattleRecord.ATTACKER
	return BattleRecord.DEFENDER


func _finish(winner: int, reason: BattleRecord.EndReason) -> void:
	finished = true
	record.winner = winner
	record.end_reason = reason
	record.duration = time
	if record.snapshots.is_empty() or record.snapshots.back().time < time:
		_snapshot()


func _snapshot() -> void:
	var soldiers := [[], []]
	var morale := [[], []]
	for s in 2:
		for unit in _sides[s].units:
			soldiers[s].append(unit.alive())
			morale[s].append(unit.morale)
	record.snapshots.append({"time": time, "soldiers": soldiers, "morale": morale})

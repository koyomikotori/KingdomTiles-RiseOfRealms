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
## A second gun volley (Tinh binh, M27b) follows the first after this long.
const EXTRA_GUN_DELAY := 1.0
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
## Periodic stratagems are tried this often, from the first try on (M20f).
const PERIODIC_INTERVAL := 5.0
## Trấn Thủ's morale (BattleSide.steady_morale) comes this often.
const STEADY_INTERVAL := 5.0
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
## _hits[side][unit_index] = Array of [source Unit, casualties, kind] collected during one tick
## (kind: one of KILL_KINDS).
var _hits: Array = []
## How a unit's casualties were dealt (M21a): Unit.kills_by keys.
const KILL_KINDS: Array[StringName] = [&"melee", &"ranged", &"charge"]
## Charges struck this tick: [charge event, unit, the unit's charge kills before]; the event gets
## "killed" (enemy soldiers the charge took down) once the tick's hits are applied.
var _charges: Array = []
## Battle time each side may next swap rows.
var _swap_ready: Array[float] = [0.0, 0.0]
## Timed skill bonuses to take back: [end time, unit, &"attack" / &"defense", amount].
var _skill_ends: Array = []
## Battle time each side may next use its skill (Vô song's second use, M20e).
var _skill_ready: Array[float] = [0.0, 0.0]
## Per side: broken units seen so far, and whether the side swapped rows or rode around since the
## last tick (situational stratagems of the other side, M20f).
var _broken_seen: Array[int] = [0, 0]
var _moved: Array[bool] = [false, false]
## Mid-battle decisions (GDD §51c, M25c): the side asked (NO_SIDE = none: small battles, AI ones)
## and whether the machine answers for it (a skipped battle, or the setting).
var decision_side := BattleRecord.NO_SIDE
var auto_decide := false
## The situation waiting for the player's answer (&"" = none); the battle goes on meanwhile
## (BattlePlayback slows it).
var pending_decision := &""
## Situations rolled (shown or not) and how many were shown; tests set the chances.
var _decisions_seen: Array[StringName] = []
var _decisions_shown := 0
var appear_chance := BattleDecision.APPEAR_CHANCE
var success_chances: Array[float] = BattleDecision.SUCCESS.duplicate()
## Its own rolls, so a battle's fighting goes the same whether decisions are on or not.
var _decision_rng := RandomNumberGenerator.new()
## The planned turn of the weather (set_weather_change), {} when none is left.
var _weather_change := {}


func _init(attacker: BattleSide, defender: BattleSide, seed_value: int) -> void:
	_sides = [attacker, defender]
	_rng.seed = seed_value
	_decision_rng.seed = seed_value + 1
	record = BattleRecord.new(attacker, defender)
	for side in _sides:
		for unit in side.units:
			unit.next_volley_at = 0.0 if unit.opening_volley else FIRST_ARROW_TIME
			unit.next_gun_at = GUN_TIME
	_snapshot()
	if attacker.alive_total() == 0 or defender.alive_total() == 0:
		var winner := BattleRecord.ATTACKER if defender.alive_total() == 0 else BattleRecord.DEFENDER
		_finish(winner, BattleRecord.EndReason.NO_ARMY)


## Runs a whole battle with nobody retreating.
## The battle's terrain and weather (M21b, BattleField); call before the first step.
func set_field(terrain: int, weather: int) -> BattleSimulator:
	record.terrain = terrain
	record.weather = weather
	record.weather_before = weather
	return self


## The weather turns during this battle (M27c, BattleField.plan_change; {} = it stays).
func set_weather_change(change: Dictionary) -> BattleSimulator:
	_weather_change = change
	return self


func _turn_weather() -> void:
	if _weather_change.is_empty() or time < _weather_change.time:
		return
	record.weather_before = record.weather
	record.weather = _weather_change.weather
	record.weather_since = time
	_weather_change = {}
	record.events.append({"time": time, "type": &"weather", "side": BattleRecord.NO_SIDE, "unit": -1,
			"weather": record.weather})


static func simulate(attacker: BattleSide, defender: BattleSide, seed_value: int,
		terrain: int = BattleField.Terrain.PLAIN, weather: int = BattleField.Weather.SUNNY) -> BattleRecord:
	var simulator := BattleSimulator.new(attacker, defender, seed_value).set_field(terrain, weather)
	while not simulator.finished:
		simulator.step()
	return simulator.record


## Advances the battle by one TICK.
func step() -> void:
	if finished:
		return
	_hits = [[], []]
	_charges = []
	for s in 2:
		for unit in _sides[s].units:
			_hits[s].append([])
	if _ticks == 0:
		for s in 2:
			_use_opening(s)
		# Uy chấn (M20e): the enemy enters the field shaken.
		for s in 2:
			var drop := _sides[s].enemy_morale_drop
			if drop > 0.0:
				for unit in _sides[1 - s].units:
					if not unit.is_steadfast():
						unit.morale = maxf(MIN_START_MORALE, unit.morale - drop)
		# Resting brings morale back to where the battle began, stratagems included (M20c).
		for side in _sides:
			for unit in side.units:
				unit.start_morale = unit.morale
	_turn_weather()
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
	for charge in _charges:
		charge[0]["killed"] = roundi(charge[1].kills_by[&"charge"] - charge[2])
	for s in 2:
		for i in _sides[s].units.size():
			_rest(s, _sides[s].units[i])
			_steady(s, _sides[s].units[i])
			_update_morale(s, i)
		_check_general(s)
	for s in 2:
		_use_later_stratagems(s)
	_check_decisions()
	_moved = [false, false]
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
		_moved[side] = true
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
		unit.flank_at = maxf(time, CONTACT_TIME) + maxf(MIN_FLANK_TIME, FLANK_TIME - _sides[side].flank_time_cut - unit.flank_cut)
		record.events.append({"time": time, "type": &"flank", "side": side, "unit": i})
	if not sent.is_empty():
		_moved[side] = true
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
				if unit.is_active() and not unit.is_flanking() and unit.row == front and not unit.is_steadfast():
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
	_add_mult(unit, stat, amount)
	_skill_ends.append([time + seconds, unit, stat, amount])


func _add_mult(unit: BattleSide.Unit, stat: StringName, amount: float) -> void:
	match stat:
		&"attack":
			unit.attack_mult += amount
		&"range":
			unit.range_mult += amount
		_:
			unit.defense_mult += amount


func _end_skills() -> void:
	for i in range(_skill_ends.size() - 1, -1, -1):
		var entry: Array = _skill_ends[i]
		if time + 0.0001 < entry[0]:
			continue
		_add_mult(entry[1], entry[2], -entry[3])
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
		var rest := REST_MORALE * _sides[s].rest_mult * (BattleField.SNOW_REST if record.weather == BattleField.Weather.SNOW else 1.0)
		unit.morale = minf(unit.start_morale, unit.morale + rest * TICK)


## Trấn Thủ (M27f): even units in melee find heart again, up to where they began.
func _steady(s: int, unit: BattleSide.Unit) -> void:
	if _sides[s].steady_morale > 0.0 and _ticks > 0 and _ticks % roundi(STEADY_INTERVAL / TICK) == 0 \
			and unit.is_active() and unit.morale < unit.start_morale:
		unit.morale = minf(unit.start_morale, unit.morale + _sides[s].steady_morale)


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


# --- Mid-battle decisions (GDD §51c, M25c) ------------------------------------------------

func _check_decisions() -> void:
	var s := decision_side
	if s == BattleRecord.NO_SIDE or pending_decision != &"" \
			or _decisions_shown >= BattleDecision.MAX_PER_BATTLE:
		return
	for situation in BattleDecision.SITUATIONS:
		if not _decisions_seen.has(situation) and decision_happens(s, situation):
			_decisions_seen.append(situation)
			if _decision_rng.randf() >= appear_chance:
				continue
			_decisions_shown += 1
			if auto_decide:
				_apply_decision(s, situation, BattleDecision.SAFE, BattleDecision.AUTO_POWER, true)
			else:
				pending_decision = situation
			return


func decision_happens(s: int, situation: StringName) -> bool:
	match situation:
		BattleDecision.GENERAL_FALLEN:
			return _sides[s].general_fallen
		BattleDecision.FLANKED:
			return _flankers_engaged(1 - s)
		BattleDecision.FRONT_SHAKEN:
			if not is_melee_started():
				return false
			var condition := _row_condition(s, _sides[s].front_row(), true)
			return condition >= 0.0 and condition <= BattleDecision.SHAKEN_SHARE
		BattleDecision.ENEMY_BREAKING:
			if not is_melee_started():
				return false
			var start := 0
			var fighting := 0
			for unit in _sides[1 - s].units:
				start += unit.start_soldiers
				fighting += unit.alive() if unit.is_active() else 0
			return start > 0 and fighting <= start * BattleDecision.BREAKING_SHARE
	return false


## The player answers the pending situation (0 or 1).
func decide(choice: int) -> void:
	if pending_decision == &"":
		return
	var situation := pending_decision
	pending_decision = &""
	choice = clampi(choice, 0, 1)
	_apply_decision(decision_side, situation, choice, BattleDecision.power_of(choice), false)


## The machine answers the pending situation and every later one (skipping the battle).
func decide_automatically() -> void:
	auto_decide = true
	decide_by_machine()


## The machine answers the pending situation only (the player let the time run out).
func decide_by_machine() -> void:
	if pending_decision != &"":
		var situation := pending_decision
		pending_decision = &""
		_apply_decision(decision_side, situation, BattleDecision.SAFE, BattleDecision.AUTO_POWER, true)


func _apply_decision(s: int, situation: StringName, choice: int, power: float, auto: bool) -> void:
	var ours := _sides[s]
	var enemy := _sides[1 - s]
	var success := _decision_rng.randf() < success_chances[choice] + BattleDecision.nerve(ours, choice)
	record.events.append({"time": time, "type": &"decision", "side": s, "unit": -1,
			"situation": situation, "choice": choice, "auto": auto, "success": success})
	if not success:
		# The order goes wrong: nothing gained, the ranks waver.
		for unit in ours.units:
			if unit.is_active() and not unit.is_steadfast():
				unit.morale = maxf(MIN_START_MORALE, unit.morale - BattleDecision.FAIL_MORALE)
		return
	if not auto:
		for unit in ours.units:
			if unit.is_active():
				unit.morale += BattleDecision.CHEER_MORALE
	match [situation, choice]:
		[BattleDecision.FRONT_SHAKEN, 0]:
			var front := ours.front_row()
			for unit in ours.units:
				if unit.is_active() and not unit.is_flanking() and unit.row == front:
					unit.hold_until = maxf(unit.hold_until, time + BattleDecision.HOLD_TIME * power)
		[BattleDecision.FRONT_SHAKEN, 1]:
			for unit in ours.units:
				if unit.is_active() and unit.data.is_ranged():
					_timed_bonus(unit, &"range", BattleDecision.SUPPORT_RANGE * power, BattleDecision.EFFECT_TIME)
		[BattleDecision.FLANKED, 0]:
			var rear := ours.rear_row()
			for unit in ours.units:
				if unit.is_active() and not unit.is_flanking() and unit.row == rear:
					_timed_bonus(unit, &"defense", BattleDecision.WALL_DEFENSE * power, BattleDecision.WALL_TIME)
		[BattleDecision.FLANKED, 1]:
			var shooters := 0
			for unit in ours.units:
				if unit.is_active() and not unit.is_flanking() and unit.data.is_ranged():
					shooters += 1
			var share := minf(BattleDecision.FOCUS_MAX_SHARE, BattleDecision.FOCUS_SHARE_PER_UNIT * shooters) * power
			for unit in enemy.units:
				if unit.is_active() and unit.is_flanking():
					unit.soldiers = maxf(0.0, unit.soldiers - unit.soldiers * share)
					if not unit.is_steadfast():
						unit.morale = maxf(0.0, unit.morale - BattleDecision.FOCUS_MORALE * power)
		[BattleDecision.ENEMY_BREAKING, 0]:
			for unit in ours.units:
				if unit.is_active():
					_timed_bonus(unit, &"attack", BattleDecision.PURSUE_ATTACK * power, BattleDecision.EFFECT_TIME)
		[BattleDecision.ENEMY_BREAKING, 1]:
			for unit in enemy.units:
				if unit.is_active() and not unit.is_steadfast():
					unit.morale = maxf(0.0, unit.morale - BattleDecision.PRESS_MORALE * power)
		[BattleDecision.GENERAL_FALLEN, 0]:
			for unit in ours.units:
				if unit.is_active():
					unit.morale = minf(maxf(unit.start_morale, unit.morale), unit.morale + BattleDecision.STEADY_MORALE * power)
		[BattleDecision.GENERAL_FALLEN, 1]:
			for unit in ours.units:
				if unit.is_active():
					_timed_bonus(unit, &"attack", BattleDecision.REVENGE_ATTACK * power, BattleDecision.EFFECT_TIME)
					if not unit.is_steadfast():
						unit.morale = maxf(MIN_START_MORALE, unit.morale - BattleDecision.REVENGE_MORALE)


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


## Opening stratagems of the side's advisor are always used on the first tick (GDD §46.4, M20f).
func _use_opening(s: int) -> void:
	for stratagem in _sides[s].stratagems:
		if stratagem.trigger == StratagemData.Trigger.OPENING:
			_use_stratagem(s, stratagem)


## After each tick: periodic stratagems are tried every PERIODIC_INTERVAL with the side's
## periodic_chance, situational ones are used when their situation happens; each only as many
## times as the side allows (periodic_uses / situation_uses).
func _use_later_stratagems(s: int) -> void:
	var side := _sides[s]
	if side.stratagems.is_empty():
		return
	var periodic_turn := _ticks > 0 and _ticks % roundi(PERIODIC_INTERVAL / TICK) == 0
	for stratagem in side.stratagems:
		match stratagem.trigger:
			StratagemData.Trigger.PERIODIC:
				if periodic_turn and _uses_left(s, stratagem) and _periodic_works(side):
					_use_stratagem(s, stratagem)
			StratagemData.Trigger.SITUATION:
				if _uses_left(s, stratagem) and _situation_happens(s, stratagem.situation):
					_use_stratagem(s, stratagem)
	_broken_seen[s] = _count_broken(s)


## One try of a periodic stratagem; the first failure may be tried again at once (Quỷ Mưu, M27f).
func _periodic_works(side: BattleSide) -> bool:
	if _rng.randf() < side.periodic_chance:
		return true
	if side.stratagem_retries <= 0:
		return false
	side.stratagem_retries -= 1
	return _rng.randf() < side.periodic_chance


func _uses_left(s: int, stratagem: StratagemData) -> bool:
	var side := _sides[s]
	var most := 1
	match stratagem.trigger:
		StratagemData.Trigger.PERIODIC:
			most = side.periodic_uses
		StratagemData.Trigger.SITUATION:
			most = side.situation_uses
	return side.stratagem_used.get(stratagem.stratagem_id, 0) < most


func _count_broken(s: int) -> int:
	var count := 0
	for unit in _sides[s].units:
		if unit.broken:
			count += 1
	return count


## Whether `situation` (StratagemData situation ids) is true for side `s` right now. Situations
## that happen once (a unit breaking, the enemy moving) are only true on the tick they happen.
func _situation_happens(s: int, situation: StringName) -> bool:
	match situation:
		StratagemData.OWN_BROKEN:
			return _count_broken(s) > _broken_seen[s]
		StratagemData.ENEMY_MOVES:
			return _moved[1 - s]
		StratagemData.GENERAL_FALLEN:
			return _sides[s].general_fallen
		StratagemData.ENEMY_LARGEST_HALF:
			var largest: BattleSide.Unit = null
			for unit in _sides[1 - s].active_units():
				if largest == null or unit.start_soldiers > largest.start_soldiers:
					largest = unit
			return largest != null and largest.alive() < largest.start_soldiers * 0.5
		StratagemData.FRONT_HALF:
			var front := _sides[s].front_row()
			var alive := 0.0
			var start := 0.0
			for unit in _sides[s].units:
				if unit.row == front and unit.flank_at < 0.0:
					alive += unit.alive()
					start += unit.start_soldiers
			return start > 0.0 and alive < start * 0.5
	return false


## Uses one stratagem: its effect on its targets (Hỏa công sư and Thần cơ make it stronger), the
## "stratagem" event, and maybe a second one by Liên hoàn kế (`chained`: this one was).
func _use_stratagem(s: int, stratagem: StratagemData, chained: bool = false) -> void:
	var side := _sides[s]
	var targets := _stratagem_targets(s, stratagem)
	if targets.is_empty():
		return
	side.stratagem_used[stratagem.stratagem_id] = side.stratagem_used.get(stratagem.stratagem_id, 0) + 1
	var points := side.strategy
	var power := 1.0
	if stratagem.stratagem_id == Advisors.FIRE_ATTACK:
		power += side.fire_power
		if record.weather == BattleField.Weather.RAIN:
			power *= BattleField.RAIN_FIRE
		elif record.weather == BattleField.Weather.WIND:
			power *= BattleField.WIND_FIRE
	if stratagem.trigger == StratagemData.Trigger.SITUATION:
		power += side.situation_power
	var on_enemy := stratagem.targets_enemy()
	for unit in targets:
		if on_enemy and unit.fire_immune and stratagem.stratagem_id == Advisors.FIRE_ATTACK:
			continue  # Thuẫn tường (M27b)
		var loss := (stratagem.soldier_loss_base + stratagem.soldier_loss_per_point * points) * power
		var before := unit.soldiers
		unit.soldiers = maxf(0.0, unit.soldiers * (1.0 - minf(0.9, loss)))
		if on_enemy:
			side.stratagem_kills += before - unit.soldiers
		if not (on_enemy and unit.is_steadfast()):  # Tĩnh tâm (M16f)
			unit.morale += (stratagem.morale_base + stratagem.morale_per_point * points) * power
		unit.attack_mult += (stratagem.attack_base + stratagem.attack_per_point * points) * power
		unit.defense_mult += (stratagem.defense_base + stratagem.defense_per_point * points) * power
		unit.range_mult = maxf(0.1, unit.range_mult + (stratagem.range_base + stratagem.range_per_point * points) * power)
	record.events.append({"time": time, "type": &"stratagem", "side": s, "unit": -1,
			"stratagem": stratagem.stratagem_id, "chained": chained})
	if chained or side.linked_chance <= 0.0 or _rng.randf() >= side.linked_chance:
		return
	# Liên hoàn kế: another stratagem with uses left follows at once.
	var others: Array[StratagemData] = []
	for other in side.stratagems:
		if other != stratagem and _uses_left(s, other):
			others.append(other)
	if not others.is_empty():
		_use_stratagem(s, others[_rng.randi_range(0, others.size() - 1)], true)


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
		StratagemData.Target.ENEMY_REAR:
			var rear := _sides[1 - s].rear_row()
			return enemy.filter(func(u: BattleSide.Unit) -> bool: return u.row == rear and u.flank_at < 0.0)
	return enemy


func _fire_guns(s: int) -> void:
	if time < GUN_TIME:
		return
	for i in _sides[s].units.size():
		var unit := _sides[s].units[i]
		if unit.is_active() and unit.data.attack_kind == UnitData.AttackKind.GUN and unit.gun_shots > 0 \
				and time + 0.0001 >= unit.next_gun_at and not (unit.has_fired and _is_in_melee(s, unit)):
			unit.has_fired = true
			unit.gun_shots -= 1
			unit.next_gun_at = time + EXTRA_GUN_DELAY
			_ranged_attack(s, unit, GUN_FACTOR, unit.data.volley_all_rows)
			record.events.append({"time": time, "type": &"gun_volley", "side": s, "unit": i,
					"all_rows": unit.data.volley_all_rows})
			if unit.data.melee_after_volley and unit.gun_shots <= 0:
				unit.row = UnitData.Row.FRONT


func _fire_arrows(s: int) -> void:
	for i in _sides[s].units.size():
		var unit := _sides[s].units[i]
		if not unit.is_active() or unit.data.attack_kind != UnitData.AttackKind.BOW:
			continue
		if time + 0.0001 < unit.next_volley_at or _is_in_melee(s, unit):
			continue
		unit.next_volley_at = maxf(unit.next_volley_at, FIRST_ARROW_TIME if unit.volleys == 0 else 0.0) \
				+ unit.data.reload_time * maxf(0.3, 1.0 - unit.reload_cut)
		_ranged_attack(s, unit, ARROW_FACTOR, true)
		unit.volleys += 1
		record.events.append({"time": time, "type": &"arrow_volley", "side": s, "unit": i})
		if unit.has_closed_in():  # horse archers ride in after their last volley (M16f)
			unit.row = UnitData.Row.FRONT


## Arrows rain on every row; bullets hit the front row. Damage within a row is split by soldiers.
func _ranged_attack(s: int, source: BattleSide.Unit, factor: float, spread_over_rows: bool) -> void:
	_shoot_at(s, source, factor, _pick_targets(1 - s, spread_over_rows))


## One volley of `source` at `targets` (unit index of the other side -> its share of the volley).
func _shoot_at(s: int, source: BattleSide.Unit, factor: float, targets: Dictionary) -> void:
	factor *= shooting_factor(s, source.data, source) * source.shot_mult
	for target_index in targets:
		var target := _sides[1 - s].units[target_index]
		var armor := target.data.armor * target.defense_mult * (1.0 - minf(0.9, source.data.armor_pierce + source.pierce_bonus))
		var ratio := _ratio(source.range_attack(), armor)
		var cut := 1.0 - minf(0.9, target.ranged_cut)
		_hit(1 - s, target_index, source, source.alive() * source.data.damage_per_soldier * ratio * factor * cut
				* targets[target_index], &"ranged")
		if source.shot_morale > 0.0 and not target.is_steadfast():
			target.morale -= source.shot_morale


## What the field and the weather do to side `s`'s shooting with `data` (M21b, BattleField).
func shooting_factor(s: int, data: UnitData, unit: BattleSide.Unit = null) -> float:
	var factor := 1.0
	var weatherproof := unit != null and unit.weatherproof
	var gun := data.attack_kind == UnitData.AttackKind.GUN
	if record.terrain == BattleField.Terrain.FOREST and not gun:
		factor *= BattleField.FOREST_ARROWS
	elif record.terrain == BattleField.Terrain.HILL and s == BattleRecord.DEFENDER:
		factor *= BattleField.HILL_SHOOTING
	if weatherproof:  # Liên nỏ (M27b)
		return factor
	match record.weather:
		BattleField.Weather.RAIN:
			factor *= BattleField.RAIN_GUNS if gun else BattleField.RAIN_ARROWS
		BattleField.Weather.WIND:
			if not gun:
				factor *= BattleField.WIND_ARROWS
		BattleField.Weather.FOG:
			if time - record.weather_since < BattleField.FOG_TIME:
				factor *= BattleField.FOG_SHOOTING
	return factor


## A cavalry charge's share left by the field and the weather (M21b).
func cavalry_charge_factor() -> float:
	var factor := 1.0
	if record.terrain == BattleField.Terrain.FOREST:
		factor *= BattleField.FOREST_CAVALRY_CHARGE
	if record.weather == BattleField.Weather.SNOW:
		factor *= BattleField.SNOW_CAVALRY_CHARGE
	return factor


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
	# The high ground (M21b).
	var ground := BattleField.HILL_DEFENSE if record.terrain == BattleField.Terrain.HILL and side == BattleRecord.DEFENDER else 1.0
	for target_index in info.ids:
		var target := _sides[side].units[target_index]
		info.shares.append(targets[target_index])
		info.defenses.append(target.melee_defense() * ground)
		info.cavalry.append(target.data.is_cavalry)
		info.resists.append(minf(0.95, target.data.charge_resist + target.charge_resist_bonus))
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
		# "blocked": it hit a unit that resists charges (spearmen, M21a: "Bị chặn!" over the field).
		var event := {"time": time, "type": &"charge", "side": s, "unit": i, "killed": 0,
				"blocked": targets.resists.any(func(resist: float) -> bool: return resist > 0.0)}
		record.events.append(event)
		_charges.append([event, unit, unit.kills_by[&"charge"]])
	unit.last_melee = time
	var alive := unit.alive() * (SWAP_PENALTY if unit.is_moving() else 1.0)
	var base_attack := unit.melee_attack()
	var pierce := 1.0 - unit.defense_pierce
	var charge_attack := (unit.data.charge_attack + unit.charge_flat) * unit.charge_mult
	if unit.data.is_cavalry:
		charge_attack *= cavalry_charge_factor()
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
			attack *= 1.0 + unit.data.charge_resist + unit.cavalry_bonus
		var casualties := alive * _ratio(attack, defense) * MELEE_RATE * TICK
		_sides[1 - s].units[ids[t]].last_melee = time
		_hit(1 - s, ids[t], unit, casualties * per_soldier * targets.shares[t])
		if charging:
			var resist: float = 0.0 if unit.unblockable else targets.resists[t]
			var shock: float = alive * _ratio(charge_attack, defense) * CHARGE_FACTOR * (1.0 - resist)
			_hit(1 - s, ids[t], unit, shock * per_soldier * targets.shares[t], &"charge")
			# Trọng kỵ / Khinh kỵ (M27b): the blow shakes them.
			var shaken := unit.charge_morale + (unit.flank_shock if flanking else 0.0)
			var target := _sides[1 - s].units[ids[t]]
			if shaken > 0.0 and not target.is_steadfast():
				target.morale -= shaken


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


func _hit(side: int, unit_index: int, source: BattleSide.Unit, casualties: float, kind: StringName = &"melee") -> void:
	if casualties > 0.0:
		_hits[side][unit_index].append([source, casualties * _rng.randf_range(1.0 - VARIANCE, 1.0 + VARIANCE), kind])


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
		var kills: float = hit[1] / target.data.hit_points * effective
		hit[0].kills += kills
		hit[0].kills_by[hit[2]] += kills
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
	if unit.alive() > 0 and unit.morale <= 0.0 and not unit.unbreakable and time >= unit.unbreakable_until:
		unit.broken = true
		record.events.append({"time": time, "type": &"broken", "side": s, "unit": i})
		_enemy_broke(1 - s)


## M27b: an enemy unit of side `s`'s foe broke: Cuồng chiến / La hán gain morale, Đột trận lifts
## its whole front row.
func _enemy_broke(s: int) -> void:
	var side := _sides[s]
	var front := side.front_row()
	var lift := 0.0
	for unit in side.units:
		if unit.is_active():
			unit.morale += unit.rout_morale
			lift += unit.rout_front_morale
	if lift > 0.0:
		for unit in side.units:
			if unit.is_active() and unit.row == front and not unit.is_flanking():
				unit.morale += lift


## The commander falls once their bodyguard breaks or dies: every other unit of the side loses
## Generals.FALL_MORALE_LOSS morale (GDD §8, M11d); steadfast units (Tĩnh tâm, Kiên giáp, M16f) lose none.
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
				if other != unit and other.is_active() and not other.is_steadfast():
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

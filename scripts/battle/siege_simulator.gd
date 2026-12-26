class_name SiegeSimulator
extends BattleSimulator
## A siege in two stages (GDD §58b, M31b), one battle to everyone outside: the same sides, one record.
##
## Stage.WALL: the attackers' front row pushes the gate, their middle row climbs ladders and fights the
## squads on the wall, their rear row shoots up at those squads; artillery fires once, before anyone
## climbs. Riders and generals wait outside. The defenders on the wall (as many squads as the fortress
## level allows) shoot down or fight the climbers; a squad down to half its soldiers or morale leaves the
## wall. Climbers go on until their morale is gone. The stage is passed when the gate falls or the whole
## wall is taken (event &"breached"), and lost when nobody can attack any more or the time runs out.
##
## Stage.CITY: an ordinary battle (BattleSimulator) between those who are left, its clock starting anew;
## half of the lost morale is back. General skills, stratagems and orders belong to this stage only.
##
## Events of the wall: gun_volley / arrow_volley with "targets" (unit indexes of the other side),
## on_wall {unit, slot}, wall_left {unit, slot}, slot_taken {unit, slot}, breached {by: &"gate" / &"wall"}.

enum Stage { WALL, CITY }
enum Role { WAIT, GATE, CLIMB, SHOOT, CANNON }

const MAX_LEVEL := 6
## By fortress level (1 … 6): seconds the gate stands against a force as large as the defenders, and the
## squads that fit on the wall.
const GATE_TIME: Array[float] = [12.0, 16.0, 20.0, 25.0, 30.0, 36.0]
const WALL_SQUADS: Array[int] = [3, 4, 5, 6, 7, 8]
## The gate counts this share of a force as its front row; a garrison smaller than MIN_FORCE still has a
## sound gate. More men than fit at the gate push no faster than MAX_PUSH.
const FRONT_SHARE := 0.4
const MIN_FORCE := 80
const MAX_PUSH := 2.0
const PUSH_ATTACK := 9.0
const RIDER_PUSH := 0.6
## Artillery: the gate's share a full battery (BATTERY_POWER) breaks, for all batteries at most
## CANNON_GATE_CAP, and what it does to the squads on the wall against a volley in the field.
const CANNON_TIME := 1.5
const BATTERY_POWER := 34.0
const CANNON_GATE := 0.06
const CANNON_GATE_CAP := 0.5
const CANNON_WALL := 0.7
## Seconds on the ladder, and walking along the wall to the next squad.
const CLIMB_TIME := 6.0
const WALK_TIME := 1.5
## Squads of ours that find room against one defending squad.
const FIGHTERS_PER_SLOT := 2
const WALL_MELEE_RATE := 0.11
## Shooting up at men behind battlements.
const SHOOT_UP := 0.75
## Arrows and powder lie ready on the wall: its shooters are this much faster.
const WALL_RATE := 1.25
## Climbers have nowhere to hide.
const ON_LADDER_HARM := 1.25
const WALL_GUN_RELOAD := 12.0
## How the wall shares its fire: while our squads climb they draw most of it.
const FIRE_CLIMBERS := 1.2
const FIRE_GATE := 0.5
const FIRE_REAR := 0.3
const FIRE_GATE_ALONE := 1.2
const FIRE_REAR_ALONE := 0.8
const LEAVE_WALL := 0.5
const MORALE_BACK := 0.5
## A third of the places on the wall go to melee squads when there are any.
const WALL_FIGHTERS := 3

var stage := Stage.WALL
var level := 1
var gate_max := 0.0
var gate := 0.0
## Defending unit on each place of the wall, or -1 once it left; and whether ours stand there.
var slots: Array[int] = []
var taken: Array[bool] = []
## Attacking unit -> its place on the wall, how far up the ladder (0 … 1), when it is done walking.
var post: Dictionary[int, int] = {}
var climbed: Dictionary[int, float] = {}
var walking: Dictionary[int, float] = {}
var wall_duration := 0.0
var _roles: Array[int] = []
var _cannon_share := 0.0
var _next_shot := {}
## Per side: morale and soldiers of every unit as the siege began.
var _full_morale: Array = [[], []]


func _init(attacker: BattleSide, defender: BattleSide, seed_value: int, fort_level: int = 1) -> void:
	super(attacker, defender, seed_value)
	level = clampi(fort_level, 1, MAX_LEVEL)
	gate_max = GATE_TIME[level - 1] * maxf(MIN_FORCE, defender.start_total()) * FRONT_SHARE
	gate = gate_max
	_man_the_wall()


static func wall_squads(fort_level: int) -> int:
	return WALL_SQUADS[clampi(fort_level, 1, MAX_LEVEL) - 1]


## What a fortress is worth to its defenders, for a rough comparison (ForceCompare).
static func worth(fort_level: int) -> float:
	return 0.05 * clampi(fort_level, 1, MAX_LEVEL)


## Whether `unit` may stand on the wall: on foot, no battery, no general.
static func fits_wall(unit: BattleSide.Unit) -> bool:
	return not (_is_general(unit) or unit.data.is_cavalry or unit.data.volley_all_rows)


static func _is_general(unit: BattleSide.Unit) -> bool:
	return unit.is_general_guard or unit.deputy != null


## Shooters first, a third of the places for the best melee squads.
func _man_the_wall() -> void:
	var units := _sides[BattleRecord.DEFENDER].units
	var shooters: Array[int] = []
	var fighters: Array[int] = []
	for i in units.size():
		if fits_wall(units[i]):
			(shooters if units[i].data.is_ranged() else fighters).append(i)
	shooters.sort_custom(func(a: int, b: int) -> bool:
			return units[a].range_attack() * units[a].alive() > units[b].range_attack() * units[b].alive())
	fighters.sort_custom(func(a: int, b: int) -> bool:
			return units[a].melee_defense() * units[a].alive() > units[b].melee_defense() * units[b].alive())
	var room := wall_squads(level)
	var melee := mini(fighters.size(), maxi(room / WALL_FIGHTERS, room - shooters.size()))
	var chosen: Array[int] = []
	chosen.append_array(shooters.slice(0, room - melee))
	# The fighters spread out between the shooters.
	for i in melee:
		chosen.insert(mini(chosen.size(), i * 3 + 1), fighters[i])
	slots = chosen
	taken.resize(slots.size())
	taken.fill(false)


# --- What the view asks -------------------------------------------------------------------------

## What the attacking unit does in front of the wall; follows the rows until the stage begins.
func role_of(i: int) -> int:
	return _roles[i] if i < _roles.size() else _role_by_row(_sides[BattleRecord.ATTACKER].units[i])


static func _role_by_row(unit: BattleSide.Unit) -> int:
	if _is_general(unit) or unit.data.is_cavalry:
		return Role.WAIT
	if unit.data.volley_all_rows:
		return Role.CANNON
	match unit.row:
		UnitData.Row.FRONT:
			return Role.GATE
		UnitData.Row.MIDDLE:
			return Role.CLIMB
	return Role.SHOOT if unit.data.is_ranged() else Role.WAIT


func slot_of_defender(i: int) -> int:
	return slots.find(i)


func is_on_top(i: int) -> bool:
	return climbed.get(i, 0.0) >= 1.0


func gate_share() -> float:
	return clampf(gate / gate_max, 0.0, 1.0)


# --- The wall -------------------------------------------------------------------------------------

func step() -> void:
	if finished:
		return
	if stage == Stage.CITY:
		super()
		return
	if _ticks == 0:
		_begin_wall()
	_hits = [[], []]
	for s in 2:
		for unit in _sides[s].units:
			_hits[s].append([])
	_turn_weather()
	_send_reserves()
	_fire_cannon()
	_shoot_up()
	_shoot_down()
	_climb()
	_fight_on_wall()
	_push_gate()
	for s in 2:
		for i in _sides[s].units.size():
			_apply_hits(_sides[s].units[i], _hits[s][i])
			_update_morale(s, i)
	_leave_wall()
	time += TICK
	_ticks += 1
	if _ticks % roundi(SNAPSHOT_INTERVAL / TICK) == 0:
		_snapshot()
	_check_wall()


func _begin_wall() -> void:
	for unit in _sides[BattleRecord.ATTACKER].units:
		_roles.append(_role_by_row(unit))
	for s in 2:
		for unit in _sides[s].units:
			unit.start_morale = unit.morale
			_full_morale[s].append(unit.morale)


func _with_role(role: int) -> Array[int]:
	var result: Array[int] = []
	var units := _sides[BattleRecord.ATTACKER].units
	for i in units.size():
		if role_of(i) == role and units[i].is_active():
			result.append(i)
	return result


## Nobody at the gate or on the ladders any more: whoever waits behind goes to the gate, foot soldiers
## first, then the shooters and gunners, riders last.
func _send_reserves() -> void:
	if not _with_role(Role.GATE).is_empty() or not _with_role(Role.CLIMB).is_empty():
		return
	var units := _sides[BattleRecord.ATTACKER].units
	var foot: Array[int] = []
	var riders: Array[int] = []
	for i in _with_role(Role.WAIT):
		if not _is_general(units[i]):
			(riders if units[i].data.is_cavalry else foot).append(i)
	for group: Array[int] in [foot, _with_role(Role.SHOOT) + _with_role(Role.CANNON), riders]:
		if not group.is_empty():
			for i in group:
				_roles[i] = Role.GATE
			return


func _fire_cannon() -> void:
	if time + 0.0001 < CANNON_TIME or time >= CANNON_TIME + TICK - 0.0001:
		return
	var targets := _spread(BattleRecord.DEFENDER, _on_wall(false), CANNON_WALL)
	for i in _with_role(Role.CANNON):
		var unit := _sides[BattleRecord.ATTACKER].units[i]
		_volley(BattleRecord.ATTACKER, i, targets, GUN_FACTOR)
		var share := unit.alive() * unit.data.damage_per_soldier / BATTERY_POWER * CANNON_GATE
		_cannon_share += share
		gate -= gate_max * minf(share, maxf(0.0, CANNON_GATE_CAP - _cannon_share + share))


## The defending units still on the wall; `free` leaves out those our squads are fighting.
func _on_wall(free: bool) -> Array[int]:
	var result: Array[int] = []
	for slot in slots.size():
		if slots[slot] >= 0 and not (free and not _fighters_at(slot).is_empty()):
			result.append(slots[slot])
	return result


## Our rear shoots until the last enemy shooter has left the wall, never into a fight.
func _shoot_up() -> void:
	var units := _sides[BattleRecord.DEFENDER].units
	var targets := _on_wall(true)
	if not _on_wall(false).any(func(i: int) -> bool: return units[i].data.is_ranged()) or targets.is_empty():
		return
	for i in _with_role(Role.SHOOT):
		_shoot(BattleRecord.ATTACKER, i, _spread(BattleRecord.DEFENDER, targets, SHOOT_UP))


func _shoot_down() -> void:
	var units := _sides[BattleRecord.ATTACKER].units
	var climbers: Array[int] = []
	for i in _with_role(Role.CLIMB):
		if not is_on_top(i):
			climbers.append(i)
	# Squads fighting on the wall still keep its eyes on them.
	var drawn := time >= CONTACT_TIME and not _with_role(Role.CLIMB).is_empty()
	var gate_crew := _with_role(Role.GATE)
	var rear := _with_role(Role.SHOOT) + _with_role(Role.CANNON)
	var shares := _spread(BattleRecord.ATTACKER, climbers, FIRE_CLIMBERS if drawn else 0.0)
	for i: int in shares:
		if climbed.get(i, 0.0) > 0.0:
			shares[i] *= ON_LADDER_HARM
	shares.merge(_spread(BattleRecord.ATTACKER, gate_crew, FIRE_GATE if drawn else FIRE_GATE_ALONE))
	shares.merge(_spread(BattleRecord.ATTACKER, rear, FIRE_REAR if drawn else FIRE_REAR_ALONE))
	if units.is_empty() or shares.is_empty():
		return
	for i in _on_wall(true):
		if _sides[BattleRecord.DEFENDER].units[i].data.is_ranged():
			_shoot(BattleRecord.DEFENDER, i, shares)


## `weight` split over `targets` by their soldiers.
func _spread(side: int, targets: Array[int], weight: float) -> Dictionary:
	var total := 0
	for i in targets:
		total += _sides[side].units[i].alive()
	var result := {}
	if total > 0 and weight > 0.0:
		for i in targets:
			result[i] = weight * _sides[side].units[i].alive() / total
	return result


func _shoot(s: int, i: int, targets: Dictionary) -> void:
	var unit := _sides[s].units[i]
	var gun := unit.data.attack_kind == UnitData.AttackKind.GUN
	var key := Vector2i(s, i)
	if time + 0.0001 < _next_shot.get(key, GUN_TIME if gun else FIRST_ARROW_TIME):
		return
	_next_shot[key] = time + (WALL_GUN_RELOAD if gun else unit.data.reload_time) * maxf(0.3, 1.0 - unit.reload_cut) \
			/ (WALL_RATE if s == BattleRecord.DEFENDER else 1.0)
	_volley(s, i, targets, GUN_FACTOR if gun else ARROW_FACTOR)


func _volley(s: int, i: int, targets: Dictionary, factor: float) -> void:
	var unit := _sides[s].units[i]
	_shoot_at(s, unit, factor, targets)
	record.events.append({"time": time, "type": &"gun_volley" if unit.data.attack_kind == UnitData.AttackKind.GUN else &"arrow_volley",
			"side": s, "unit": i, "all_rows": unit.data.volley_all_rows, "targets": targets.keys()})


## Our squads at `slot` that are up and in the fight.
func _fighters_at(slot: int) -> Array[int]:
	var result: Array[int] = []
	for i: int in post:
		if post[i] == slot and is_on_top(i) and time >= walking.get(i, 0.0) and _sides[BattleRecord.ATTACKER].units[i].is_active():
			result.append(i)
	return result


func _assigned(slot: int) -> int:
	var count := 0
	for i: int in post:
		if post[i] == slot and _sides[BattleRecord.ATTACKER].units[i].is_active():
			count += 1
	return count


func _climb() -> void:
	if time < CONTACT_TIME:
		return
	for i in _with_role(Role.CLIMB):
		if not post.has(i):
			var slot := _choose_slot(-1)
			if slot >= 0:
				post[i] = slot
				climbed[i] = 0.0
		elif climbed[i] < 1.0:
			climbed[i] = minf(1.0, climbed[i] + TICK / CLIMB_TIME)
			if climbed[i] >= 1.0:
				record.events.append({"time": time, "type": &"on_wall", "side": BattleRecord.ATTACKER, "unit": i, "slot": post[i]})
		elif slots[post[i]] < 0 and time >= walking.get(i, 0.0):
			if not taken[post[i]]:
				taken[post[i]] = true
				record.events.append({"time": time, "type": &"slot_taken", "side": BattleRecord.ATTACKER, "unit": i, "slot": post[i]})
			var next := _choose_slot(post[i])
			if next >= 0 and slots[next] >= 0:
				walking[i] = time + WALK_TIME * absi(next - post[i])
				post[i] = next


## The place to climb to (`from` -1: the least crowded) or to walk to from `from` (the nearest), one that
## is still defended and has room; for those still below an empty one will do. -1 = wait.
func _choose_slot(from: int) -> int:
	var best := -1
	var best_score := INF
	for slot in slots.size():
		var crowd := _assigned(slot)
		if crowd >= FIGHTERS_PER_SLOT:
			continue
		if slots[slot] < 0 and from >= 0:
			continue
		var score := crowd * 10.0 + slot * 0.1 + (100.0 if slots[slot] < 0 else 0.0)
		if from >= 0:
			score = absf(slot - from) + crowd * 0.5
		if score < best_score:
			best_score = score
			best = slot
	return best


func _fight_on_wall() -> void:
	for slot in slots.size():
		if slots[slot] < 0:
			continue
		var fighters := _fighters_at(slot)
		if fighters.is_empty():
			continue
		var holder := _sides[BattleRecord.DEFENDER].units[slots[slot]]
		var total := 0
		for i in fighters:
			total += _sides[BattleRecord.ATTACKER].units[i].alive()
		for i in fighters:
			var unit := _sides[BattleRecord.ATTACKER].units[i]
			_blow(BattleRecord.ATTACKER, unit, slots[slot], holder, 1.0)
			_blow(BattleRecord.DEFENDER, holder, i, unit, float(unit.alive()) / maxi(1, total))


func _blow(s: int, unit: BattleSide.Unit, target_index: int, target: BattleSide.Unit, share: float) -> void:
	var ratio := _ratio(unit.melee_attack(), target.melee_defense() * (1.0 - unit.defense_pierce))
	_hit(1 - s, target_index, unit, unit.alive() * ratio * WALL_MELEE_RATE * TICK * unit.data.damage_per_soldier * share)


func _push_gate() -> void:
	if time < CONTACT_TIME:
		return
	var force := 0.0
	for i in _with_role(Role.GATE):
		var unit := _sides[BattleRecord.ATTACKER].units[i]
		force += unit.alive() * clampf(unit.melee_attack() / PUSH_ATTACK, 0.5, 1.6) * (RIDER_PUSH if unit.data.is_cavalry else 1.0)
	gate -= minf(force, gate_max / GATE_TIME[level - 1] * MAX_PUSH) * TICK


func _leave_wall() -> void:
	for slot in slots.size():
		var i := slots[slot]
		if i < 0:
			continue
		var unit := _sides[BattleRecord.DEFENDER].units[i]
		if not unit.is_active() or unit.alive() <= unit.start_soldiers * LEAVE_WALL \
				or unit.morale <= _full_morale[BattleRecord.DEFENDER][i] * LEAVE_WALL:
			slots[slot] = -1
			record.events.append({"time": time, "type": &"wall_left", "side": BattleRecord.DEFENDER, "unit": i, "slot": slot})


func _check_wall() -> void:
	if not _sides[BattleRecord.DEFENDER].has_active():
		_finish(BattleRecord.ATTACKER, BattleRecord.EndReason.ALL_BROKEN)
	elif gate <= 0.0:
		_breach(&"gate")
	elif _on_wall(false).is_empty() and _with_role(Role.CLIMB).any(func(i: int) -> bool: return is_on_top(i)):
		_breach(&"wall")
	elif not _sides[BattleRecord.ATTACKER].units.any(func(unit: BattleSide.Unit) -> bool:
			return unit.is_active() and not _is_general(unit)):
		_finish(BattleRecord.DEFENDER, BattleRecord.EndReason.ALL_BROKEN)
	elif time >= TIME_LIMIT - 0.0001:
		_finish(BattleRecord.DEFENDER, BattleRecord.EndReason.TIME_LIMIT)


## The way in is open: everyone with soldiers left goes on into the city, riders of ours first.
func _breach(by: StringName) -> void:
	gate = 0.0 if by == &"gate" else gate
	record.events.append({"time": time, "type": &"breached", "side": BattleRecord.ATTACKER, "unit": -1, "by": by})
	for s in 2:
		for i in _sides[s].units.size():
			var unit := _sides[s].units[i]
			var full: float = _full_morale[s][i]
			unit.morale = lerpf(clampf(unit.morale, 0.0, full), full, MORALE_BACK) if unit.morale < full else unit.morale
			unit.broken = false
			if s == BattleRecord.ATTACKER and unit.data.is_cavalry and not unit.data.is_ranged():
				unit.row = UnitData.Row.FRONT
	stage = Stage.CITY
	wall_duration = time
	if not _weather_change.is_empty():
		_weather_change.time = maxf(0.0, _weather_change.time - time)
	record.weather_before = record.weather
	record.weather_since = 0.0
	time = 0.0
	_ticks = 0
	record.snapshots.clear()
	_snapshot()


# --- Orders wait for the city ------------------------------------------------------------------------

func can_swap(side: int) -> bool:
	return stage == Stage.CITY and super(side)


func flankers(side: int) -> Array[int]:
	if stage == Stage.WALL:
		return []
	return super(side)


func can_use_skill(side: int) -> bool:
	return stage == Stage.CITY and super(side)


func _finish(winner: int, reason: BattleRecord.EndReason) -> void:
	super(winner, reason)
	record.duration = time + (wall_duration if stage == Stage.CITY else 0.0)

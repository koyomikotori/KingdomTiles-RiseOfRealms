class_name Army
extends RefCounted
## The kingdom's soldiers as a list of squads. Each recruitment adds one squad; a squad keeps
## its own soldier count after battles (GDD §7.6) and its own experience (GDD §8, M11e).

signal changed


class Squad:
	extends RefCounted
	var unit_id: StringName
	var soldiers: int
	## Average XP per soldier (Experience.squad_level).
	var xp := 0.0
	## On an expedition (M14i): no battles at home, no replenishment, cannot be disbanded.
	var away := false
	## What keeps an away squad busy in the realm phase (Realm, M18f), for the UI; "" = an expedition. Not saved.
	var duty := ""
	## Its row in battle (UnitData.Row) as the player last arranged it; -1 = its unit type's (M20c).
	var row := -1
	## The general whose corps it is in (GDD §50a, M24a); null = the garrison.
	var general: General = null
	## The saved corps (an index in the generals list) until link_corps; -1 = none.
	var corps_index := -1
	## The veteran trait path chosen at Tinh nhuệ (UnitTraits, M27b); NONE = not chosen.
	var trait_path := UnitTraits.NONE
	## The realm army (Realm.Force) it marches with, or null; set by Realm, not saved.
	var force: RefCounted = null

	func _init(p_unit_id: StringName, p_soldiers: int, p_xp: float = 0.0) -> void:
		unit_id = p_unit_id
		soldiers = p_soldiers
		xp = p_xp

	func level() -> int:
		return Experience.squad_level(xp)

	## Whose honors it fights under (M27b): the general of its realm army, else of its corps.
	func leader() -> General:
		if force != null and force.get("general") != null:
			return force.get("general")
		return general


var squads: Array[Squad] = []
## Multiplies every XP gain (the Võ tướng background, M18d; set by KingdomState, not saved).
var xp_rate := 1.0


func add_squad(unit_id: StringName, soldiers: int) -> void:
	if soldiers > 0:
		squads.append(Squad.new(unit_id, soldiers))
		changed.emit()


# --- Corps (GDD §50a, M24a) ----------------------------------------------------------------

## Squads a general leads by stars (index = stars); every CORPS_COMMAND_STEP Thống suất adds one.
const CORPS_BY_STARS: Array[int] = [3, 3, 3, 4, 4, 5, 6]
const CORPS_COMMAND_STEP := 5


static func corps_size(general: General) -> int:
	return CORPS_BY_STARS[clampi(general.stars, 0, CORPS_BY_STARS.size() - 1)] \
			+ general.total_command() / CORPS_COMMAND_STEP + general.corps_bonus + (Honors.level(general) if general.corps_honors else 0)


func corps_of(general: General) -> Array[Squad]:
	var result: Array[Squad] = []
	for squad in squads:
		if squad.general == general:
			result.append(squad)
	return result


## The squads at home that no general leads.
func garrison() -> Array[Squad]:
	return corps_of(null).filter(func(squad: Squad) -> bool: return not squad.away)


func has_room(general: General) -> bool:
	return general == null or corps_of(general).size() < corps_size(general)


## Moves a squad at home into `general`'s corps (null: the garrison). False when it is away or the
## corps is full.
func can_assign(squad: Squad, general: General) -> bool:
	return squads.has(squad) and not squad.away and (squad.general == general or has_room(general))


func assign(squad: Squad, general: General) -> bool:
	if not can_assign(squad, general):
		return false
	squad.general = general
	changed.emit()
	return true


## Moves every squad it can (in order, while the corps has room). Returns how many moved.
func assign_many(moving: Array, general: General) -> int:
	var moved := 0
	for squad: Squad in moving:
		if squad.general != general and can_assign(squad, general):
			squad.general = general
			moved += 1
	if moved > 0:
		changed.emit()
	return moved


## Moves soldiers from `from` into `into` (same unit type, both at home) until `into` has `full`;
## the XP is averaged by soldiers, an emptied `from` leaves the army. Returns the soldiers moved
## (GDD §51a, M25a).
func merge(into: Squad, from: Squad, full: int) -> int:
	if not can_merge(into, from, full):
		return 0
	var moved := mini(from.soldiers, full - into.soldiers)
	var total := into.soldiers + moved
	# M27b: the bigger squad's trait path stays.
	if from.soldiers > into.soldiers and from.trait_path != UnitTraits.NONE:
		into.trait_path = from.trait_path
	elif into.trait_path == UnitTraits.NONE:
		into.trait_path = from.trait_path
	into.xp = (into.xp * into.soldiers + from.xp * moved) / total
	into.soldiers = total
	from.soldiers -= moved
	if from.soldiers <= 0:
		squads.erase(from)
	changed.emit()
	return moved


func can_merge(into: Squad, from: Squad, full: int) -> bool:
	return into != from and into.unit_id == from.unit_id and not into.away and not from.away \
			and squads.has(into) and squads.has(from) and into.soldiers < full and from.soldiers > 0


## The general left: their squads join the garrison.
func release(general: General) -> void:
	for squad in corps_of(general):
		squad.general = null
	changed.emit()


## After a load: the saved corps indexes become generals.
func link_corps(generals: Array[General]) -> void:
	for squad in squads:
		squad.general = generals[squad.corps_index] if squad.corps_index >= 0 and squad.corps_index < generals.size() else null
		squad.corps_index = -1


## Sets a squad's soldier count; squads that reach 0 are removed.
func set_soldiers(squad: Squad, soldiers: int) -> void:
	squad.soldiers = maxi(0, soldiers)
	if squad.soldiers == 0:
		squads.erase(squad)
	changed.emit()


## Adds new soldiers (0 XP) to a squad: its average XP drops to xp × old / (old + added).
func add_soldiers(squad: Squad, added: int) -> void:
	if added <= 0:
		return
	var total := squad.soldiers + added
	squad.xp = squad.xp * squad.soldiers / total if total > 0 else 0.0
	squad.soldiers = total
	changed.emit()


func add_xp(squad: Squad, amount: float) -> void:
	if amount > 0.0:
		squad.xp += amount * xp_rate
		changed.emit()


## Barracks training: every squad gains `amount`, but never trains past
## Experience.TRAINING_MAX_LEVEL (squads already above it keep their XP), or with `elite` on to the
## top level at Experience.ELITE_TRAINING_SHARE speed past it.
func train(amount: float = Experience.TRAINING_XP, elite: bool = false) -> void:
	var veteran: float = Experience.SQUAD_LEVEL_XP[Experience.TRAINING_MAX_LEVEL]
	var cap: float = Experience.SQUAD_LEVEL_XP.back() if elite else veteran
	for squad in squads:
		if squad.xp >= cap:
			continue
		var gain := amount * xp_rate
		if squad.xp >= veteran:
			gain *= Experience.ELITE_TRAINING_SHARE
		squad.xp = minf(cap, squad.xp + gain)
	changed.emit()


func remove_squad(squad: Squad) -> void:
	squads.erase(squad)
	changed.emit()


func count_squads(unit_id: StringName = &"") -> int:
	if unit_id == &"":
		return squads.size()
	return squads.filter(func(s: Squad) -> bool: return s.unit_id == unit_id).size()


func count_soldiers(unit_id: StringName = &"") -> int:
	var total := 0
	for squad in squads:
		if unit_id == &"" or squad.unit_id == unit_id:
			total += squad.soldiers
	return total


## Total upkeep per turn: each squad pays its unit's upkeep.
func get_upkeep(units: Dictionary[StringName, UnitData]) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for squad in squads:
		var unit: UnitData = units.get(squad.unit_id)
		if unit != null:
			Economy.add_into(total, unit.upkeep)
	return total


## `generals`: the kingdom's list, to save each squad's corps by index.
func to_save(generals: Array[General] = []) -> Array:
	var result: Array = []
	for squad in squads:
		result.append({"unit": String(squad.unit_id), "soldiers": squad.soldiers, "xp": squad.xp, "away": squad.away,
				"row": squad.row, "corps": generals.find(squad.general) if squad.general != null else -1,
				"trait": squad.trait_path})
	return result


## Squads of unit types that no longer exist in `units` are dropped.
func load_save(data: Array, units: Dictionary[StringName, UnitData]) -> void:
	squads.clear()
	for entry: Dictionary in data:
		if units.has(StringName(entry.unit)) and int(entry.soldiers) > 0:
			squads.append(Squad.new(StringName(entry.unit), int(entry.soldiers), float(entry.xp)))
			squads.back().away = bool(entry.get("away", false))
			squads.back().row = clampi(int(entry.get("row", -1)), -1, UnitData.Row.BACK)
			squads.back().corps_index = int(entry.get("corps", -1))
			squads.back().trait_path = int(entry.get("trait", UnitTraits.NONE))
	changed.emit()

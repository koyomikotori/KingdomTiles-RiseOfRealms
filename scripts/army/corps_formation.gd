class_name CorpsFormation
extends RefCounted
## A corps' formation (GDD §51b, M25b): read off its squads, nothing to choose. A corps of at least
## MIN_SQUADS gets one: half or more cavalry, ranged or spear / shield squads make it Thiết kỵ,
## Vạn tiễn or Thiết bích (the biggest share first, in that order on a tie); otherwise a front,
## middle and back row make Tam tài. The garrison has none. Pure; KingdomState.bless_army applies it.

const NONE := &""
const CAVALRY := &"cavalry"
const ARROWS := &"arrows"
const WALL := &"wall"
const TRIAD := &"triad"
const SPECIAL: Array[StringName] = [CAVALRY, ARROWS, WALL]
const NAMES: Dictionary[StringName, String] = {CAVALRY: "Thiết kỵ", ARROWS: "Vạn tiễn", WALL: "Thiết bích", TRIAD: "Tam tài"}
const MIN_SQUADS := 3

const CHARGE := 0.25
const RANGE := 0.15
const DEFENSE := 0.15
const TRIAD_MORALE := 2.0
const TRIAD_ATTACK := 0.05


## Whether a unit type counts toward a special formation.
static func counts(formation: StringName, unit: UnitData) -> bool:
	match formation:
		CAVALRY:
			return unit.unit_type == UnitData.Type.CAVALRY
		ARROWS:
			return unit.is_ranged()
		WALL:
			return unit.unit_type in [UnitData.Type.SPEAR, UnitData.Type.SHIELD]
	return false


## The formation of `squads` (rows: a squad's battle row, UnitData.Row).
static func of(squads: Array, units: Dictionary, rows: Callable) -> StringName:
	if squads.size() < MIN_SQUADS:
		return NONE
	var best := NONE
	var best_count := 0
	for formation in SPECIAL:
		var count := _count(formation, squads, units)
		if count * 2 >= squads.size() and count > best_count:
			best = formation
			best_count = count
	if best != NONE:
		return best
	var seen := {}
	for squad: Army.Squad in squads:
		seen[rows.call(squad)] = true
	return TRIAD if seen.size() >= 3 else NONE


static func _count(formation: StringName, squads: Array, units: Dictionary) -> int:
	var count := 0
	for squad: Army.Squad in squads:
		if counts(formation, units[squad.unit_id]):
			count += 1
	return count


static func describe(formation: StringName) -> String:
	match formation:
		CAVALRY:
			return "xung kích +%d%%" % roundi(CHARGE * 100)
		ARROWS:
			return "bắn +%d%%" % roundi(RANGE * 100)
		WALL:
			return "phòng thủ +%d%%" % roundi(DEFENSE * 100)
		TRIAD:
			return "nhuệ khí +%d, công +%d%%" % [roundi(TRIAD_MORALE), roundi(TRIAD_ATTACK * 100)]
	return ""


## Applies the formation's bonus to one unit.
static func apply(formation: StringName, unit: BattleSide.Unit) -> void:
	match formation:
		CAVALRY:
			unit.charge_mult += CHARGE
		ARROWS:
			unit.range_mult += RANGE
		WALL:
			unit.defense_mult += DEFENSE
		TRIAD:
			unit.morale += TRIAD_MORALE
			unit.attack_mult += TRIAD_ATTACK

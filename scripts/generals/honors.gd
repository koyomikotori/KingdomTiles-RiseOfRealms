class_name Honors
extends RefCounted
## Corps honors (GDD §53b, M27b): a general who wins battles with their corps earns an honor title
## at WINS 5 / 15 / 30 wins. The title belongs to the general: their corps' squads get MORALE, and
## at the top level TOP_BONUS attack and defense; veteran traits (UnitTraits) open steps 2 and 3
## at levels 2 and 3. Lost when the general dies, is dismissed or sent as a hostage, or when their
## corps is wiped out in a battle (moving squads out by hand keeps it).

const WINS: Array[int] = [5, 15, 30]
const MORALE: Array[int] = [0, 1, 2, 3]
const TOP_BONUS := 1
const SUFFIXES: Array[String] = ["", "doanh", "quân", "thiên quân"]
## Named after the corps' most common unit type when the first level is reached.
const PREFIXES := {
	UnitData.Type.SWORD: "Thiết Kiếm", UnitData.Type.SPEAR: "Trường Thương", UnitData.Type.SHIELD: "Đằng Bài",
	UnitData.Type.CAVALRY: "Long Kỵ", UnitData.Type.BOW: "Thần Tiễn", UnitData.Type.CROSSBOW: "Cường Nỏ",
	UnitData.Type.FIREARM: "Hỏa Lôi", UnitData.Type.HORSE_ARCHER: "Phi Kỵ", UnitData.Type.MONK: "La Hán",
}
## Less than this share of one type: a mixed corps.
const MIXED_SHARE := 0.5
const MIXED := "Hổ Báo"


static func level(general: General) -> int:
	if general == null:
		return 0
	var result := 0
	for wins in WINS:
		if general.honor_wins >= wins:
			result += 1
	return result


## Wins needed for the next level, or 0 at the top.
static func next_wins(general: General) -> int:
	var lvl := level(general)
	return WINS[lvl] if lvl < WINS.size() else 0


## "Thiết Kỵ quân", or "" before the first level.
static func title(general: General) -> String:
	var lvl := level(general)
	if lvl == 0:
		return ""
	var prefix := general.honor_name if general.honor_name != "" else MIXED
	return "%s %s" % [prefix, SUFFIXES[lvl]]


## The prefix for a corps of these unit types (UnitData.Type values, one per squad).
static func name_for(types: Array) -> String:
	var counts := {}
	for type: int in types:
		counts[type] = counts.get(type, 0) + 1
	var best := -1
	for type: int in counts:
		if best < 0 or counts[type] > counts[best]:
			best = type
	if best < 0 or counts[best] < types.size() * MIXED_SHARE:
		return MIXED
	return PREFIXES.get(best, MIXED)


static func clear(general: General) -> void:
	if general != null:
		general.honor_wins = 0
		general.honor_name = ""


## The generals whose corps (or realm army, Army.Squad.leader) fought on `side`, with their squads' unit types: General -> types.
## Taken before the outcome is applied (BattleOutcome.apply_to_army).
static func corps_in(record: BattleRecord, side: int) -> Dictionary:
	var result := {}
	for unit in record.sides[side].units:
		var leader := unit.squad.leader() if unit.squad != null else null
		if leader != null and unit.ally == null:
			result.get_or_add(leader, []).append(unit.data.unit_type)
	return result


## After the outcome: each corps that fought gets the win (named at its first level); a corps left
## with no squads loses its title. Returns {"raised": [{general, level, title}], "lost": [General]}.
static func after_battle(army: Army, corps: Dictionary, won: bool) -> Dictionary:
	var raised: Array = []
	var lost: Array[General] = []
	for general: General in corps:
		if not army.squads.any(func(squad: Army.Squad) -> bool: return squad.leader() == general):
			if general.honor_wins > 0:
				lost.append(general)
			clear(general)
			continue
		if not won:
			continue
		var before := level(general)
		general.honor_wins += 1
		var after := level(general)
		if after > before:
			if general.honor_name == "":
				general.honor_name = name_for(corps[general])
			raised.append({"general": general, "level": after, "title": title(general)})
	return {"raised": raised, "lost": lost}

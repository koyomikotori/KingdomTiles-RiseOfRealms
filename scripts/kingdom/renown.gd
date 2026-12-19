class_name Renown
extends RefCounted
## Danh vọng and the ruler's rank (Tước vị, GDD §47c, M21c): points from edicts and big deeds; the
## rank follows the points and never drops. The rank gives nothing by itself: it is shown with the
## ruler's name and sets how many national policies there are room for (M21d). Owned by KingdomState.

signal promoted(rank: int)

const RANK_NAMES: Array[String] = ["Trấn chủ", "Huyện lệnh", "Thái thú", "Thứ sử", "Châu mục", "Vương"]
## Points each rank needs.
const RANK_POINTS: Array[int] = [0, 60, 160, 320, 560, 900]
## The rank shown once the ruler is crowned (GDD §40).
const EMPEROR_NAME := "Hoàng đế"

## Points per deed (KingdomState.note_deed); clans count by the square and once each (`honored`).
const DEEDS: Dictionary[StringName, int] = {&"battle_won": 2, &"castle": 10, &"expeditions_cleared": 10,
		&"town_taken": 10, &"nation_fallen": 30, &"nation_submitted": 20, &"wonder": 30}
const CLAN_SQUARE := 10

var points := 0
## Clans that already gave their points (allied or annexed): an alliance that ends and starts
## again, or an ally who joins later, gives nothing more.
var honored: Array[StringName] = []


static func rank_for(value: int) -> int:
	var rank := 0
	while rank + 1 < RANK_POINTS.size() and value >= RANK_POINTS[rank + 1]:
		rank += 1
	return rank


func rank() -> int:
	return rank_for(points)


## Points the next rank needs, or 0 at the top.
func next_points() -> int:
	var next := rank() + 1
	return RANK_POINTS[next] if next < RANK_POINTS.size() else 0


func add(amount: int) -> void:
	var before := rank()
	points += maxi(0, amount)
	if rank() > before:
		promoted.emit(rank())


## A clan of `squares` squares joined or allied with us.
func honor_clan(clan_id: StringName, squares: int) -> void:
	if not honored.has(clan_id):
		honored.append(clan_id)
		add(CLAN_SQUARE * squares)


func to_save() -> Dictionary:
	return {"points": points, "honored": honored.map(func(id: StringName) -> String: return String(id))}


## {} = a save from before M21c: what the kingdom did so far is counted from the state.
func load_save(data: Dictionary, state: KingdomState) -> void:
	honored.clear()
	if not data.is_empty():
		points = int(data.get("points", 0))
		for id in data.get("honored", []):
			honored.append(StringName(id))
		return
	points = DEEDS[&"battle_won"] * int(state.stats.battles_won) + DEEDS[&"castle"] * (state.castle_level - 1) \
			+ DEEDS[&"expeditions_cleared"] * int(state.stats.expeditions_cleared)
	for clan_id in state.diplomacy.clans:
		var clan := state.diplomacy.clans[clan_id]
		if clan.annexed or (clan.is_allied() and not clan.is_gone()):
			honored.append(clan_id)
			points += CLAN_SQUARE * clan.squares().size()
	if state.realm.active:
		points += DEEDS[&"town_taken"] * state.realm.captured_towns().size()

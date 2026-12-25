class_name Research
extends RefCounted
## Nghiên cứu kỹ thuật (GDD §47e, M21e): 15 techniques in 3 branches of 5 tiers, studied one at a
## time in the Học quán. Each needs the one before it in its branch, some also need techniques of
## the other branches (`needs`), and the castle's level (tier + 1). Paid when started, finished
## after turns_for(); lasting small gains, no burdens. Study goes on while the Học quán is being
## upgraded and waits while there is none. Owned by KingdomState, which asks `value(effect)`.

signal changed
signal finished(id: StringName)

const ACADEMY_ID: StringName = &"academy"
const BRANCHES: Array[String] = ["Nông công", "Quân bị", "Học thuật"]
const TIERS := 5
## Cost and turns by tier.
const COSTS: Array[Dictionary] = [
	{&"wood": 30, &"stone": 30},
	{&"wood": 50, &"stone": 50, &"ore": 8, &"hardwood": 8},
	{&"wood": 80, &"stone": 80, &"ore": 15, &"hardwood": 15},
	{&"wood": 120, &"stone": 120, &"ore": 25, &"hardwood": 25},
	{&"wood": 180, &"stone": 180, &"ore": 40, &"hardwood": 40},
]
const TURNS: Array[int] = [3, 4, 5, 6, 8]
const MIN_TURNS := 2
## The Học quán saves a turn for every this many levels above 1 (level 3: 1, level 5: 2).
const LEVELS_PER_TURN := 2

## id -> {name, branch, tier (0-based), needs (besides the previous tier), effects, text}. Effects are
## the ids KingdomState.modifier knows, signed like Policies'.
const LIST: Dictionary[StringName, Dictionary] = {
	&"irrigation": {"name": "Thủy lợi", "branch": 0, "tier": 0, "needs": [],
			"effects": {&"farm": 0.1}, "text": "Lương thực +10%"},
	&"prospecting": {"name": "Khai khoáng", "branch": 0, "tier": 1, "needs": [],
			"effects": {&"craft": 0.1}, "text": "Gỗ, đá, quặng, ngựa +10%"},
	&"architecture": {"name": "Kiến trúc", "branch": 0, "tier": 2, "needs": [],
			"effects": {&"build_cost": -0.1}, "text": "Chi phí xây và nâng cấp −10%"},
	&"logistics": {"name": "Kho vận", "branch": 0, "tier": 3, "needs": [&"armor"],
			"effects": {&"army_food": -0.1}, "text": "Lương thực nuôi quân −10%"},
	&"industry": {"name": "Bách công", "branch": 0, "tier": 4, "needs": [&"tactics"],
			"effects": {&"farm": 0.15, &"craft": 0.15}, "text": "Mọi sản lượng +15%"},
	&"steel": {"name": "Luyện thép", "branch": 1, "tier": 0, "needs": [],
			"effects": {&"melee": 0.05}, "text": "Tấn công cận chiến +5%"},
	&"armor": {"name": "Giáp trụ", "branch": 1, "tier": 1, "needs": [],
			"effects": {&"defense": 0.05}, "text": "Phòng thủ +5%"},
	&"bows": {"name": "Cung nỏ", "branch": 1, "tier": 2, "needs": [&"prospecting"],
			"effects": {&"bow": 0.08}, "text": "Sức bắn cung nỏ +8%"},
	&"cavalry": {"name": "Kỵ thuật", "branch": 1, "tier": 3, "needs": [],
			"effects": {&"charge": 0.15}, "text": "Xung kích +15%"},
	&"gunpowder": {"name": "Hỏa dược", "branch": 1, "tier": 4, "needs": [&"logistics", &"embassy"],
			"effects": {&"gun": 0.2}, "text": "Pháo và hỏa mai +20%"},
	&"schooling": {"name": "Giáo hóa", "branch": 2, "tier": 0, "needs": [],
			"effects": {&"training": 0.1}, "text": "Kinh nghiệm quân tướng +10%"},
	&"medicine": {"name": "Y thuật", "branch": 2, "tier": 1, "needs": [],
			"effects": {&"replenish": 0.2}, "text": "Quân ta hồi quân +20%"},
	&"tactics": {"name": "Binh thư", "branch": 2, "tier": 2, "needs": [&"steel"],
			"effects": {&"morale": 5.0}, "text": "Sĩ khí quân ta +5"},
	&"embassy": {"name": "Sứ lược", "branch": 2, "tier": 3, "needs": [&"architecture"],
			"effects": {&"envoy": 0.08}, "text": "Đàm phán thành công +8%"},
	&"statecraft": {"name": "Trị quốc", "branch": 2, "tier": 4, "needs": [&"logistics"],
			"effects": {&"policy_pace": 1.0}, "text": "Quốc sách lên bậc nhanh hơn 1/3"},
}

enum Result { OK, DONE, BUSY, NO_ACADEMY, NEEDS_TECH, CASTLE_TOO_LOW, CANNOT_AFFORD }

var done: Array[StringName] = []
## The technique being studied, &"" for none, and its turns left.
var current: StringName = &""
var turns_left := 0


## The technique of `branch` at `tier`.
static func at(branch: int, tier: int) -> StringName:
	for id in LIST:
		if LIST[id].branch == branch and LIST[id].tier == tier:
			return id
	return &""


## Everything `id` needs first: the tier before it, then its `needs`.
static func required(id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if LIST[id].tier > 0:
		result.append(at(LIST[id].branch, LIST[id].tier - 1))
	for need: StringName in LIST[id].needs:
		result.append(need)
	return result


static func castle_level_for(id: StringName) -> int:
	return int(LIST[id].tier) + 2


static func cost(id: StringName) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	result.assign(COSTS[LIST[id].tier])
	return result


static func turns_for(state: KingdomState, id: StringName) -> int:
	var level := maxi(1, state.board.highest_building_level(ACADEMY_ID))
	return maxi(MIN_TURNS, TURNS[LIST[id].tier] - (level - 1) / LEVELS_PER_TURN)


func has(id: StringName) -> bool:
	return done.has(id)


func missing(id: StringName) -> Array[StringName]:
	return required(id).filter(func(need: StringName) -> bool: return not has(need))


func check(state: KingdomState, id: StringName) -> Result:
	if has(id):
		return Result.DONE
	if current != &"":
		return Result.BUSY
	if state.board.count_buildings(ACADEMY_ID) == 0:
		return Result.NO_ACADEMY
	if not missing(id).is_empty():
		return Result.NEEDS_TECH
	if state.castle_level < castle_level_for(id):
		return Result.CASTLE_TOO_LOW
	if not state.stockpile.can_afford(cost(id)):
		return Result.CANNOT_AFFORD
	return Result.OK


func start(state: KingdomState, id: StringName) -> Result:
	var result := check(state, id)
	if result == Result.OK:
		current = id
		turns_left = turns_for(state, id)
		state.stockpile.spend(cost(id))
		changed.emit()
	return result


## A turn of study. Returns the technique it finished, or &"".
func end_turn(state: KingdomState) -> StringName:
	if current == &"" or state.board.count_buildings(ACADEMY_ID, true) == 0:
		return &""
	turns_left -= 1
	if turns_left > 0:
		return &""
	var id := current
	current = &""
	turns_left = 0
	done.append(id)
	changed.emit()
	finished.emit(id)
	return id


## What the finished techniques add to `effect`, signed.
func value(effect: StringName) -> float:
	var total := 0.0
	for id in done:
		total += LIST[id].effects.get(effect, 0.0)
	return total


func to_save() -> Dictionary:
	return {"done": done.map(func(id: StringName) -> String: return String(id)), "current": String(current),
			"turns_left": turns_left}


## {} = a save from before M21e: nothing studied.
func load_save(data: Dictionary) -> void:
	done.clear()
	for id in data.get("done", []):
		if LIST.has(StringName(id)):
			done.append(StringName(id))
	current = StringName(data.get("current", ""))
	if not LIST.has(current):
		current = &""
	turns_left = int(data.get("turns_left", 0)) if current != &"" else 0
	changed.emit()

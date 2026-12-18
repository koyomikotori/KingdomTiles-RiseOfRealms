class_name Policies
extends RefCounted
## Quốc sách (GDD §47d, M21d): lasting policies the player picks, one per slot; the ruler's rank
## gives the slots (SLOTS). Every policy has a gain and a fixed burden worth about half as much; no
## burden is the opposite of its own policy's gain and no two policies share one. Enacting costs
## resources and a policy stays MIN_TURNS turns. While in force each one also costs UPKEEP a turn; a
## turn it cannot be paid, every policy stops (gains and burdens) until it is paid again. Owned by
## KingdomState, which asks `value(effect)` where the rules apply: the signed sum in force.

signal changed

const GROUPS: Array[String] = ["Nội chính", "Quân sự", "Ngoại giao"]
## Resources a policy of each group costs, × Edicts.REWARD_SCALE by tier.
const COSTS: Array[Dictionary] = [{&"wood": 60, &"stone": 60}, {&"food": 80, &"ore": 20}, {&"food": 60, &"hardwood": 20}]
## What every policy in force costs a turn, by Edicts.tier (castle 1–2, 3–4, 5–6, realm phase).
const UPKEEP: Array[Dictionary] = [
	{&"wood": 3, &"stone": 3, &"ore": 1, &"hardwood": 1},
	{&"wood": 5, &"stone": 5, &"ore": 2, &"hardwood": 2},
	{&"wood": 8, &"stone": 8, &"ore": 3, &"hardwood": 3},
	{&"wood": 12, &"stone": 12, &"ore": 4, &"hardwood": 4},
]
## Slots by rank (Renown.RANK_NAMES).
const SLOTS: Array[int] = [0, 1, 1, 2, 2, 3]
const MIN_TURNS := 10

## id -> {name, group, effects: {effect: signed value}, gain, burden}. A value is signed the way its
## effect is used (a cost cut is < 0).
const LIST: Dictionary[StringName, Dictionary] = {
	&"farming": {"name": "Trọng nông", "group": 0, "effects": {&"farm": 0.2, &"craft": -0.1},
			"gain": "Sản lượng lương thực +20%", "burden": "Gỗ, đá, quặng, ngựa −10%"},
	&"crafts": {"name": "Khuyến công", "group": 0, "effects": {&"craft": 0.2, &"farm": -0.1},
			"gain": "Gỗ, đá, quặng, ngựa +20%", "burden": "Sản lượng lương thực −10%"},
	&"works": {"name": "Hưng công", "group": 0, "effects": {&"build_cost": -0.2, &"recruit_cost": 0.15},
			"gain": "Chi phí xây và nâng cấp −20%", "burden": "Chi phí tuyển lính +15%"},
	&"thrift": {"name": "Cần kiệm", "group": 0, "effects": {&"building_upkeep": -0.3, &"build_cost": 0.1},
			"gain": "Phí duy trì công trình −30%", "burden": "Chi phí xây và nâng cấp +10%"},
	&"levy": {"name": "Trưng binh", "group": 1, "effects": {&"recruit_cost": -0.3, &"training": -0.15},
			"gain": "Chi phí tuyển lính −30%", "burden": "Kinh nghiệm quân tướng −15%"},
	&"colonies": {"name": "Đồn điền", "group": 1, "effects": {&"army_food": -0.2, &"morale": -4.0},
			"gain": "Lương thực nuôi quân −20%", "burden": "Sĩ khí quân ta −4"},
	&"drill": {"name": "Luyện binh", "group": 1, "effects": {&"training": 0.3, &"army_food": 0.1},
			"gain": "Kinh nghiệm quân tướng +30%", "burden": "Lương thực nuôi quân +10%"},
	&"valor": {"name": "Thượng võ", "group": 1, "effects": {&"morale": 8.0, &"relation": -6.0},
			"gain": "Sĩ khí quân ta +8", "burden": "Quan hệ mọi thế lực −6"},
	&"harmony": {"name": "Hòa hiếu", "group": 2, "effects": {&"relation": 12.0, &"enemy_regen": 0.3},
			"gain": "Quan hệ mọi thế lực +12", "burden": "Quân địch hồi quân +30%"},
	&"trade": {"name": "Thông thương", "group": 2, "effects": {&"trade": 0.15, &"unrest": 0.3},
			"gain": "Giao thương, chợ đen lợi 15%", "burden": "Đạo tặc, nổi loạn +30%"},
	&"humility": {"name": "Khiêm nhường", "group": 2, "effects": {&"wariness": -0.4, &"enemy_morale": 4.0},
			"gain": "Các thế lực e dè ta −40%", "burden": "Sĩ khí quân địch +4"},
	&"envoys": {"name": "Trọng sứ thần", "group": 2, "effects": {&"envoy": 0.1, &"building_upkeep": 0.15},
			"gain": "Đàm phán thành công +10%", "burden": "Phí duy trì công trình +15%"},
}

enum Result { OK, NO_SLOT, ALREADY_ACTIVE, NOT_ACTIVE, TOO_SOON, CANNOT_AFFORD }

## Enacted policies: id -> the turn it was enacted.
var active: Dictionary[StringName, int] = {}
## False when their upkeep could not be paid last turn: no policy works until it is.
var supplied := true:
	set(now):
		var flipped := now != supplied
		supplied = now
		if flipped:
			changed.emit()


static func slots(state: KingdomState) -> int:
	return SLOTS[state.renown.rank()]


func free_slots(state: KingdomState) -> int:
	return maxi(0, slots(state) - active.size())


static func cost(state: KingdomState, group: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in COSTS[group]:
		result[resource_id] = roundi(COSTS[group][resource_id] * Edicts.REWARD_SCALE[Edicts.tier(state)])
	return result


func check_enact(state: KingdomState, id: StringName) -> Result:
	if active.has(id):
		return Result.ALREADY_ACTIVE
	if free_slots(state) <= 0:
		return Result.NO_SLOT
	if not state.stockpile.can_afford(cost(state, LIST[id].group)):
		return Result.CANNOT_AFFORD
	return Result.OK


func enact(state: KingdomState, id: StringName) -> Result:
	var result := check_enact(state, id)
	if result == Result.OK:
		active[id] = state.turn
		state.stockpile.spend(cost(state, LIST[id].group))
		changed.emit()
	return result


## Turns before the policy may be repealed (0 = now).
func turns_locked(id: StringName, turn: int) -> int:
	return maxi(0, active[id] + MIN_TURNS - turn) if active.has(id) else 0


func repeal(state: KingdomState, id: StringName) -> Result:
	if not active.has(id):
		return Result.NOT_ACTIVE
	if turns_locked(id, state.turn) > 0:
		return Result.TOO_SOON
	active.erase(id)
	changed.emit()
	return Result.OK


## What one policy costs a turn now.
static func upkeep_each(state: KingdomState) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	result.assign(UPKEEP[Edicts.tier(state)])
	return result


## What the policies in force cost a turn together.
func upkeep(state: KingdomState) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for id in active:
		Economy.add_into(result, upkeep_each(state))
	return result


## The gains and burdens on `effect` of every policy in force together, signed.
func value(effect: StringName) -> float:
	var total := 0.0
	if supplied:
		for id in active:
			total += LIST[id].effects.get(effect, 0.0)
	return total


## `amounts` × `share`, rounded, signed; zero amounts are left out.
static func share_of(amounts: Dictionary[StringName, int], share: float) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in amounts:
		var change := roundi(amounts[resource_id] * share)
		if change != 0:
			result[resource_id] = change
	return result


## A cost with the policies' change on `effect`.
func priced(amounts: Dictionary[StringName, int], effect: StringName) -> Dictionary[StringName, int]:
	var result := amounts.duplicate()
	Economy.add_into(result, share_of(amounts, value(effect)))
	return result


## Gives the enemy side of a battle the morale the policies in force cost us.
func strengthen(side: BattleSide) -> void:
	var morale := value(&"enemy_morale")
	for unit in side.units:
		unit.morale += morale


func to_save() -> Dictionary:
	var enacted := {}
	for id in active:
		enacted[String(id)] = active[id]
	return {"active": enacted, "supplied": supplied}


## {} = a save from before M21d: nothing enacted.
func load_save(data: Dictionary) -> void:
	active.clear()
	for id in data.get("active", {}):
		if LIST.has(StringName(id)):
			active[StringName(id)] = int(data.active[id])
	supplied = bool(data.get("supplied", true))
	changed.emit()

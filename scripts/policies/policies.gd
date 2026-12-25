class_name Policies
extends RefCounted
## Quốc sách (GDD §47d, remade in M30a §56a): nine lasting policies the player picks, one per slot; the
## ruler's rank gives the slots (SLOTS). Enacting is paid once and nothing after that. A policy grows
## the longer it is kept (STAGE_TURNS): its gains rise with each stage and the last one adds a
## privilege; its burden never changes. Repealed, it starts over. Owned by KingdomState, which
## calls `sync` every turn and asks `value(effect)` where the rules apply: the signed sum in force.

signal changed
signal enacted(id: StringName)
## A policy reached `stage` (1 or 2, 0-based).
signal advanced(id: StringName, stage: int)

const GROUPS: Array[String] = ["Nội chính", "Quân sự", "Ngoại giao"]
## Resources a policy of each group costs, × COST_SCALE by Edicts.tier (castle 1–2, 3–4, 5–6, realm).
const COSTS: Array[Dictionary] = [{&"wood": 80, &"stone": 80}, {&"food": 100, &"ore": 25}, {&"food": 80, &"hardwood": 25}]
const COST_SCALE: Array[int] = [1, 2, 5, 10]
## Slots by rank (Renown.RANK_NAMES).
const SLOTS: Array[int] = [0, 1, 1, 2, 2, 3]
const MIN_TURNS := 5
const STAGE_NAMES: Array[String] = ["I", "II", "III"]
const LAST_STAGE := 2
## Turns in force each stage starts at (a year, then two more), and with the technique Trị quốc.
const STAGE_TURNS: Array[int] = [0, 12, 36]
const FAST_STAGE_TURNS: Array[int] = [0, 8, 24]

## id -> {name, group, gains: {effect: value by stage}, gain_text: a line per gain (%d: its amount),
## burden: {effect: value}, burden_text, perk: {effect: value} at the last stage, perk_text}. A value
## is signed the way its effect is used (a cost cut is < 0).
const LIST: Dictionary[StringName, Dictionary] = {
	&"farming": {"name": "Trọng nông", "group": 0,
			"gains": {&"farm": [0.2, 0.3, 0.4]}, "gain_text": ["Sản lượng lương thực +%d%%"],
			"burden": {&"craft": -0.1}, "burden_text": "Gỗ, đá, quặng, ngựa −10%",
			"perk": {&"growth": 0.5}, "perk_text": "Dân số tăng nhanh gấp rưỡi"},
	&"crafts": {"name": "Khuyến công", "group": 0,
			"gains": {&"craft": [0.2, 0.3, 0.4]}, "gain_text": ["Gỗ, đá, quặng, ngựa +%d%%"],
			"burden": {&"farm": -0.15}, "burden_text": "Sản lượng lương thực −15%",
			"perk": {&"forge_cost": -0.25}, "perk_text": "Rèn trang bị rẻ hơn 25%"},
	&"works": {"name": "Hưng công", "group": 0,
			"gains": {&"build_cost": [-0.2, -0.3, -0.4], &"building_upkeep": [-0.1, -0.2, -0.3]},
			"gain_text": ["Chi phí xây và nâng cấp −%d%%", "Phí duy trì công trình −%d%%"],
			"burden": {&"recruit_cost": 0.2}, "burden_text": "Chi phí tuyển lính +20%",
			"perk": {&"build_turns": 1.0}, "perk_text": "Xây và nâng cấp nhanh hơn 1 lượt"},
	&"levy": {"name": "Trưng binh", "group": 1,
			"gains": {&"recruit_cost": [-0.3, -0.4, -0.5], &"army_food": [-0.1, -0.15, -0.2]},
			"gain_text": ["Chi phí tuyển lính −%d%%", "Lương thực nuôi quân −%d%%"],
			"burden": {&"training": -0.15}, "burden_text": "Kinh nghiệm quân tướng −15%",
			"perk": {&"reserve_training": 1.0}, "perk_text": "Luyện quân dự bị nhanh gấp đôi"},
	&"drill": {"name": "Luyện binh", "group": 1,
			"gains": {&"training": [0.3, 0.5, 0.7]}, "gain_text": ["Kinh nghiệm quân tướng +%d%%"],
			"burden": {&"army_food": 0.15}, "burden_text": "Lương thực nuôi quân +15%",
			"perk": {&"corps_size": 1.0}, "perk_text": "Bộ của mỗi tướng thêm 1 đơn vị"},
	&"valor": {"name": "Thượng võ", "group": 1,
			"gains": {&"morale": [6.0, 9.0, 12.0]}, "gain_text": ["Sĩ khí quân ta +%d"],
			"burden": {&"relation": -8.0}, "burden_text": "Quan hệ mọi thế lực −8",
			"perk": {&"attack": 0.1}, "perk_text": "Tấn công toàn quân +10%"},
	&"harmony": {"name": "Hòa hiếu", "group": 2,
			"gains": {&"relation": [10.0, 15.0, 20.0], &"wariness": [-0.2, -0.3, -0.4]},
			"gain_text": ["Quan hệ mọi thế lực +%d", "Các thế lực e dè ta −%d%%"],
			"burden": {&"enemy_regen": 0.3}, "burden_text": "Quân địch hồi quân +30%",
			"perk": {&"peace": 1.0}, "perk_text": "Chỉ kẻ Thù địch mới tuyên chiến với ta"},
	&"trade": {"name": "Thông thương", "group": 2,
			"gains": {&"trade": [0.15, 0.2, 0.25]}, "gain_text": ["Giao thương, chợ đen lợi %d%%"],
			"burden": {&"unrest": 0.3}, "burden_text": "Đạo tặc, nổi loạn +30%",
			"realm_burden": {&"army_food": 0.1}, "realm_burden_text": "Lương thực nuôi quân +10%",
			"perk": {&"market_visits": 2.0}, "perk_text": "Chợ đen ghé sớm hơn 2 lượt"},
	&"envoys": {"name": "Trọng sứ thần", "group": 2,
			"gains": {&"envoy": [0.1, 0.15, 0.2]}, "gain_text": ["Đàm phán thành công +%d%%"],
			"burden": {&"building_upkeep": 0.15}, "burden_text": "Phí duy trì công trình +15%",
			"perk": {&"gift": 0.5}, "perk_text": "Quà và chuyến thăm tăng quan hệ gấp rưỡi"},
}
## Policies of older saves that became part of another one (M30a).
const MERGED: Dictionary[StringName, StringName] = {&"thrift": &"works", &"colonies": &"levy", &"humility": &"harmony"}

enum Result { OK, NO_SLOT, ALREADY_ACTIVE, NOT_ACTIVE, TOO_SOON, CANNOT_AFFORD }

## Enacted policies: id -> the turn it was enacted.
var active: Dictionary[StringName, int] = {}
## The realm phase, where a policy may have another burden (realm_burden, M30c; set by KingdomState).
var in_realm := false
## Their stages (0-based), as of the last `sync`.
var _stages: Dictionary[StringName, int] = {}
var _stage_turns := STAGE_TURNS


static func slots(state: KingdomState) -> int:
	return SLOTS[state.renown.rank()]


func free_slots(state: KingdomState) -> int:
	return maxi(0, slots(state) - active.size())


static func cost(state: KingdomState, group: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in COSTS[group]:
		result[resource_id] = COSTS[group][resource_id] * COST_SCALE[Edicts.tier(state)]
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
		_stages[id] = 0
		state.stockpile.spend(cost(state, LIST[id].group))
		changed.emit()
		enacted.emit(id)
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
	_stages.erase(id)
	changed.emit()
	return Result.OK


## The stage (0-based) of a policy in force.
func stage(id: StringName) -> int:
	return _stages.get(id, 0)


## Turns until its next stage, 0 at the last one.
func turns_to_next(id: StringName, turn: int) -> int:
	var now := stage(id)
	return maxi(1, active[id] + _stage_turns[now + 1] - turn) if active.has(id) and now < LAST_STAGE else 0


## Turns in force `at_stage` starts at.
func turns_of(at_stage: int) -> int:
	return _stage_turns[at_stage]


## How far it is on the way to its next stage, 0–1 (1 at the last).
func progress(id: StringName, turn: int) -> float:
	var now := stage(id)
	if not active.has(id) or now >= LAST_STAGE:
		return 1.0
	var from := _stage_turns[now]
	return clampf(float(turn - active[id] - from) / (_stage_turns[now + 1] - from), 0.0, 1.0)


## Brings the stages up to date with `turn`; `fast`: the technique Trị quốc is known. `tell` announces
## the ones that rose.
func sync(turn: int, fast: bool, tell: bool = true) -> void:
	_stage_turns = FAST_STAGE_TURNS if fast else STAGE_TURNS
	var risen: Array[StringName] = []
	for id in active:
		var now := 0
		while now < LAST_STAGE and turn - active[id] >= _stage_turns[now + 1]:
			now += 1
		if now != stage(id):
			_stages[id] = now
			risen.append(id)
	if risen.is_empty():
		return
	changed.emit()
	if tell:
		for id in risen:
			advanced.emit(id, stage(id))


## What `id` costs now, and its line.
func burden(id: StringName) -> Dictionary:
	return LIST[id].realm_burden if in_realm and LIST[id].has("realm_burden") else LIST[id].burden


func burden_text(id: StringName) -> String:
	return LIST[id].realm_burden_text if in_realm and LIST[id].has("realm_burden") else LIST[id].burden_text


## The gains and burdens on `effect` of every policy in force together, signed.
func value(effect: StringName) -> float:
	var total := 0.0
	for id in active:
		var policy := LIST[id]
		var now := stage(id)
		if policy.gains.has(effect):
			total += policy.gains[effect][now]
		total += burden(id).get(effect, 0.0)
		if now == LAST_STAGE:
			total += policy.perk.get(effect, 0.0)
	return total


## What it gives at `at_stage`, a line per gain (the privilege is LIST's perk_text).
static func gain_lines(id: StringName, at_stage: int) -> Array[String]:
	var result: Array[String] = []
	var gains: Dictionary = LIST[id].gains
	for i in gains.size():
		var amount := absf(gains.values()[i][at_stage])
		result.append(LIST[id].gain_text[i] % roundi(amount if amount >= 1.0 else amount * 100.0))
	return result


## `amounts` × `share`, rounded, signed; zero amounts are left out.
static func share_of(amounts: Dictionary[StringName, int], share: float) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in amounts:
		var change := roundi(amounts[resource_id] * share)
		if change != 0:
			result[resource_id] = change
	return result


func to_save() -> Dictionary:
	var kept := {}
	for id in active:
		kept[String(id)] = active[id]
	return {"active": kept}


## {} = a save from before M21d: nothing enacted. `sync` follows once the turn is known.
func load_save(data: Dictionary) -> void:
	active.clear()
	_stages.clear()
	for key in data.get("active", {}):
		var id: StringName = MERGED.get(StringName(key), StringName(key))
		if LIST.has(id):
			active[id] = mini(active.get(id, int(data.active[key])), int(data.active[key]))
	changed.emit()

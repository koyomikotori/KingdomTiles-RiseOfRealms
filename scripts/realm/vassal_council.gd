class_name VassalCouncil
extends RefCounted
## The council of our vassals (M27d, GDD §53d). Every COUNCIL_EVERY turns (the first
## FIRST_COUNCIL turns after the first vassal) the kings come to court and one of them, two once
## there are TWO_PETITIONS_FROM vassals, brings a petition the player must answer. What they ask
## depends on their temper (Realm.Nation.temper) and on what is happening; every answer moves the
## loyalty of those it touches. Pure state and rules: `petitions` wait for CouncilWindow, which shows
## `options` and calls `answer`.

const COUNCIL_EVERY := 8
const FIRST_COUNCIL := 3
const TWO_PETITIONS_FROM := 3

enum Temper { LOYAL, GREEDY, WARLIKE, WARY }
const TEMPER_NAMES: Array[String] = ["Trung hậu", "Tham tài", "Hiếu chiến", "Đa nghi"]
## How hard each temper takes a refusal, and how much it thanks a favor.
const REFUSAL_SCALE: Array[float] = [0.5, 1.0, 1.0, 1.5]
const FAVOR_SCALE: Array[float] = [1.0, 1.25, 1.0, 0.75]

const GOODS := &"goods"
const RELIEF := &"relief"
const RESCUE := &"rescue"
const QUARREL := &"quarrel"
const CAMPAIGN := &"campaign"
const GIFT := &"gift"
const ACCUSE := &"accuse"
const KINDS: Array[StringName] = [GOODS, RELIEF, RESCUE, QUARREL, CAMPAIGN, GIFT, ACCUSE]
const TITLES: Dictionary[StringName, String] = {GOODS: "Xin tiền lương", RELIEF: "Xin miễn cống",
		RESCUE: "Xin cứu viện", QUARREL: "Tranh chấp ranh giới", CAMPAIGN: "Xin cùng xuất chinh",
		GIFT: "Dâng lễ vật", ACCUSE: "Tố giác"}
const WEIGHTS: Dictionary[StringName, int] = {GOODS: 3, RELIEF: 3, RESCUE: 6, QUARREL: 3, CAMPAIGN: 3, GIFT: 4, ACCUSE: 4}
## Extra weight of a temper's favorite petitions.
const FAVORITES: Array[Dictionary] = [{GIFT: 3}, {GOODS: 3, RELIEF: 3}, {CAMPAIGN: 5}, {ACCUSE: 3, QUARREL: 3}]
## A happy vassal brings gifts; one below ACCUSE_BELOW may be accused.
const GIFT_FROM := 70
const ACCUSE_BELOW := 40
## Turns of tribute let off, of a common campaign, and a rebuked king is watched (cannot plot).
const RELIEF_TURNS := 8
const CAMPAIGN_TURNS := 8
const WATCH_TURNS := 8
## The vassals attack the campaign's enemy from this strength (RealmWar.NATION_RATIO otherwise).
const CAMPAIGN_RATIO := 1.4
## A gift of goods is this many turns of the king's tribute; an officer has GIFT_STARS stars.
const GIFT_TURNS := 6
const GIFT_STARS := Vector2i(3, 4)

## The turn of the next council; 0 without a vassal.
var next_turn := 0
## Waiting for an answer: [{"kind", "nation", "other", "officer"}] ("other": a vassal, or the
## campaign's enemy; "officer": the gift's, General or Advisor, else null).
var petitions: Array[Dictionary] = []
var campaign: StringName = &""
var campaign_turns := 0


## End of a turn: the campaign ticks, and on its turn the council meets (petitions for the coming
## turn's start).
func end_turn(realm: Realm, state: KingdomState) -> void:
	if campaign_turns > 0:
		campaign_turns -= 1
		if campaign_turns == 0 or not realm.nations.has(campaign) or realm.nations[campaign].destroyed \
				or realm.nations[campaign].submitted:
			campaign = &""
			campaign_turns = 0
	petitions.clear()
	var vassals := realm.vassals()
	if vassals.is_empty():
		next_turn = 0
		return
	var coming := state.turn + 1
	if next_turn == 0:
		next_turn = coming + FIRST_COUNCIL
	if coming < next_turn:
		return
	next_turn = coming + COUNCIL_EVERY
	var speakers := vassals.duplicate()
	for i in (2 if vassals.size() >= TWO_PETITIONS_FROM else 1):
		var speaker: Realm.Nation = speakers.pop_at(realm.rng.randi() % speakers.size())
		petitions.append(roll(realm, state, speaker))


func turns_left(turn: int) -> int:
	return maxi(0, next_turn - turn)


## The petition `nation`'s king brings, by what is possible now, its temper and the situation.
func roll(realm: Realm, state: KingdomState, nation: Realm.Nation) -> Dictionary:
	var weights := {}
	var total := 0
	for kind in KINDS:
		if not _possible(realm, nation, kind) or petitions.any(func(p: Dictionary) -> bool: return p.kind == kind):
			continue
		weights[kind] = WEIGHTS[kind] + int(FAVORITES[nation.temper].get(kind, 0))
		total += weights[kind]
	var at := realm.rng.randi() % maxi(1, total)
	for kind: StringName in weights:
		at -= weights[kind]
		if at < 0:
			return make(realm, state, nation, kind)
	return make(realm, state, nation, GOODS)


func make(realm: Realm, state: KingdomState, nation: Realm.Nation, kind: StringName) -> Dictionary:
	var petition := {"kind": kind, "nation": nation.id, "other": &"", "officer": null}
	match kind:
		QUARREL:
			petition.other = _pick(_others(realm, nation), realm.rng).id
		ACCUSE:
			petition.other = _pick(_suspects(realm, nation), realm.rng).id
		CAMPAIGN:
			petition.other = _pick(_enemies(realm, nation), realm.rng).id
		GIFT:
			var stars := realm.rng.randi_range(GIFT_STARS.x, GIFT_STARS.y)
			petition.officer = state.generals.generate(stars) if realm.rng.randf() < 0.5 else state.advisors.generate(stars)
	return petition


## The petition still makes sense (its kings are still our vassals, its enemy still stands).
func holds(realm: Realm, petition: Dictionary) -> bool:
	if not realm.nations.has(petition.nation) or realm.nations[petition.nation].vassal == null:
		return false
	match petition.kind:
		QUARREL, ACCUSE:
			return realm.nations.has(petition.other) and realm.nations[petition.other].vassal != null
		CAMPAIGN:
			return realm.nations.has(petition.other) and RealmWar.live_nations(realm).has(realm.nations[petition.other])
	return true


func drop_stale(realm: Realm) -> void:
	petitions.assign(petitions.filter(func(petition: Dictionary) -> bool: return holds(realm, petition)))


# --- What a petition says and what can be answered ------------------------------------------

static func goods_cost(king: General) -> Dictionary[StringName, int]:
	return {&"food": 80 * king.stars, &"wood": 40 * king.stars, &"stone": 40 * king.stars}


static func rescue_cost(king: General) -> Dictionary[StringName, int]:
	return {&"food": 100 * king.stars, &"ore": 10 * king.stars}


static func half(cost: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for id in cost:
		result[id] = cost[id] / 2
	return result


static func gift_goods(king: General) -> Dictionary[StringName, int]:
	var result := Realm.tribute_of(king)
	for id in result:
		result[id] *= GIFT_TURNS
	return result


## `amount` of loyalty as `nation`'s temper takes it.
static func felt(nation: Realm.Nation, amount: int) -> int:
	return roundi(amount * (FAVOR_SCALE if amount > 0 else REFUSAL_SCALE)[nation.temper])


## The answers: [{"text", "cost", "goods" (received), "loyalty": {nation id: change}, "notes": [String],
## "blocked": why it cannot be picked now}].
func options(realm: Realm, state: KingdomState, petition: Dictionary) -> Array[Dictionary]:
	var nation: Realm.Nation = realm.nations[petition.nation]
	var other: Realm.Nation = realm.nations.get(petition.other)
	var king := nation.vassal
	var result: Array[Dictionary] = []
	match petition.kind:
		GOODS:
			result.append(_option("Ban đủ", {nation: 12}, goods_cost(king)))
			result.append(_option("Ban một nửa", {nation: 5}, half(goods_cost(king))))
			result.append(_option("Khước từ", {nation: -8}))
		RELIEF:
			result.append(_option("Miễn hẳn", {nation: 14}, {}, ["Không cống nạp %d lượt" % RELIEF_TURNS]))
			result.append(_option("Giảm một nửa", {nation: 6}, {}, ["Cống nạp còn một nửa trong %d lượt" % RELIEF_TURNS]))
			result.append(_option("Khước từ", {nation: -6}))
		RESCUE:
			result.append(_option("Gửi lương và binh khí", {nation: 12}, rescue_cost(king),
					["Các đạo quân của họ đầy quân trở lại, lập thêm một đạo"]))
			result.append(_option("Để họ tự lo", {nation: -10}))
		QUARREL:
			var cost: Dictionary[StringName, int] = {&"wood": 150, &"stone": 150}
			result.append(_option("Xử cho %s" % nation.name, {nation: 10, other: -10}))
			result.append(_option("Xử cho %s" % other.name, {nation: -10, other: 10}))
			result.append(_option("Đắp mốc giới, bồi thường cả hai", {nation: 4, other: 4}, cost))
		CAMPAIGN:
			var notes: Array[String] = ["Mọi chư hầu dồn sức đánh %s trong %d lượt" % [other.name, CAMPAIGN_TURNS]]
			if not realm.diplomacy.at_war(Realm.PLAYER, other.id):
				var p := realm.diplomacy.pact(Realm.PLAYER, other.id)
				notes.append("Ta tuyên chiến với %s%s" % [other.name,
						"" if p == RealmDiplomacy.Pact.NEUTRAL else " (phá %s)" % RealmDiplomacy.PACT_NAMES[p].to_lower()])
			var moved := {nation: 8}
			for ally in realm.vassals():
				if ally != nation and ally.temper == Temper.WARLIKE:
					moved[ally] = 4
			result.append(_option("Xuất chinh", moved, {}, notes))
			result.append(_option("Chưa phải lúc", {nation: -4}))
		GIFT:
			var goods := _option("Nhận sản vật", {nation: 2})
			goods.goods = gift_goods(king)
			result.append(goods)
			var officer: Officer = petition.officer
			var man := _option("Nhận %s %s %s" % ["mưu sĩ" if officer is Advisor else "tướng", officer.name, officer.star_text()],
					{nation: 2}, {}, ["%s về dưới trướng ta" % officer.name])
			if not state.generals.has_room_for(officer):
				man.blocked = "Không còn chỗ"
			result.append(man)
			result.append(_option("Cảm tạ, trả lễ vật về", {nation: 8}))
		ACCUSE:
			var cost: Dictionary[StringName, int] = {&"food": 200, &"wood": 100}
			result.append(_option("Khiển trách %s" % other.name, {nation: 6, other: -6}, {},
					["%s bị giám sát, không thể kéo bè trong %d lượt" % [other.name, WATCH_TURNS]]))
			result.append(_option("Vỗ về %s" % other.name, {nation: -3, other: 14}, cost))
			result.append(_option("Bỏ ngoài tai", {nation: -5}))
	for option in result:
		if option.blocked == "" and not state.stockpile.can_afford(option.cost):
			option.blocked = "Không đủ tài nguyên"
	return result


static func _option(text: String, moved: Dictionary, cost: Dictionary[StringName, int] = {},
		notes: Array[String] = []) -> Dictionary:
	var loyalty := {}
	for nation: Realm.Nation in moved:
		loyalty[nation.id] = felt(nation, moved[nation])
	return {"text": text, "cost": cost, "goods": {} as Dictionary[StringName, int], "loyalty": loyalty, "notes": notes,
			"blocked": ""}


## Applies answer `index` of the first petition and takes it off the list. Returns the option
## picked ({} when it cannot be picked).
func answer(realm: Realm, state: KingdomState, index: int) -> Dictionary:
	if petitions.is_empty():
		return {}
	var petition := petitions[0]
	var picked: Dictionary = options(realm, state, petition)[index]
	if picked.blocked != "":
		return {}
	petitions.pop_front()
	var nation: Realm.Nation = realm.nations[petition.nation]
	state.stockpile.spend(picked.cost)
	state.stockpile.add(picked.goods)
	for id: StringName in picked.loyalty:
		realm.add_loyalty(realm.nations[id], picked.loyalty[id])
	match petition.kind:
		RELIEF:
			if index < 2:
				nation.relief_turns = RELIEF_TURNS
				nation.relief = 1.0 if index == 0 else 0.5
		RESCUE:
			if index == 0:
				RealmVassals.raise_army(realm, state, nation)
				for army in realm.armies_of(nation.id):
					army.soldiers = army.max_soldiers
		CAMPAIGN:
			if index == 0:
				campaign = petition.other
				campaign_turns = CAMPAIGN_TURNS
				realm.diplomacy.player_declares(realm, state, petition.other)
		GIFT:
			if index == 1:
				if petition.officer is Advisor:
					state.advisors.add(petition.officer)
				else:
					state.generals.add(petition.officer)
		ACCUSE:
			if index == 0:
				realm.nations[petition.other].watched = WATCH_TURNS
	return picked


## How strong a vassal army must be against a town of `owner` to attack it.
func attack_ratio(owner: StringName) -> float:
	return CAMPAIGN_RATIO if campaign_turns > 0 and owner == campaign else RealmWar.NATION_RATIO


## The king's words when they step forward.
static func speech(realm: Realm, petition: Dictionary) -> String:
	var nation: Realm.Nation = realm.nations[petition.nation]
	var other: String = realm.nations[petition.other].name if realm.nations.has(petition.other) else ""
	match petition.kind:
		GOODS:
			return ["Mùa màng thất bát, dân đất thần không đủ ăn. Cúi xin Chúa công cứu giúp.",
					"Kho lẫm của thần trống trơn. Chúa công giàu có, há tiếc chút lương tiền?",
					"Quân sĩ của thần đói thì cầm giáo sao vững? Xin ban lương thảo.",
					"Người ta đồn Chúa công chỉ biết thu cống. Xin cho thần một chứng cứ rằng họ sai."][nation.temper]
		RELIEF:
			return ["Đất thần vừa qua binh lửa, xin nới tay thuế cống ít lâu cho dân hồi sức.",
					"Cống phẩm năm nào cũng nặng. Bớt cho thần một chút, thần sẽ nhớ ơn mãi.",
					"Tiền cống ấy nếu để thần nuôi quân thì lợi cho Chúa công hơn nhiều.",
					"Các nước khác có phải cống nhiều như thần không? Xin Chúa công xét lại."][nation.temper]
		RESCUE:
			return "Giặc áp sát bờ cõi, quân của thần không còn đủ giữ thành. Xin Chúa công cứu viện!"
		QUARREL:
			return "Người của %s dời mốc giới, chiếm đồng cỏ của thần! Xin Chúa công phân xử." % other
		CAMPAIGN:
			return ("Quân sĩ mài gươm đã lâu. Xin cho chư hầu cùng tiến đánh %s!" if nation.temper == Temper.WARLIKE
					else "%s ngày một lấn tới. Nếu chư hầu cùng ra quân, ắt phá được họ.") % other
		GIFT:
			return "Đội ơn che chở, đất thần được yên ổn. Có chút lễ mọn, xin Chúa công nhận cho."
		ACCUSE:
			return "Thần nghe nói %s đêm đêm tiếp sứ giả lạ. Chúa công nên đề phòng." % other
	return ""


## What `nation` says after the answer moved its loyalty by `change`.
static func reply(nation: Realm.Nation, change: int) -> String:
	if change >= 5:
		return ["Ơn này thần xin khắc cốt ghi tâm.", "Chúa công thật rộng rãi!", "Thần nguyện đi đầu nơi trận mạc!",
				"Xem ra thần đã nghĩ sai về Chúa công."][nation.temper]
	if change >= 0:
		return "Thần xin tuân mệnh."
	return ["Thần hiểu Chúa công cũng có chỗ khó.", "Hừ... thần đã rõ.", "Chuyện này thần sẽ nhớ.",
			"Quả nhiên, đúng như thần đã ngờ."][nation.temper]


# --- What can be asked ----------------------------------------------------------------------

func _possible(realm: Realm, nation: Realm.Nation, kind: StringName) -> bool:
	match kind:
		RELIEF:
			return nation.relief_turns == 0
		RESCUE:
			return _in_danger(realm, nation)
		QUARREL:
			return not _others(realm, nation).is_empty()
		CAMPAIGN:
			return campaign_turns == 0 and not _enemies(realm, nation).is_empty()
		GIFT:
			return nation.loyalty >= GIFT_FROM
		ACCUSE:
			return not _suspects(realm, nation).is_empty()
	return true


static func _pick(list: Array[Realm.Nation], rng: RandomNumberGenerator) -> Realm.Nation:
	return list[rng.randi() % list.size()]


static func _others(realm: Realm, nation: Realm.Nation) -> Array[Realm.Nation]:
	return realm.vassals().filter(func(other: Realm.Nation) -> bool: return other != nation)


## Shakier vassals than the accuser.
static func _suspects(realm: Realm, nation: Realm.Nation) -> Array[Realm.Nation]:
	return _others(realm, nation).filter(func(other: Realm.Nation) -> bool:
		return other.loyalty < ACCUSE_BELOW and other.loyalty < nation.loyalty and other.watched == 0)


## Independent nations next to its land, not our allies.
static func _enemies(realm: Realm, nation: Realm.Nation) -> Array[Realm.Nation]:
	var near := {}
	for town in realm.land_of(nation):
		for id in RealmMap.neighbors(town.id):
			near[realm.towns[id].owner] = true
	return RealmWar.live_nations(realm).filter(func(other: Realm.Nation) -> bool:
		return near.has(other.id) and not realm.diplomacy.allied(Realm.PLAYER, other.id))


## An enemy army marches on its land, or its armies are gone or down to half.
static func _in_danger(realm: Realm, nation: Realm.Nation) -> bool:
	for army in realm.armies:
		if army.has_target() and not realm.is_ally(army) and RealmVassals._in_land(nation, realm.towns[army.target]):
			return true
	var soldiers := 0
	var full := 0
	for army in realm.armies_of(nation.id):
		soldiers += army.soldiers
		full += army.max_soldiers
	return soldiers * 2 < full or full == 0


# --- Save -----------------------------------------------------------------------------------

func to_save() -> Dictionary:
	return {"next": next_turn, "campaign": String(campaign), "campaign_turns": campaign_turns,
			"petitions": petitions.map(func(petition: Dictionary) -> Dictionary:
				var entry := {"kind": String(petition.kind), "nation": String(petition.nation), "other": String(petition.other)}
				if petition.officer != null:
					entry["officer"] = petition.officer.to_save()
					entry["advisor"] = petition.officer is Advisor
				return entry)}


func load_save(data: Dictionary) -> void:
	next_turn = int(data.get("next", 0))
	campaign = StringName(data.get("campaign", ""))
	campaign_turns = int(data.get("campaign_turns", 0))
	petitions.clear()
	for entry: Dictionary in data.get("petitions", []):
		var officer: Officer = null
		if entry.has("officer"):
			officer = Advisor.from_save(entry.officer) if entry.get("advisor", false) else General.from_save(entry.officer)
		petitions.append({"kind": StringName(entry.kind), "nation": StringName(entry.nation),
				"other": StringName(entry.other), "officer": officer})

class_name Population
extends RefCounted
## Dân số, lòng dân and the tax rate (GDD §47g, M21g), owned by KingdomState.population. People
## live in the castle and the houses (Housing); they raise production and are what squads are
## recruited from. Lòng dân (`order`, 0–100) moves ORDER_STEP a turn toward target(): BASE_ORDER
## plus every reason in factors(), like Shogun 2's public order.

signal changed

## Room for people: the castle's level 1 and each level above.
const CASTLE_PEOPLE := 100
const CASTLE_PEOPLE_PER_LEVEL := 60
## People a turn brings: GROWTH and a share of the people, larger once houses are merged (the biggest
## finished kind on the board, Housing.biggest); ROOMY_GROWTH times as many while the homes are less
## than ROOMY_SHARE full.
const GROWTH := 10.0
const GROWTH_SHARE: Dictionary[StringName, float] = {Housing.HOUSE: 0.04, Housing.BLOCK: 0.06, Housing.QUARTER: 0.08}
const ROOMY_SHARE := 0.5
const ROOMY_GROWTH := 1.5
## M29a (GDD §55): while that empty, each house (a merged one counts for all it is made of) also
## brings this share of the people; ROOMY_GROWTH does not multiply it.
const HOUSE_GROWTH := 0.01
## The barracks and the automatic refill never take people below this share of the homes (M29a).
const KEEP_SHARE := 0.3
## Over the room, this share of the extra people leaves each turn.
const LEAVE_SHARE := 0.1
## Production +1% per PEOPLE_PER_PERCENT people, at most MAX_PEOPLE_SHARE.
const PEOPLE_PER_PERCENT := 20
const MAX_PEOPLE_SHARE := 0.2

enum Tax { VERY_LOW, LOW, NORMAL, HIGH, VERY_HIGH }
const TAX_NAMES: Array[String] = ["Rất nhẹ", "Nhẹ", "Vừa", "Nặng", "Rất nặng"]
const TAX_PRODUCTION: Array[float] = [-0.3, -0.15, 0.0, 0.1, 0.2]
## Heavy taxes slow the growth.
const TAX_GROWTH: Array[float] = [0.0, 0.0, 0.0, -0.25, -0.5]
const TAX_ORDER: Array[int] = [25, 12, 0, -15, -35]

const BASE_ORDER := 50
const ORDER_STEP := 3
## Tiers from their lowest points: Oán than, Bất bình, Bình thường, An cư.
const TIER_FROM: Array[int] = [0, 25, 50, 75]
const TIER_NAMES: Array[String] = ["Oán than", "Bất bình", "Bình thường", "An cư"]
const TIER_PRODUCTION: Array[float] = [-0.15, -0.05, 0.0, 0.05]
const TIER_UNREST: Array[float] = [2.0, 1.5, 1.0, 0.5]
## An cư: people grow this much faster. Oán than: this share leaves each turn.
const HAPPY_GROWTH := 0.5
const ANGRY_LEAVE := 0.03
## Turns in a row of Oán than before the people rise: a bandit zone, or a captured town in the realm phase.
const ANGRY_TURNS := 3

const CARE_BUILDINGS: Array[StringName] = [&"temple", &"infirmary", &"granary"]
const CARE_ORDER := 5
## Each finished watchtower makes the people feel safe, up to WATCH_MOST together.
const WATCHTOWER: StringName = &"watchtower"
const WATCH_ORDER := 2
const WATCH_MOST := 10
const UNPAID_ORDER := -15
const HUNGER_ORDER := -15
## A bandit zone rising costs this at once, then 1 more a turn (at most REBELS_MOST) until it is cleared.
const REBELS_SHOCK := 10
const REBELS_MOST := 10
## Each war being fought, and the most they add up to.
const WAR_ORDER := -3
const WAR_MOST := -12
## Events the people remember: what one adds and the most it adds up to; each fades 1 a turn.
const HOME_WIN: StringName = &"home_win"
const EDICT: StringName = &"edict"
const LAND_LOST: StringName = &"land_lost"
const CONSCRIPTION: StringName = &"conscription"
## M27a: bowing to a strong clan's tribute demand.
const TRIBUTE_PAID: StringName = &"tribute_paid"
const HOSTAGE_SENT: StringName = &"hostage_sent"
## M28b: the Quan phủ judged the people's cases.
const TRIAL: StringName = &"trial"
## M27e: the stores opened in a disaster, or the people left to it.
const RELIEF: StringName = &"relief"
const ABANDONED: StringName = &"abandoned"
## M27g: a feast given at Tết, or a festival left to the people.
const FEAST: StringName = &"feast"
const FESTIVAL: StringName = &"festival"
const MEMORY: Dictionary[StringName, int] = {HOME_WIN: 5, EDICT: 5, LAND_LOST: -10, CONSCRIPTION: -1,
		TRIBUTE_PAID: -5, HOSTAGE_SENT: -12, TRIAL: 10, RELIEF: 8, ABANDONED: -10, FEAST: 8, FESTIVAL: 2}
const MEMORY_MOST: Dictionary[StringName, int] = {HOME_WIN: 10, EDICT: 10, LAND_LOST: -20, CONSCRIPTION: -20,
		TRIBUTE_PAID: -15, HOSTAGE_SENT: -24, TRIAL: 10, RELIEF: 16, ABANDONED: -20, FEAST: 8, FESTIVAL: 2}
const MEMORY_NAMES: Dictionary[StringName, String] = {HOME_WIN: "Thắng trận giữ nhà", EDICT: "Hoàn thành chiếu chỉ",
		LAND_LOST: "Mất đất", CONSCRIPTION: "Bắt lính", TRIBUTE_PAID: "Nộp cống", HOSTAGE_SENT: "Gửi con tin",
		TRIAL: "Xử án", RELIEF: "Mở kho cứu tế", ABANDONED: "Bỏ mặc dân gặp nạn",
		FEAST: "Khao dân ngày Tết", FESTIVAL: "Dân vui hội"}

var people := CASTLE_PEOPLE
var order := BASE_ORDER
var tax: int = Tax.NORMAL
var memory: Dictionary[StringName, int] = {}
## Squads deserted for lack of food last turn.
var hungry := false
## Turns the bandit zone on our land has stood (REBELS_MOST).
var rebel_turns := 0
## Turns spent in Oán than so far (ANGRY_TURNS).
var angry_turns := 0


static func room(state: KingdomState) -> int:
	return CASTLE_PEOPLE + CASTLE_PEOPLE_PER_LEVEL * (state.castle_level - 1) + Housing.room(state.board, state.buildings)


func tier() -> int:
	for i in range(TIER_FROM.size() - 1, 0, -1):
		if order >= TIER_FROM[i]:
			return i
	return 0


func tier_name() -> String:
	return TIER_NAMES[tier()]


func people_share() -> float:
	return minf(MAX_PEOPLE_SHARE, floorf(float(people) / PEOPLE_PER_PERCENT) / 100.0)


## Bandit zones and the realm's revolts are this many times as likely.
func unrest_scale() -> float:
	return TIER_UNREST[tier()] if KingdomState.population_on else 1.0


## Why the people feel as they do: [{"text", "amount"}], without the zeros.
func factors(state: KingdomState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var add := func(text: String, amount: int) -> void:
		if amount != 0:
			result.append({"text": text, "amount": amount})
	add.call("Thuế %s" % TAX_NAMES[tax].to_lower(), TAX_ORDER[tax])
	for id in CARE_BUILDINGS:
		if state.buildings_supplied and state.buildings.has(id) and state.board.count_buildings(id) > 0:
			add.call(state.buildings[id].display_name, CARE_ORDER)
	if state.buildings_supplied and state.buildings.has(WATCHTOWER):
		add.call(state.buildings[WATCHTOWER].display_name,
				mini(WATCH_MOST, WATCH_ORDER * state.board.count_buildings(WATCHTOWER)))
	var by_path := _path_order(state)
	for path_name in by_path:
		add.call(path_name, roundi(by_path[path_name]))
	if not state.buildings_supplied:
		add.call("Thiếu phí duy trì công trình", UNPAID_ORDER)
	if hungry:
		add.call("Quân đói bỏ trốn", HUNGER_ORDER)
	if state.uprising.is_active():
		add.call("Nổi dậy chưa dẹp", -rebel_turns)
	add.call("Chiến tranh", maxi(WAR_MOST, WAR_ORDER * count_wars(state)))
	add.call("Tướng tuần thành", state.patrol_order())
	add.call("Bộ Ngọa Long", ItemSet.DRAGON_ORDER if state.advisors.has_dragon() else 0)
	for kind in memory:
		add.call(MEMORY_NAMES[kind], memory[kind])
	return result


## What the buildings' chosen ways (Nghĩa thương, Sở cảnh sát, M28b) add, by name.
static func _path_order(state: KingdomState) -> Dictionary[String, float]:
	var result: Dictionary[String, float] = {}
	if not state.buildings_supplied:
		return result
	for cell in state.board.get_all_cells():
		if cell.building_path == 0 or cell.coord != cell.building_origin or cell.is_idle() or not state.buildings.has(cell.building_id):
			continue
		var building := state.buildings[cell.building_id]
		var order_added := building.path_effect(&"order", cell.building_path) * state.work_share(cell)
		if order_added != 0.0:
			var path_name := building.name_at(cell.building_level, cell.building_path)
			result[path_name] = result.get(path_name, 0.0) + order_added
	return result


static func count_wars(state: KingdomState) -> int:
	var count := 0
	if state.realm.active:
		for nation in RealmWar.live_nations(state.realm):
			if state.realm.diplomacy.at_war(Realm.PLAYER, nation.id):
				count += 1
		return count
	for clan_id in state.wars.fronts:
		if state.wars.at_war_with(clan_id):
			count += 1
	return count


## Turns until the people rise; 0 while they will not.
func turns_to_uprising(state: KingdomState) -> int:
	return ANGRY_TURNS - angry_turns if tier() == 0 and _can_rise(state) else 0


static func _can_rise(state: KingdomState) -> bool:
	if state.realm.active:
		return not state.realm.captured_towns().is_empty()
	return not state.uprising.is_active()


func target(state: KingdomState) -> int:
	var total := BASE_ORDER
	for factor in factors(state):
		total += int(factor.amount)
	return clampi(total, 0, 100)


## How many people the next turn brings (< 0: they leave).
func growth(state: KingdomState) -> int:
	var free := room(state) - people
	if free < 0:
		return -ceili(-free * LEAVE_SHARE)
	if tier() == 0:
		return -ceili(people * ANGRY_LEAVE)
	var gain := (GROWTH + people * GROWTH_SHARE[Housing.biggest(state.board)]) * (1.0 + TAX_GROWTH[tax])
	if people < room(state) * ROOMY_SHARE:
		gain *= ROOMY_GROWTH
		gain += people * HOUSE_GROWTH * Housing.count_standing(state.board) * (1.0 + TAX_GROWTH[tax])
	if tier() == TIER_NAMES.size() - 1:
		gain *= 1.0 + HAPPY_GROWTH
	gain *= 1.0 + state.festivals.growth_bonus(state.turn)
	gain *= 1.0 + state.building_effect(&"growth") + state.policies.value(&"growth") + (ItemSet.DRAGON_GROWTH if state.advisors.has_dragon() else 0.0)
	return mini(free, roundi(gain))


func set_tax(level: int) -> void:
	tax = clampi(level, 0, TAX_NAMES.size() - 1)
	changed.emit()


func take(amount: int) -> void:
	people = maxi(0, people - amount)
	changed.emit()


## People who join the army to fill its ranks: as many of `wanted` as there are, leaving
## `keep` at home. No signal: it runs per squad at the end of a turn.
func draft(wanted: int, keep: int = 0) -> int:
	if not KingdomState.population_on:
		return wanted
	var joined := clampi(people - keep, 0, wanted)
	people -= joined
	return joined


## People the barracks leave at home (KEEP_SHARE).
func kept(state: KingdomState) -> int:
	return ceili(room(state) * KEEP_SHARE)


## A disbanded squad's soldiers go home.
func come_home(amount: int) -> void:
	people += amount
	changed.emit()


func remember(kind: StringName) -> void:
	var total: int = memory.get(kind, 0) + MEMORY[kind]
	memory[kind] = maxi(total, MEMORY_MOST[kind]) if total < 0 else mini(total, MEMORY_MOST[kind])
	changed.emit()


## A bandit zone has just risen.
func uprising_started() -> void:
	order = maxi(0, order - REBELS_SHOCK)
	changed.emit()


func end_turn(state: KingdomState, deserted: bool) -> void:
	hungry = deserted
	rebel_turns = mini(REBELS_MOST, rebel_turns + 1) if state.uprising.is_active() else 0
	if tier() > 0 or not _can_rise(state):
		angry_turns = 0
	else:
		angry_turns += 1
		if angry_turns >= ANGRY_TURNS:
			angry_turns = 0
			if state.realm.active:
				state.realm.forced_revolt = true
			else:
				state.uprising.forced = true
	people = maxi(0, people + growth(state))
	order += clampi(target(state) - order, -ORDER_STEP, ORDER_STEP)
	for kind: StringName in memory.keys():
		memory[kind] -= signi(memory[kind])
		if memory[kind] == 0:
			memory.erase(kind)
	changed.emit()


func to_save() -> Dictionary:
	var remembered := {}
	for kind in memory:
		remembered[String(kind)] = memory[kind]
	return {"people": people, "order": order, "tax": tax, "memory": remembered, "hungry": hungry, "angry_turns": angry_turns, "rebel_turns": rebel_turns}


## Saves from before M21g: every home is full and the people are content enough.
func load_save(data: Dictionary, state: KingdomState) -> void:
	people = maxi(0, int(data.get("people", room(state))))
	order = clampi(int(data.get("order", BASE_ORDER)), 0, 100)
	tax = clampi(int(data.get("tax", Tax.NORMAL)), 0, TAX_NAMES.size() - 1)
	hungry = bool(data.get("hungry", false))
	angry_turns = clampi(int(data.get("angry_turns", 0)), 0, ANGRY_TURNS - 1)
	rebel_turns = clampi(int(data.get("rebel_turns", 0)), 0, REBELS_MOST)
	memory.clear()
	var remembered: Dictionary = data.get("memory", {})
	for kind: String in remembered:
		if MEMORY.has(StringName(kind)):
			memory[StringName(kind)] = int(remembered[kind])

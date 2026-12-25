class_name RealmEvents
extends RefCounted
## Events of the realm (M27e, GDD §53e), owned by Realm.events. Every EVERY turns one of them comes:
## a disaster over a region of five towns, a king dying with two claimants to the throne, or the
## tournament of the realm. Each asks for one answer in a window (`pending`, shown at the start of the
## turn), then works on the realm map for a few turns. Things can go wrong, but the odds are never
## shown to the player; the advisor sent along makes them better and is away HELPER_TURNS.
## Pure state and rules; realm.gd, RealmWar and RealmVassals ask it what a town still yields,
## whether a road is open and whether a nation is torn by its succession.

const FIRST_AFTER := 6
const FIRST_SPREAD := 3
const EVERY := Vector2i(8, 12)

const DISASTER: StringName = &"disaster"
const SUCCESSION: StringName = &"succession"
const TOURNAMENT: StringName = &"tournament"
## The end of a succession, shown like an event.
const CROWNED: StringName = &"crowned"
## The seal comes to light (once a game), then someone becomes its master.
const SEAL: StringName = &"seal"
const SEAL_WON: StringName = &"seal_won"
## A wave of the horde at the border, and a town we freed from it (on the horde's own clock).
const HORDE: StringName = &"horde"
const FREED: StringName = &"freed"
const WEIGHTS: Dictionary[StringName, int] = {DISASTER: 4, SUCCESSION: 3, TOURNAMENT: 3, SEAL: 2}
const TOURNAMENT_EVERY := 25

const DROUGHT: StringName = &"drought"
const FLOOD: StringName = &"flood"
const PLAGUE: StringName = &"plague"
const DISASTER_NAMES: Dictionary[StringName, String] = {DROUGHT: "Đại hạn", FLOOD: "Lũ lớn", PLAGUE: "Dịch bệnh"}
const DISASTER_TURNS: Dictionary[StringName, int] = {DROUGHT: 4, FLOOD: 3, PLAGUE: 4}
## What the towns there still yield, and the share of its food our home land loses.
const YIELD_SHARE: Dictionary[StringName, float] = {DROUGHT: 0.0, FLOOD: 0.5, PLAGUE: 1.0}
const HOME_FOOD_LOSS: Dictionary[StringName, float] = {DROUGHT: 0.5, FLOOD: 0.25, PLAGUE: 0.0}
const PLAGUE_LOSS := 0.06
const PLAGUE_PEOPLE := 0.03

const STORES: StringName = &"stores"
const ENDURE: StringName = &"endure"
const AID: StringName = &"aid"
const REFUGE: StringName = &"refuge"
const IGNORE: StringName = &"ignore"
## Opening the stores: food per town of ours there, and the turns it saves.
const STORES_FOOD := 100
const STORES_TURNS := 2
## Land left to itself revolts this much more often until the disaster is over.
const ENDURE_UNREST := 1.5
const AID_COST: Dictionary[StringName, int] = {&"food": 300, &"wood": 100}
const AID_RELATION := 15
const AID_LOYALTY := 10
const REFUGE_COST: Dictionary[StringName, int] = {&"food": 200}
const REFUGE_PEOPLE := 80
## The wagons are robbed, or the refugees bring the plague (PLAGUE_BROUGHT turns at home).
const RISK := 0.15
const RISK_PER_POINT := 0.01
const PLAGUE_BROUGHT := 2

const PRINCE: StringName = &"prince"
const UNCLE: StringName = &"uncle"
const CRISIS_TURNS := 5
const CRISIS_TOWNS := 3
const CRISIS_GARRISON := 0.75
const BACK_CHANCE: Dictionary[StringName, float] = {PRINCE: 0.6, UNCLE: 0.4}
const GIFT_VALUE := 300
const GIFT_CHANCE := 0.15
const CHANCE_MOST := 0.95
const CROWN_RELATION := 30
const CROWN_NAP := 15
const CROWN_WRONG := -20
const CROWN_LOYALTY := 20
## What the uncle pays back once he sits on the throne.
const UNCLE_THANKS := 400
const UNCLE_ORE := 40
const CLAIMANT_STARS := 4

const HELPER_TURNS := 2
const HELP_PER_POINT := 0.02
const HELP_MOST := 0.3


class Disaster:
	extends RefCounted
	var kind: StringName
	var region := 0
	var turns_left := 0
	## Our people there were left to it (ENDURE).
	var left_alone := false


class Crisis:
	extends RefCounted
	var nation: StringName
	var prince: General
	var uncle: General
	var turns_left := CRISIS_TURNS
	## PRINCE, UNCLE or &"" (we stayed out), and the chance the one we backed wins.
	var backed: StringName = &""
	var chance := 0.0

	func claimant(side: StringName) -> General:
		return prince if side == PRINCE else uncle


## Set by run_tests.gd: suites about something else run without events.
static var enabled := true

var rng := RandomNumberGenerator.new()
## The turn the next event comes on (0: not set yet), and that of the last tournament.
var next_turn := 0
var last_tournament := -TOURNAMENT_EVERY
var last_kind: StringName = &""
## Waiting for the player at the start of the turn, first one first.
var pending: Array[StringName] = []
var disasters: Array[Disaster] = []
var crisis: Crisis
var tournament: Tournament
## Advisors away for an event: [{"advisor": Advisor, "turns": int}].
var helpers: Array[Dictionary] = []
## How the succession ended (CROWNED): {"nation", "winner": PRINCE / UNCLE, "king": General,
## "backed", "right": bool, "vassal": bool, "goods": what the new king sends}.
var crowned := {}
var seal := RealmSeal.new()
var hordes := Hordes.new()


func start(turn: int) -> void:
	clear()
	hordes.start(turn)
	next_turn = turn + FIRST_AFTER + rng.randi_range(0, FIRST_SPREAD)


func clear() -> void:
	next_turn = 0
	last_tournament = -TOURNAMENT_EVERY
	last_kind = &""
	pending.clear()
	disasters.clear()
	crisis = null
	tournament = null
	helpers.clear()
	crowned = {}
	seal.clear()
	hordes.clear()


# --- What an event does to the map ----------------------------------------------------------

func disaster_in(region: int) -> Disaster:
	for disaster in disasters:
		if disaster.region == region:
			return disaster
	return null


func disaster_at(town: int) -> Disaster:
	return null if disasters.is_empty() else disaster_in(RealmMap.region_of(town))


func _strikes(town: int, kind: StringName) -> bool:
	var disaster := disaster_at(town)
	return disaster != null and disaster.kind == kind


## The share of its yield (and of a nation's income from it) `town` still gives.
func yield_share(town: int) -> float:
	var disaster := disaster_at(town)
	return 1.0 if disaster == null else YIELD_SHARE[disaster.kind]


## The share of the food made on our home land that is lost.
func home_food_loss() -> float:
	var disaster := disaster_in(RealmMap.HOME_REGION)
	return 0.0 if disaster == null else HOME_FOOD_LOSS[disaster.kind]


## Soldiers in `town` get no fresh men in a drought or a plague.
func recovers(town: int) -> bool:
	return not _strikes(town, DROUGHT) and not _strikes(town, PLAGUE)


## The road between two neighboring towns is under water.
func road_cut(from: int, to: int) -> bool:
	return not disasters.is_empty() and (_strikes(from, FLOOD) or _strikes(to, FLOOD))


## The neighbors of `town` its roads still lead to.
func open_neighbors(town: int) -> Array[int]:
	var near := RealmMap.neighbors(town)
	if disasters.is_empty():
		return near
	var result: Array[int] = []
	for id in near:
		if not road_cut(town, id):
			result.append(id)
	return result


func unrest_at(town: int) -> float:
	var disaster := disaster_at(town)
	return ENDURE_UNREST if disaster != null and disaster.left_alone else 1.0


## `nation`'s armies stay at home while its throne is contested.
func in_crisis(nation: StringName) -> bool:
	return crisis != null and crisis.nation == nation


## We back a claimant of `nation`, so we and it (our vassals too) hold our weapons until the new king.
## The war itself goes on underneath: with the wrong king it simply resumes. The same with a nation
## that stands with us against the horde.
func truce_with(nation: StringName) -> bool:
	return (in_crisis(nation) and crisis.backed != &"") or hordes.rallied.has(nation)


## `a` and `b` are at war and no truce stops them: what every attack asks.
func may_attack(realm: Realm, a: StringName, b: StringName) -> bool:
	var dip := realm.diplomacy
	if not dip.at_war(a, b):
		return false
	a = dip.side(a)
	b = dip.side(b)
	return not (a == Realm.PLAYER and truce_with(b)) and not (b == Realm.PLAYER and truce_with(a))


# --- The turn -------------------------------------------------------------------------------

## Before anyone acts: the plague takes its share of every garrison, army and squad in its land.
func strike(realm: Realm, state: KingdomState) -> void:
	for disaster in disasters:
		if disaster.kind != PLAGUE:
			continue
		for town in realm.towns:
			if RealmMap.region_of(town.id) != disaster.region:
				continue
			town.garrison -= roundi(town.garrison * PLAGUE_LOSS)
			for army in realm.armies_at(town.id):
				army.soldiers = maxi(1, army.soldiers - ceili(army.soldiers * PLAGUE_LOSS))
			for force in realm.forces_at(town.id):
				_sicken(state, force.squads)
		if disaster.region == RealmMap.HOME_REGION:
			_sicken(state, Realm.home_squads(state))
			if KingdomState.population_on:
				state.population.take(roundi(state.population.people * PLAGUE_PEOPLE))


func _sicken(state: KingdomState, squads: Array[Army.Squad]) -> void:
	for squad in squads.duplicate():
		state.army.set_soldiers(squad, maxi(1, squad.soldiers - ceili(squad.soldiers * PLAGUE_LOSS)))


## End of a turn: advisors come home, what is going on runs out, and on its turn the next event
## comes (its window waits in `pending` for the start of the coming turn). Returns the news.
func end_turn(realm: Realm, state: KingdomState) -> Array[String]:
	var news: Array[String] = []
	pending.clear()
	hordes.freed.clear()
	crowned = {}
	if hordes.announced:
		pending.append(HORDE)
	news.append_array(seal.end_turn(realm))
	if seal.won and seal.age == 0:
		pending.append(SEAL_WON)
	if tournament != null:
		tournament = null
	for helper in helpers.duplicate():
		helper.turns -= 1
		if helper.turns <= 0:
			Realm._set_away(helper.advisor, false)
			helpers.erase(helper)
	for disaster in disasters.duplicate():
		disaster.turns_left -= 1
		if disaster.turns_left <= 0:
			disasters.erase(disaster)
			news.append("%s ở %s đã qua." % [DISASTER_NAMES[disaster.kind], region_name(realm, disaster.region)])
	if crisis != null:
		if not _crisis_holds(realm):
			news.append("%s đã mất, cuộc tranh ngôi chấm dứt.%s" % [realm.nations[crisis.nation].name,
					" Công sức ta giúp %s coi như bỏ." % crisis.claimant(crisis.backed).name if crisis.backed != &"" else ""])
			crisis = null
		else:
			crisis.turns_left -= 1
			if crisis.turns_left <= 0:
				news.append(_crown(realm, state))
	if not enabled:
		return news
	var coming := state.turn + 1
	if next_turn == 0:
		next_turn = coming + FIRST_AFTER + rng.randi_range(0, FIRST_SPREAD)
	if coming < next_turn or not disasters.is_empty() or crisis != null:
		return news
	var kind := _pick(realm, coming)
	if kind != &"":
		begin(realm, state, kind)
	return news


## Which event comes on `turn`: by weight, not the same twice in a row while another is possible.
func _pick(realm: Realm, turn: int) -> StringName:
	var possible: Array[StringName] = []
	for kind in WEIGHTS:
		if _possible(realm, kind, turn):
			possible.append(kind)
	if possible.size() > 1:
		possible.erase(last_kind)
	var total := 0
	for kind in possible:
		total += WEIGHTS[kind]
	if total == 0:
		return &""
	var at := rng.randi() % total
	for kind in possible:
		at -= WEIGHTS[kind]
		if at < 0:
			return kind
	return &""


func _possible(realm: Realm, kind: StringName, turn: int) -> bool:
	match kind:
		DISASTER:
			return not regions(realm).is_empty()
		SUCCESSION:
			return not thrones(realm).is_empty()
		SEAL:
			return not seal.is_found()
	return turn - last_tournament >= TOURNAMENT_EVERY


## Starts an event of `kind` for the coming turn (also used by tests and previews).
func begin(realm: Realm, state: KingdomState, kind: StringName) -> void:
	var coming := state.turn + 1
	next_turn = coming + rng.randi_range(EVERY.x, EVERY.y)
	last_kind = kind
	match kind:
		DISASTER:
			var kinds := disaster_kinds(Seasons.of(coming))
			var places := regions(realm)
			strike_region(realm, kinds[rng.randi() % kinds.size()], places[rng.randi() % places.size()])
		SUCCESSION:
			var nations := thrones(realm)
			king_dies(realm, state, nations[rng.randi() % nations.size()])
		TOURNAMENT:
			last_tournament = coming
			tournament = Tournament.new()
			tournament.gather(realm, rng)
			pending.append(TOURNAMENT)
		SEAL:
			# Anywhere but our capital, which no one could take without ending the game.
			seal.appear(realm, (Realm.HOME_CAPITAL + 1 + rng.randi() % (RealmMap.TOWN_COUNT - 1)) % RealmMap.TOWN_COUNT)
			pending.append(SEAL)


# --- Disasters ------------------------------------------------------------------------------

static func disaster_kinds(season: int) -> Array[StringName]:
	var result: Array[StringName] = [PLAGUE]
	if season in [Seasons.Season.SUMMER, Seasons.Season.AUTUMN]:
		result.append(DROUGHT)
	if season in [Seasons.Season.SPRING, Seasons.Season.SUMMER]:
		result.append(FLOOD)
	return result


## Regions a disaster may strike: held by us or a nation, with no attack on us about to be fought there.
func regions(realm: Realm) -> Array[int]:
	var result: Array[int] = []
	for region in RealmMap.REGIONS:
		if disaster_in(region) != null or Realm.is_outsider(master_of(realm, region)):
			continue
		if realm.pending_attacks.any(func(entry: Dictionary) -> bool: return RealmMap.region_of(entry.town) == region):
			continue
		result.append(region)
	return result


## Whose disaster it is: ours when we hold a town there, else the owner of most towns.
static func master_of(realm: Realm, region: int) -> StringName:
	var held := {}
	for slot in RealmMap.TOWNS_PER_REGION:
		var owner := realm.towns[region * RealmMap.TOWNS_PER_REGION + slot].owner
		if owner == Realm.PLAYER:
			return owner
		held[owner] = held.get(owner, 0) + 1
	var best: StringName = &""
	for owner: StringName in held:
		if best == &"" or held[owner] > held[best]:
			best = owner
	return best


static func region_name(realm: Realm, region: int) -> String:
	if region == RealmMap.HOME_REGION:
		return "đất nhà"
	return "vùng %s" % realm.nation_in(region).name.trim_suffix(" Quốc")


func strike_region(realm: Realm, kind: StringName, region: int, turns: int = 0, ask: bool = true) -> Disaster:
	var disaster := Disaster.new()
	disaster.kind = kind
	disaster.region = region
	disaster.turns_left = turns if turns > 0 else DISASTER_TURNS[kind]
	disasters.append(disaster)
	if ask:
		pending.append(DISASTER)
	if kind == FLOOD:
		# Marches and attacks over the roads now under water are off.
		for force in realm.forces:
			if force.order in [Realm.MOVE, Realm.SIEGE, Realm.INTERCEPT] and road_cut(force.town, force.target):
				realm._set_order(force, &"", -1, 0)
		for army in realm.armies:
			if army.has_target() and road_cut(army.town, army.target):
				army.target = -1
	return disaster


## The disaster the window asks about: the newest.
func asked_disaster() -> Disaster:
	return disasters.back() if not disasters.is_empty() else null


## The answers: [{"id", "text", "cost", "people", "notes": [String], "stat": what an advisor helps
## with or &"", "blocked": why it cannot be picked}].
func disaster_options(realm: Realm, state: KingdomState) -> Array[Dictionary]:
	var disaster := asked_disaster()
	var result: Array[Dictionary] = []
	if master_of(realm, disaster.region) == Realm.PLAYER:
		var towns := realm.region_towns(disaster.region)
		var food: Dictionary[StringName, int] = {&"food": STORES_FOOD * towns.size()}
		result.append(_option(STORES, "Mở kho cứu tế", food, ["Thiên tai qua sớm %d lượt" % STORES_TURNS, "Lòng dân tăng"]))
		var notes: Array[String] = ["Lòng dân giảm"]
		if towns.any(func(town: Realm.Town) -> bool: return town.is_captured()):
			notes.append("Dân vùng này dễ nổi loạn hơn")
		result.append(_option(ENDURE, "Để dân tự lo", {}, notes))
	else:
		var nation := realm.nations[master_of(realm, disaster.region)]
		result.append(_option(AID, "Gửi cứu trợ", AID_COST, ["%s cảm kích" % nation.name, "Đường xa, dễ gặp cướp"], &"admin"))
		var refuge := _option(REFUGE, "Đón dân chạy nạn", REFUGE_COST, ["Có thể mang theo mầm bệnh"], &"admin")
		refuge.people = REFUGE_PEOPLE if KingdomState.population_on else 0
		result.append(refuge)
		result.append(_option(IGNORE, "Bỏ qua"))
	for option in result:
		if not state.stockpile.can_afford(option.cost):
			option.blocked = "Không đủ tài nguyên"
	return result


static func _option(id: StringName, text: String, cost: Dictionary[StringName, int] = {}, notes: Array[String] = [],
		stat: StringName = &"") -> Dictionary:
	return {"id": id, "text": text, "cost": cost, "people": 0, "notes": notes, "stat": stat, "blocked": ""}


## Applies the answer `id`; `advisor` (or null) sees to it. Returns {"text", "good"}, {} when it
## cannot be picked.
func answer_disaster(realm: Realm, state: KingdomState, id: StringName, advisor: Advisor = null) -> Dictionary:
	if pending.is_empty() or pending[0] != DISASTER:
		return {}
	var picked := {}
	for option in disaster_options(realm, state):
		if option.id == id and option.blocked == "":
			picked = option
	if picked.is_empty() or (advisor != null and not advisor.is_ready()):
		return {}
	var disaster := asked_disaster()
	var master := master_of(realm, disaster.region)
	pending.pop_front()
	state.stockpile.spend(picked.cost)
	var risk := RISK
	if picked.stat != &"" and advisor != null:
		risk = risk_with(advisor)
		_send(advisor, "lo việc %s" % DISASTER_NAMES[disaster.kind].to_lower())
	match id:
		STORES:
			disaster.turns_left = maxi(1, disaster.turns_left - STORES_TURNS)
			if KingdomState.population_on:
				state.population.remember(Population.RELIEF)
			return {"text": "Kho lương mở cửa, trăm họ được cứu, thiên tai sớm qua.", "good": true}
		ENDURE:
			disaster.left_alone = true
			if KingdomState.population_on:
				state.population.remember(Population.ABANDONED)
			return {"text": "Dân đói khổ, oán thán khắp nơi.", "good": false}
		AID:
			var nation := realm.nations[master]
			if rng.randf() < risk:
				return {"text": "Đoàn xe cứu trợ bị cướp sạch giữa đường!", "good": false}
			if nation.vassal != null:
				realm.add_loyalty(nation, AID_LOYALTY)
				return {"text": "Lương cứu trợ tới nơi. Chư hầu %s thêm trung thành." % nation.name, "good": true}
			realm.diplomacy.add_memory(Realm.PLAYER, master, AID_RELATION)
			return {"text": "Lương cứu trợ tới nơi. %s ghi nhớ ơn này." % nation.name, "good": true}
		REFUGE:
			if KingdomState.population_on:
				state.population.come_home(REFUGE_PEOPLE)
			if rng.randf() < risk and disaster_in(RealmMap.HOME_REGION) == null:
				strike_region(realm, PLAGUE, RealmMap.HOME_REGION, PLAGUE_BROUGHT, false)
				return {"text": "Dân chạy nạn đã vào thành, nhưng mầm bệnh cũng theo vào!", "good": false}
			return {"text": "Dân chạy nạn đã yên nơi ăn chốn ở.", "good": true}
	return {"text": "Ta đóng cửa ải, lo việc nhà mình.", "good": true}


static func risk_with(advisor: Advisor) -> float:
	return maxf(0.0, RISK - RISK_PER_POINT * advisor.power_for(&"admin"))


# --- A contested throne ---------------------------------------------------------------------

## Nations whose king may die: the ones standing with CRISIS_TOWNS towns, and our vassals. Not one
## whose attack on us is about to be fought.
static func thrones(realm: Realm) -> Array[Realm.Nation]:
	var result: Array[Realm.Nation] = []
	for nation in RealmWar.live_nations(realm):
		if realm.count_owned(nation.id) >= CRISIS_TOWNS:
			result.append(nation)
	result.append_array(realm.vassals())
	return result.filter(func(nation: Realm.Nation) -> bool:
		return not realm.pending_attacks.any(func(entry: Dictionary) -> bool:
			return realm.attack_armies(entry).any(func(army: NationArmy) -> bool: return army.nation == nation.id)))


func king_dies(realm: Realm, state: KingdomState, nation: Realm.Nation) -> void:
	crisis = Crisis.new()
	crisis.nation = nation.id
	var stars := nation.vassal.stars if nation.vassal != null else CLAIMANT_STARS
	crisis.prince = _man(state, stars)
	crisis.uncle = _man(state, stars)
	for i in 20:
		if crisis.uncle.look.portrait != crisis.prince.look.portrait:
			break
		crisis.uncle = _man(state, stars)
	if nation.vassal != null:
		# The heir holds the seal until it is settled, so the vassal always has a king.
		nation.vassal = crisis.prince
	for town in realm.towns:
		if town.owner == nation.id:
			town.garrison = roundi(town.garrison * CRISIS_GARRISON)
	for army in realm.armies_of(nation.id):
		army.target = -1
	pending.append(SUCCESSION)


static func _man(state: KingdomState, stars: int) -> General:
	var man := state.generals.generate(stars)
	while man.look.is_female():
		man = state.generals.generate(stars)
	return man


func _crisis_holds(realm: Realm) -> bool:
	if not realm.nations.has(crisis.nation):
		return false
	var nation := realm.nations[crisis.nation]
	return nation.vassal != null or RealmWar.live_nations(realm).has(nation)


static func gift_cost() -> Dictionary[StringName, int]:
	return RealmDiplomacy.goods_for(GIFT_VALUE)


## The chance the claimant we back wins.
static func back_chance(side: StringName, gift: bool, advisor: Advisor = null) -> float:
	var help := minf(HELP_MOST, HELP_PER_POINT * advisor.power_for(&"military")) if advisor != null else 0.0
	return minf(CHANCE_MOST, BACK_CHANCE[side] + (GIFT_CHANCE if gift else 0.0) + help)


## Backs PRINCE or UNCLE, or stays out (&""). Returns {"text", "good"}, {} when it cannot be.
func answer_succession(realm: Realm, state: KingdomState, side: StringName, gift: bool = false, advisor: Advisor = null) -> Dictionary:
	if pending.is_empty() or pending[0] != SUCCESSION or crisis == null:
		return {}
	var nation := realm.nations[crisis.nation]
	if side == &"":
		pending.pop_front()
		return {"text": "Ta đứng ngoài nhìn %s tự định đoạt." % nation.name, "good": true}
	if (gift and not state.stockpile.can_afford(gift_cost())) or (advisor != null and not advisor.is_ready()):
		return {}
	pending.pop_front()
	crisis.backed = side
	crisis.chance = back_chance(side, gift, advisor)
	if nation.vassal == null:
		realm.diplomacy._call_off(realm, Realm.PLAYER, nation.id)
		realm.diplomacy._call_off(realm, nation.id, Realm.PLAYER)
	if gift:
		state.stockpile.spend(gift_cost())
	if advisor != null:
		_send(advisor, "giúp %s" % crisis.claimant(side).name)
	return {"text": "Người của ta đã sang %s, giúp %s giành ngôi. %d lượt nữa sẽ rõ." % [nation.name,
			crisis.claimant(side).name, crisis.turns_left], "good": true}


## The crisis is over: one of the two takes the throne. Returns the news line.
func _crown(realm: Realm, state: KingdomState) -> String:
	var nation := realm.nations[crisis.nation]
	var backed := crisis.backed
	var winner := PRINCE
	if backed == &"":
		winner = PRINCE if rng.randf() < BACK_CHANCE[PRINCE] else UNCLE
	elif rng.randf() < crisis.chance:
		winner = backed
	else:
		winner = UNCLE if backed == PRINCE else PRINCE
	var king := crisis.claimant(winner)
	var right := backed != &"" and winner == backed
	var goods: Dictionary[StringName, int] = {}
	if nation.vassal != null:
		nation.vassal = king
		if backed != &"":
			realm.add_loyalty(nation, CROWN_LOYALTY if right else -CROWN_LOYALTY)
	elif right:
		realm.diplomacy.add_memory(Realm.PLAYER, nation.id, CROWN_RELATION)
		var pair := realm.diplomacy.pair(Realm.PLAYER, nation.id)
		if pair.pact != RealmDiplomacy.Pact.ALLIANCE:
			realm.diplomacy.set_pact(realm, state, Realm.PLAYER, nation.id, RealmDiplomacy.Pact.NAP,
					maxi(CROWN_NAP, pair.turns if pair.pact == RealmDiplomacy.Pact.NAP else 0))
	elif backed != &"":
		realm.diplomacy.add_memory(Realm.PLAYER, nation.id, CROWN_WRONG)
	if right and winner == UNCLE:
		goods = RealmDiplomacy.goods_for(UNCLE_THANKS)
		goods[&"ore"] = UNCLE_ORE
		state.stockpile.add(goods)
	crowned = {"nation": nation.id, "winner": winner, "king": king, "backed": backed, "right": right,
			"vassal": nation.vassal != null, "goods": goods}
	crisis = null
	if backed != &"":
		pending.append(CROWNED)
	return "%s %s lên ngôi vua %s." % ["Thái tử" if winner == PRINCE else "Hoàng thúc", king.name, nation.name]


# --- Telling it -----------------------------------------------------------------------------

## The title of the first waiting window.
func headline(realm: Realm) -> String:
	match pending[0]:
		DISASTER:
			var disaster := asked_disaster()
			return "%s ở %s" % [DISASTER_NAMES[disaster.kind], region_name(realm, disaster.region)]
		SUCCESSION:
			return "%s tranh ngôi" % realm.nations[crisis.nation].name
		CROWNED:
			return "%s có tân vương" % realm.nations[crowned.nation].name
		SEAL:
			return "Ngọc tỉ truyền quốc"
		SEAL_WON:
			return "Ngọc tỉ về tay %s" % RealmSeal.side_name(realm, seal.holder).to_lower() if seal.holder == Realm.PLAYER \
					else "Ngọc tỉ về tay %s" % realm.nations[seal.holder].name
		HORDE:
			return "Man tộc tràn vào"
		FREED:
			return "Giải phóng trấn %s" % hordes.freed_town(realm).name
	return "Đại hội tỉ võ"


func story(realm: Realm) -> String:
	if pending[0] == SUCCESSION:
		return "Vua %s băng hà. Thái tử và Hoàng thúc cùng đòi ngôi báu, trong triều chia làm hai phe. Trong %d lượt họ không xuất quân." % [
				realm.nations[crisis.nation].name, crisis.turns_left]
	match pending[0]:
		SEAL:
			return "Ngọc tỉ lộ ra ở trấn %s, đang thuộc về %s. Ai giữ trấn này %d lượt liền sẽ nắm được ngọc tỉ. Trấn đổi chủ thì đếm lại từ đầu." % [
					realm.towns[seal.town].name, "ta" if seal.holder == Realm.PLAYER else realm.nations[seal.holder].name, RealmSeal.HOLD]
		SEAL_WON:
			if seal.holder == Realm.PLAYER:
				return "Ngọc tỉ đã về tay ta, thiên mệnh ở đây! Hãy giữ chắc trấn %s." % realm.towns[seal.town].name
			if seal.holder == Realm.HORDE:
				return "Man tộc giương ngọc tỉ làm cờ hiệu, khí thế càng hung hãn. Chiếm lại trấn %s để chấm dứt." % realm.towns[seal.town].name
			return "%s tự xưng thiên mệnh, lòng người dao động. Chiếm trấn %s để đoạt lại ngọc tỉ." % [
					realm.nations[seal.holder].name, realm.towns[seal.town].name]
		HORDE:
			return HordeWindow.story(realm)
		FREED:
			return "Ta đã đánh đuổi Man tộc khỏi trấn %s. Trước đây trấn này là của %s." % [
					hordes.freed_town(realm).name, hordes.freed_owner(realm).name]
	var disaster := asked_disaster()
	var home := disaster.region == RealmMap.HOME_REGION
	match disaster.kind:
		DROUGHT:
			return ("Ruộng đồng nứt nẻ: nông trại mất nửa sản lượng, đạo quân đóng ở đây không hồi quân. Còn %d lượt." if home
					else "Ruộng đồng nứt nẻ: các trấn không còn sản lượng, quân đóng ở đó không hồi. Còn %d lượt.") % disaster.turns_left
		FLOOD:
			return ("Nước ngập mọi nẻo đường: không hành quân được, lương thực giảm một phần tư. Còn %d lượt." if home
					else "Nước ngập mọi nẻo đường: không hành quân, không công thành, sản lượng còn một nửa. Còn %d lượt.") % disaster.turns_left
	return "Bệnh lan khắp vùng: quân đóng ở đó hao dần mỗi lượt và không hồi. Còn %d lượt." % disaster.turns_left


## What the messenger says in the throne hall.
func report(realm: Realm) -> String:
	match pending[0]:
		DISASTER:
			var place := region_name(realm, asked_disaster().region)
			match asked_disaster().kind:
				DROUGHT:
					return "Cấp báo! Trời không một giọt mưa, %s hạn hán, ruộng đồng cháy khô!" % place
				FLOOD:
					return "Cấp báo! Nước sông dâng cao, %s chìm trong biển nước!" % place
			return "Cấp báo! Dịch bệnh hoành hành ở %s, người ngã bệnh la liệt!" % place
		SUCCESSION:
			return "Cấp báo! Vua %s băng hà, Thái tử và Hoàng thúc tranh nhau ngôi báu!" % realm.nations[crisis.nation].name
		SEAL:
			return "Bẩm! Ngọc tỉ truyền quốc thất lạc bao năm vừa lộ ra ở trấn %s!" % realm.towns[seal.town].name
		SEAL_WON:
			return "Bẩm! Ngọc tỉ truyền quốc đã về tay ta!" if seal.holder == Realm.PLAYER \
					else "Cấp báo! %s đã nắm được ngọc tỉ truyền quốc!" % realm.nations[seal.holder].name
		HORDE:
			return "Cấp báo! Man tộc từ quan ngoại tràn vào, khói lửa ngợp trời!"
	return "Bẩm! Anh hùng các nước tụ về mở đại hội tỉ võ, mời ta cử người tranh tài!"


# --- Common ---------------------------------------------------------------------------------

func _send(advisor: Advisor, duty: String) -> void:
	Realm._set_away(advisor, true, duty)
	helpers.append({"advisor": advisor,
			"turns": HELPER_TURNS - (ItemSet.PERSUADER_TURNS if ItemSet.has(advisor, ItemSet.PERSUADER) else 0)})


## The first window of `pending` is done with (a result read, the tournament over or declined).
func dismiss() -> void:
	if pending.is_empty():
		return
	match pending.pop_front():
		TOURNAMENT:
			tournament = null
		CROWNED:
			crowned = {}


## Drops windows whose subject is gone (a nation fell in this turn's battles).
func drop_stale(realm: Realm) -> void:
	hordes.drop_stale(realm)
	if crisis != null and not _crisis_holds(realm):
		crisis = null
	pending.assign(pending.filter(func(kind: StringName) -> bool:
		match kind:
			DISASTER:
				return asked_disaster() != null
			SUCCESSION:
				return crisis != null
			TOURNAMENT:
				return tournament != null
			SEAL, SEAL_WON:
				return seal.is_found() and (kind == SEAL or seal.won)
			HORDE:
				return Hordes.here(realm)
			FREED:
				return not hordes.freed.is_empty()
		return not crowned.is_empty()))


func to_save(state: KingdomState) -> Dictionary:
	var data := {"next": next_turn, "last_tournament": last_tournament, "last_kind": String(last_kind),
			"pending": pending.map(func(kind: StringName) -> String: return String(kind)),
			"disasters": disasters.map(func(disaster: Disaster) -> Dictionary:
				return {"kind": String(disaster.kind), "region": disaster.region, "turns": disaster.turns_left, "alone": disaster.left_alone}),
			"helpers": helpers.map(func(helper: Dictionary) -> Dictionary:
				return {"advisor": state.advisors.advisors.find(helper.advisor), "turns": helper.turns})}
	data["seal"] = seal.to_save()
	data["hordes"] = hordes.to_save()
	if crisis != null:
		data["crisis"] = {"nation": String(crisis.nation), "prince": crisis.prince.to_save(), "uncle": crisis.uncle.to_save(),
				"turns": crisis.turns_left, "backed": String(crisis.backed), "chance": crisis.chance}
	if tournament != null:
		data["tournament"] = tournament.to_save(state)
	if not crowned.is_empty():
		var goods := {}
		for id: StringName in crowned.goods:
			goods[String(id)] = crowned.goods[id]
		data["crowned"] = {"nation": String(crowned.nation), "winner": String(crowned.winner), "king": crowned.king.to_save(),
				"backed": String(crowned.backed), "right": crowned.right, "vassal": crowned.vassal, "goods": goods}
	return data


## After the nations and their vassal kings were loaded.
func load_save(data: Dictionary, realm: Realm, state: KingdomState) -> void:
	clear()
	next_turn = int(data.get("next", 0))
	last_tournament = int(data.get("last_tournament", -TOURNAMENT_EVERY))
	last_kind = StringName(data.get("last_kind", ""))
	seal.load_save(data.get("seal", {}))
	hordes.load_save(data.get("hordes", {}))
	for kind: String in data.get("pending", []):
		pending.append(StringName(kind))
	for entry: Dictionary in data.get("disasters", []):
		var disaster := Disaster.new()
		disaster.kind = StringName(entry.kind)
		disaster.region = int(entry.region)
		disaster.turns_left = int(entry.turns)
		disaster.left_alone = bool(entry.alone)
		disasters.append(disaster)
	for entry: Dictionary in data.get("helpers", []):
		var index := int(entry.advisor)
		if index >= 0 and index < state.advisors.advisors.size():
			_send(state.advisors.advisors[index], "lo việc thiên hạ")
			helpers.back().turns = int(entry.turns)
	var throne: Dictionary = data.get("crisis", {})
	if not throne.is_empty():
		crisis = Crisis.new()
		crisis.nation = StringName(throne.nation)
		crisis.prince = General.from_save(throne.prince)
		crisis.uncle = General.from_save(throne.uncle)
		crisis.turns_left = int(throne.turns)
		crisis.backed = StringName(throne.backed)
		crisis.chance = float(throne.chance)
		if realm.nations.has(crisis.nation) and realm.nations[crisis.nation].vassal != null:
			realm.nations[crisis.nation].vassal = crisis.prince
	if data.has("tournament"):
		tournament = Tournament.from_save(data.tournament, state)
	var done: Dictionary = data.get("crowned", {})
	if not done.is_empty():
		var goods: Dictionary[StringName, int] = {}
		for id: String in done.goods:
			goods[StringName(id)] = int(done.goods[id])
		crowned = {"nation": StringName(done.nation), "winner": StringName(done.winner), "king": General.from_save(done.king),
				"backed": StringName(done.backed), "right": bool(done.right), "vassal": bool(done.vassal), "goods": goods}
	drop_stale(realm)

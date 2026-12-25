class_name Hordes
extends RefCounted
## The horde from beyond the border, "Man tộc" (M27e, GDD §53e), owned by RealmEvents.hordes: armies of
## the pseudo-nation Realm.HORDE, at war with everyone. It has its own clock beside the other events:
## from FIRST_AFTER turns into the realm phase a wave may ride in every EVERY turns, likelier the longer
## earlier ones are left alone. An army outside the map stands in town −1; its target is announced a
## turn ahead like any attack. A town it takes it holds for REST turns before it goes for the next.
## Once a wave we may each: call the nations to stand together (`rally`), pay it off (`bribe`) and set
## its chiefs against each other (`sow_discord`). The odds are never shown to the player.

const FIRST_AFTER := 15
const EVERY := 8
const CHANCE := 0.25
const CHANCE_STEP := 0.2
## At least this many armies left at a check raise the chance of the next wave.
const RESTLESS := 2
const WAVE := Vector2i(2, 3)
const MOST := 6
## Next to the strongest army of the nations.
const STRENGTH := 1.8
const REST := 2
## An army beaten down to this share of its men rides home.
const BROKEN := 0.4
## Towns this close to the edge of the map can be struck from outside (map units).
const EDGE := 125.0
## Below this ratio to the defense an army waits instead of attacking the next town.
const DARE := 0.8
const GRUDGE_FOCUS := 4.0
const UNITS: Dictionary[StringName, float] = {&"elite_horse_archer": 2.0, &"lancer_cavalry": 2.0, &"elite_swordsman": 2.0,
		&"elite_spearman": 1.0}

const RALLY: StringName = &"rally"
const BRIBE: StringName = &"bribe"
const DISCORD: StringName = &"discord"
const RALLY_CHANCE := 0.3
const RALLY_PER_RELATION := 0.005
const BRIBE_CHANCE := 0.7
const BRIBE_VALUE := 1800
## Of ore, hardwood and horses each, on top of that.
const BRIBE_RARE := 60
const BRIBE_TURNS := 6
const BRIBE_RELATION := -10
const BRIBE_LOYALTY := -10
const DISCORD_CHANCE := 0.25
const DISCORD_LOSS := 0.25
## How much more a nation that answered the call wants a town of the horde.
const RALLY_FOCUS := 5.0
## What we find on an army we destroy.
const SPOILS: Dictionary[StringName, int] = {&"food": 100, &"wood": 100, &"stone": 60, &"ore": 30, &"horses": 30}
const RETURN_RELATION := 25
const RETURN_LOYALTY := 15
const RETURN_GARRISON := 0.5

## The turn of the next check (0: not set yet) and its chance.
var next_check := 0
var chance := CHANCE
## Answers already used against this wave, the nations that stand with us until the horde is gone, the
## last turn it keeps off our land, and whether it goes for us first.
var used: Array[StringName] = []
var rallied: Array[StringName] = []
var quiet_until := 0
var grudge := false
## Town -> who held it before the horde.
var taken_from: Dictionary[int, StringName] = {}
## Towns we freed, waiting to be given back or kept.
var freed: Array[int] = []
## A wave was announced this end of turn (RealmEvents tells it).
var announced := false
var rng := RandomNumberGenerator.new()


func start(turn: int) -> void:
	clear()
	next_check = turn + FIRST_AFTER


func clear() -> void:
	next_check = 0
	chance = CHANCE
	taken_from.clear()
	freed.clear()
	announced = false
	_forget_wave()


func _forget_wave() -> void:
	used.clear()
	rallied.clear()
	quiet_until = 0
	grudge = false


static func armies(realm: Realm) -> Array[NationArmy]:
	return realm.armies_of(Realm.HORDE)


static func here(realm: Realm) -> bool:
	return realm.armies.any(func(army: NationArmy) -> bool: return army.nation == Realm.HORDE)


static func edge_towns() -> Array[int]:
	var result: Array[int] = []
	for town in RealmMap.TOWN_COUNT:
		if town != Realm.HOME_CAPITAL and _edge_distance(RealmMap.position(town)) <= EDGE:
			result.append(town)
	return result


static func _edge_distance(at: Vector2) -> float:
	return minf(minf(at.x, RealmMap.MAP_SIZE.x - at.x), minf(at.y, RealmMap.MAP_SIZE.y - at.y))


## Where on the border an army outside rides toward `town` from.
static func entry_point(town: int) -> Vector2:
	var at := RealmMap.position(town)
	var gap := _edge_distance(at)
	var out := 30.0
	if gap == at.x:
		return Vector2(-out, at.y)
	if gap == RealmMap.MAP_SIZE.x - at.x:
		return Vector2(RealmMap.MAP_SIZE.x + out, at.y)
	if gap == at.y:
		return Vector2(at.x, -out)
	return Vector2(at.x, RealmMap.MAP_SIZE.y + out)


# --- The turn -------------------------------------------------------------------------------

## End of a turn, after the nations acted: attacks announced earlier are carried out (on our towns they
## wait in Realm.pending_attacks), rested armies announce the next, and at a check a wave may come.
## Returns {"news": [String], "threats": [{army, town}]} like RealmWar.run_turn.
func run_turn(realm: Realm, state: KingdomState) -> Dictionary:
	var news: Array[String] = []
	var threats: Array[Dictionary] = []
	announced = false
	var were_here := here(realm)
	if were_here:
		_attack(realm, state, news)
		_new_orders(realm, state, threats)
	news.append_array(sweep(realm))
	for town: int in taken_from.keys():
		if realm.towns[town].owner != Realm.HORDE:
			taken_from.erase(town)
	if RealmEvents.enabled:
		_check(realm, state, threats)
	if not here(realm):
		_forget_wave()
	return {"news": news, "threats": threats}


func _attack(realm: Realm, state: KingdomState, news: Array[String]) -> void:
	var groups := {}
	for army in armies(realm):
		if not army.has_target() or army.order_turn >= state.turn:
			continue
		var target := realm.towns[army.target]
		if target.owner == Realm.HORDE or (army.town >= 0 and realm.events.road_cut(army.town, target.id)):
			army.target = -1
			continue
		if not groups.has(target.id):
			groups[target.id] = []
		groups[target.id].append(army)
	var fights: Array[Dictionary] = []
	for town_id: int in groups:
		var group: Array = groups[town_id]
		var town := realm.towns[town_id]
		if town.owner == Realm.PLAYER:
			realm.pending_attacks.append({"town": town_id,
					"armies": group.map(func(army: NationArmy) -> int: return army.id)})
			continue
		fights.append({"group": group, "town": town})
	news.append_array(RealmWar.fight_all(realm, state, fights))
	for entry in fights:
		after_attack(realm, entry.group, entry.town, entry.owner, state.turn + REST)


## The armies of `group` fought for `town`, `before`'s until then: the winners settle in, the beaten
## ride home once too few are left. They rest until `rested` ends.
func after_attack(realm: Realm, group: Array, town: Realm.Town, before: StringName, rested: int) -> void:
	if town.owner == Realm.HORDE and before != Realm.HORDE:
		taken_from[town.id] = before
	for army: NationArmy in group:
		if not realm.armies.has(army):
			continue
		army.rest_until = rested
		if town.owner != Realm.HORDE and army.soldiers < army.max_soldiers * BROKEN:
			realm.remove_army(army)


func _new_orders(realm: Realm, state: KingdomState, threats: Array[Dictionary]) -> void:
	var busy := {}
	for entry in realm.pending_attacks:
		for id in entry.armies:
			busy[int(id)] = true
	for army in armies(realm):
		if army.has_target() or busy.has(army.id) or state.turn < army.rest_until:
			continue
		var target := _outside_target(realm, [], state.turn < quiet_until) if army.town < 0 else _pick_target(realm, state, army)
		if target >= 0:
			_aim(realm, state, army, target, threats)
		elif army.town >= 0:
			var step := RealmWar.step_to_border(realm, army)
			if step >= 0:
				army.town = step


func _aim(realm: Realm, state: KingdomState, army: NationArmy, target: int, threats: Array[Dictionary]) -> void:
	army.target = target
	army.order_turn = state.turn
	if realm.towns[target].owner == Realm.PLAYER:
		threats.append({"army": army.id, "town": target})


func _ours(realm: Realm, town: int) -> bool:
	return realm.diplomacy.side(realm.towns[town].owner) == Realm.PLAYER


## The horde was paid to keep off our land (the coming turn still counts).
func _spares(realm: Realm, state: KingdomState, town: int) -> bool:
	return state.turn < quiet_until and _ours(realm, town)


## The neighbor it takes most easily; ours first when it holds a grudge.
func _pick_target(realm: Realm, state: KingdomState, army: NationArmy) -> int:
	var best := -1
	var best_score := 0.0
	for id in realm.events.open_neighbors(army.town):
		var town := realm.towns[id]
		if town.owner == Realm.HORDE or _spares(realm, state, id):
			continue
		var power := 0.0
		for mate in realm.armies_at(army.town):
			if mate.nation == Realm.HORDE and (not mate.has_target() or mate.target == id):
				power += mate.soldiers
		var ratio := power / maxf(1.0, RealmWar.defense_of(realm, town, state))
		if ratio < DARE:
			continue
		var score := ratio * (GRUDGE_FOCUS if grudge and _ours(realm, id) else 1.0)
		if score > best_score:
			best = id
			best_score = score
	return best


## A town on the edge of the map no other army of `taken` rides for, near the first of them.
func _outside_target(realm: Realm, taken: Array[int], spare_us: bool = false) -> int:
	var places := edge_towns().filter(func(town: int) -> bool:
		return realm.towns[town].owner != Realm.HORDE and not taken.has(town) and not (spare_us and _ours(realm, town)))
	if places.is_empty():
		return -1
	if grudge:
		var ours := places.filter(func(town: int) -> bool: return _ours(realm, town))
		if not ours.is_empty():
			places = ours
	if taken.is_empty():
		return places[rng.randi() % places.size()]
	var first := RealmMap.position(taken[0])
	places.sort_custom(func(a: int, b: int) -> bool:
		return RealmMap.position(a).distance_squared_to(first) < RealmMap.position(b).distance_squared_to(first))
	return places[0]


## Every EVERY turns: quiet land starts the odds anew, a horde left alone raises them.
func _check(realm: Realm, state: KingdomState, threats: Array[Dictionary]) -> void:
	var coming := state.turn + 1
	if next_check == 0:
		next_check = coming + EVERY
	if coming < next_check:
		return
	next_check = coming + EVERY
	var left := armies(realm).size()
	if left == 0:
		chance = CHANCE
	elif left >= RESTLESS:
		chance += CHANCE_STEP
	if left < MOST and rng.randf() < chance:
		ride_in(realm, state, mini(MOST - left, rng.randi_range(WAVE.x, WAVE.y)), threats)


## A wave of `count` armies is seen at the border (also used by tests and previews).
func ride_in(realm: Realm, state: KingdomState, count: int, threats: Array[Dictionary] = []) -> void:
	realm.outsider(Realm.HORDE)
	# A new wave may be answered anew; who stands with us and what was paid still hold.
	used.clear()
	var size := army_size(realm, state)
	var taken: Array[int] = []
	for i in count:
		var target := _outside_target(realm, taken, state.turn < quiet_until)
		if target < 0:
			break
		taken.append(target)
		var army := NationArmy.new()
		army.id = realm.next_army_id
		realm.next_army_id += 1
		army.nation = Realm.HORDE
		army.general = state.generals.generate(RealmWar.STARS_BY_DISTANCE.back())
		army.max_soldiers = size
		army.soldiers = size
		realm.armies.append(army)
		_aim(realm, state, army, target, threats)
	announced = not taken.is_empty()


static func army_size(realm: Realm, state: KingdomState) -> int:
	var strongest := 0
	for army in realm.armies:
		if army.nation != Realm.HORDE and not realm.is_ally(army):
			strongest = maxi(strongest, army.max_soldiers)
	if strongest == 0:
		strongest = Army.CORPS_BY_STARS[RealmWar.STARS_BY_DISTANCE.back()] * RealmWar.SQUAD_SOLDIERS
	return roundi(strongest * STRENGTH)


## A nation lives on without its capital when the horde took it, but not without any town. Returns the news.
static func sweep(realm: Realm) -> Array[String]:
	var news: Array[String] = []
	for nation in RealmWar.live_nations(realm):
		if realm.count_owned(nation.id) == 0:
			RealmWar.fall(realm, nation, Realm.HORDE)
			news.append("%s không còn mảnh đất nào, từ nay mất nước." % nation.name)
	return news


# --- What we can do about it ----------------------------------------------------------------

static func bribe_cost() -> Dictionary[StringName, int]:
	var cost := RealmDiplomacy.goods_for(BRIBE_VALUE)
	for resource_id: StringName in [&"ore", &"hardwood", &"horses"]:
		cost[resource_id] = BRIBE_RARE
	return cost


static func _help(advisor: Advisor, stat: StringName) -> float:
	return minf(RealmEvents.HELP_MOST, RealmEvents.HELP_PER_POINT * advisor.power_for(stat)) if advisor != null else 0.0


## Nations that could stand with us: the free ones with a king, not yet called.
func to_call(realm: Realm) -> Array[Realm.Nation]:
	return RealmWar.live_nations(realm).filter(func(nation: Realm.Nation) -> bool:
		return not realm.events.in_crisis(nation.id) and not rallied.has(nation.id))


## The answers: like RealmEvents.disaster_options.
func options(realm: Realm, state: KingdomState) -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		RealmEvents._option(RALLY, "Kêu gọi chung sức", {}, ["Nước nào nhận lời sẽ đình chiến với ta, đánh Man tộc trước"], &"diplomacy"),
		RealmEvents._option(BRIBE, "Mua chuộc", bribe_cost(), ["Man tộc tránh đất ta %d lượt" % BRIBE_TURNS,
				"Các nước khinh ta, chư hầu bất mãn"], &"diplomacy"),
		RealmEvents._option(DISCORD, "Ly gián", {}, ["Các đạo Man tộc đánh lẫn nhau", "Hỏng việc thì chúng nhắm đất ta trước"], &"military")]
	for option in result:
		if used.has(option.id):
			option.blocked = "Đã dùng với đợt này"
		elif not here(realm):
			option.blocked = "Man tộc đã rút"
		elif option.id == RALLY and to_call(realm).is_empty():
			option.blocked = "Không còn nước nào để gọi"
		elif not state.stockpile.can_afford(option.cost):
			option.blocked = "Không đủ tài nguyên"
	return result


static func rally_chance(realm: Realm, nation: StringName, advisor: Advisor = null) -> float:
	return clampf(RALLY_CHANCE + realm.diplomacy.relation(Realm.PLAYER, nation) * RALLY_PER_RELATION
			+ _help(advisor, &"diplomacy"), 0.0, RealmEvents.CHANCE_MOST)


## Tries `id`; `advisor` (or null) sees to it. Returns {"text", "good"}, {} when it cannot be done.
func answer(realm: Realm, state: KingdomState, id: StringName, advisor: Advisor = null) -> Dictionary:
	var picked := {}
	for option in options(realm, state):
		if option.id == id and option.blocked == "":
			picked = option
	if picked.is_empty() or (advisor != null and not advisor.is_ready()):
		return {}
	used.append(id)
	var result := {}
	match id:
		RALLY:
			result = _rally(realm, advisor)
		BRIBE:
			result = _bribe(realm, state, advisor)
		DISCORD:
			result = _sow_discord(realm, advisor)
	if advisor != null:
		realm.events._send(advisor, "lo việc Man tộc")
	return result


func _rally(realm: Realm, advisor: Advisor) -> Dictionary:
	var names: Array[String] = []
	for nation in to_call(realm):
		if rng.randf() < rally_chance(realm, nation.id, advisor):
			rallied.append(nation.id)
			names.append(nation.name)
			realm.diplomacy._call_off(realm, Realm.PLAYER, nation.id)
			realm.diplomacy._call_off(realm, nation.id, Realm.PLAYER)
	if names.is_empty():
		return {"text": "Không nước nào chịu chung sức. Ai cũng chỉ lo giữ nhà mình.", "good": false}
	return {"text": "%s nhận lời: đình chiến với ta cho tới khi dẹp xong Man tộc." % ", ".join(names), "good": true}


func _bribe(realm: Realm, state: KingdomState, advisor: Advisor) -> Dictionary:
	var cost := bribe_cost()
	if rng.randf() >= minf(RealmEvents.CHANCE_MOST, BRIBE_CHANCE + _help(advisor, &"diplomacy")):
		for resource_id in cost:
			cost[resource_id] = ceili(cost[resource_id] * 0.5)
		state.stockpile.spend(cost)
		return {"text": "Sứ giả bị cướp mất nửa số vật tư, Man tộc cười vang rồi vẫn mài đao.", "good": false}
	state.stockpile.spend(cost)
	quiet_until = state.turn + BRIBE_TURNS
	for army in armies(realm):
		if army.has_target() and _ours(realm, army.target):
			# Those riding for us turn aside for someone else, or wait.
			army.target = -1
			if army.town < 0:
				var other := _outside_target(realm, [], true)
				if other >= 0:
					army.target = other
					army.order_turn = state.turn
	for nation in RealmWar.live_nations(realm):
		realm.diplomacy.add_memory(Realm.PLAYER, nation.id, BRIBE_RELATION)
	realm.change_loyalty(BRIBE_LOYALTY)
	return {"text": "Man tộc nhận lễ vật, hứa không động tới đất ta. Thiên hạ chê cười ta nuôi giặc.", "good": true}


func _sow_discord(realm: Realm, advisor: Advisor) -> Dictionary:
	if rng.randf() >= DISCORD_CHANCE + _help(advisor, &"military"):
		grudge = true
		return {"text": "Kế bị lộ! Các tù trưởng nổi giận, thề san phẳng đất ta trước.", "good": false}
	for army in armies(realm):
		army.soldiers = maxi(1, army.soldiers - roundi(army.soldiers * DISCORD_LOSS))
	return {"text": "Các tù trưởng nghi kỵ lẫn nhau, trong trại chém giết suốt đêm. Man tộc hao binh tổn tướng.", "good": true}


# --- What we win ----------------------------------------------------------------------------

## The spoils of `count` armies we destroyed, added to the stockpile.
static func spoils(state: KingdomState, count: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if count > 0:
		for resource_id in SPOILS:
			result[resource_id] = SPOILS[resource_id] * count
		state.stockpile.add(result)
	return result


## We took `town` back from the horde: it asks whether to give it back when its last holder still stands.
func note_freed(realm: Realm, town: int) -> void:
	var from: StringName = taken_from.get(town, &"")
	if not realm.nations.has(from) or Realm.is_outsider(from) or realm.nations[from].destroyed:
		taken_from.erase(town)
		return
	freed.append(town)
	realm.events.pending.append(RealmEvents.FREED)


func freed_town(realm: Realm) -> Realm.Town:
	return realm.towns[freed[0]]


func freed_owner(realm: Realm) -> Realm.Nation:
	return realm.nations[taken_from[freed[0]]]


## Gives the first freed town back to its nation, or keeps it. Returns {"text", "good"}.
func answer_freed(realm: Realm, state: KingdomState, give: bool) -> Dictionary:
	if freed.is_empty() or realm.events.pending.is_empty() or realm.events.pending[0] != RealmEvents.FREED:
		return {}
	var town := freed_town(realm)
	var nation := freed_owner(realm)
	realm.events.pending.pop_front()
	freed.pop_front()
	taken_from.erase(town.id)
	if not give:
		return {"text": "Từ nay trấn %s thuộc về ta." % town.name, "good": true}
	realm.hand_over(state, town, nation.id, RETURN_GARRISON)
	if nation.vassal != null:
		realm.add_loyalty(nation, RETURN_LOYALTY)
	else:
		realm.diplomacy.add_memory(Realm.PLAYER, nation.id, RETURN_RELATION)
	return {"text": "Trấn %s về lại tay %s. Họ khắc cốt ghi tâm ơn này." % [town.name, nation.name], "good": true}


func drop_stale(realm: Realm) -> void:
	freed.assign(freed.filter(func(town: int) -> bool:
		return realm.towns[town].owner == Realm.PLAYER and taken_from.has(town) and not realm.nations[taken_from[town]].destroyed))
	if not here(realm):
		_forget_wave()


func to_save() -> Dictionary:
	var taken := {}
	for town in taken_from:
		taken[str(town)] = String(taken_from[town])
	var names := func(id: StringName) -> String: return String(id)
	return {"next": next_check, "chance": chance, "used": used.map(names), "rallied": rallied.map(names),
			"quiet": quiet_until, "grudge": grudge, "taken": taken, "freed": freed.duplicate()}


func load_save(data: Dictionary) -> void:
	clear()
	next_check = int(data.get("next", 0))
	chance = float(data.get("chance", CHANCE))
	for id: String in data.get("used", []):
		used.append(StringName(id))
	for id: String in data.get("rallied", []):
		rallied.append(StringName(id))
	quiet_until = int(data.get("quiet", 0))
	grudge = bool(data.get("grudge", false))
	var taken: Dictionary = data.get("taken", {})
	for town: String in taken:
		taken_from[int(town)] = StringName(taken[town])
	for town in data.get("freed", []):
		freed.append(int(town))

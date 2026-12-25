class_name Diplomacy
extends RefCounted
## Relations, gifts, one-off trades and long-term trade agreements with the clans (GDD §9).
## Pure logic, owned by KingdomState.

signal changed
## The player did business with a clan: &"trade", &"gift", &"agreement" or &"alliance" (M21c).
signal dealt(kind: StringName, clan_id: StringName)

enum Tier { HOSTILE, TENSE, NEUTRAL, FRIENDLY, CLOSE }
enum GiftResult { OK, EMPTY, CANNOT_AFFORD, LIMIT_REACHED, ANNEXED, TOO_SMALL, TOO_FAR, SATED }
enum TradeResult { OK, REFUSED, SAME_RESOURCE, EMPTY, CANNOT_AFFORD, OVER_CAPACITY, TOO_SMALL, TOO_FAR,
		OUT_OF_STOCK }
## OK = the clan signed. DECLINED = valid offer, but the clan said no.
enum ProposalResult { OK, DECLINED, REFUSED, SAME_RESOURCE, EMPTY, TOO_LARGE, BAD_DURATION, ALREADY_HAS, ASKED_THIS_TURN,
		TOO_FAR, NOT_YET }

const TIER_NAMES: Array[String] = ["Thù địch", "Căng thẳng", "Trung lập", "Thân thiện", "Thân thiết"]
## Lowest relation of each tier above HOSTILE.
const TIER_THRESHOLDS: Array[int] = [-59, -19, 20, 60]
const MIN_RELATION := -100
const MAX_RELATION := 100

## Points per turn each recent event fades toward 0, and wariness moves toward its target,
## by personality.
const DRIFT_PER_TURN: Array[int] = [2, 3, 2, 1]  # PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED

## Sources of relation changes, remembered separately so the player can see why a clan feels the
## way it does (GDD §9.3). Each fades toward 0 every turn.
const MEMORY_FIRST_IMPRESSION: StringName = &"first_impression"
const MEMORY_GIFT: StringName = &"gift"
const MEMORY_TRADE: StringName = &"trade"
const MEMORY_AGREEMENT: StringName = &"agreement"
const MEMORY_WAR: StringName = &"war"
const MEMORY_AGGRESSION: StringName = &"aggression"
const MEMORY_BATTLE: StringName = &"battle"
const MEMORY_TREATY: StringName = &"treaty"
const MEMORY_EVENT: StringName = &"event"
const MEMORY_AGENT: StringName = &"agent"
const MEMORY_EXPEDITION: StringName = &"expedition"
const MEMORY_TRIBUTE: StringName = &"tribute"
const MEMORY_COMMON_ENEMY: StringName = &"common_enemy"
const MEMORY_OTHER: StringName = &"other"
## Lasting factors in relation_factors(), in display order.
const LASTING_FACTORS: Array[StringName] = [&"base", &"wariness", &"agreement_bonus", &"alliance_bonus", &"pact_bonus",
		&"ambition", &"persuasion", &"policy", &"wonder"]
## Display names of the lasting factors, the memory sources and the clamp ("limit").
const FACTOR_NAMES: Dictionary[StringName, String] = {
	&"base": "Thiện cảm gốc",
	&"wariness": "E dè vương quốc lớn mạnh",
	&"agreement_bonus": "Đang có hợp đồng giao thương",
	&"alliance_bonus": "Đang liên minh",
	&"pact_bonus": "Đang có hiệp định bất tương xâm",
	&"ambition": "Tham vọng (đã thôn tính gia tộc khác)",
	&"persuasion": "Thuyết khách của vương quốc",
	&"policy": "Quốc sách",
	&"wonder": "Kỳ quan",
	&"limit": "Giới hạn −100 → 100",
	&"first_impression": "Ấn tượng ban đầu",
	&"gift": "Quà tặng",
	&"trade": "Giao thương",
	&"agreement": "Chuyện hợp đồng (ký, giao hàng, hủy)",
	&"war": "Chiến tranh với vương quốc",
	&"aggression": "Vương quốc gây chiến với gia tộc khác",
	&"battle": "Trận đánh chung",
	&"treaty": "Bị hủy liên minh / hiệp định",
	&"event": "Sự kiện",
	&"agent": "Đặc vụ",
	&"expedition": "Dẹp loạn đạo tặc",
	&"tribute": "Cống nạp",
	&"common_enemy": "Kẻ thù chung",
	&"other": "Khác",
}
## Gift value per relation point before the personality multiplier.
const GIFT_VALUE_PER_POINT := 5
const GIFT_MULTIPLIER: Array[float] = [1.5, 0.6, 1.0, 0.5]
const MAX_GIFT_GAIN_PER_TURN := 15
const TRADE_RELATION_GAIN := 1
const MAX_TRADE_GAIN_PER_TURN := 3
## Total value of goods a clan accepts from the player per turn (stops buy-here-sell-there loops).
const TRADE_CAPACITY_PER_TURN := 40
## Markets make prices at most this much better (GDD §8 M14e).
const MAX_MARKET_PRICE := 0.5
## Clans below this tier refuse to trade.
const MIN_TRADE_TIER := Tier.NEUTRAL

const BASE_PRICE := 0.6
const RELATION_PRICE := 0.2
const MERCHANT_BONUS := 0.15
const DEFICIT_BONUS := 1.4
const SURPLUS_BONUS := 1.3
const DISTANT_PENALTY := 0.85

# Long-term trade agreements (GDD §9.5).
const AGREEMENT_MIN_TURNS := 5
const AGREEMENT_MAX_TURNS := 30
## Most value the player may give per turn under one agreement.
const AGREEMENT_MAX_VALUE := 30
const AGREEMENT_SIGN_GAIN := 8
const AGREEMENT_TURN_GAIN := 1
const AGREEMENT_COMPLETE_GAIN := 3
const AGREEMENT_MISSED_PENALTY := 3
const AGREEMENT_CANCEL_PENALTY := 20
## A running agreement can be renewed on the same terms during its last turns (M16f, like
## Alliances.ALLIANCE_RENEW_TURNS).
const AGREEMENT_RENEW_TURNS := 5
## Added to the relation while an agreement runs.
const AGREEMENT_BASE_BONUS := 15
## Added to the relation while allied with the kingdom (GDD §9.7).
const ALLIANCE_BASE_BONUS := 30
## Added to the relation while a non-aggression pact runs (M16a).
const PACT_BASE_BONUS := 10
## Clans farther than this many steps from the kingdom's territory (GDD §15) cannot trade, take
## gifts, sign agreements or ally with it; only those 1 step away can go to war with it.
const REACH := 2
## How strongly each personality reacts to the kingdom's threat (GDD §9.3):
## PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED.
const WARINESS: Array[float] = [0.5, 1.0, 0.4, 0.8]
## M19a (GDD §42): a clan grown by absorbing others trusts the kingdom less: AMBITION_PER_SQUARE for
## every square beyond its own, at most MAX_AMBITION.
const AMBITION_PER_SQUARE := 6
const MAX_AMBITION := 24
## Clans fighting another clan pay this much more for WAR_GOODS (GDD §42).
const WAR_DEMAND_BONUS := 1.25
const WAR_GOODS: Array[StringName] = [&"food", &"horses", &"ore"]
## Most relation wariness can take away (M16a: late in the game the threat kept growing and pushed
## every clan to Hostile whatever the player did).
const MAX_WARINESS := 40
## M29b (GDD §55b): next to a clan that absorbed this many squares, a clan feels only this share of its
## wariness and is likelier to ally with the kingdom (Alliances.FEAR_CHANCE).
const FEAR_SQUARES := 3
const FEAR_WARINESS := 0.5
const AGREEMENT_MAX_CHANCE := 0.95
## Added to the acceptance chance, by personality: PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED.
const AGREEMENT_PERSONALITY: Array[float] = [0.05, -0.1, 0.15, -0.2]
## The Ngoại giao advisor (GDD §8, M11f), per point of `envoy`: better trade prices, likelier
## acceptance (agreements, alliances, peace), less wariness, bigger gift gains.
const ENVOY_PRICE := 0.0075
const ENVOY_CHANCE := 0.01125
const ENVOY_WARINESS := 0.015
const ENVOY_GIFT := 0.01125

# --- M18c: hidden goods, supply and demand, tired of gifts (GDD §9.8) ---
## Trade value of each resource a clan keeps for trading (units = value / trade value), before the
## multipliers below. Never shown to the player.
const STOCK_VALUE := 60.0
const STOCK_SURPLUS := 2.0
const STOCK_DEFICIT := 0.5
const STOCK_MERCHANT := 1.5
## By Wars.Tier (weak, medium, strong).
const STOCK_TIER: Array[float] = [1.0, 1.2, 1.5]
## Share of the full stock that comes back each turn.
const STOCK_REFILL := 0.25
## Below this share of the full stock the trade dialog hints that their goods run low.
const STOCK_LOW_SHARE := 0.3
## Selling the same resource to a clan lowers its price: up to DEMAND_DROP once the value sold
## lately reaches DEMAND_VALUE; what was sold fades to DEMAND_KEEP of itself every turn.
const DEMAND_DROP := 0.4
const DEMAND_VALUE := 120.0
const DEMAND_KEEP := 0.7
## Every URGENT_TURNS turns a clan badly needs one resource (never one it has in surplus) and pays
## URGENT_BONUS more for it; gifts of it (or of anything it lacks) count GIFT_NEED_BONUS more.
const URGENT_TURNS := 6
const URGENT_BONUS := 1.3
const GIFT_NEED_BONUS := 1.5
## Gifts tire: their effect is multiplied by 1 − fatigue / GIFT_FATIGUE_SCALE (at least
## GIFT_MIN_APPEAL); fatigue grows by the relation gained and falls GIFT_FATIGUE_DECAY a turn.
const GIFT_FATIGUE_SCALE := 60.0
const GIFT_MIN_APPEAL := 0.25
const GIFT_FATIGUE_DECAY := 5
## Relation remembered from gifts never goes past this (it fades like every memory).
const GIFT_MEMORY_CAP := 30


## The relation is never stored: it is the sum of lasting factors (base, wariness, treaties) and
## recent events that fade, so the panel can always show where every point comes from (GDD §9.3).
class ClanState:
	extends RefCounted
	var data: ClanData
	## Wariness of the kingdom felt right now (subtracted); moves toward Diplomacy.wariness_target()
	## by DRIFT_PER_TURN each turn.
	var wariness := 0
	## Recent events, source (MEMORY_*) -> relation points. Each fades toward 0 every turn.
	var memories: Dictionary[StringName, int] = {}
	## Running long-term trade agreement, or null.
	var agreement: Agreement
	var relation: int:
		get:
			return clampi(unclamped_relation(), MIN_RELATION, MAX_RELATION)
	var gift_gain_this_turn := 0
	var trade_gain_this_turn := 0
	var traded_value_this_turn := 0
	## A refused or accepted proposal blocks further proposals to this clan until next turn.
	var proposed_this_turn := false
	## Part of the kingdom now (Wars.annex): no more diplomacy.
	var annexed := false
	## Treaties (GDD §9.7, managed by Alliances): turns left, 0 = none.
	var alliance_turns := 0
	## Turns before the clan hears another alliance offer after refusing one.
	var alliance_cooldown := 0
	## Non-aggression pact (M16a): turns left, 0 = none; and turns before another offer.
	var pact_turns := 0
	var pact_cooldown := 0
	## M18c. Goods the clan can still hand over (resource -> units); a resource missing is full.
	var stock: Dictionary[StringName, int] = {}
	## Trade value of each resource the kingdom sold it lately (fades by DEMAND_KEEP a turn).
	var sold: Dictionary[StringName, int] = {}
	## The resource it badly needs now (&"" before the first turn ends) and turns until it changes.
	var urgent: StringName = &""
	var urgent_turns := 0
	var gift_fatigue := 0
	## Turns before the kingdom may demand tribute again (Tribute).
	var tribute_cooldown := 0
	## Turns the clan keeps the peace after the kingdom paid it tribute (an event): it declares no war.
	var tribute_peace := 0
	## M19a (GDD §42). Squares taken from clans it absorbed (its own square is data.grid).
	var extra_squares: Array[Vector2i] = []
	## The clan that absorbed this one (&"" = still standing): it is gone from the map.
	var absorbed_by: StringName = &""

	## Every square the clan holds, its own first.
	func squares() -> Array[Vector2i]:
		var result: Array[Vector2i] = [data.grid]
		result.append_array(extra_squares)
		return result

	## Annexed by the kingdom or absorbed by another clan: no longer a party on the map.
	func is_gone() -> bool:
		return annexed or absorbed_by != &""

	func is_allied() -> bool:
		return alliance_turns > 0

	func has_pact() -> bool:
		return pact_turns > 0

	## Lasting relation from the kingdom's Thuyết khách (Diplomacy.set_persuasion, M20f; not saved).
	var persuasion := 0
	## Lasting relation from the national policies (Diplomacy.set_policy_relation, M21d; not saved).
	var policy := 0
	## The same from the wonder Vạn quốc lâu (M21e).
	var wonder := 0

	func _init(p_data: ClanData) -> void:
		data = p_data
		if p_data.start_relation != p_data.base_relation:
			memories[MEMORY_FIRST_IMPRESSION] = p_data.start_relation - p_data.base_relation

	## Every lasting factor by id (LASTING_FACTORS), signed.
	func lasting_factors() -> Dictionary[StringName, int]:
		return {&"base": data.base_relation, &"wariness": -wariness,
				&"agreement_bonus": AGREEMENT_BASE_BONUS if agreement != null else 0,
				&"alliance_bonus": ALLIANCE_BASE_BONUS if is_allied() else 0,
				&"pact_bonus": PACT_BASE_BONUS if has_pact() else 0,
				&"ambition": -mini(MAX_AMBITION, AMBITION_PER_SQUARE * extra_squares.size()),
				&"persuasion": persuasion, &"policy": policy, &"wonder": wonder}

	func unclamped_relation() -> int:
		var total := 0
		for amount in lasting_factors().values():
			total += amount
		for amount in memories.values():
			total += amount
		return total


## The player gives `give_amount` of `give_id` and receives `get_amount` of `get_id` every turn.
class Agreement:
	extends RefCounted
	var clan_id: StringName
	var give_id: StringName
	var give_amount: int
	var get_id: StringName
	var get_amount: int
	var total_turns: int
	var turns_left: int


var clans: Dictionary[StringName, ClanState] = {}
## Every running agreement (each lives on its ClanState), in clan order.
var agreements: Array[Agreement]:
	get:
		var result: Array[Agreement] = []
		for clan_id in clans:
			if clans[clan_id].agreement != null:
				result.append(clans[clan_id].agreement)
		return result
## The kingdom's square on the campaign map (ClanData.HOME on the fixed map; ClanLayout sets a
## random edge square for new games, M18e).
var home := ClanData.HOME
## Ngoại giao of the kingdom's working diplomacy advisor, 0 without one (set by KingdomState).
var envoy := 0.0
## The kingdom's administrative effects (KingdomState.building_effect: effect id -> amount);
## unset in tests that build a Diplomacy alone. Markets: trade_capacity, trade_price.
var admin_effect: Callable
## The Thiên tử background (RulerOrigin, M18d; set by KingdomState): added to every proposal's
## chance (agreements, renewals, alliances, pacts, peace, tribute) and to trade prices.
var origin_chance := 0.0
var origin_price := 0.0
## Share of wariness the diplomacy advisor's Uy danh takes away (M20f; set by KingdomState).
var wariness_cut := 0.0
## Lasting relation every clan feels from the diplomacy advisor's Thuyết khách (set_persuasion).
var persuasion := 0
## Extra share of relation from gifts (the diplomacy advisor's items, M12e; set by KingdomState).
var gift_bonus := 0.0
## How threatening the kingdom looks (KingdomState.get_threat()); every clan's wariness grows toward
## it (wariness_target).
var threat := 0
## The clan's Wars.Tier (0 weak, 1 medium, 2 strong) for its stock; unset = weak (tests).
var clan_tier: Callable
## M19a. The clan another clan is fighting, or &"" (ClanWars.enemy_of; set by KingdomState); unset
## in tests that build a Diplomacy alone.
var clan_enemy: Callable
## M27a. Whether a hostage (ours with them, or theirs with us) keeps the clan at peace
## (Hostages.keeps_peace; set by KingdomState).
var hostage_peace: Callable
## M18c. Picks each clan's urgent need; seeded by KingdomState (seed + 9).
var rng := RandomNumberGenerator.new()
var _trade_values: Dictionary[StringName, int] = {}


func _init(clan_list: Array[ClanData], resource_types: Array[ResourceTypeData]) -> void:
	for clan in clan_list:
		clans[clan.clan_id] = ClanState.new(clan)
	for type in resource_types:
		_trade_values[type.resource_id] = type.trade_value


static func tier_for(relation: int) -> Tier:
	var tier := 0
	for threshold in TIER_THRESHOLDS:
		if relation >= threshold:
			tier += 1
	return tier as Tier


# --- The campaign map (GDD §15) ---------------------------------------------------------

## The squares the kingdom holds: its home and every square of every annexed clan.
func territory() -> Array[Vector2i]:
	var result: Array[Vector2i] = [home]
	for clan_id in clans:
		if clans[clan_id].annexed:
			result.append_array(clans[clan_id].squares())
	return result


## Steps on the campaign map from the kingdom's territory to the clan's nearest square (0 once
## annexed).
func distance(clan_id: StringName) -> int:
	var best := ClanData.GRID_SIZE * 2
	var held := territory()
	for grid in clans[clan_id].squares():
		for square in held:
			best = mini(best, ClanData.grid_distance(square, grid))
	return best


## Steps between the nearest squares of two clans (M19a).
func clan_distance(a: StringName, b: StringName) -> int:
	var best := ClanData.GRID_SIZE * 2
	for first in clans[a].squares():
		for second in clans[b].squares():
			best = mini(best, ClanData.grid_distance(first, second))
	return best


## Who holds the clan's own square now (M19a): the clan itself, or the clan that absorbed it (or
## the one that absorbed that one…). An annexed result means the kingdom holds it.
func holder_of(clan_id: StringName) -> StringName:
	var current := clan_id
	while clans[current].absorbed_by != &"" and clans.has(clans[current].absorbed_by):
		current = clans[current].absorbed_by
	return current


## The standing clan holding `square`, or &"" (the kingdom's or nobody's).
func clan_at(square: Vector2i) -> StringName:
	for clan_id in clans:
		if not clans[clan_id].is_gone() and clans[clan_id].squares().has(square):
			return clan_id
	return &""


## Close enough to trade, give gifts, sign agreements and ally (not annexed).
func in_reach(clan_id: StringName) -> bool:
	return not clans[clan_id].is_gone() and distance(clan_id) <= REACH


## Next to the kingdom's territory: war can be declared either way, and it can invade.
func borders(clan_id: StringName) -> bool:
	return not clans[clan_id].is_gone() and distance(clan_id) == 1


## The kingdom board's side facing the clan: from the nearest held square toward its nearest square.
func direction_to(clan_id: StringName) -> ClanData.Direction:
	var best := ClanData.GRID_SIZE * 4
	var offset := Vector2i.RIGHT
	for grid in clans[clan_id].squares():
		for square in territory():
			var steps := ClanData.grid_distance(square, grid)
			if steps < best:
				best = steps
				offset = grid - square
	return ClanData.direction_of(offset)


## Squares of clans annexed or allied: they count toward the castle's levels (GDD §15, M19a: a clan
## that absorbed others counts every square it holds).
func count_united() -> int:
	var total := 0
	for clan_id in clans:
		var clan := clans[clan_id]
		if clan.annexed or (clan.absorbed_by == &"" and clan.is_allied()):
			total += clan.squares().size()
	return total


func get_tier(clan_id: StringName) -> Tier:
	return tier_for(clans[clan_id].relation)


## Moves the shown relation by `amount` (within -100..100) and remembers it under `source`
## (MEMORY_*). Points past the limits are dropped so they never sit unseen in the memory; when
## lasting factors already pass a limit, the change starts from the shown value.
func change_relation(clan_id: StringName, amount: int, source: StringName = MEMORY_OTHER) -> void:
	var clan := clans[clan_id]
	var applied := clampi(clan.relation + amount, MIN_RELATION, MAX_RELATION) - clan.unclamped_relation()
	if applied * amount <= 0:  # still held at a limit by the lasting factors
		return
	var remembered: int = clan.memories.get(source, 0) + applied
	if remembered == 0:
		clan.memories.erase(source)
	else:
		clan.memories[source] = remembered
	changed.emit()


## Each turn recent events fade and wariness moves toward the kingdom's current threat, both by
## DRIFT_PER_TURN; per-turn gift, trade and proposal limits reset.
func end_turn() -> void:
	for clan_id in clans:
		var clan := clans[clan_id]
		if clan.is_gone():
			continue
		var step: int = DRIFT_PER_TURN[clan.data.personality]
		clan.wariness = int(move_toward(mini(clan.wariness, MAX_WARINESS), wariness_target(clan_id), step))
		for source in clan.memories.keys():
			var left := int(move_toward(clan.memories[source], 0, step))
			if left == 0:
				clan.memories.erase(source)
			else:
				clan.memories[source] = left
		clan.gift_gain_this_turn = 0
		clan.trade_gain_this_turn = 0
		clan.traded_value_this_turn = 0
		clan.proposed_this_turn = false
		_market_turn(clan)
	changed.emit()


## M18c: goods come back, sales fade, gifts tire less, a new urgent need now and then, tribute
## counters run down.
func _market_turn(clan: ClanState) -> void:
	var clan_id := clan.data.clan_id
	for resource_id in clan.stock.keys():
		var full := stock_max(clan_id, resource_id)
		_set_stock(clan, resource_id, clan.stock[resource_id] + ceili(full * STOCK_REFILL))
	for resource_id in clan.sold.keys():
		var left := floori(clan.sold[resource_id] * DEMAND_KEEP)
		if left <= 0:
			clan.sold.erase(resource_id)
		else:
			clan.sold[resource_id] = left
	clan.gift_fatigue = maxi(0, clan.gift_fatigue - GIFT_FATIGUE_DECAY)
	clan.tribute_cooldown = maxi(0, clan.tribute_cooldown - 1)
	clan.tribute_peace = maxi(0, clan.tribute_peace - 1)
	clan.urgent_turns -= 1
	if clan.urgent_turns <= 0:
		var options: Array[StringName] = []
		for resource_id in _trade_values:
			if not clan.data.surplus.has(resource_id):
				options.append(resource_id)
		options.sort()
		clan.urgent = options[rng.randi_range(0, options.size() - 1)] if not options.is_empty() else &""
		clan.urgent_turns = URGENT_TURNS


## Relation once every recent event has faded and wariness has caught up with the threat:
## base, lowered by wariness of a strong kingdom, raised while a trade agreement or an alliance runs.
func target_relation(clan_id: StringName) -> int:
	var factors := clans[clan_id].lasting_factors()
	factors[&"wariness"] = -wariness_target(clan_id)
	var target := 0
	for amount in factors.values():
		target += amount
	return clampi(target, MIN_RELATION, MAX_RELATION)


## The biggest clan bordering `clan_id` that has absorbed FEAR_SQUARES squares or more, or &"" (M29b):
## its neighbors would rather have the kingdom on their side. Friends do not fear each other.
func feared_neighbor(clan_id: StringName) -> StringName:
	var most := FEAR_SQUARES - 1
	var feared: StringName = &""
	for other in clans:
		if other == clan_id or clans[other].is_gone() or clans[other].extra_squares.size() <= most \
				or clan_distance(clan_id, other) != 1 \
				or clans[clan_id].data.friends.has(other) or clans[other].data.friends.has(clan_id):
			continue
		most = clans[other].extra_squares.size()
		feared = other
	return feared


## Wariness the clan's wariness grows (or shrinks) toward: threat (MAX_WARINESS at most) x personality
## factor (M29b: so late in the game merchants stop at 16, aggressive clans at 40), halved next to a
## clan it fears more, lowered by the diplomacy advisor; allies feel none.
func wariness_target(clan_id: StringName) -> int:
	if clans[clan_id].is_allied():
		return 0
	var felt: float = minf(MAX_WARINESS, threat) * WARINESS[clans[clan_id].data.personality]
	if feared_neighbor(clan_id) != &"":
		felt *= FEAR_WARINESS
	return roundi(felt * maxf(0.0, 1.0 - envoy * ENVOY_WARINESS - wariness_cut))


## Thuyết khách (M20f): `amount` lasting relation with every clan.
func set_persuasion(amount: int) -> void:
	persuasion = amount
	for clan_id in clans:
		clans[clan_id].persuasion = amount


## Lasting relation with every clan from the national policies (M21d, signed) and the wonder (M21e).
func set_policy_relation(policy: int, wonder: int) -> void:
	for clan_id in clans:
		clans[clan_id].policy = policy
		clans[clan_id].wonder = wonder


## Where the relation comes from: [{"id": factor id or MEMORY_*, "amount": signed int,
## "fading": bool}], lasting factors first (zero ones left out), then recent events, largest first.
## The amounts add up to the relation ("limit" covers clamping).
func relation_factors(clan_id: StringName) -> Array[Dictionary]:
	var clan := clans[clan_id]
	var result: Array[Dictionary] = []
	var lasting := clan.lasting_factors()
	for id in LASTING_FACTORS:
		if lasting[id] != 0:
			result.append({"id": id, "amount": lasting[id], "fading": false})
	var recent: Array[Dictionary] = []
	for source in clan.memories:
		recent.append({"id": source, "amount": clan.memories[source], "fading": true})
	recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absi(a.amount) > absi(b.amount))
	result.append_array(recent)
	var overflow := clan.relation - clan.unclamped_relation()
	if overflow != 0:
		result.append({"id": &"limit", "amount": overflow, "fading": false})
	return result


func value_of(amounts: Dictionary[StringName, int]) -> int:
	var total := 0
	for resource_id in amounts:
		total += amounts[resource_id] * _trade_values.get(resource_id, 1)
	return total


# --- Gifts --------------------------------------------------------------------------------

## Relation the gift would add right now (after the per-turn limit).
## Things the clan lacks or needs urgently count GIFT_NEED_BONUS more; tired of gifts, less
## (gift_appeal); never past the per-turn limit or GIFT_MEMORY_CAP.
func gift_gain(clan_id: StringName, amounts: Dictionary[StringName, int]) -> int:
	var clan := clans[clan_id]
	var value := 0.0
	for resource_id in amounts:
		var needed := clan.data.deficit.has(resource_id) or clan.urgent == resource_id
		value += amounts[resource_id] * _trade_values.get(resource_id, 1) * (GIFT_NEED_BONUS if needed else 1.0)
	var raw := floori(value / GIFT_VALUE_PER_POINT * GIFT_MULTIPLIER[clan.data.personality]
			* (1.0 + envoy * ENVOY_GIFT + gift_bonus) * gift_appeal(clan_id))
	var room := mini(MAX_GIFT_GAIN_PER_TURN - clan.gift_gain_this_turn,
			GIFT_MEMORY_CAP - clan.memories.get(MEMORY_GIFT, 0))
	return clampi(raw, 0, maxi(0, room))


## How much a gift still pleases the clan, GIFT_MIN_APPEAL..1 (lower after many gifts).
func gift_appeal(clan_id: StringName) -> float:
	return maxf(GIFT_MIN_APPEAL, 1.0 - clans[clan_id].gift_fatigue / GIFT_FATIGUE_SCALE)


func check_gift(stockpile: Stockpile, clan_id: StringName, amounts: Dictionary[StringName, int]) -> GiftResult:
	if clans[clan_id].annexed:
		return GiftResult.ANNEXED
	if not in_reach(clan_id):
		return GiftResult.TOO_FAR
	if value_of(amounts) <= 0:
		return GiftResult.EMPTY
	if clans[clan_id].gift_gain_this_turn >= MAX_GIFT_GAIN_PER_TURN:
		return GiftResult.LIMIT_REACHED
	if clans[clan_id].memories.get(MEMORY_GIFT, 0) >= GIFT_MEMORY_CAP:
		return GiftResult.SATED
	if not stockpile.can_afford(amounts):
		return GiftResult.CANNOT_AFFORD
	if gift_gain(clan_id, amounts) <= 0:
		return GiftResult.TOO_SMALL
	return GiftResult.OK


## Pays the gift and raises the relation. Nothing happens unless check_gift() is OK.
func give_gift(stockpile: Stockpile, clan_id: StringName, amounts: Dictionary[StringName, int]) -> GiftResult:
	var result := check_gift(stockpile, clan_id, amounts)
	if result != GiftResult.OK:
		return result
	var gain := gift_gain(clan_id, amounts)
	stockpile.spend(amounts)
	clans[clan_id].gift_gain_this_turn += gain
	clans[clan_id].gift_fatigue += gain
	change_relation(clan_id, gain, MEMORY_GIFT)
	dealt.emit(&"gift", clan_id)
	return GiftResult.OK


static func describe_gift(result: GiftResult) -> String:
	match result:
		GiftResult.OK:
			return "Đã tặng quà."
		GiftResult.EMPTY:
			return "Chọn tài nguyên và số lượng để tặng."
		GiftResult.CANNOT_AFFORD:
			return "Không đủ tài nguyên."
		GiftResult.LIMIT_REACHED:
			return "Lượt này họ đã nhận đủ quà (tối đa +%d quan hệ mỗi lượt)." % MAX_GIFT_GAIN_PER_TURN
		GiftResult.ANNEXED:
			return "Gia tộc này đã thuộc về vương quốc."
		GiftResult.TOO_SMALL:
			return "Món quà quá nhỏ, họ sẽ không để ý (quan hệ +0)."
		GiftResult.TOO_FAR:
			return "Quá xa: chỉ qua lại được với gia tộc cách lãnh thổ tối đa %d vùng." % REACH
		GiftResult.SATED:
			return "Họ đã nhận quá nhiều quà, thêm quà lúc này chẳng còn ý nghĩa. Hãy đợi ít lâu."
	return ""


# --- Trade --------------------------------------------------------------------------------

## How generous the clan is when the player gives `give_id` for `get_id`.
func price_factor(clan_id: StringName, give_id: StringName, get_id: StringName) -> float:
	var clan := clans[clan_id]
	var factor := BASE_PRICE + clan.relation / 100.0 * RELATION_PRICE
	if clan.data.personality == ClanData.Personality.MERCHANT:
		factor += MERCHANT_BONUS
	if clan.data.deficit.has(give_id):
		factor *= DEFICIT_BONUS
	if clan.data.surplus.has(get_id):
		factor *= SURPLUS_BONUS
	if distance(clan_id) > 1:
		factor *= DISTANT_PENALTY
	factor *= demand_factor(clan_id, give_id)
	return factor * (1.0 + envoy * ENVOY_PRICE) * (1.0 + minf(MAX_MARKET_PRICE, _admin(&"trade_price"))) \
			* (1.0 + origin_price)


## Units of `get_id` the player would receive for `give_amount` of `give_id` (rounded down).
func trade_quote(clan_id: StringName, give_id: StringName, give_amount: int, get_id: StringName) -> int:
	var value: int = give_amount * _trade_values.get(give_id, 1)
	return floori(value * price_factor(clan_id, give_id, get_id) / _trade_values.get(get_id, 1))


## M18c: how much the clan still wants `give_id`: lower after the kingdom sold it a lot lately,
## higher when it is the clan's urgent need.
func demand_factor(clan_id: StringName, give_id: StringName) -> float:
	var clan := clans[clan_id]
	var factor := 1.0 - DEMAND_DROP * minf(1.0, clan.sold.get(give_id, 0) / DEMAND_VALUE)
	factor *= URGENT_BONUS if clan.urgent == give_id else 1.0
	if WAR_GOODS.has(give_id) and in_clan_war(clan_id):
		factor *= WAR_DEMAND_BONUS
	return factor


## M19a: the clan is at war with another clan right now.
func in_clan_war(clan_id: StringName) -> bool:
	return enemy_in_clan_war(clan_id) != &""


## M19a: the clan fighting `clan_id` now, or &"".
func enemy_in_clan_war(clan_id: StringName) -> StringName:
	return StringName(clan_enemy.call(clan_id)) if clan_enemy.is_valid() else &""


## M18c: the most of `resource_id` the clan keeps for trading (hidden from the player).
func stock_max(clan_id: StringName, resource_id: StringName) -> int:
	var clan := clans[clan_id]
	var amount: float = STOCK_VALUE / _trade_values.get(resource_id, 1)
	if clan.data.surplus.has(resource_id):
		amount *= STOCK_SURPLUS
	elif clan.data.deficit.has(resource_id):
		amount *= STOCK_DEFICIT
	if clan.data.personality == ClanData.Personality.MERCHANT:
		amount *= STOCK_MERCHANT
	var tier: int = clan_tier.call(clan_id) if clan_tier.is_valid() else 0
	return roundi(amount * STOCK_TIER[clampi(tier, 0, STOCK_TIER.size() - 1)])


## M18c: what the clan can still hand over of `resource_id` right now (hidden).
func stock_left(clan_id: StringName, resource_id: StringName) -> int:
	return clans[clan_id].stock.get(resource_id, stock_max(clan_id, resource_id))


## The clan's goods of this kind run low (a vague hint for the trade dialog; no numbers).
func stock_low(clan_id: StringName, resource_id: StringName) -> bool:
	return stock_left(clan_id, resource_id) < stock_max(clan_id, resource_id) * STOCK_LOW_SHARE


func _set_stock(clan: ClanState, resource_id: StringName, amount: int) -> void:
	var full := stock_max(clan.data.clan_id, resource_id)
	if amount >= full:
		clan.stock.erase(resource_id)
	else:
		clan.stock[resource_id] = maxi(0, amount)


func remaining_capacity(clan_id: StringName) -> int:
	return TRADE_CAPACITY_PER_TURN + roundi(_admin(&"trade_capacity")) - clans[clan_id].traded_value_this_turn


func _admin(effect_id: StringName) -> float:
	return admin_effect.call(effect_id) if admin_effect.is_valid() else 0.0


func check_trade(stockpile: Stockpile, clan_id: StringName, give_id: StringName, give_amount: int,
		get_id: StringName) -> TradeResult:
	if not clans[clan_id].annexed and not in_reach(clan_id):
		return TradeResult.TOO_FAR
	if clans[clan_id].annexed or get_tier(clan_id) < MIN_TRADE_TIER:
		return TradeResult.REFUSED
	if give_id == get_id:
		return TradeResult.SAME_RESOURCE
	if give_amount <= 0:
		return TradeResult.EMPTY
	if stockpile.get_amount(give_id) < give_amount:
		return TradeResult.CANNOT_AFFORD
	if give_amount * _trade_values.get(give_id, 1) > remaining_capacity(clan_id):
		return TradeResult.OVER_CAPACITY
	var quote := trade_quote(clan_id, give_id, give_amount, get_id)
	if quote <= 0:
		return TradeResult.TOO_SMALL
	if quote > stock_left(clan_id, get_id):
		return TradeResult.OUT_OF_STOCK
	return TradeResult.OK


## Swaps the goods and nudges the relation up. Nothing happens unless check_trade() is OK.
func trade(stockpile: Stockpile, clan_id: StringName, give_id: StringName, give_amount: int,
		get_id: StringName) -> TradeResult:
	var result := check_trade(stockpile, clan_id, give_id, give_amount, get_id)
	if result != TradeResult.OK:
		return result
	var received := trade_quote(clan_id, give_id, give_amount, get_id)
	stockpile.spend({give_id: give_amount})
	stockpile.add({get_id: received})
	var clan := clans[clan_id]
	var given_value: int = give_amount * _trade_values.get(give_id, 1)
	clan.traded_value_this_turn += given_value
	_set_stock(clan, get_id, stock_left(clan_id, get_id) - received)
	_set_stock(clan, give_id, stock_left(clan_id, give_id) + give_amount)
	clan.sold[give_id] = clan.sold.get(give_id, 0) + given_value
	if clan.trade_gain_this_turn < MAX_TRADE_GAIN_PER_TURN:
		clan.trade_gain_this_turn += TRADE_RELATION_GAIN
		change_relation(clan_id, TRADE_RELATION_GAIN, MEMORY_TRADE)
	else:
		changed.emit()
	dealt.emit(&"trade", clan_id)
	return TradeResult.OK


static func describe_trade(result: TradeResult) -> String:
	match result:
		TradeResult.OK:
			return "Giao dịch thành công."
		TradeResult.REFUSED:
			return "Họ từ chối giao thương khi quan hệ đang căng thẳng."
		TradeResult.SAME_RESOURCE:
			return "Chọn hai loại tài nguyên khác nhau."
		TradeResult.EMPTY:
			return "Chọn số lượng muốn đưa."
		TradeResult.CANNOT_AFFORD:
			return "Không đủ tài nguyên."
		TradeResult.OVER_CAPACITY:
			return "Lượt này họ không nhận thêm nhiều hàng như vậy."
		TradeResult.TOO_SMALL:
			return "Số lượng quá ít để đổi được gì."
		TradeResult.TOO_FAR:
			return "Quá xa: chỉ qua lại được với gia tộc cách lãnh thổ tối đa %d vùng." % REACH
		TradeResult.OUT_OF_STOCK:
			return "Họ không còn nhiều hàng đó để đổi lúc này."
	return ""


# --- Long-term agreements -----------------------------------------------------------------

func get_agreement(clan_id: StringName) -> Agreement:
	return clans[clan_id].agreement


## Ends the clan's agreement without any relation change (war, annexation).
func remove_agreement(clan_id: StringName) -> void:
	clans[clan_id].agreement = null
	changed.emit()


## Chance (0..AGREEMENT_MAX_CHANCE) that the clan signs. Asking for less than the fair amount
## (what they would pay in a one-off trade) makes it likelier; asking for more makes it harder.
func agreement_chance(clan_id: StringName, give_id: StringName, give_amount: int, get_id: StringName,
		get_amount: int) -> float:
	var fair := trade_quote(clan_id, give_id, give_amount, get_id)
	if fair <= 0 or get_amount <= 0:
		return 0.0
	var clan := clans[clan_id]
	var chance := 1.5 - float(get_amount) / fair + clan.relation / 200.0 + AGREEMENT_PERSONALITY[clan.data.personality] \
			+ envoy * ENVOY_CHANCE + origin_chance
	return clampf(chance, 0.0, AGREEMENT_MAX_CHANCE)


static func chance_name(chance: float) -> String:
	if chance >= 0.8:
		return "Rất có thể"
	if chance >= 0.55:
		return "Có thể"
	if chance >= 0.3:
		return "Khó"
	if chance > 0.0:
		return "Rất khó"
	return "Không thể"


func check_proposal(clan_id: StringName, give_id: StringName, give_amount: int, get_id: StringName,
		get_amount: int, turns: int) -> ProposalResult:
	if not clans[clan_id].annexed and not in_reach(clan_id):
		return ProposalResult.TOO_FAR
	if clans[clan_id].annexed or get_tier(clan_id) < MIN_TRADE_TIER:
		return ProposalResult.REFUSED
	if get_agreement(clan_id) != null:
		return ProposalResult.ALREADY_HAS
	if clans[clan_id].proposed_this_turn:
		return ProposalResult.ASKED_THIS_TURN
	if give_id == get_id:
		return ProposalResult.SAME_RESOURCE
	if give_amount <= 0 or get_amount <= 0:
		return ProposalResult.EMPTY
	if give_amount * _trade_values.get(give_id, 1) > AGREEMENT_MAX_VALUE:
		return ProposalResult.TOO_LARGE
	if turns < AGREEMENT_MIN_TURNS or turns > AGREEMENT_MAX_TURNS:
		return ProposalResult.BAD_DURATION
	return ProposalResult.OK


## Sends the offer. The clan accepts with agreement_chance(); either way it will not hear another
## offer until next turn. Signing raises the relation at once.
func propose(rng: RandomNumberGenerator, clan_id: StringName, give_id: StringName, give_amount: int,
		get_id: StringName, get_amount: int, turns: int) -> ProposalResult:
	var result := check_proposal(clan_id, give_id, give_amount, get_id, get_amount, turns)
	if result != ProposalResult.OK:
		return result
	clans[clan_id].proposed_this_turn = true
	if rng.randf() >= agreement_chance(clan_id, give_id, give_amount, get_id, get_amount):
		changed.emit()
		return ProposalResult.DECLINED
	var agreement := Agreement.new()
	agreement.clan_id = clan_id
	agreement.give_id = give_id
	agreement.give_amount = give_amount
	agreement.get_id = get_id
	agreement.get_amount = get_amount
	agreement.total_turns = turns
	agreement.turns_left = turns
	clans[clan_id].agreement = agreement
	change_relation(clan_id, AGREEMENT_SIGN_GAIN, MEMORY_AGREEMENT)
	dealt.emit(&"agreement", clan_id)
	return ProposalResult.OK


## Whether the running agreement can be renewed for `turns` more turns now (M16f).
func check_renewal(clan_id: StringName, turns: int) -> ProposalResult:
	var agreement := get_agreement(clan_id)
	if agreement == null:
		return ProposalResult.EMPTY
	if agreement.turns_left > AGREEMENT_RENEW_TURNS:
		return ProposalResult.NOT_YET
	if not in_reach(clan_id):
		return ProposalResult.TOO_FAR
	if get_tier(clan_id) < MIN_TRADE_TIER:
		return ProposalResult.REFUSED
	if clans[clan_id].proposed_this_turn:
		return ProposalResult.ASKED_THIS_TURN
	if turns < AGREEMENT_MIN_TURNS or turns > AGREEMENT_MAX_TURNS:
		return ProposalResult.BAD_DURATION
	return ProposalResult.OK


## The chance the clan renews the running agreement: agreement_chance for its terms today.
func renewal_chance(clan_id: StringName) -> float:
	var agreement := get_agreement(clan_id)
	if agreement == null:
		return 0.0
	return agreement_chance(clan_id, agreement.give_id, agreement.give_amount, agreement.get_id, agreement.get_amount)


## Asks to renew the running agreement on the same terms: accepted with renewal_chance(), it runs
## `turns` more turns on top of the ones left. Either way no other offer this turn.
func renew_agreement(rng: RandomNumberGenerator, clan_id: StringName, turns: int) -> ProposalResult:
	var result := check_renewal(clan_id, turns)
	if result != ProposalResult.OK:
		return result
	clans[clan_id].proposed_this_turn = true
	if rng.randf() >= renewal_chance(clan_id):
		changed.emit()
		return ProposalResult.DECLINED
	var agreement := get_agreement(clan_id)
	agreement.turns_left += turns
	agreement.total_turns = agreement.turns_left
	changed.emit()
	return ProposalResult.OK


## The player breaks the agreement early: big relation penalty.
func cancel_agreement(clan_id: StringName) -> void:
	var agreement := get_agreement(clan_id)
	if agreement == null:
		return
	clans[clan_id].agreement = null
	change_relation(clan_id, -AGREEMENT_CANCEL_PENALTY, MEMORY_AGREEMENT)


## Runs every agreement for one turn. Returns one entry per agreement:
## {"clan_id", "agreement", "event": &"delivered" | &"missed" | &"cancelled_by_clan", "completed": bool}.
func run_agreements(stockpile: Stockpile) -> Array[Dictionary]:
	var report: Array[Dictionary] = []
	for agreement in agreements:
		var entry := {"clan_id": agreement.clan_id, "agreement": agreement, "completed": false}
		report.append(entry)
		if get_tier(agreement.clan_id) == Tier.HOSTILE:
			clans[agreement.clan_id].agreement = null
			entry["event"] = &"cancelled_by_clan"
			continue
		var payment: Dictionary[StringName, int] = {agreement.give_id: agreement.give_amount}
		if stockpile.spend(payment):
			var delivery: Dictionary[StringName, int] = {agreement.get_id: agreement.get_amount}
			stockpile.add(delivery)
			change_relation(agreement.clan_id, AGREEMENT_TURN_GAIN, MEMORY_AGREEMENT)
			entry["event"] = &"delivered"
		else:
			change_relation(agreement.clan_id, -AGREEMENT_MISSED_PENALTY, MEMORY_AGREEMENT)
			entry["event"] = &"missed"
		agreement.turns_left -= 1
		if agreement.turns_left <= 0:
			clans[agreement.clan_id].agreement = null
			change_relation(agreement.clan_id, AGREEMENT_COMPLETE_GAIN, MEMORY_AGREEMENT)
			entry["completed"] = true
	return report


static func describe_proposal(result: ProposalResult) -> String:
	match result:
		ProposalResult.OK:
			return "Họ đồng ý ký hợp đồng!"
		ProposalResult.DECLINED:
			return "Họ từ chối đề nghị. Hãy thử lại vào lượt sau."
		ProposalResult.REFUSED:
			return "Họ không muốn làm ăn khi quan hệ đang căng thẳng."
		ProposalResult.SAME_RESOURCE:
			return "Chọn hai loại tài nguyên khác nhau."
		ProposalResult.EMPTY:
			return "Chọn số lượng đưa và nhận mỗi lượt."
		ProposalResult.TOO_LARGE:
			return "Hợp đồng tối đa %d giá trị hàng mỗi lượt." % AGREEMENT_MAX_VALUE
		ProposalResult.BAD_DURATION:
			return "Thời hạn từ %d đến %d lượt." % [AGREEMENT_MIN_TURNS, AGREEMENT_MAX_TURNS]
		ProposalResult.ALREADY_HAS:
			return "Đã có hợp đồng với gia tộc này."
		ProposalResult.ASKED_THIS_TURN:
			return "Họ cần thời gian cân nhắc. Hãy đề nghị lại vào lượt sau."
		ProposalResult.TOO_FAR:
			return "Quá xa: chỉ qua lại được với gia tộc cách lãnh thổ tối đa %d vùng." % REACH
		ProposalResult.NOT_YET:
			return "Chỉ gia hạn được khi hợp đồng còn %d lượt trở xuống." % AGREEMENT_RENEW_TURNS
	return ""


# --- Save (GDD §10.1) ---------------------------------------------------------------------

## ClanState fields written as they are (ints and bools); add new plain fields here.
const SAVED_CLAN_FIELDS: Array[StringName] = [&"wariness", &"gift_gain_this_turn", &"trade_gain_this_turn",
		&"traded_value_this_turn", &"proposed_this_turn", &"annexed", &"alliance_turns",
		&"alliance_cooldown", &"pact_turns", &"pact_cooldown", &"urgent_turns", &"gift_fatigue",
		&"tribute_cooldown", &"tribute_peace"]
const SAVED_AGREEMENT_FIELDS: Array[StringName] = [&"give_amount", &"get_amount", &"total_turns", &"turns_left"]


func to_save() -> Dictionary:
	var saved_clans := {}
	for clan_id in clans:
		var clan := clans[clan_id]
		var entry := {}
		for field in SAVED_CLAN_FIELDS:
			entry[String(field)] = clan.get(field)
		var memories := {}
		for source in clan.memories:
			memories[String(source)] = clan.memories[source]
		entry["memories"] = memories
		entry["stock"] = _plain_amounts(clan.stock)
		entry["sold"] = _plain_amounts(clan.sold)
		entry["urgent"] = String(clan.urgent)
		if not clan.extra_squares.is_empty():
			var squares := []
			for square in clan.extra_squares:
				squares.append([square.x, square.y])
			entry["extra_squares"] = squares
		if clan.absorbed_by != &"":
			entry["absorbed_by"] = String(clan.absorbed_by)
		if clan.agreement != null:
			var agreement := {"give_id": String(clan.agreement.give_id), "get_id": String(clan.agreement.get_id)}
			for field in SAVED_AGREEMENT_FIELDS:
				agreement[String(field)] = clan.agreement.get(field)
			entry["agreement"] = agreement
		saved_clans[String(clan_id)] = entry
	return {"threat": threat, "clans": saved_clans}


## Clans missing from the save keep their starting state; saved clans no longer in the data are skipped.
func load_save(data: Dictionary) -> void:
	threat = int(data.threat)
	for clan_name: String in data.clans:
		var clan: ClanState = clans.get(StringName(clan_name))
		if clan == null:
			continue
		var entry: Dictionary = data.clans[clan_name]
		for field in SAVED_CLAN_FIELDS:
			if entry.has(String(field)):
				clan.set(field, _plain(entry[String(field)], clan.get(field)))
		clan.wariness = mini(clan.wariness, MAX_WARINESS)
		clan.memories.clear()
		for source: String in entry.memories:
			clan.memories[StringName(source)] = int(entry.memories[source])
		# M18c fields: older saves start with full goods and no sales.
		clan.stock = _loaded_amounts(entry.get("stock", {}))
		clan.sold = _loaded_amounts(entry.get("sold", {}))
		clan.urgent = StringName(entry.get("urgent", ""))
		# M19a fields: older saves hold one square per clan, nobody absorbed.
		clan.extra_squares.clear()
		for square: Array in entry.get("extra_squares", []):
			clan.extra_squares.append(Vector2i(int(square[0]), int(square[1])))
		clan.absorbed_by = StringName(entry.get("absorbed_by", ""))
		clan.agreement = null
		if entry.has("agreement"):
			var saved: Dictionary = entry.agreement
			var agreement := Agreement.new()
			agreement.clan_id = clan.data.clan_id
			agreement.give_id = StringName(saved.give_id)
			agreement.get_id = StringName(saved.get_id)
			for field in SAVED_AGREEMENT_FIELDS:
				agreement.set(field, int(saved[String(field)]))
			clan.agreement = agreement
	changed.emit()


static func _plain_amounts(amounts: Dictionary[StringName, int]) -> Dictionary:
	var result := {}
	for resource_id in amounts:
		result[String(resource_id)] = amounts[resource_id]
	return result


static func _loaded_amounts(data: Dictionary) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_name: String in data:
		result[StringName(resource_name)] = int(data[resource_name])
	return result


## JSON numbers come back as floats: give a loaded value the type of the field it replaces.
static func _plain(value: Variant, current: Variant) -> Variant:
	if current is bool:
		return bool(value)
	if current is int:
		return int(value)
	return value


## The clan will not go to war with us on its own: paid tribute (M18c) or a hostage (M27a).
func keeps_peace(clan_id: StringName) -> bool:
	if clans[clan_id].tribute_peace > 0:
		return true
	return hostage_peace.is_valid() and bool(hostage_peace.call(clan_id))

class_name Advisors
extends RefCounted
## The kingdom's advisors (mưu sĩ, GDD §8 M11f): up to max_advisors, each holding at most one of
## the three posts. Nội chính helps the economy, Ngoại giao the diplomacy, Quân sự goes to battle
## (army bonuses + stratagems). Owned by KingdomState; takes what it needs as arguments.
## Recruitment goes through the shared candidate list in Generals.

signal changed
## An advisor joined (recruited, an event, the start); for the statistics (M18h).
signal joined(advisor: Advisor)

const BASE_ADVISORS := 3
const POSTS: Array[StringName] = [&"admin", &"diplomacy", &"military"]
const POST_NAMES: Dictionary[StringName, String] = {&"admin": "Nội chính", &"diplomacy": "Ngoại giao",
		&"military": "Quân sự"}
const STAT_IDS: Array[StringName] = [&"admin", &"diplomacy", &"strategy"]
const STAT_NAMES: Dictionary[StringName, String] = {&"admin": "Nội chính", &"diplomacy": "Ngoại giao",
		&"strategy": "Mưu lược"}
const STAT_MIN := 1
const STAT_MAX := 10
## Advisors have three stats: their total is this many times a general's of the same stars.
const STAT_TOTAL_FACTOR := 1.5

## Nội chính, per point: production building yield, building and castle cost (less), army and
## generals upkeep (less). Halved in M20f: the power moved to the tree.
const ADMIN_YIELD := 0.0075
const ADMIN_COST := 0.0075
const ADMIN_UPKEEP := 0.0075
## Quân sự, per point of Mưu lược: morale and range attack for the kingdom's own units.
const MILITARY_MORALE := 0.125
const MILITARY_RANGE := 0.01
## Periodic stratagems (StratagemData.Trigger.PERIODIC) are tried every
## BattleSimulator.PERIODIC_INTERVAL with this chance (+ per point of Mưu lược, Tinh thông, Thần toán).
const PERIODIC_CHANCE := 0.25
const PERIODIC_CHANCE_PER_POINT := 0.01
## The military advisor may be wounded only when the battle is lost; never killed.
const WOUND_CHANCE := 0.5
const WOUND_TURNS := 3
## XP per turn for the admin and diplomacy posts; the military post learns in battle.
const POST_TURN_XP := 10
const BATTLE_XP := 30
const WIN_XP := 30
## Male given names for advisors (family, middle and female names are in Officer).
const ADVISOR_NAMES: Array[String] = ["Trí", "Mưu", "Luận", "Thông", "Hiền", "Tuệ", "Đoán", "Liêm", "Tri", "Kế",
		"Lược", "Văn", "Học", "Sách", "Minh", "Đức"]

const FIRE_ATTACK: StringName = &"fire_attack"

var advisors: Array[Advisor] = []
var ranks: Dictionary[int, GeneralRankData] = GeneralRankData.load_all()
var stratagems: Dictionary[StringName, StratagemData] = StratagemData.load_all()
## Own random numbers, so advisors never shift the kingdom's other rolls.
var rng := RandomNumberGenerator.new()


## A new random advisor: three stats summing to STAT_TOTAL_FACTOR × the rank's general total, a
## random passive and one innate stratagem (Hỏa công sư always knows Hỏa công).
func generate(stars: int) -> Advisor:
	var rank := ranks[clampi(stars, 1, ranks.size())]
	var advisor := Advisor.new()
	advisor.stars = rank.stars
	advisor.look = OfficerLook.random(rng)
	advisor.name = Officer.random_name(rng, advisor.look.is_female(), ADVISOR_NAMES)
	GameArt.assign_portrait(advisor)
	var total := clampi(roundi(rng.randi_range(rank.total_min, rank.total_max) * STAT_TOTAL_FACTOR),
			STAT_MIN * 3, STAT_MAX * 3)
	var stats := [STAT_MIN, STAT_MIN, STAT_MIN]
	for i in total - STAT_MIN * 3:
		var open: Array[int] = []
		for s in 3:
			if stats[s] < STAT_MAX:
				open.append(s)
		stats[open[rng.randi_range(0, open.size() - 1)]] += 1
	advisor.admin = stats[0]
	advisor.diplomacy = stats[1]
	advisor.strategy = stats[2]
	advisor.passive = AdvisorPassive.random(rng)
	var pool := AdvisorTree.stratagem_ids()
	advisor.innate = FIRE_ATTACK if advisor.passive == AdvisorPassive.FIRE_MASTER \
			else pool[rng.randi_range(0, pool.size() - 1)]
	advisor.stratagems.assign([advisor.innate])
	return advisor


## The cap in this game: cap_for the castle, Realm.MAX_ADVISORS in the realm phase (set by
## KingdomState.sync_officer_caps).
var max_advisors := BASE_ADVISORS


## One per post up to castle level 3, then as many as the castle's level (6 at level 6).
static func cap_for(castle_level: int) -> int:
	return maxi(BASE_ADVISORS, castle_level)


func is_full() -> bool:
	return advisors.size() >= max_advisors


## Adds an advisor (recruited) and gives them the first free post. False when there is no room.
func add(advisor: Advisor, announce := true) -> bool:
	if is_full():
		return false
	advisors.append(advisor)
	advisor.post = Advisor.NO_POST
	for post_id in POSTS:
		if holder(post_id) == null:
			advisor.post = post_id
			break
	changed.emit()
	if announce:
		joined.emit(advisor)
	return true


func dismiss(advisor: Advisor) -> void:
	advisors.erase(advisor)
	changed.emit()


## Gives `post_id` to the advisor. Whoever held it takes the advisor's old post (a swap). A
## strategist following an army (away, M20g) cannot take a post until they come home.
func assign(advisor: Advisor, post_id: StringName) -> void:
	if not advisors.has(advisor) or not POSTS.has(post_id) or advisor.post == post_id or advisor.away:
		return
	var current := holder(post_id)
	if current != null:
		current.post = advisor.post
	advisor.post = post_id
	changed.emit()


func holder(post_id: StringName) -> Advisor:
	for advisor in advisors:
		if advisor.post == post_id:
			return advisor
	return null


## The holder of the post when able to work (not wounded), or null.
func active(post_id: StringName) -> Advisor:
	var advisor := holder(post_id)
	return advisor if advisor != null and advisor.is_ready() else null


## What the working holder's stat for that post is worth (items and loyalty included), or 0 without one.
func post_stat(post_id: StringName) -> float:
	var advisor := active(post_id)
	return advisor.power_for(post_id) if advisor != null else 0.0


## An item effect (ItemEffectData) of the working holder of `post_id`, when the effect works in
## that post (M12e); 0.0 otherwise.
func post_effect(post_id: StringName, effect_id: StringName) -> float:
	return officer_effect(active(post_id), post_id, effect_id)


## An item effect of `advisor` working as `post_id` (a strategist works as &"military", M20g).
func officer_effect(advisor: Advisor, post_id: StringName, effect_id: StringName) -> float:
	var data: ItemEffectData = Equipment.effect_data().get(effect_id)
	if advisor == null or data == null or (data.post != &"" and data.post != post_id):
		return 0.0
	return advisor.item_effect(effect_id)


## Adds one of the advisor's level points to a stat (STAT_IDS = the tree's roots). False (nothing
## changes) without points or when that stat is already at its cap (STAT_MAX, raised by limit
## breaks: Officer.stat_cap).
func spend_point(advisor: Advisor, stat: StringName) -> bool:
	if not can_spend_point(advisor, stat):
		return false
	return raise_tree(advisor, stat) == AdvisorTree.Result.OK


## Spends a level point on a tree node or root (AdvisorTree.raise with this rng).
func raise_tree(advisor: Advisor, node: StringName) -> AdvisorTree.Result:
	var result := AdvisorTree.raise(advisor, node, rng)
	if result == AdvisorTree.Result.OK:
		changed.emit()
	return result


func can_spend_point(advisor: Advisor, stat: StringName) -> bool:
	if advisor == null or advisor.points <= 0 or not STAT_IDS.has(stat):
		return false
	return advisor.get_stat(stat) < advisor.stat_cap(STAT_MAX)


## What a post gives right now with `points` in its stat, for the UI.
static func describe_post(post_id: StringName, points: float) -> String:
	match post_id:
		&"admin":
			return "Đang cộng: +%d%% sản lượng công trình khai thác, −%d%% giá xây dựng và nâng cấp, −%d%% phí nuôi quân và tướng." % [
					roundi(points * ADMIN_YIELD * 100), roundi(points * ADMIN_COST * 100), roundi(points * ADMIN_UPKEEP * 100)]
		&"diplomacy":
			return "Đang cộng: giao thương lợi hơn %d%%, +%d%% khả năng được chấp nhận, −%d%% cảnh giác, +%d%% quà tặng." % [
					roundi(points * Diplomacy.ENVOY_PRICE * 100), roundi(points * Diplomacy.ENVOY_CHANCE * 100),
					roundi(points * Diplomacy.ENVOY_WARINESS * 100), roundi(points * Diplomacy.ENVOY_GIFT * 100)]
		&"military":
			return "Đang cộng: +%s sĩ khí, +%s%% tấn công tầm xa; mưu kế định kỳ %d%% mỗi lần thử." % [
					GeneralPassive._number(points * MILITARY_MORALE), GeneralPassive._number(points * MILITARY_RANGE * 100),
					roundi(periodic_chance(points) * 100)]
	return ""


func get_upkeep() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for advisor in advisors:
		var upkeep := ranks[advisor.stars].upkeep
		if advisor.passive == AdvisorPassive.HONEST:  # Liêm chính
			upkeep = upkeep.duplicate()
			var off := share_of(upkeep, AdvisorPassive.HONEST_OWN_UPKEEP)
			for resource_id in off:
				upkeep[resource_id] -= off[resource_id]
		Economy.add_into(total, upkeep)
	return total


# --- Passives and tree (M20f) ---------------------------------------------------------------

## The amount of a passive from the advisors at home who can work: battle passives are read in
## assist_officer instead. Biện tài needs the Ngoại giao post, Trị thủy the Nội chính post.
func passive_amount(passive_id: StringName) -> float:
	var total := 0.0
	for advisor in advisors:
		if advisor.passive != passive_id or not advisor.is_ready():
			continue
		if passive_id == AdvisorPassive.ELOQUENT and advisor.post != &"diplomacy":
			continue
		if passive_id == AdvisorPassive.WATER_MASTER and advisor.post != &"admin":
			continue
		total += AdvisorPassive.value(passive_id, advisor.passive_rank())
	return total


## The rank of a tree node of the working holder of `post_id` (0 without one).
func post_rank(post_id: StringName, node: StringName) -> int:
	var advisor := active(post_id)
	return AdvisorTree.rank(advisor, node) if advisor != null else 0


## An advisor at court wears the whole Ngọa Long set (M27f): it works in any post, or none.
func has_dragon() -> bool:
	return advisors.any(func(advisor: Advisor) -> bool:
		return advisor.is_ready() and ItemSet.has(advisor, ItemSet.SLEEPING_DRAGON))


## Every proposal's extra chance (Biện sĩ, Biện tài).
func diplomacy_chance() -> float:
	return post_rank(&"diplomacy", AdvisorTree.ORATOR) * AdvisorTree.ORATOR_CHANCE \
			+ passive_amount(AdvisorPassive.ELOQUENT) + (ItemSet.DRAGON_DIPLOMACY if has_dragon() else 0.0)


## Better trade prices (Thương thuyết).
func trade_price() -> float:
	return post_rank(&"diplomacy", AdvisorTree.NEGOTIATOR) * AdvisorTree.NEGOTIATOR_PRICE \
			+ (ItemSet.PERSUADER_PRICE if ItemSet.has(active(&"diplomacy"), ItemSet.PERSUADER) else 0.0)


## Share of wariness taken away (Uy danh).
func wariness_cut() -> float:
	return AdvisorTree.PRESTIGE_WARINESS if post_rank(&"diplomacy", AdvisorTree.PRESTIGE) > 0 else 0.0


## Lasting relation with every clan (Thuyết khách).
func persuasion() -> int:
	return AdvisorTree.PERSUADER_RELATION if post_rank(&"diplomacy", AdvisorTree.PERSUADER) > 0 else 0


## Turns off constructions and upgrades (Đốc công).
func build_turn_cut() -> int:
	return (AdvisorTree.FOREMAN_TURNS if post_rank(&"admin", AdvisorTree.FOREMAN) > 0 else 0) \
			+ (ItemSet.MINISTER_TURNS if ItemSet.has(active(&"admin"), ItemSet.GOOD_MINISTER) else 0)


## Extra share of production (Khai khẩn).
func reclaim_share() -> float:
	return post_rank(&"admin", AdvisorTree.RECLAIM) * AdvisorTree.RECLAIM_YIELD


## Extra share off squads' and generals' upkeep (Tiết kiệm, Liêm chính).
func upkeep_cut() -> float:
	return post_rank(&"admin", AdvisorTree.THRIFT) * AdvisorTree.THRIFT_UPKEEP + passive_amount(AdvisorPassive.HONEST)


## End of a turn: wounds heal; the admin and diplomacy holders gain POST_TURN_XP. Returns the
## advisors that recovered this turn.
## `extra_healing` more turns of a wound heal each turn (the Y quán, GDD §8 M14e).
func end_turn(extra_healing: int = 0) -> Array[Advisor]:
	var healed: Array[Advisor] = []
	for advisor in advisors:
		if advisor.wounded_turns > 0:
			advisor.wounded_turns = maxi(0, advisor.wounded_turns - 1 - extra_healing)
			if advisor.wounded_turns == 0:
				healed.append(advisor)
		if advisor.post == &"admin" or advisor.post == &"diplomacy":
			advisor.gain_xp(POST_TURN_XP)
	changed.emit()
	return healed


# --- Economy (Nội chính) -------------------------------------------------------------------

## Extra amounts: `share` of each amount, rounded to the nearest whole number.
static func share_of(amounts: Dictionary[StringName, int], share: float) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if share <= 0.0:
		return result
	for resource_id in amounts:
		var extra := roundi(amounts[resource_id] * share)
		if extra > 0:
			result[resource_id] = extra
	return result


## Cost after the Nội chính discount (each amount loses its share, rounded).
func discounted(cost: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var result := cost.duplicate()
	var off := share_of(cost, post_stat(&"admin") * ADMIN_COST + post_effect(&"admin", &"build_discount"))
	for resource_id in off:
		result[resource_id] -= off[resource_id]
	return result


# --- Battle (Quân sự) ----------------------------------------------------------------------

## Puts the working military advisor behind `side`: their bonuses on the kingdom's own units and
## their stratagems, used by the simulator during the battle (StratagemData.Trigger).
## `defending`: a raid or invasion (Thiên văn).
func assist(side: BattleSide, defending: bool = false) -> void:
	var advisor := active(&"military")
	if advisor == null:
		return
	assist_officer(side, advisor, advisor.power_for(&"military"), post_effect(&"military", &"stratagem"), defending)


## `advisor` follows `side` with `strategy` points (the kingdom's military advisor, or a clan's,
## M14h). Advisors nobody plays build their tree first (AdvisorTree.auto_build).
func assist_officer(side: BattleSide, advisor: Advisor, strategy: float, stratagem_bonus: float,
		defending: bool = false) -> void:
	if not advisors.has(advisor):
		var before := advisor.strategy
		AdvisorTree.auto_build(advisor, AdvisorTree.enemy_points(advisor.stars), rng)
		strategy += advisor.strategy - before
	side.advisor_name = advisor.name
	side.advisor_look = advisor.look
	side.advisor_officer = advisor
	side.advisor_stars = advisor.stars
	side.strategy = strategy
	side.stratagem_bonus = stratagem_bonus
	for id in advisor.stratagems:
		if stratagems.has(id):
			side.stratagems.append(stratagems[id])
	var passive_rank := advisor.passive_rank()
	var passive := advisor.passive
	side.periodic_chance = periodic_chance(strategy) + stratagem_bonus \
			+ AdvisorTree.rank(advisor, AdvisorTree.MASTERY) * AdvisorTree.MASTERY_CHANCE \
			+ (AdvisorPassive.value(passive, passive_rank) if passive == AdvisorPassive.CALCULATOR else 0.0)
	side.periodic_uses = 1 + (AdvisorTree.DEEP_USES if AdvisorTree.has(advisor, AdvisorTree.DEEP) else 0)
	side.situation_uses = 1 + (AdvisorPassive.DIVINE_EXTRA_USES if passive == AdvisorPassive.DIVINE_PLAN else 0)
	if ItemSet.has(advisor, ItemSet.SLEEPING_DRAGON):
		side.periodic_uses = maxi(side.periodic_uses, ItemSet.DRAGON_USES)
		side.situation_uses = maxi(side.situation_uses, ItemSet.DRAGON_USES)
	side.stratagem_retries = ItemSet.SCHEMER_RETRIES if ItemSet.has(advisor, ItemSet.SCHEMER) else 0
	side.situation_power = AdvisorPassive.value(passive, passive_rank) if passive == AdvisorPassive.DIVINE_PLAN else 0.0
	side.fire_power = AdvisorPassive.value(passive, passive_rank) if passive == AdvisorPassive.FIRE_MASTER else 0.0
	side.linked_chance = AdvisorTree.LINKED_CHANCE if AdvisorTree.has(advisor, AdvisorTree.LINKED) else 0.0
	var morale := strategy * MILITARY_MORALE
	if passive == AdvisorPassive.BENEVOLENT:  # Nhân đức
		morale += AdvisorPassive.value(passive, passive_rank)
	var defense := AdvisorPassive.value(passive, passive_rank) \
			if passive == AdvisorPassive.ASTRONOMER and defending else 0.0  # Thiên văn
	for unit in side.units:
		if unit.ally != null:
			continue
		unit.morale += morale
		unit.range_mult += strategy * MILITARY_RANGE
		unit.defense_mult += defense


## The chance of each periodic stratagem with `strategy` points of Mưu lược (before the tree).
static func periodic_chance(strategy: float) -> float:
	return clampf(PERIODIC_CHANCE + strategy * PERIODIC_CHANCE_PER_POINT, 0.0, 1.0)


## After a battle the military advisor followed on `side`: battle XP (more on a win); a lost
## battle may wound them. Returns {"name", "fate": &"none" | &"wounded", "xp", "levels"}.
func after_battle(record: BattleRecord, side: int) -> Dictionary:
	var advisor := holder(&"military")
	if record.sides[side].advisor_name.is_empty() or advisor == null:
		return {"name": "", "fate": &"none", "xp": 0, "levels": 0}
	return after_battle_of(advisor, record, side)


## `advisor` fought on `side` (the Quân sự post or an army's strategist, M20g): XP, maybe a wound.
func after_battle_of(advisor: Advisor, record: BattleRecord, side: int) -> Dictionary:
	var won := record.winner == side
	var fate := &"none"
	if not won and rng.randf() < WOUND_CHANCE:
		advisor.wounded_turns = WOUND_TURNS
		fate = &"wounded"
	var xp := roundi((BATTLE_XP + (WIN_XP if won else 0)) * (1.0 + advisor.item_effect(&"advisor_xp")))
	var levels := advisor.gain_xp(xp)
	Loyalty.after_battle(advisor, won, fate == &"wounded")
	changed.emit()
	return {"name": advisor.name, "fate": fate, "xp": xp, "levels": levels}


# --- Save (GDD §10.1) ---------------------------------------------------------------------

func to_save() -> Array:
	var result: Array = []
	for advisor in advisors:
		result.append(advisor.to_save())
	return result


func load_save(data: Array) -> void:
	advisors.clear()
	for entry: Dictionary in data:
		advisors.append(Advisor.from_save(entry))
	changed.emit()

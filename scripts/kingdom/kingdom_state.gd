class_name KingdomState
extends RefCounted
## Runtime state of one game: board, piece hand, stockpile, army and turn counter.
## All game actions go through here so the scene script only handles input and display.

signal turn_started(turn: int)
signal castle_changed
## A decree of the ruler to nation or vassal, to show (Fanfare.decree): the line above, the word in capitals.
signal decreed(line: String, word: String)

## The player's default main color: the kingdom's soldiers wear it in battle, the world map and
## the walkers show it. A new game may pick another from PLAYER_COLORS (M14h).
const PLAYER_COLOR := Color(0.27, 0.45, 0.82)
const PLAYER_COLORS: Array[Color] = [PLAYER_COLOR, Color(0.78, 0.2, 0.18), Color(0.2, 0.6, 0.28),
		Color(0.55, 0.3, 0.72), Color(0.9, 0.52, 0.12), Color(0.15, 0.62, 0.62), Color(0.85, 0.7, 0.15),
		Color(0.3, 0.3, 0.34)]
const DEFAULT_KINGDOM_NAME := "Vương quốc của bạn"
const MAX_NAME_LENGTH := 24
## The color of the game being played, for views that have no state at hand (portraits, figures).
static var shown_color := PLAYER_COLOR
## The Sở cảnh sát, removed with the agents (M18f-a balance): older saves get it demolished and
## everything it cost back (_remove_police, from its old cost POLICE_COST).
const POLICE_ID: StringName = &"police"
## What each level from 3 on cost it besides (BuildingData.UPGRADE_EXTRA of the time).
const POLICE_EXTRA: Dictionary[StringName, int] = {&"ore": 2, &"hardwood": 2}
const POLICE_COST: Dictionary[StringName, int] = {&"wood": 12, &"stone": 12, &"ore": 4}
## Squads the castle holds at level 1 without any barracks (each castle level adds its
## CastleLevelData.squad_capacity: 3 → 8 at level 6, GDD §8 M14d).
const BASE_SQUAD_CAPACITY := 3
## A new game's army: one full peasant squad of each (GDD §8 M14d).
const STARTING_SQUADS: Array[StringName] = [&"swordsman", &"spearman", &"archer"]
## What a new game starts with (GDD §8, economy v2): land no longer yields, so the first
## buildings are paid from this.
const CHEAT_RESOURCES := 999999
const STARTING_RESOURCES: Dictionary[StringName, int] = {&"food": 80, &"wood": 80, &"stone": 80, &"ore": 10,
		&"hardwood": 10, &"horses": 10}
## Each turn, squads below full strength regain this fraction of their full size (rounded up),
## plus each finished barracks' level × BuildingData.replenish_per_level (replenish_fraction);
## the new soldiers dilute the squad's XP (Army.add_soldiers).
const REPLENISH_FRACTION := 0.05
## Granaries keep at most this share of the stockpile from plunder (GDD §8 M14e).
const MAX_PLUNDER_PROTECTION := 0.5

var board: BoardData
var hand: PieceHand
var stockpile := Stockpile.new()
var army := Army.new()
var turn := 1
var terrains: Dictionary[StringName, TerrainData] = {}
var buildings: Dictionary[StringName, BuildingData] = {}
var units: Dictionary[StringName, UnitData] = {}
## Bandit raid tuning; null disables raids.
var raid: RaidData = RaidData.load_bandits()
var enemy_units: Dictionary[StringName, UnitData] = UnitData.load_enemies()
var diplomacy := Diplomacy.new(ClanData.load_all(), ResourceTypeData.load_all())
var wars := Wars.new(diplomacy)
var alliances := Alliances.new(diplomacy, wars)
var victory := Victory.new()
var events := EventSystem.new()
var generals := Generals.new()
var advisors := Advisors.new()
var equipment := Equipment.new()
## The clans' generals and advisors (GDD §15 M14h).
var clan_officers := ClanOfficers.new()
## Wars between the AI clans (GDD §42, M19a).
var clan_wars := ClanWars.new()
## The bandit and rebel zone and the expedition against it (GDD §15 M14i); `rebels` makes and
## leads the rebel generals met at the end of a stage.
var uprising := Uprising.new()
## Finds in the wild and marks on our land (M23c, GDD §49c); `dungeon` is the trip going on now (all
## within the player's turn, so never saved).
var finds := MapFinds.new()
## Gradual opening for new players (M23d); off = everything open.
var unlocks := Unlocks.new()
var dungeon: Dungeon
var expedition: Expedition
var rebels := Generals.new()
## The realm phase after the clans are united (Phân Chia Thiên Hạ, GDD §33, M18f); inactive until
## start_realm.
var realm := Realm.new()
## Bí kíp đột phá held (M16c, LimitBreak), won by clearing expeditions or bought (M16d).
var scrolls := 0
## The merchant who stops by every BlackMarket.INTERVAL turns (GDD §20, M16d).
var black_market := BlackMarket.new()
## From land pieces left at the end of the turn, for the merchant's star cells (M29b, GDD §55b).
var land_points := 0
## Events' lasting changes to starting morale (GDD §21, M16e), applied to every battle but
## expeditions.
var morale_effects := MoraleEffects.new()
## Timed changes to the raid chance left by the bandit leader's challenge (M16e).
var raid_pressure := RaidPressure.new()
## M29a (GDD §55): turns left in which neither bandits nor clans attack, after a lost home battle
## left at most LULL_ARMY_SHARE of the soldiers (Difficulty.LULL_TURNS). The player's own attack
## on a clan ends it. Saved.
var lull := 0
const LULL_ARMY_SHARE := 0.25
## Picked when the game starts (GDD §15 M14h): Difficulty.Level, the kingdom's name and color.
var difficulty: int = Difficulty.Level.NORMAL
var kingdom_name := DEFAULT_KINGDOM_NAME
var player_color := PLAYER_COLOR
## The player's ruler (Chúa công, M16h): a preset look and a name, no stats.
var ruler := Ruler.from_preset(0)
## The counselor chosen on the new game screen (Counselor id, M16i); the only one who speaks.
var counselor := Counselor.LINH_NHI
## The first-game tutorial's progress (M18a); off unless the new game screen turned it on.
var tutorial := Tutorial.new()
## Counters for the end-of-game screen: {"battles_won", "battles_lost"}.
## Counts for the end of a game and the achievements (M18b, Achievements.STAT_MEASURES); saved,
## older saves start at 0.
var stats := {"battles_won": 0, "battles_lost": 0, "items_forged": 0, "expeditions_cleared": 0,
		"spars_won": 0, "memories_won": 0, "market_buys": 0, "events_answered": 0, "tutorial_finished": 0,
		"commanders_lost": 0, "deserted": 0, "duels_won": 0}
## The end-of-game statistics (GDD §41, M18h): more counters, the charts' history, the best general.
var game_stats := GameStats.new()
## The ruler's fame and rank, and the running edict (GDD §47c, M21c).
var renown := Renown.new()
## Captured enemy generals (GDD §52a, M26a).
var prison := Prison.new()
## Named clan leaders (GDD §52b, M26b).
var clan_leaders := ClanLeaders.new()
## Tribute coming in, hostages offered to us, our officers held as hostages (GDD §53a, M27a).
var hostages := Hostages.new()
var edicts := Edicts.new()
## The national policies in force (GDD §47d, M21d).
var policies := Policies.new()
## The techniques studied in the Học quán (GDD §47e, M21e).
var research := Research.new()
## What the one-of-a-kind buildings can be told to do (GDD §54d, M28b).
var jobs := BuildingJobs.new()
## Tết and Trung Thu (M27g, GDD §53h).
var festivals := Festivals.new()
## False when building upkeep could not be paid last turn; building effects pause.
var buildings_supplied := true
## Materials of the upkeep were short last turn (M28a): buildings from BuildingData.MATERIAL_FROM on
## do half their work.
var buildings_worn := false
## Castle level, 1..castle_levels.size() (GDD §8, M11c).
var castle_level := 1:
	set(value):
		castle_level = value
		sync_hand_unlocks()
		sync_officer_caps()
## Turns left on the castle's upgrade to castle_level + 1 (GDD §8, M12d); 0 = none.
var castle_turns := 0
## Tests and previews: building and upgrading finish at once instead of taking turns.
static var instant_construction := false
## Castle levels need united clans (CastleLevelData.required_clans, GDD §15). Tests and previews
## that are about something else turn this off.
static var castle_needs_clans := true
## The ruler's background gives its advantages (RulerOrigin, GDD §31). Tests that are about
## something else turn this off (run_tests.gd).
static var origins_on := true
## New games shuffle the clans (ClanLayout, GDD §31); tests turn this off and keep the fixed map.
static var shuffle_clans := true
## Battles get terrain and weather (BattleField, GDD §47b, M21b); tests that are about something
## else turn this off (run_tests.gd) and fight on sunny plains.
static var fields_on := true
## Edicts are given (GDD §47c); tests that are about something else turn this off (run_tests.gd).
static var edicts_on := true
## Squads take people and the people matter (GDD §47g); tests that are about something else turn
## this off (run_tests.gd).
static var population_on := true
## Barracks train people into a reserve that fills the squads (GDD §50b, M24b); off in run_tests.gd
## so older tests keep the per-squad replenishment.
static var reserve_on := true
## Reserve soldiers waiting to fill squads or join new ones (saved).
var reserve := 0
const RESERVE_PER_CASTLE_LEVEL := 20
const RESERVE_PER_BARRACKS_LEVEL := 10
const RESERVE_TRAIN_BASE := 4
const RESERVE_TRAIN_PER_LEVEL := 2
const STARTING_RESERVE := 20
## Share of their food the food buildings still make while building upkeep is unpaid (M29a).
const UNPAID_FOOD_SHARE := 0.5
## Matching land and leftover pieces pay resources (LandMatch, GDD §49b); tests that are about
## something else turn this off (run_tests.gd).
static var land_rewards_on := true
## Finds and marks appear on the map (MapFinds, GDD §49c); off in run_tests.gd like the above.
static var finds_on := true
var population := Population.new()
## Rolls the battles' weather and unknown terrain, apart from `rng` so the other rolls stay as they were.
var field_rng := RandomNumberGenerator.new()
## This game's clan layout (ClanLayout); {} = the fixed map of data/clans/.
var clan_layout := {}
var castle_levels: Array[CastleLevelData] = CastleLevelData.load_all()
var rng := RandomNumberGenerator.new()


func _init(p_board: BoardData, p_hand: PieceHand, p_terrains: Dictionary[StringName, TerrainData],
		p_buildings: Dictionary[StringName, BuildingData] = {}, p_units: Array[UnitData] = [],
		seed_value: int = 0) -> void:
	board = p_board
	hand = p_hand
	terrains = p_terrains
	buildings = p_buildings
	for unit in p_units:
		units[unit.unit_id] = unit
	rng.seed = seed_value
	tutorial.ended.connect(func(skipped: bool) -> void:
		if not skipped:
			stats["tutorial_finished"] = 1)
	generals.rng.seed = seed_value + 1
	advisors.rng.seed = seed_value + 2
	equipment.rng.seed = seed_value + 3
	clan_officers.rng.seed = seed_value + 5
	uprising.rng.seed = seed_value + 6
	rebels.rng.seed = seed_value + 7
	black_market.rng.seed = seed_value + 8
	diplomacy.rng.seed = seed_value + 9
	realm.rng.seed = seed_value + 11
	clan_wars.rng.seed = seed_value + 12
	field_rng.seed = seed_value + 13
	edicts.rng.seed = seed_value + 14
	finds.rng.seed = seed_value + 15
	prison.rng.seed = seed_value + 16
	clan_leaders.rng.seed = seed_value + 17
	hostages.rng.seed = seed_value + 18
	realm.events.rng.seed = seed_value + 19
	realm.events.hordes.rng.seed = seed_value + 20
	diplomacy.hostage_peace = func(clan_id: StringName) -> bool: return hostages.keeps_peace(self, clan_id)
	policies.changed.connect(_apply_origin)
	research.changed.connect(_apply_origin)
	diplomacy.dealt.connect(_on_dealt)
	edicts.completed.connect(func(_edict: Dictionary) -> void: population.remember(Population.EDICT))
	diplomacy.clan_enemy = clan_wars.enemy_of
	diplomacy.admin_effect = building_effect
	diplomacy.clan_tier = wars.tier
	generals.advisors = advisors
	equipment.changed.connect(func() -> void:
		for officer in Loyalty.officers(self):
			Loyalty.note_gifts(officer)
		_on_officers_changed())
	generals.changed.connect(_on_officers_changed)
	advisors.changed.connect(_on_officers_changed)
	_apply_origin()
	stockpile.moved.connect(game_stats.note_resources)
	generals.joined.connect(func(_general: General) -> void:
		game_stats.add("generals_joined")
		note_deed(&"officer_joined"))
	advisors.joined.connect(func(_advisor: Advisor) -> void:
		game_stats.add("advisors_joined")
		note_deed(&"officer_joined"))
	generals.departed.connect(func(general: General) -> void:
		game_stats.note_departed(general)
		army.release(general))


## An officer's lifelong wish came true (LifeWish, M21f).
signal wish_fulfilled(officer: Officer)


## Wishes first: one that comes true changes the officer's loyalty, so their strength.
func _on_officers_changed() -> void:
	for officer in Loyalty.officers(self):
		if LifeWish.check(officer):
			wish_fulfilled.emit(officer)
	_apply_origin()


## The ruler's background (RulerOrigin), &"" while origins_on is off.
func origin() -> StringName:
	return ruler.origin() if origins_on else &""


## Hands the background's advantages to the parts that use them; called again whenever the
## officers change (new ones gain XP faster too).
func _apply_origin() -> void:
	policies.in_realm = realm != null and realm.active
	var emperor := origin() == RulerOrigin.EMPEROR
	var training := modifier(&"training")
	army.xp_rate = 1.0 + (RulerOrigin.SQUAD_XP if origin() == RulerOrigin.WARLORD else 0.0) + training
	# Bác học (M20f): every officer learns faster.
	var officer_rate := 1.0 + (RulerOrigin.OFFICER_XP if emperor else 0.0) + advisors.passive_amount(AdvisorPassive.SCHOLAR) + training
	var corps_bonus := int(policies.value(&"corps_size"))
	for general in generals.generals:
		general.xp_rate = officer_rate
		general.corps_bonus = corps_bonus
		general.corps_honors = realm != null and realm.active
	for advisor in advisors.advisors:
		advisor.xp_rate = officer_rate
	_sync_advisors()


## The diplomacy advisor's skill lives in Diplomacy (its rules use it); keep it current. The
## advisors' tree and passives (M20f) add to the chances, prices, wariness and relations there,
## and to the black market's prices.
func _sync_advisors() -> void:
	var emperor := origin() == RulerOrigin.EMPEROR
	diplomacy.envoy = advisors.post_stat(&"diplomacy")
	diplomacy.gift_bonus = advisors.post_effect(&"diplomacy", &"relation_gain") + policies.value(&"gift")
	diplomacy.origin_chance = (RulerOrigin.DIPLOMACY_CHANCE if emperor else 0.0) + advisors.diplomacy_chance() \
			+ modifier(&"envoy")
	diplomacy.origin_price = (RulerOrigin.TRADE_PRICE if emperor else 0.0) + advisors.trade_price() \
			+ modifier(&"trade")
	diplomacy.wariness_cut = advisors.wariness_cut() - policies.value(&"wariness")
	diplomacy.set_persuasion(advisors.persuasion())
	diplomacy.set_policy_relation(roundi(policies.value(&"relation")), roundi(building_effect(&"relation")))
	black_market.discount = advisors.passive_amount(AdvisorPassive.MERCHANT) + modifier(&"trade") \
			+ minf(BlackMarket.MAX_NIGHT_DISCOUNT, building_effect(&"market_discount"))
	black_market.visit_cut = roundi(modifier(&"market_visits"))
	equipment.forge_change = policies.value(&"forge_cost")
	wars.peaceful = policies.value(&"peace") > 0.0
	wars.regen_bonus = policies.value(&"enemy_regen")
	realm.enemy_regen = policies.value(&"enemy_regen")
	_sync_unrest()
	realm.diplomacy.policy_chance = modifier(&"envoy") + (ItemSet.DRAGON_DIPLOMACY if advisors.has_dragon() else 0.0)


## Policies and lòng dân change how often towns revolt and bandit zones appear.
func _sync_unrest() -> void:
	var scale := population.unrest_scale()
	realm.unrest = policies.value(&"unrest") if scale == 1.0 else (1.0 + policies.value(&"unrest")) * scale - 1.0
	uprising.chance_scale = scale


## A new game's stockpile (KingdomState.STARTING_RESOURCES). The kingdom scene calls it for new
## games only; tests start from an empty stockpile.
func give_starting_resources() -> void:
	var amounts := STARTING_RESOURCES.duplicate()
	if origin() == RulerOrigin.EMPEROR:
		for resource_id in amounts:
			amounts[resource_id] = roundi(amounts[resource_id] * (1.0 + RulerOrigin.START_RESOURCES))
	stockpile.add(amounts)


## Testing cheat (kingdom scene, Ctrl+Shift+M): fills every resource type up to `amount`.
func cheat_fill_resources(amount: int = CHEAT_RESOURCES) -> void:
	var top_up: Dictionary[StringName, int] = {}
	for type in ResourceTypeData.load_all():
		top_up[type.resource_id] = maxi(0, amount - stockpile.get_amount(type.resource_id))
	stockpile.add(top_up)


## A new game's army (STARTING_SQUADS, full strength). The kingdom scene calls it for new games only.
func give_starting_army() -> void:
	reserve = mini(STARTING_RESERVE, reserve_cap())
	for unit_id in STARTING_SQUADS:
		army.add_squad(unit_id, units[unit_id].squad_size)
	# The background's officer (GDD §31).
	match origin():
		RulerOrigin.WARLORD:
			generals.add(generals.generate(RulerOrigin.START_STARS))
		RulerOrigin.STRATEGIST:
			advisors.add(advisors.generate(RulerOrigin.START_STARS))


## Deals the first hand. Call once after connecting signals.
## M20a (GDD §45a): the castle opens the next turn's pieces (PREVIEW_CASTLE_LEVELS: level 2 shows
## one, 3 two, 4 all three) and the hold slot (HOLD_CASTLE_LEVEL).
const PREVIEW_CASTLE_LEVELS: Array[int] = [2, 3, 4]
const HOLD_CASTLE_LEVEL := 4


## How many generals and advisors may serve: by the castle level (Generals.cap_for, M26a;
## Advisors.cap_for), Realm.MAX_GENERALS / MAX_ADVISORS in the realm phase.
func sync_officer_caps() -> void:
	var in_realm := realm != null and realm.active
	if generals != null:
		generals.max_generals = Realm.MAX_GENERALS if in_realm else Generals.cap_for(castle_level)
	if advisors != null:
		advisors.max_advisors = Realm.MAX_ADVISORS if in_realm else Advisors.cap_for(castle_level)


func sync_hand_unlocks() -> void:
	if hand == null:
		return
	var count := 0
	for level in PREVIEW_CASTLE_LEVELS:
		if castle_level >= level:
			count += 1
	var hold := castle_level >= HOLD_CASTLE_LEVEL
	if count != hand.preview_count or hold != hand.hold_unlocked:
		hand.preview_count = count
		hand.hold_unlocked = hold
		hand.changed.emit()


## M20b: production uses the season of the turn; pieces are drawn a turn ahead (PieceHand.upcoming),
## so they follow the season of `turn + 1`.
func sync_season() -> void:
	board.season = Seasons.of(turn)
	hand.set_terrain_scale(Seasons.PIECE_SCALE[Seasons.of(turn + 1)])


func season() -> int:
	return Seasons.of(turn)


## Puts `simulator`'s battle on `terrain` (BattleField.Terrain; -1 = rolled) in weather of this
## season (M21b). Does nothing while `fields_on` is off. Returns the simulator (null stays null).
func place_battle(simulator: BattleSimulator, terrain: int = -1) -> BattleSimulator:
	if simulator == null:
		return simulator
	var enemy := _enemy_side(simulator)
	# The wonder Trường thành (M21e): our squads hold harder when attacked.
	if enemy == simulator.record.sides[BattleRecord.ATTACKER]:
		var guard := building_effect(&"guard")
		for unit in simulator.record.sides[BattleRecord.DEFENDER].units:
			if unit.squad != null:
				unit.defense_mult += guard
	if not fields_on:
		return simulator
	if terrain < 0:
		terrain = BattleField.roll_terrain(field_rng)
	var weather := BattleField.roll_weather(season(), field_rng)
	return simulator.set_field(terrain, weather).set_weather_change(BattleField.plan_change(season(), weather, field_rng))


## The side fighting the kingdom: the one facing our squads; without any (militia, duels) we defend.
func _enemy_side(simulator: BattleSimulator) -> BattleSide:
	var sides := simulator.record.sides
	for unit in sides[BattleRecord.ATTACKER].units:
		if unit.squad != null:
			return sides[BattleRecord.DEFENDER]
	return sides[BattleRecord.ATTACKER]


## The kingdom's own ground on `direction`'s side (ClanData.Direction; NONE = every edge).
func home_terrain(direction: int) -> int:
	return BattleField.terrain_of_cells(BattleField.edge_terrains(board, direction))


## The ground of a clan's land on the world map (its first square).
func clan_terrain(clan_id: StringName) -> int:
	if not diplomacy.clans.has(clan_id):
		return BattleField.Terrain.PLAIN
	return WorldMapView.square_terrain(diplomacy.clans[clan_id].squares()[0])


func start() -> void:
	if finds_on:
		finds.scatter(board)
	sync_hand_unlocks()
	board.season = Seasons.of(turn)
	hand.set_terrain_scale(Seasons.PIECE_SCALE[Seasons.of(turn)])
	generals.refresh_candidates(castle_level, turn)
	hand.deal_new_hand()
	sample_history()
	turn_started.emit(turn)


## Continues a loaded game (load_save) mid-turn: keeps its hand. Call once after connecting signals.
func resume() -> void:
	hand.changed.emit()
	turn_started.emit(turn)


# --- Save (GDD §10.1) ---------------------------------------------------------------------

## Counts one of the player's battles, fought on `side`: won / lost (M18b) and the statistics.
func record_battle(record: BattleRecord, side: int) -> void:
	stats["battles_won" if record.winner == side else "battles_lost"] += 1
	game_stats.note_battle(record, side)
	note_deed(&"kills", GameStats.soldiers_down(record, 1 - side))
	if record.winner == side:
		note_deed(&"battle_won")


## Something worth fame (Renown.DEEDS) or asked for by the running edict (M21c).
func note_deed(kind: StringName, amount: int = 1) -> void:
	renown.add(Renown.DEEDS.get(kind, 0) * amount)
	# The wishes of the advisors in office (LifeWish, M21f).
	if kind in [&"alliance", &"realm_treaty"]:
		LifeWish.note(advisors.holder(&"diplomacy"), LifeWish.ALLIANCE)
	elif kind in [&"built", &"upgraded", &"castle"]:
		LifeWish.note(advisors.holder(&"admin"), LifeWish.BUILDER)
	edicts.note(self, kind, amount)


## The ruler's rank by name; the crowned emperor is above them all.
func rank_name() -> String:
	return Renown.EMPEROR_NAME if victory.emperor else Renown.RANK_NAMES[renown.rank()]


## The ruler's name with the rank in front: "Thái thú Minh" ("Chúa công · Thái thú" for the default name).
func ruler_title() -> String:
	if ruler.name == Ruler.DEFAULT_NAME:
		return "%s · %s" % [ruler.full_name(), rank_name()]
	return "%s %s" % [rank_name(), ruler.full_name()]


## Diplomacy.dealt: a trade, a gift, an agreement or an alliance with a clan.
func _on_dealt(kind: StringName, clan_id: StringName) -> void:
	if kind == &"alliance":
		renown.honor_clan(clan_id, diplomacy.clans[clan_id].squares().size())
	note_deed(kind)


## A point of the statistics' charts: the kingdom at the start of this turn (GDD §41).
func sample_history() -> void:
	var wealth := 0
	for amount in stockpile.get_all().values():
		wealth += amount
	game_stats.sample(turn, {"land": board.count_owned_cells(), "soldiers": army.count_soldiers(), "wealth": wealth})


## Adds to one of `stats` (M18b).
func count_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
	note_deed(StringName(key), amount)


## Generals.after_battle, counting a commander who fell (M18b).
func general_after_battle(record: BattleRecord, side: int, leader: General = null) -> Dictionary:
	var result := generals.after_battle_of(leader, record, side) if leader != null else generals.after_battle(record, side)
	if result.get("fate", &"none") == &"dead":
		count_stat("commanders_lost")
	return result


## A new game's choices: {"difficulty": Difficulty.Level, "name": String, "color": Color,
## "ruler_preset": int, "ruler_name": String, "counselor": StringName, "tutorial": bool (default on; tests turn it off)}; missing keys keep the
## defaults.
func setup_new_game(settings: Dictionary) -> void:
	difficulty = clampi(int(settings.get("difficulty", Difficulty.Level.NORMAL)), 0, Difficulty.NAMES.size() - 1)
	var chosen_name := String(settings.get("name", "")).strip_edges().left(MAX_NAME_LENGTH)
	kingdom_name = chosen_name if not chosen_name.is_empty() else DEFAULT_KINGDOM_NAME
	# Rounded as the save writes it, so a loaded game looks the same.
	player_color = Color.html(Color(settings.get("color", PLAYER_COLOR)).to_html(false))
	ruler = Ruler.from_preset(int(settings.get("ruler_preset", 0)), String(settings.get("ruler_name", "")))
	ruler.honor = String(settings.get("ruler_honor", ""))
	ruler.frame = String(settings.get("ruler_frame", ""))
	counselor = Counselor.valid(StringName(settings.get("counselor", Counselor.LINH_NHI)))
	# Every new game opens with the tutorial (M18a); "Bỏ qua hướng dẫn" ends it at once.
	if bool(settings.get("tutorial", true)):
		tutorial.start(self)
	if bool(settings.get("gradual", false)):
		unlocks.start()
	# A new map every game (GDD §31), from its own rolls so the game's other rolls stay the same.
	if shuffle_clans:
		var layout_rng := RandomNumberGenerator.new()
		layout_rng.seed = rng.seed + 10
		clan_layout = ClanLayout.roll(ClanData.load_all(), layout_rng)
		ClanLayout.apply(diplomacy, clan_layout)
	wars.difficulty = difficulty
	wars.set_enemy_scale(Difficulty.enemy_scale(difficulty), turn)
	_apply_origin()


## The whole game as JSON-safe data. The board is restored separately (BoardData.from_save),
## because the state is built around it.
func to_save() -> Dictionary:
	return {"turn": turn, "buildings_supplied": buildings_supplied, "buildings_worn": buildings_worn, "castle_level": castle_level,
			"castle_turns": castle_turns, "board": board.to_save(),
			"hand": hand.to_save(), "hand_extra": hand.extra_to_save(), "land_features": true, "stockpile": stockpile.to_save(), "army": army.to_save(generals.generals), "corps": true,
			"diplomacy": diplomacy.to_save(), "wars": wars.to_save(), "victory": victory.to_save(), "stats": stats.duplicate(), "game_stats": game_stats.to_save(), "renown": renown.to_save(), "edicts": edicts.to_save(), "policies": policies.to_save(), "research": research.to_save(), "jobs": jobs.to_save(), "festivals": festivals.to_save(), "population": population.to_save(), "reserve": reserve,
			"events": events.to_save(), "generals": generals.to_save(), "advisors": advisors.to_save(),
			"equipment": equipment.to_save(), "clan_officers": clan_officers.to_save(), "prison": prison.to_save(), "clan_leaders": clan_leaders.to_save(), "hostages": hostages.to_save(), "clan_wars": clan_wars.to_save(), "finds": finds.to_save(), "unlocks": unlocks.to_save(),
			"difficulty": difficulty, "kingdom_name": kingdom_name, "player_color": player_color.to_html(false), "ruler": ruler.to_save(), "counselor": counselor,
			"tutorial": tutorial.to_save(), "clan_layout": clan_layout, "scrolls": scrolls, "land_points": land_points, "black_market": black_market.to_save(), "morale_effects": morale_effects.to_save(), "raid_pressure": raid_pressure.to_save(), "lull": lull, "uprising": uprising.to_save(), "realm": realm.to_save(self), "expedition": expedition.to_save(self) if expedition != null else {}}


## Restores everything but the board from to_save() data. Random rolls are not saved: they come
## out differently after loading (GDD §10.1).
func load_save(data: Dictionary) -> void:
	turn = int(data.turn)
	buildings_supplied = bool(data.buildings_supplied)
	buildings_worn = bool(data.get("buildings_worn", false))
	unlocks.load_save(data.get("unlocks", {}))
	jobs.load_save(data.get("jobs", {}))
	# Saves from before M14h: Normal, the default name and color.
	difficulty = clampi(int(data.get("difficulty", Difficulty.Level.NORMAL)), 0, Difficulty.NAMES.size() - 1)
	kingdom_name = String(data.get("kingdom_name", DEFAULT_KINGDOM_NAME))
	player_color = Color.html(data.get("player_color", PLAYER_COLOR.to_html(false)))
	# Saves from before M16h: the first preset, named Chúa công.
	ruler = Ruler.from_save(data.get("ruler", {}))
	# Saves from before M16i: Linh Nhi leads.
	counselor = Counselor.valid(StringName(data.get("counselor", Counselor.LINH_NHI)))
	tutorial.load_save(data.get("tutorial", {}))
	wars.difficulty = difficulty
	wars.enemy_scale = Difficulty.enemy_scale(difficulty)
	# Saves from before M11c have no castle level.
	castle_level = clampi(int(data.get("castle_level", 1)), 1, castle_levels.size())
	castle_turns = int(data.get("castle_turns", 0)) if castle_level < castle_levels.size() else 0
	hand.load_save(data.hand, data.get("hand_extra", {}))
	sync_hand_unlocks()
	Housing.split_quarters(board)
	# Saves from before M20b have no lakes or mountains.
	if not data.has("land_features") and board.feature_seed == 0:
		board.feature_seed = rng.randi() | 1
		board.reveal_features()
	sync_season()
	stockpile.load_save(data.stockpile)
	army.load_save(data.army, units)
	# Saves from before M18d: the fixed map.
	clan_layout = data.get("clan_layout", {})
	ClanLayout.apply(diplomacy, clan_layout)
	diplomacy.load_save(data.diplomacy)
	wars.load_save(data.wars, turn)
	# Saves from before M11a have no victory state or stats.
	if data.has("victory"):
		victory.load_save(data.victory)
	for key in stats:
		stats[key] = int(data.get("stats", {}).get(key, 0))
	# Saves from before M18h: the new counters show "—", the charts start here.
	game_stats.load_save(data.get("game_stats", {}))
	if data.has("events"):
		events.load_save(data.events)
	# Saves from before M11d have no generals; a new candidate list is made.
	if data.has("generals"):
		generals.load_save(data.generals)
	else:
		generals.refresh_candidates(castle_level, turn)
	# Saves from before M11f have no advisors.
	advisors.load_save(data.get("advisors", []))
	# Saves from before M12e have no items.
	equipment.load_save(data.get("equipment", {}))
	# Agents are gone (M18f-a balance): a saved "agents" entry is ignored, the Sở cảnh sát demolished.
	_remove_police()
	clan_officers.load_save(data.get("clan_officers", {}))
	# Saves from before M26a: an empty prison.
	prison.load_save(data.get("prison", []))
	clan_leaders.load_save(data.get("clan_leaders", {}))
	# Saves from before M27a: no tribute on the way, no hostages.
	hostages.load_save(data.get("hostages", {}))
	festivals.load_save(data.get("festivals", {}))
	# Saves from before M19a: no clan wars.
	clan_wars.load_save(data.get("clan_wars", {}), diplomacy)
	# Saves from before M16c have no scrolls.
	scrolls = int(data.get("scrolls", 0))
	# Saves from before M29b have no land points.
	land_points = int(data.get("land_points", 0))
	# Saves from before M16d have no black market.
	black_market.load_save(data.get("black_market", {}), turn)
	# Saves from before M16e have no morale effects.
	morale_effects.load_save(data.get("morale_effects", []))
	raid_pressure.load_save(data.get("raid_pressure", []))
	lull = int(data.get("lull", 0))
	# Saves from before M14i have no uprising.
	uprising.load_save(data.get("uprising", {}), board)
	if finds_on:
		finds.load_save(data.get("finds", {}), board, int(data.turn))
	var saved_expedition: Dictionary = data.get("expedition", {})
	expedition = Expedition.from_save(saved_expedition, self) if not saved_expedition.is_empty() else null
	# Saves from before M18f have no realm phase.
	realm.load_save(data.get("realm", {}), self)
	army.link_corps(generals.generals)
	# Saves from before M24a: a realm army's squads are its general's corps.
	if not data.get("corps", false):
		for force in realm.forces:
			for squad in force.squads:
				squad.general = force.general
	sync_officer_caps()
	renown.load_save(data.get("renown", {}), self)
	edicts.load_save(data.get("edicts", {}))
	policies.load_save(data.get("policies", {}))
	research.load_save(data.get("research", {}))
	policies.sync(turn, research.value(&"policy_pace") > 0.0, false)
	population.load_save(data.get("population", {}), self)
	reserve = int(data.get("reserve", 0))
	_apply_origin()


## Older saves: the Sở cảnh sát (removed with the agents) is demolished and everything paid for it
## (POLICE_COST per level, as BuildingData.upgrade_cost charged it) comes back. Returns the refund.
func _remove_police() -> Dictionary[StringName, int]:
	var refund: Dictionary[StringName, int] = {}
	for cell in board.get_all_cells():
		if cell.building_id != POLICE_ID or cell.coord != cell.building_origin:
			continue
		for level in range(1, maxi(1, cell.building_level) + 1):
			for resource_id in POLICE_COST:
				refund[resource_id] = refund.get(resource_id, 0) + POLICE_COST[resource_id] * level
			if level >= 3:
				for resource_id in POLICE_EXTRA:
					refund[resource_id] = refund.get(resource_id, 0) + POLICE_EXTRA[resource_id] * (level - 2)
		board.remove_building(cell.coord)
	if not refund.is_empty():
		stockpile.add(refund)
	return refund


## What a save slot shows: {"turn", "cells", "soldiers", "difficulty", "kingdom_name", "emperor"}.
func save_summary() -> Dictionary:
	return {"turn": turn, "cells": board.count_owned_cells(), "soldiers": army.count_soldiers(), "difficulty": difficulty,
			"kingdom_name": kingdom_name, "emperor": victory.emperor}


## What placing `piece` at `origin` would pay at once.
func land_reward(piece: LandPiece, origin: Vector2i) -> LandMatch.Reward:
	return LandMatch.of(board, piece, origin) if land_rewards_on else LandMatch.Reward.new()


## What the pieces in hand turn into if the turn ends now.
func leftover_yield() -> Dictionary[StringName, int]:
	if not land_rewards_on:
		return {}
	return LandMatch.leftovers(hand.pieces)


## The land points the pieces in hand turn into if the turn ends now (M29b).
func leftover_points() -> int:
	return LandMatch.leftover_points(hand.pieces) if land_rewards_on else 0


## Places the hand piece at `index`. The piece is used up only when placement succeeds.
func place_piece(index: int, origin: Vector2i) -> PlacementRules.Result:
	var piece := hand.pieces[index]
	var reward := land_reward(piece, origin)
	var result := PlacementRules.apply(board, piece, origin)
	if result == PlacementRules.Result.OK:
		if not reward.amounts.is_empty():
			stockpile.add(reward.amounts)
		for cells: Array in reward.regions.values():
			for coord: Vector2i in cells:
				board.get_cell(coord).region_paid = true
		hand.take(index)
		game_stats.add("pieces_placed")
		note_deed(&"pieces")
		for coord in piece.get_board_coords(origin):
			note_deed(board.get_cell(coord).terrain_id)
	return result


## Lays the foundation; the building is finished after its build_turns (GDD §8, M12d).
## Whether `building_id` can be built at `origin` now (BuildRules.check with this kingdom's cost).
func check_build(building_id: StringName, origin: Vector2i) -> BuildRules.Result:
	var building := buildings[building_id]
	if not knows_techs(building):
		return BuildRules.Result.NEEDS_TECH
	return BuildRules.check(board, stockpile, building, origin, castle_level, building_cost(building), has_free_builder())


## Turns building and upgrading are shorter by: Đốc công (M20f), Hưng công (M30a).
func build_turn_cut() -> int:
	return advisors.build_turn_cut() + int(policies.value(&"build_turns"))


func build_turns(building: BuildingData) -> int:
	return maxi(1, building.build_turns - build_turn_cut())


func build(building_id: StringName, origin: Vector2i) -> BuildRules.Result:
	var building := buildings[building_id]
	if not knows_techs(building):
		return BuildRules.Result.NEEDS_TECH
	var result := BuildRules.apply(board, stockpile, building, origin, castle_level, building_cost(building),
			has_free_builder())
	if result == BuildRules.Result.OK:
		game_stats.add("buildings_built")
		if build_turn_cut() > 0:
			board.set_construction(origin, build_turns(building), false)
	if result == BuildRules.Result.OK and instant_construction:
		finish_construction(origin)
	return result


# --- Equipment (GDD §8 "Trang bị", M12e) --------------------------------------------------

const FORGE_ID: StringName = &"forge"


## The forge's top-left cell (finished or not), or NO_FORGE without one.
const NO_FORGE := Vector2i(-1, -1)


func forge_origin() -> Vector2i:
	for cell in board.get_all_cells():
		if cell.building_id == FORGE_ID and cell.coord == cell.building_origin:
			return cell.coord
	return NO_FORGE


## The working forge's level (finished, not being upgraded), 0 without one.
func forge_level() -> int:
	for cell in board.get_all_cells():
		if cell.building_id == FORGE_ID and cell.coord == cell.building_origin and not cell.is_idle():
			return cell.building_level
	return 0


## `column` −1: the first free one.
func start_forge(kind: StringName, slot: StringName, column: int = -1) -> Equipment.Result:
	return equipment.start_forge(stockpile, forge_level(), kind, slot, column)


## Dismisses an officer; their items go back to storage (a general killed in battle loses them).
func dismiss_officer(officer: Officer) -> void:
	if officer.away:
		return
	equipment.take_back(officer)
	if officer is General:
		generals.dismiss(officer)
	else:
		advisors.dismiss(officer)


# --- Construction (GDD §8, M12d) ----------------------------------------------------------

## Builder teams: how many buildings (the castle included) may be built or upgraded at once.
func builder_limit() -> int:
	return 1 + castle_level


func builders_busy() -> int:
	return board.get_construction_origins().size() + (1 if castle_turns > 0 else 0)


func has_free_builder() -> bool:
	return builders_busy() < builder_limit()


## Finishes the construction at `origin` now (instant_construction; an upgrade gains its level).
func finish_construction(origin: Vector2i) -> void:
	var cell := board.get_cell(origin)
	if cell == null or not cell.is_constructing():
		return
	var upgraded := cell.building_upgrading
	if upgraded:
		board.set_building_level(origin, cell.building_level + 1)
	board.set_construction(origin, 0)
	_note_built(cell.building_id, upgraded)
	Housing.merge(board, buildings)


func _note_built(building_id: StringName, upgraded: bool) -> void:
	note_deed(&"upgraded" if upgraded else &"built")
	if BuildingData.WONDER_IDS.has(building_id):
		note_deed(&"wonder")
		_apply_origin()


## One turn of work on every construction; finished ones start working. Returns what was finished:
## [{"name": String, "level": int, "upgrade": bool}].
func _advance_construction() -> Array[Dictionary]:
	var finished: Array[Dictionary] = []
	for origin in board.get_construction_origins():
		var cell := board.get_cell(origin)
		var turns_left := cell.building_turns - 1
		var upgrading := cell.building_upgrading
		board.set_construction(origin, turns_left, upgrading)
		if turns_left > 0:
			continue
		if upgrading:
			board.set_building_level(origin, cell.building_level + 1)
		var data: BuildingData = buildings.get(cell.building_id)
		finished.append({"name": data.name_at(cell.building_level, cell.building_path) if data != null else String(cell.building_id),
				"level": cell.building_level, "upgrade": upgrading, "origin": origin})
		_note_built(cell.building_id, upgrading)
	for made in Housing.merge(board, buildings):
		finished.append({"name": buildings[made.id].display_name, "level": made.level, "upgrade": false, "origin": made.origin})
	if castle_turns > 0:
		castle_turns -= 1
		if castle_turns == 0:
			castle_level += 1
			note_deed(&"castle")
			finished.append({"name": "Thành chính", "level": castle_level, "upgrade": true})
			castle_changed.emit()
	return finished


## What a building costs right now: its cost less the Nội chính discount (Advisors.discounted).
## `amounts` with everything that changes `effect` (modifier) applied.
func priced(amounts: Dictionary[StringName, int], effect: StringName) -> Dictionary[StringName, int]:
	var result := amounts.duplicate()
	Economy.add_into(result, Policies.share_of(amounts, modifier(effect)))
	return result


## Policies, techniques, the wonder and our vassals' gifts (M27d) together on one effect, signed (M21d, M21e).
func modifier(effect: StringName) -> float:
	return policies.value(effect) + research.value(effect) + building_effect(effect) + realm.vassal_perk(effect) \
			+ jobs.value(effect) + festivals.value(effect, turn)


func knows_techs(building: BuildingData) -> bool:
	return building.required_techs.all(func(id: StringName) -> bool: return research.has(id))


func building_cost(building: BuildingData) -> Dictionary[StringName, int]:
	return priced(advisors.discounted(_full_cost(building, 1)), &"build_cost")


## Its cost with `others` wonders already standing: from there on SECOND_WONDER_COST times (M28a).
func _full_cost(building: BuildingData, others: int) -> Dictionary[StringName, int]:
	var cost := building.cost.duplicate()
	if building.is_wonder() and BuildRules.count_wonders(board) >= others:
		for resource_id in cost:
			cost[resource_id] *= BuildingData.SECOND_WONDER_COST
	return cost


## Share of the building cost given back when a building is demolished.
const DEMOLISH_REFUND := 0.5


## What demolishing a building of this type gives back (half its cost, rounded down).
func demolish_refund(building_id: StringName) -> Dictionary[StringName, int]:
	var refund: Dictionary[StringName, int] = {}
	var building: BuildingData = buildings.get(building_id)
	if building != null:
		var paid := _full_cost(building, 2)
		for resource_id in paid:
			var amount := floori(paid[resource_id] * DEMOLISH_REFUND)
			if amount > 0:
				refund[resource_id] = amount
	return refund


## Removes the building whose origin is `origin` (finished, or still a foundation) and refunds
## half its cost. The castle cannot be demolished; an upgrade is called off with cancel_upgrade().
## Returns the refund ({} when nothing was demolished).
func demolish(origin: Vector2i) -> Dictionary[StringName, int]:
	var cell := board.get_cell(origin)
	if cell == null or not cell.has_building() or cell.building_id == BoardData.CASTLE_ID or cell.building_origin != origin:
		return {}
	if cell.building_upgrading:
		return cancel_upgrade(origin)
	if cell.building_id == FORGE_ID:
		equipment.cancel_forge()
	var removed := cell.building_id
	var refund := demolish_refund(removed)
	board.remove_building(origin)
	if BuildingData.WONDER_IDS.has(removed):
		_apply_origin()
	stockpile.add(refund)
	return refund


## Moves the building whose origin is `from_origin` for free. Nothing changes unless
## BuildRules.check_move() is OK; the castle and buildings under construction never move.
func move_building(from_origin: Vector2i, to_origin: Vector2i) -> BuildRules.Result:
	var cell := board.get_cell(from_origin)
	if cell == null or not buildings.has(cell.building_id) or cell.building_origin != from_origin:
		return BuildRules.Result.OCCUPIED
	if cell.is_constructing():
		return BuildRules.Result.UNDER_CONSTRUCTION
	var building := buildings[cell.building_id]
	var result := BuildRules.check_move(board, building, from_origin, to_origin)
	if result == BuildRules.Result.OK:
		var level := board.get_building_level(from_origin)
		var path := board.get_building_path(from_origin)
		board.remove_building(from_origin)
		board.place_building(building.building_id, to_origin, building.size)
		board.set_building_level(to_origin, level)
		board.set_building_path(to_origin, path)
		Housing.merge(board, buildings)
	return result


# --- Ways a building goes (GDD §54d, M28b) ------------------------------------------------

func can_choose_path(origin: Vector2i) -> bool:
	var cell := board.get_cell(origin)
	return cell != null and buildings.has(cell.building_id) and buildings[cell.building_id].has_paths() \
			and cell.building_level >= BuildingData.PATH_LEVEL and cell.building_path == 0 and not cell.is_idle()


## Sets the building at `origin` on way 1 or 2 for good.
func choose_path(origin: Vector2i, path: int) -> bool:
	if not can_choose_path(origin) or path < 1 or path > 2:
		return false
	board.set_building_path(origin, path)
	_apply_origin()
	jobs.changed.emit()
	return true


# --- Building levels (GDD §8, economy v2) -------------------------------------------------

enum UpgradeResult { OK, NOT_UPGRADABLE, MAX_LEVEL, CASTLE_TOO_LOW, CANNOT_AFFORD, NO_BUILDERS, UNDER_CONSTRUCTION,
		FORGING, REBELS }


## What raising the building at `origin` one level costs right now (Nội chính discount included).
func building_upgrade_cost(origin: Vector2i) -> Dictionary[StringName, int]:
	var cell := board.get_cell(origin)
	var none: Dictionary[StringName, int] = {}
	if cell == null or not buildings.has(cell.building_id):
		return none
	return priced(advisors.discounted(buildings[cell.building_id].upgrade_cost(cell.building_level + 1)), &"build_cost")


## A building's level never goes above the castle's.
func check_building_upgrade(origin: Vector2i) -> UpgradeResult:
	var cell := board.get_cell(origin)
	if cell == null or not buildings.has(cell.building_id) or cell.building_origin != origin \
			or not buildings[cell.building_id].is_upgradable():
		return UpgradeResult.NOT_UPGRADABLE
	if cell.building_level >= buildings[cell.building_id].max_level():
		return UpgradeResult.MAX_LEVEL
	if cell.is_constructing():
		return UpgradeResult.UNDER_CONSTRUCTION
	if cell.building_id == FORGE_ID and not equipment.forge_jobs.is_empty():
		return UpgradeResult.FORGING
	if cell.occupied:
		return UpgradeResult.REBELS
	if cell.building_level + buildings[cell.building_id].castle_level_gap >= castle_level:
		return UpgradeResult.CASTLE_TOO_LOW
	if not has_free_builder():
		return UpgradeResult.NO_BUILDERS
	if not stockpile.can_afford(building_upgrade_cost(origin)):
		return UpgradeResult.CANNOT_AFFORD
	return UpgradeResult.OK


## Turns the next upgrade of the building at `origin` takes.
func building_upgrade_turns(origin: Vector2i) -> int:
	return maxi(1, BuildingData.upgrade_turns(board.get_building_level(origin) + 1) - build_turn_cut())


## Pays and starts the upgrade; the building stops working and reaches the next level after
## building_upgrade_turns(). Nothing changes unless check_building_upgrade() is OK.
func upgrade_building(origin: Vector2i) -> UpgradeResult:
	var result := check_building_upgrade(origin)
	if result == UpgradeResult.OK:
		# Construction first: paying emits stockpile.changed, and the income shown must already
		# leave the building out.
		var cost := building_upgrade_cost(origin)
		board.set_construction(origin, building_upgrade_turns(origin), true)
		if instant_construction:
			finish_construction(origin)
		stockpile.spend(cost)
	return result


## Calls off the upgrade of the building at `origin`: it keeps its level and half the upgrade's
## cost comes back. Returns the refund ({} when there was no upgrade).
func cancel_upgrade(origin: Vector2i) -> Dictionary[StringName, int]:
	var cell := board.get_cell(origin)
	var refund: Dictionary[StringName, int] = {}
	if cell == null or not cell.building_upgrading or not buildings.has(cell.building_id):
		return refund
	refund = half_refund(buildings[cell.building_id].upgrade_cost(cell.building_level + 1))
	board.set_construction(origin, 0)
	stockpile.add(refund)
	return refund


## Half of `amounts` (DEMOLISH_REFUND), rounded down, without the zeros.
func half_refund(amounts: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in amounts:
		var amount := floori(amounts[resource_id] * DEMOLISH_REFUND)
		if amount > 0:
			result[resource_id] = amount
	return result


## RecruitmentRules.check at this kingdom's cost, and enough people for the squad (M21g).
func check_recruit(unit_id: StringName) -> RecruitmentRules.Result:
	var result := RecruitmentRules.check(board, stockpile, army, get_squad_capacity(), units[unit_id], recruit_cost(unit_id))
	if result == RecruitmentRules.Result.OK and population_on \
			and population.people + _reserve_for_recruits() < units[unit_id].squad_size:
		return RecruitmentRules.Result.NO_PEOPLE
	return result


func recruit(unit_id: StringName) -> RecruitmentRules.Result:
	var result := check_recruit(unit_id)
	if result == RecruitmentRules.Result.OK:
		RecruitmentRules.apply(board, stockpile, army, get_squad_capacity(), units[unit_id], recruit_cost(unit_id))
		var from_people := units[unit_id].squad_size - draw_reserve(units[unit_id].squad_size)
		if population_on and from_people > 0:
			population.take(from_people)
			population.remember(Population.CONSCRIPTION)
		game_stats.add("squads_recruited")
		note_deed(&"recruited")
	return result


## How many squads of `unit_id` the stockpile and the free squad slots allow now (M18g batches;
## other requirements are RecruitmentRules.check's).
func affordable_recruits(unit_id: StringName) -> int:
	var count := get_squad_capacity() - army.count_squads()
	if population_on:
		count = mini(count, (population.people + _reserve_for_recruits()) / units[unit_id].squad_size)
	var cost := recruit_cost(unit_id)
	for resource_id in cost:
		if cost[resource_id] > 0:
			count = mini(count, stockpile.get_amount(resource_id) / cost[resource_id])
	return maxi(0, count)


## Recruits `count` squads at once, all or nothing: returns how many were recruited (0 or count).
func recruit_many(unit_id: StringName, count: int) -> int:
	if count <= 0 or affordable_recruits(unit_id) < count:
		return 0
	if check_recruit(unit_id) != RecruitmentRules.Result.OK:
		return 0
	var done := 0
	for i in count:
		if recruit(unit_id) != RecruitmentRules.Result.OK:
			break
		done += 1
	return done


## What a squad costs: its recruit_cost, less the Võ tướng's discount (GDD §31).
func recruit_cost(unit_id: StringName) -> Dictionary[StringName, int]:
	var cost := priced(units[unit_id].recruit_cost, &"recruit_cost")
	if origin() != RulerOrigin.WARLORD:
		return cost
	var saved := Advisors.share_of(cost, RulerOrigin.RECRUIT_DISCOUNT)
	var result: Dictionary[StringName, int] = {}
	for resource_id in cost:
		result[resource_id] = cost[resource_id] - saved.get(resource_id, 0)
	return result


## Removes a squad for good. Nothing is refunded; its soldiers go home (M21g).
func disband(squad: Army.Squad) -> void:
	if not squad.away:
		army.remove_squad(squad)
		var back := mini(squad.soldiers, reserve_cap() - reserve) if reserve_on else 0
		reserve += maxi(0, back)
		population.come_home(squad.soldiers - maxi(0, back))


## Most squads the kingdom may have: castle garrison, every castle level reached and every
## building's squad_capacity.
func get_squad_capacity() -> int:
	var capacity := BASE_SQUAD_CAPACITY
	for level in castle_levels:
		if level.level <= castle_level:
			capacity += level.squad_capacity
	for building_id in buildings:
		capacity += buildings[building_id].squad_capacity * board.count_buildings(building_id)
	return capacity + realm.squad_bonus()


# --- Castle (GDD §8, M11c) ----------------------------------------------------------------

enum CastleResult { OK, MAX_LEVEL, CANNOT_AFFORD, NO_BUILDERS, IN_PROGRESS, NEEDS_CLANS }


## The level the castle would reach next, or null at the top.
func next_castle_level() -> CastleLevelData:
	for level in castle_levels:
		if level.level == castle_level + 1:
			return level
	return null


## The next castle level's cost less the Nội chính discount; empty at the top level.
func castle_upgrade_cost() -> Dictionary[StringName, int]:
	var next := next_castle_level()
	var none: Dictionary[StringName, int] = {}
	return priced(advisors.discounted(next.cost), &"build_cost") if next != null else none


func check_castle_upgrade() -> CastleResult:
	var next := next_castle_level()
	if next == null:
		return CastleResult.MAX_LEVEL
	if castle_turns > 0:
		return CastleResult.IN_PROGRESS
	if castle_needs_clans and diplomacy.count_united() < next.required_clans:
		return CastleResult.NEEDS_CLANS
	if not has_free_builder():
		return CastleResult.NO_BUILDERS
	if not stockpile.can_afford(castle_upgrade_cost()):
		return CastleResult.CANNOT_AFFORD
	return CastleResult.OK


## Turns the castle's next upgrade takes: the new level + 1.
func castle_upgrade_turns() -> int:
	return maxi(1, castle_level + 2 - build_turn_cut())


## Pays and starts the castle's upgrade; it keeps the current level's limits until it is finished
## (castle_upgrade_turns() later) and Chiêu hiền is closed meanwhile. Nothing changes unless
## check_castle_upgrade() is OK.
func upgrade_castle() -> CastleResult:
	var result := check_castle_upgrade()
	if result == CastleResult.OK:
		var cost := castle_upgrade_cost()
		castle_turns = castle_upgrade_turns()
		if instant_construction:
			castle_turns = 0
			castle_level += 1
			note_deed(&"castle")
		stockpile.spend(cost)
		castle_changed.emit()
	return result


## Calls off the castle's upgrade and gives half its cost back. Returns the refund.
func cancel_castle_upgrade() -> Dictionary[StringName, int]:
	var refund: Dictionary[StringName, int] = {}
	var next := next_castle_level()
	if castle_turns <= 0 or next == null:
		return refund
	refund = half_refund(next.cost)
	castle_turns = 0
	stockpile.add(refund)
	castle_changed.emit()
	return refund


func can_replenish() -> bool:
	for building_id in buildings:
		if buildings[building_id].enables_replenishment and board.count_buildings(building_id) > 0:
			return true
	return false


## An administrative effect (BuildingData.effects / level_effects, GDD §8 M14e) added up over
## every finished building; nothing while building upkeep is unpaid.
func building_effect(effect_id: StringName) -> float:
	if not buildings_supplied:
		return 0.0
	var total := 0.0
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle() \
				and buildings.has(cell.building_id):
			var building := buildings[cell.building_id]
			total += (building.effect_at(effect_id, cell.building_level)
					+ building.path_effect(effect_id, cell.building_path)) * work_share(cell)
	return total


## Half for a building that lacks its materials, else all (M28a).
func work_share(cell: CellData) -> float:
	return BuildingData.WORN_SHARE if buildings_worn and cell.building_level >= BuildingData.MATERIAL_FROM \
			and not buildings[cell.building_id].upkeep_at(cell.building_level).is_empty() else 1.0


## What worn production buildings fail to make (M28a).
func worn_loss() -> Dictionary[StringName, int]:
	var lost: Dictionary[StringName, int] = {}
	if not buildings_worn or not buildings_supplied:
		return lost
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle() \
				and buildings.has(cell.building_id) and work_share(cell) < 1.0:
			Economy.add_into(lost, Policies.share_of(Economy.production(board, buildings[cell.building_id], cell),
					1.0 - BuildingData.WORN_SHARE))
	return lost


## The food a disaster over our home land takes (M27e).
func disaster_loss() -> Dictionary[StringName, int]:
	var share := realm.events.home_food_loss()
	if share <= 0.0:
		return {}
	var food: Dictionary[StringName, int] = {&"food": working_yield().get(&"food", 0)}
	return Policies.share_of(food, share)


## The Chùa's morale (GDD §22, M16f) for the kingdom's own units of a battle side (lent units and
## officers' bodyguards have no squad and get none).
func bless_army(side: BattleSide) -> void:
	var morale := building_effect(&"army_morale") + modifier(&"morale")
	# Techniques and the wonder Thần binh các (M21e).
	var every := modifier(&"attack")
	var melee := modifier(&"melee") + every
	var bow := modifier(&"bow") + every
	var gun := modifier(&"gun") + every
	var charge := modifier(&"charge")
	var defense := modifier(&"defense")
	# Corps formations (GDD §51b, M25b): every unit of a corps that has one; allies have no squad.
	var formations := {}
	for unit in side.units:
		if unit.squad != null and unit.squad.general != null:
			var general := unit.squad.general
			if not formations.has(general):
				formations[general] = corps_formation(general)
			CorpsFormation.apply(formations[general], unit)
	for unit in side.units:
		if unit.squad != null:
			unit.morale += morale
			unit.attack_mult += melee
			unit.range_mult += gun if unit.data.attack_kind == UnitData.AttackKind.GUN else bow
			unit.charge_mult += charge
			unit.defense_mult += defense


## The share of the stockpile granaries keep from bandits and invaders.
func plunder_protection() -> float:
	return minf(MAX_PLUNDER_PROTECTION, building_effect(&"plunder_protection"))


## What granaries save on the squads' and generals' food.
func granary_discount() -> Dictionary[StringName, int]:
	var base := army.get_upkeep(units)
	Economy.add_into(base, generals.get_upkeep())
	var food: Dictionary[StringName, int] = {&"food": base.get(&"food", 0)}
	return Advisors.share_of(food, building_effect(&"food_upkeep_cut"))


## The Quan phủ's share of what production buildings make.
func magistrate_bonus() -> Dictionary[StringName, int]:
	if not buildings_supplied:
		return {}
	return Advisors.share_of(Economy.buildings_yield(board, buildings), building_effect(&"production_bonus"))


## The share of a squad's full size it regains each turn: REPLENISH_FRACTION plus every finished
## building's level × replenish_per_level (6 barracks at level 5: +30%). 0 without a barracks.
## Barracks training a turn: Experience.TRAINING_XP plus TRAINING_XP_PER_LEVEL for every level
## above 1 of every finished barracks (0 without one).
func training_xp() -> float:
	if not can_replenish():
		return 0.0
	var amount := Experience.TRAINING_XP
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle() 				and buildings.has(cell.building_id) and buildings[cell.building_id].enables_replenishment:
			amount += Experience.TRAINING_XP_PER_LEVEL * (cell.building_level - 1)
	return amount * (1.0 + building_effect(&"drill"))


## A barracks at Experience.ELITE_TRAINING_LEVEL trains squads on to the top level.
func elite_training() -> bool:
	for building_id in buildings:
		if buildings[building_id].enables_replenishment 				and board.highest_building_level(building_id) >= Experience.ELITE_TRAINING_LEVEL:
			return true
	return false


func replenish_fraction() -> float:
	if not can_replenish():
		return 0.0
	var fraction := REPLENISH_FRACTION + realm.replenish_bonus()
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle() \
				and buildings.has(cell.building_id):
			fraction += buildings[cell.building_id].replenish_per_level * cell.building_level * work_share(cell)
	return fraction * (1.0 + modifier(&"replenish"))


## Land plus production buildings (only while their upkeep was paid last turn), plus the
## Nội chính advisor's share of both (advisor_yield_bonus).
func get_turn_yield() -> Dictionary[StringName, int]:
	var total := Economy.board_yield(board, terrains)
	Economy.add_into(total, working_yield())
	Economy.add_into(total, worn_loss(), -1)
	Economy.add_into(total, disaster_loss(), -1)
	Economy.add_into(total, advisor_yield_bonus())
	Economy.add_into(total, magistrate_bonus())
	Economy.add_into(total, origin_yield_bonus())
	for source in BONUS_SOURCES:
		Economy.add_into(total, bonus_yield(source))
	Economy.add_into(total, realm.total_yield())
	Economy.add_into(total, realm.tribute())
	# Heavy taxes, unhappy people, worn buildings and a disaster together can take more than is made.
	for resource_id in total:
		total[resource_id] = maxi(0, total[resource_id])
	return total


## What this production building makes this turn. While building upkeep is unpaid only the food
## buildings work, at UNPAID_FOOD_SHARE (M29a): a kingdom without food can climb out.
func working_production(cell: CellData) -> Dictionary[StringName, int]:
	var building := buildings[cell.building_id]
	var made := Economy.production(board, building, cell)
	if buildings_supplied:
		return made
	if building.field_resource != &"food":
		return {}
	return {&"food": roundi(made.get(&"food", 0) * UNPAID_FOOD_SHARE)}


func working_yield() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and buildings.has(cell.building_id) \
				and not cell.is_idle():
			Economy.add_into(total, working_production(cell))
	return total


## What changes yields and upkeep by a share, each with its own line in the income breakdown.
const BONUS_SOURCES: Array[StringName] = [&"policy", &"research", &"wonder", &"people", &"tax", &"order", &"rite"]


func _bonus_value(source: StringName, effect: StringName) -> float:
	match source:
		&"policy":
			return policies.value(effect)
		&"research":
			return research.value(effect)
		&"rite":
			return jobs.value(effect)
		&"people", &"tax", &"order":
			return _people_value(source) if population_on and effect in [&"farm", &"craft"] else 0.0
	return building_effect(effect)


## The number of people, the tax rate and lòng dân change what production buildings make (M21g).
func _people_value(source: StringName) -> float:
	match source:
		&"people":
			return population.people_share()
		&"tax":
			return Population.TAX_PRODUCTION[population.tax]
	return Population.TIER_PRODUCTION[population.tier()]


## The policies' (or the techniques', the wonder's) change to what production buildings make, signed.
func bonus_yield(source: StringName) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var farm := _bonus_value(source, &"farm")
	var craft := _bonus_value(source, &"craft")
	if not buildings_supplied or (farm == 0.0 and craft == 0.0):
		return result
	var made := Economy.buildings_yield(board, buildings)
	var food: Dictionary[StringName, int] = {&"food": made.get(&"food", 0)}
	made.erase(&"food")
	Economy.add_into(result, Policies.share_of(food, farm))
	Economy.add_into(result, Policies.share_of(made, craft))
	return result


## The same for the food squads and generals eat (> 0 = more).
func bonus_army_food(source: StringName) -> Dictionary[StringName, int]:
	var base := army.get_upkeep(units)
	Economy.add_into(base, generals.get_upkeep())
	var food: Dictionary[StringName, int] = {&"food": base.get(&"food", 0)}
	return Policies.share_of(food, _bonus_value(source, &"army_food"))


## The policies' change to the buildings' upkeep (< 0 = less).
func policy_building_upkeep() -> Dictionary[StringName, int]:
	var base: Dictionary[StringName, int] = {}
	for building_id in buildings:
		Economy.add_into(base, building_type_upkeep(building_id))
	return Policies.share_of(base, policies.value(&"building_upkeep"))


## The Mưu sĩ background's share of what production buildings make (GDD §31).
func origin_yield_bonus() -> Dictionary[StringName, int]:
	if not buildings_supplied or origin() != RulerOrigin.STRATEGIST:
		return {}
	return Advisors.share_of(Economy.buildings_yield(board, buildings), RulerOrigin.PRODUCTION)


## The Mưu sĩ background's cut of the food squads and generals eat (GDD §31).
func origin_upkeep_discount() -> Dictionary[StringName, int]:
	if origin() != RulerOrigin.STRATEGIST:
		return {}
	var base := army.get_upkeep(units)
	Economy.add_into(base, generals.get_upkeep())
	var food: Dictionary[StringName, int] = {&"food": base.get(&"food", 0)}
	return Advisors.share_of(food, RulerOrigin.FOOD_UPKEEP_CUT)


## Nội chính: a share of what production buildings make (economy v2: the land yields nothing).
func advisor_yield_bonus() -> Dictionary[StringName, int]:
	var bonus: Dictionary[StringName, int] = {}
	if buildings_supplied:
		var made := Economy.buildings_yield(board, buildings)
		bonus = Advisors.share_of(made, advisors.post_stat(&"admin") * Advisors.ADMIN_YIELD
				+ advisors.post_effect(&"admin", &"admin_yield") + advisors.reclaim_share())
		# Trị thủy (M20f): more food.
		var food: Dictionary[StringName, int] = {&"food": made.get(&"food", 0)}
		Economy.add_into(bonus, Advisors.share_of(food, advisors.passive_amount(AdvisorPassive.WATER_MASTER)))
	return bonus


## Squads, generals and advisors together (paid before anything else at the end of a turn), less
## the Nội chính advisor's share of the squads' and generals' part (upkeep_discount).
func get_army_upkeep() -> Dictionary[StringName, int]:
	var total := army.get_upkeep(units)
	Economy.add_into(total, generals.get_upkeep())
	var saved := upkeep_discount()
	Economy.add_into(saved, granary_discount())
	Economy.add_into(saved, origin_upkeep_discount())
	for resource_id in saved:
		total[resource_id] -= saved[resource_id]
	for source in BONUS_SOURCES:
		Economy.add_into(total, bonus_army_food(source))
	Economy.add_into(total, advisors.get_upkeep())
	return total


# --- Corps formations (GDD §51b, M25b) --------------------------------------------------

func corps_formation(general: General) -> StringName:
	return CorpsFormation.of(army.corps_of(general), units, squad_row)



# --- Merging and auto-split (GDD §51a, M25a) ---------------------------------------------

## Merges understrength squads of one unit type inside each group at home (the garrison, each
## general's corps): the weakest fill the strongest not yet full. Returns how many squads left.
func merge_short() -> int:
	var before := army.squads.size()
	var groups: Array = [null]
	for general in generals.generals:
		if not general.away:
			groups.append(general)
	for group in groups:
		var by_unit: Dictionary = {}
		for squad in army.corps_of(group):
			if not squad.away:
				by_unit.get_or_add(squad.unit_id, []).append(squad)
		for unit_id: StringName in by_unit:
			var list: Array = by_unit[unit_id]
			var full: int = units[unit_id].squad_size
			list.sort_custom(func(a: Army.Squad, b: Army.Squad) -> bool: return a.soldiers > b.soldiers)
			var i := 0
			var j := list.size() - 1
			while i < j:
				if list[i].soldiers >= full:
					i += 1
					continue
				army.merge(list[i], list[j], full)
				if list[j].soldiers <= 0:
					j -= 1
	return before - army.squads.size()


## Gives garrison squads to generals at home with room, a squad at a time and general by general
## (the commander first): each takes one of the row its corps has fewest of, the strongest first.
## Returns how many squads moved.
func auto_split() -> int:
	var takers: Array[General] = []
	for general in generals.generals:
		if not general.away:
			takers.append(general)
	if takers.has(generals.commander):
		takers.erase(generals.commander)
		takers.push_front(generals.commander)
	var pool := army.garrison()
	pool.sort_custom(func(a: Army.Squad, b: Army.Squad) -> bool:
		return a.soldiers * (1.0 + a.xp / 100.0) > b.soldiers * (1.0 + b.xp / 100.0))
	var moved := 0
	var progress := true
	while progress and not pool.is_empty():
		progress = false
		for general in takers:
			if pool.is_empty() or not army.has_room(general):
				continue
			var counts := [0, 0, 0]
			for squad in army.corps_of(general):
				counts[squad_row(squad)] += 1
			var pick: Army.Squad = null
			var order := [0, 1, 2]
			order.sort_custom(func(a: int, b: int) -> bool: return counts[a] < counts[b] or counts[a] == counts[b] and a < b)
			for row: int in order:
				for squad: Army.Squad in pool:
					if squad_row(squad) == row:
						pick = squad
						break
				if pick != null:
					break
			if pick == null:
				pick = pool[0]
			if army.assign(pick, general):
				pool.erase(pick)
				moved += 1
				progress = true
	return moved


## The battle row a squad stands in (its own, or its unit type's).
func squad_row(squad: Army.Squad) -> int:
	return squad.row if squad.row >= 0 else int(units[squad.unit_id].row)


# --- General jobs (GDD §50c, M24c) --------------------------------------------------------

## A general who may go to battle now: ready, and has not fought or sparred this turn.
func general_free(general: General) -> bool:
	return general.is_ready() and general.busy_turn != turn


## Generals at home who work their job this turn (not away, not busy; wounded ones only rest).
func working_generals(job: StringName) -> Array[General]:
	var result: Array[General] = []
	for general in generals.generals:
		if general.job == job and not general.away and general.busy_turn != turn \
				and (general.wounded_turns <= 0 or job == GeneralJobs.REST):
			result.append(general)
	return result


## Patrolling generals' defense bonus for the home army (Tuần thành).
func patrol_defense() -> float:
	return minf(GeneralJobs.PATROL_DEFENSE_MOST, GeneralJobs.PATROL_DEFENSE * working_generals(GeneralJobs.PATROL).size())


func patrol_order() -> int:
	return mini(GeneralJobs.PATROL_ORDER_MOST, GeneralJobs.PATROL_ORDER * working_generals(GeneralJobs.PATROL).size())


func _patrol_guard(side: BattleSide) -> void:
	var bonus := patrol_defense()
	if bonus <= 0.0:
		return
	for unit in side.units:
		if unit.ally == null:
			unit.defense_mult *= 1.0 + bonus


## Applies every working general's job; returns {"trained": squads, "levied": soldiers, "rested":
## wounded generals resting, who heal GeneralJobs.REST_HEALING more in Generals.end_turn}.
func _do_jobs() -> Dictionary:
	var report := {"trained": 0, "levied": 0, "rested": []}
	var top: float = Experience.SQUAD_LEVEL_XP.back()
	for general in working_generals(GeneralJobs.TRAIN):
		for squad in army.corps_of(general):
			if not squad.away and squad.xp < top:
				squad.xp = minf(top, squad.xp + GeneralJobs.train_xp(general) * army.xp_rate)
				report.trained += 1
	for general in working_generals(GeneralJobs.LEVY):
		var joined := population.draft(GeneralJobs.levy(general)) if reserve_on else 0
		reserve += joined
		report.levied += joined
	for general in working_generals(GeneralJobs.REST):
		if general.wounded_turns > 0:
			report.rested.append(general)
	if report.trained > 0:
		army.changed.emit()
	return report


## Sets a general's standing job.
func set_job(general: General, job: StringName) -> void:
	if GeneralJobs.ALL.has(job) and generals.generals.has(general):
		general.job = job
		generals.changed.emit()


## Generals at home with no job who could take one (the wounded keep resting).
func resting_generals() -> Array[General]:
	return generals.generals.filter(func(general: General) -> bool:
		return general.job == GeneralJobs.REST and not general.away and general.wounded_turns <= 0)


## Gives every resting general the same job (M30d). Returns how many took it.
func set_job_for_resting(job: StringName) -> int:
	var resting := resting_generals()
	if job == GeneralJobs.REST or not GeneralJobs.ALL.has(job) or resting.is_empty():
		return 0
	for general in resting:
		general.job = job
	generals.changed.emit()
	return resting.size()


# --- Reserve (GDD §50b, M24b) ---------------------------------------------------------------

## Most reserve soldiers: RESERVE_PER_CASTLE_LEVEL a castle level plus RESERVE_PER_BARRACKS_LEVEL
## a level of every finished barracks.
func reserve_cap() -> int:
	var cap := RESERVE_PER_CASTLE_LEVEL * castle_level
	for level in _barracks_levels():
		cap += RESERVE_PER_BARRACKS_LEVEL * level
	return cap + roundi(building_effect(&"reserve_cap"))


## Soldiers the barracks train a turn: RESERVE_TRAIN_BASE + RESERVE_TRAIN_PER_LEVEL × level each,
## raised by the replenish research and policies.
func reserve_training() -> int:
	var amount := 0
	for level in _barracks_levels():
		amount += RESERVE_TRAIN_BASE + RESERVE_TRAIN_PER_LEVEL * level
	amount += roundi(building_effect(&"reserve_training"))
	return roundi(amount * (1.0 + modifier(&"replenish")) * (1.0 + policies.value(&"reserve_training")))


func _barracks_levels() -> Array[int]:
	var levels: Array[int] = []
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle() \
				and buildings.has(cell.building_id) and buildings[cell.building_id].enables_replenishment:
			levels.append(cell.building_level)
	return levels


## Takes up to `wanted` soldiers from the reserve (all of them with the reserve off and no
## population: the old free replenishment). Returns how many came.
func draw_reserve(wanted: int) -> int:
	if not reserve_on:
		return 0
	var taken := mini(maxi(0, wanted), reserve)
	reserve -= taken
	return taken


## Soldiers for the realm's armies: from the reserve, or the people with the reserve off.
func draft_soldiers(wanted: int) -> int:
	return draw_reserve(wanted) if reserve_on else population.draft(wanted)


func _reserve_for_recruits() -> int:
	return reserve if reserve_on else 0


## Fills every squad at home from the reserve, weakest first. Returns unit_id -> soldiers added.
func _refill_from_reserve() -> Dictionary[StringName, int]:
	var added: Dictionary[StringName, int] = {}
	var home: Array = army.squads.filter(func(squad: Army.Squad) -> bool: return not squad.away)
	home.sort_custom(func(a: Army.Squad, b: Army.Squad) -> bool:
		return a.soldiers / float(units[a.unit_id].squad_size) < b.soldiers / float(units[b.unit_id].squad_size))
	for squad: Army.Squad in home:
		if reserve <= 0:
			break
		var gain := draw_reserve(units[squad.unit_id].squad_size - squad.soldiers)
		if gain > 0:
			army.add_soldiers(squad, gain)
			added[squad.unit_id] = added.get(squad.unit_id, 0) + gain
	return added


## The barracks train people into the reserve up to its cap, but leave KEEP_SHARE of the homes
## full (M29a). Returns how many joined.
func _train_reserve() -> int:
	var wanted := mini(reserve_training(), reserve_cap() - reserve)
	if wanted <= 0:
		return 0
	var joined := population.draft(wanted, population.kept(self))
	reserve += joined
	return joined


## What the Nội chính advisor saves on squad and general upkeep.
func upkeep_discount() -> Dictionary[StringName, int]:
	var base := army.get_upkeep(units)
	Economy.add_into(base, generals.get_upkeep())
	return Advisors.share_of(base, advisors.post_stat(&"admin") * Advisors.ADMIN_UPKEEP
			+ advisors.post_effect(&"admin", &"upkeep_cut") + advisors.upkeep_cut())


## Every building's upkeep at its level (BuildingData.upkeep_at).
func get_building_upkeep() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for building_id in buildings:
		Economy.add_into(total, building_type_upkeep(building_id))
	Economy.add_into(total, policy_building_upkeep())
	return total


## Upkeep of every finished building of this type, at its level (buildings under construction pay none).
func building_type_upkeep(building_id: StringName) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for cell in board.get_all_cells():
		if cell.building_id == building_id and cell.coord == cell.building_origin and not cell.is_idle():
			Economy.add_into(total, buildings[building_id].upkeep_at(cell.building_level))
	return total


func get_upkeep() -> Dictionary[StringName, int]:
	var total := get_army_upkeep()
	Economy.add_into(total, get_building_upkeep())
	return total


## Where each resource's per-turn change comes from: resource_id -> Array of entries
## {"source": &"terrain" | &"army" | &"building" | &"agreement", "id": StringName, "amount": int,
##  "count": int (cells / squads / buildings), "key_count": int (terrain only)}.
## Amounts are signed; they add up to get_net_income().
func get_income_breakdown() -> Dictionary[StringName, Array]:
	var breakdown: Dictionary[StringName, Array] = {}
	var add := func(resource_id: StringName, entry: Dictionary) -> void:
		if entry.amount == 0:
			return
		if not breakdown.has(resource_id):
			breakdown[resource_id] = []
		breakdown[resource_id].append(entry)
	# Terrain: one entry per terrain type and resource.
	var by_terrain := {}  # terrain_id -> {"cells", "key_count", "yield": amounts}
	for cell in board.get_all_cells():
		if not cell.owned or not terrains.has(cell.terrain_id):
			continue
		var cell_yield := Economy.cell_yield(terrains[cell.terrain_id], cell.is_key)
		if cell_yield.is_empty():
			continue
		if not by_terrain.has(cell.terrain_id):
			var empty: Dictionary[StringName, int] = {}
			by_terrain[cell.terrain_id] = {"cells": 0, "key_count": 0, "yield": empty}
		var info: Dictionary = by_terrain[cell.terrain_id]
		info.cells += 1
		info.key_count += 1 if cell.is_key else 0
		Economy.add_into(info.yield, cell_yield)
	for terrain_id in by_terrain:
		var info: Dictionary = by_terrain[terrain_id]
		for resource_id in info.yield:
			add.call(resource_id, {"source": &"terrain", "id": terrain_id, "amount": info.yield[resource_id],
					"count": info.cells, "key_count": info.key_count})
	# Army upkeep, all squads together, then the generals.
	var army_upkeep := army.get_upkeep(units)
	for resource_id in army_upkeep:
		add.call(resource_id, {"source": &"army", "id": &"", "amount": -army_upkeep[resource_id],
				"count": army.count_squads()})
	var general_upkeep := generals.get_upkeep()
	for resource_id in general_upkeep:
		add.call(resource_id, {"source": &"generals", "id": &"", "amount": -general_upkeep[resource_id],
				"count": generals.generals.size()})
	var advisor_upkeep := advisors.get_upkeep()
	for resource_id in advisor_upkeep:
		add.call(resource_id, {"source": &"advisors", "id": &"", "amount": -advisor_upkeep[resource_id],
				"count": advisors.advisors.size()})
	# The Nội chính advisor: upkeep saved and extra yield.
	var saved := upkeep_discount()
	for resource_id in saved:
		add.call(resource_id, {"source": &"admin_upkeep", "id": &"", "amount": saved[resource_id], "count": 1})
	var extra := advisor_yield_bonus()
	for resource_id in extra:
		add.call(resource_id, {"source": &"admin_yield", "id": &"", "amount": extra[resource_id], "count": 1})
	var granary := granary_discount()
	for resource_id in granary:
		add.call(resource_id, {"source": &"granary", "id": &"", "amount": granary[resource_id], "count": 1})
	var magistrate := magistrate_bonus()
	for resource_id in magistrate:
		add.call(resource_id, {"source": &"magistrate", "id": &"", "amount": magistrate[resource_id], "count": 1})
	var origin_yield := origin_yield_bonus()
	for resource_id in origin_yield:
		add.call(resource_id, {"source": &"origin_yield", "id": &"", "amount": origin_yield[resource_id], "count": 1})
	var origin_upkeep := origin_upkeep_discount()
	for resource_id in origin_upkeep:
		add.call(resource_id, {"source": &"origin_upkeep", "id": &"", "amount": origin_upkeep[resource_id], "count": 1})
	# National policies (M21d).
	for source in BONUS_SOURCES:
		var change := bonus_yield(source)
		for resource_id in change:
			add.call(resource_id, {"source": StringName("%s_yield" % source), "id": &"", "amount": change[resource_id], "count": 1})
		var eaten := bonus_army_food(source)
		for resource_id in eaten:
			add.call(resource_id, {"source": StringName("%s_upkeep" % source), "id": &"", "amount": -eaten[resource_id], "count": 1})
	var upkeep_change := policy_building_upkeep()
	for resource_id in upkeep_change:
		add.call(resource_id, {"source": &"policy_upkeep", "id": &"", "amount": -upkeep_change[resource_id], "count": 1})
	# Captured towns (M18f).
	var town_yield := realm.total_yield()
	for resource_id in town_yield:
		add.call(resource_id, {"source": &"towns", "id": &"", "amount": town_yield[resource_id],
				"count": realm.captured_towns().size()})
	# Vassal kings' tribute (M18f-b2a).
	var tribute := realm.tribute()
	for resource_id in tribute:
		add.call(resource_id, {"source": &"vassals", "id": &"", "amount": tribute[resource_id],
				"count": realm.vassals().size()})
	# Production buildings, per building type (only food while their upkeep is unpaid).
	var produced := {}  # building_id -> amounts
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and buildings.has(cell.building_id) \
				and not cell.is_idle():
			var amounts: Dictionary[StringName, int] = produced.get_or_add(cell.building_id, {} as Dictionary[StringName, int])
			Economy.add_into(amounts, working_production(cell))
	for building_id in produced:
		for resource_id in produced[building_id]:
			add.call(resource_id, {"source": &"production", "id": building_id,
					"amount": produced[building_id][resource_id], "count": board.count_buildings(building_id)})
	var washed := disaster_loss()
	for resource_id in washed:
		add.call(resource_id, {"source": &"disaster", "id": &"", "amount": -washed[resource_id], "count": 1})
	var lost := worn_loss()
	for resource_id in lost:
		add.call(resource_id, {"source": &"worn", "id": &"", "amount": -lost[resource_id], "count": 1})
	# Building upkeep, per building type.
	for building_id in buildings:
		var count := board.count_buildings(building_id)
		var type_upkeep := building_type_upkeep(building_id)
		for resource_id in type_upkeep:
			add.call(resource_id, {"source": &"building", "id": building_id,
					"amount": -type_upkeep[resource_id], "count": count})
	# Trade agreements.
	for agreement in diplomacy.agreements:
		add.call(agreement.give_id, {"source": &"agreement", "id": agreement.clan_id, "amount": -agreement.give_amount, "count": 1})
		add.call(agreement.get_id, {"source": &"agreement", "id": agreement.clan_id, "amount": agreement.get_amount, "count": 1})
	return breakdown


## How the stockpile changes at the end of this turn: yield, upkeep and trade agreements
## (assuming upkeep and deliveries can be paid).
func get_net_income() -> Dictionary[StringName, int]:
	var net: Dictionary[StringName, int] = {}
	var breakdown := get_income_breakdown()
	for resource_id in breakdown:
		for entry: Dictionary in breakdown[resource_id]:
			net[resource_id] = net.get(resource_id, 0) + entry.amount
	return net


## Food first: without it every building stops (false). Then as much of the materials as there is;
## short of any, buildings are worn next turn (M28a). What was paid goes into `paid`.
func _pay_buildings(cost: Dictionary[StringName, int], paid: Dictionary[StringName, int]) -> bool:
	var food: Dictionary[StringName, int] = {&"food": cost.get(&"food", 0)}
	buildings_worn = false
	if not stockpile.spend(food):
		return false
	var materials: Dictionary[StringName, int] = {}
	for resource_id in cost:
		if resource_id == &"food" or cost[resource_id] <= 0:
			continue
		var given := mini(cost[resource_id], stockpile.get_amount(resource_id))
		buildings_worn = buildings_worn or given < cost[resource_id]
		materials[resource_id] = given
	stockpile.spend(materials)
	Economy.add_into(paid, food)
	Economy.add_into(paid, materials)
	return true


## Ends the turn:
## 1. collect yield;
## 2. pay army upkeep; squads desert (most recently recruited first) until it can be paid;
## 3. pay building upkeep if possible, otherwise building effects pause next turn;
## 4. trade agreements exchange goods (Diplomacy.run_agreements);
##    squads below full strength regain soldiers for free and squads train up to Veteran (both
##    need a barracks); clan relations drift;
## 5. advance the turn and deal a fresh hand (unplaced pieces turned into leftover_yield);
## 6. bandits may raid at the start of the new turn.
## 4b. every construction gets one turn closer; finished buildings work from the next turn;
## Returns {"collected", "upkeep", "deserted", "buildings_supplied", "replenished", "agreements",
## "completed" (_advance_construction), "forged" (Items)} plus
## "treaties" (Alliances.end_turn events), "war_declared" (clan ids that declared war this turn),
## "victory" (Victory.Path won this turn, or Victory.NO_PATH), "castle_in_danger", "events" (new
## EventSystem.pending entries, answered through `events`) and,
## at most one battle per turn (the kingdom's allies already on its side):
## "pending_invasion" ({"clan_id", "simulator"}, finish with finish_invasion()) or
## "pending_raid" (a BattleSimulator, not yet run) when bandits attack. Play it (battle screen or
## BattleSimulator.step()) and then call finish_raid() with its record.
func end_turn() -> Dictionary:
	var collected := get_turn_yield()
	stockpile.add(collected)
	var leftovers := leftover_yield()
	if not leftovers.is_empty():
		stockpile.add(leftovers)
	land_points += leftover_points()
	var deserted: Dictionary[StringName, int] = {}  # unit_id -> soldiers
	while army.count_squads() > 0 and not stockpile.can_afford(get_army_upkeep()):
		var squad: Army.Squad = army.squads.back()
		deserted[squad.unit_id] = deserted.get(squad.unit_id, 0) + squad.soldiers
		army.remove_squad(squad)
	var upkeep := get_army_upkeep()
	stockpile.spend(upkeep)
	var building_upkeep := get_building_upkeep()
	var were_supplied := buildings_supplied
	var were_worn := buildings_worn
	buildings_supplied = _pay_buildings(building_upkeep, upkeep)
	if buildings_supplied != were_supplied or buildings_worn != were_worn:
		_apply_origin()
	var agreements := diplomacy.run_agreements(stockpile)
	var completed := _advance_construction()
	var studied := research.end_turn(self)
	jobs.end_turn(self)
	var back_to_work := board.tick_disabled()
	# An invasion may have taken the forge.
	if board.count_buildings(FORGE_ID, true) == 0:
		equipment.cancel_forge()
	var forged := equipment.advance_forge()
	var replenished := _replenish()
	if can_replenish():
		army.train(training_xp(), elite_training())
	diplomacy.threat = get_threat()
	diplomacy.end_turn()
	var treaties := alliances.end_turn()
	wars.calm = not unlocks.is_open(Unlocks.DIPLOMACY)
	var declared := wars.end_turn(rng, turn)
	var clan_war_news := clan_wars.end_turn(self, turn) if not realm.active else {}
	var hostage_news := hostages.end_turn(self)
	# A rebel general bars the way: the stage waits for the player's answer (answer_challenge). One
	# never answered is refused.
	var challenged := expedition != null and expedition.roll_challenge(self, rng)
	var expedition_report := {} if challenged else _advance_expedition(false, turn + 1)
	if population_on:
		population.end_turn(self, not deserted.is_empty())
	_sync_unrest()
	# In the realm phase (GDD §33a) bandit zones only come out of dungeons (M23c).
	var uprising_news := uprising.end_turn(board, turn + 1, expedition != null, not realm.active)
	var poured := false
	if finds_on:
		for coord in finds.end_turn(board, turn + 1, castle_level):
			poured = uprising.pour_out(board, coord) or poured
		if poured:
			uprising_news = &"started"
	if uprising_news == &"started" and population_on:
		population.uprising_started()
	var realm_report := realm.end_turn(self)
	var trained := _train_reserve() if reserve_on else 0
	var worked := _do_jobs()
	clan_officers.end_turn(wars)
	morale_effects.end_turn()
	raid_pressure.end_turn()
	turn += 1
	policies.sync(turn, research.value(&"policy_pace") > 0.0)
	festivals.start_turn(turn)
	unlocks.update(self)
	Loyalty.end_turn(self)
	_on_officers_changed()
	var healing := roundi(building_effect(&"wound_healing"))
	var healed := generals.end_turn(castle_level, turn, healing, worked.rested)
	var advisors_healed := advisors.end_turn(healing)
	_teach_officers()
	sync_season()
	hand.deal_new_hand()
	if not deserted.is_empty():
		count_stat("deserted")
	for item in forged:
		count_stat("items_forged")
	var report := {"collected": collected, "upkeep": upkeep, "deserted": deserted,
			"buildings_supplied": buildings_supplied, "replenished": replenished, "agreements": agreements}
	report["completed"] = completed
	report["trained"] = trained
	report["jobs"] = worked
	report["studied"] = studied
	report["back_to_work"] = back_to_work
	report["forged"] = forged
	report["treaties"] = treaties
	report["war_declared"] = declared
	report["clan_wars"] = clan_war_news
	report["hostages"] = hostage_news
	report["lost_paths"] = wars.lost_paths.duplicate()
	report["generals_healed"] = healed
	report["expedition"] = expedition_report
	report["challenge"] = challenged
	report["uprising"] = uprising_news
	report["dungeon_poured"] = poured
	report["advisors_healed"] = advisors_healed
	report["realm"] = realm_report
	report["victory"] = victory.end_turn(self)
	report["castle_in_danger"] = victory.castle_in_danger(self)
	# An event may have warned of this invasion (M16e); otherwise the clans roll as usual.
	var invader := events.take_forced_invasion(wars) if lull == 0 else &""
	var forced := invader != &""
	if invader == &"" and lull == 0:
		invader = wars.pick_invader(rng)
	var invasion: BattleSimulator = null
	# The nations' attacks on our towns (M18f-b1) are the turn's battles, fought in the turn start.
	if realm.pending_attacks.is_empty() and invader != &"":
		var defenders := create_kingdom_side(invader)
		var invaders := _invaders(invader, wars.invasion_size(invader))
		# M20a: a clan only comes when it can win (an invasion an event warned of comes anyway),
		# early in the game with fewer soldiers.
		var early := Wars.is_early(turn, difficulty)
		var dares := Wars.dares_invade(invaders, defenders, early, rng)
		var size := Wars.early_invasion_size(wars.invasion_size(invader), defenders.power(), early,
				func(soldiers: int) -> float: return _invaders(invader, soldiers).power())
		if size != wars.invasion_size(invader):
			invaders = _invaders(invader, size)
		morale_effects.apply(defenders, invaders, invader)
		if forced or dares:
			invasion = place_battle(BattleSimulator.new(invaders, defenders, rng.randi()),
					home_terrain(diplomacy.direction_to(invader)))
		else:
			report["invasion_held_back"] = invader
	if not realm.pending_attacks.is_empty():
		pass
	elif invasion != null:
		report["pending_invasion"] = {"clan_id": invader, "simulator": invasion}
	elif lull > 0:
		pass
	elif raid != null and ((events.raid_forced and not realm.active) or rng.randf() < RaidSystem.get_raid_chance(self, raid)):
		events.raid_forced = false
		var bandits := RaidSystem.create_bandit_side(raid, enemy_units, turn, rng, wars.enemy_scale * (1.0 - building_effect(&"raid_size")))
		clan_officers.lead_bandits(bandits, turn)
		var defenders := create_kingdom_side(&"")
		morale_effects.apply(defenders, bandits, ClanOfficers.BANDITS)
		var raided := field_rng.randi_range(ClanData.Direction.NORTH, ClanData.Direction.WEST)
		report["pending_raid"] = place_battle(BattleSimulator.new(bandits, defenders, rng.randi()), home_terrain(raided))
	lull = maxi(0, lull - 1)
	# Rolled last so the invasion and raid rolls above stay as they were.
	var no_events: Array[Dictionary] = []
	report["events"] = events.roll(self, rng) if not victory.lost else no_events
	# The merchant stays one turn only (GDD §20, M16d).
	if black_market.open:
		black_market.leave()
	_apply_origin()
	if black_market.is_due(turn) and not victory.lost:
		black_market.last_visit = turn
		black_market.arrive(equipment)
		report["black_market"] = true
	if edicts_on:
		edicts.end_turn(self)
	sample_history()
	turn_started.emit(turn)
	return report



# --- Expedition (GDD §15 M14i) --------------------------------------------------------------

enum ExpeditionResult { OK, NO_UPRISING, ALREADY_ON_THE_WAY, NO_SQUADS, TOO_MANY_SQUADS, NOT_READY }


func check_expedition(general: General, advisor: Advisor, squads: Array[Army.Squad]) -> ExpeditionResult:
	if not uprising.is_active():
		return ExpeditionResult.NO_UPRISING
	if expedition != null:
		return ExpeditionResult.ALREADY_ON_THE_WAY
	if squads.is_empty():
		return ExpeditionResult.NO_SQUADS
	if squads.size() > Expedition.MAX_SQUADS:
		return ExpeditionResult.TOO_MANY_SQUADS
	for officer: Officer in [general, advisor]:
		if officer != null and (not officer.is_ready() or officer is General and officer.busy_turn == turn):
			return ExpeditionResult.NOT_READY
	for squad in squads:
		if squad.away or not army.squads.has(squad):
			return ExpeditionResult.NOT_READY
	return ExpeditionResult.OK


## Sends the expedition: the first stage is fought at the end of this turn.
func start_expedition(general: General, advisor: Advisor, squads: Array[Army.Squad]) -> ExpeditionResult:
	var result := check_expedition(general, advisor, squads)
	if result != ExpeditionResult.OK:
		return result
	expedition = Expedition.new()
	expedition.general = general
	expedition.advisor = advisor
	expedition.squads.assign(squads)
	expedition.stages = Expedition.stages_for(castle_level)
	expedition.ambushes = Expedition.ambushes_for(castle_level)
	expedition.cleared_before = uprising.cleared
	expedition.size_factor = uprising.size_factor()
	expedition.enemy_scale = Expedition.DUNGEON_SCALE if uprising.from_dungeon else 1
	for officer: Officer in [general, advisor]:
		if officer != null:
			officer.away = true
	for squad in squads:
		squad.away = true
	generals.changed.emit()
	advisors.changed.emit()
	army.changed.emit()
	return ExpeditionResult.OK


static func describe_expedition(result: ExpeditionResult) -> String:
	match result:
		ExpeditionResult.NO_UPRISING:
			return "Không có vùng nổi loạn nào."
		ExpeditionResult.ALREADY_ON_THE_WAY:
			return "Đội thảo phạt đang trên đường."
		ExpeditionResult.NO_SQUADS:
			return "Chọn ít nhất một đơn vị lính."
		ExpeditionResult.TOO_MANY_SQUADS:
			return "Tối đa %d đơn vị lính." % Expedition.MAX_SQUADS
		ExpeditionResult.NOT_READY:
			return "Có người đang bị thương hoặc đang đi vắng."
	return ""


# --- Finds on the map (GDD §49c, M23c) ------------------------------------------------------

## Opens the treasure at `mark`: {"amounts", "item": Item or null}; it is paid at once.
func take_treasure(mark: MapFinds.Mark) -> Dictionary:
	finds.remove(mark)
	var found := finds.roll_treasure(castle_level)
	var item: Item = null
	if found.has("rarity"):
		item = equipment.create_random(found.rarity)
		if item != null:
			equipment.receive(item, stockpile)
	else:
		stockpile.add(found.amounts)
	return {"amounts": found.amounts, "item": item}


## Makes the event behind `mark` the one to answer now (EventWindow).
func open_find_event(mark: MapFinds.Mark) -> void:
	finds.remove(mark)
	events.pending.push_front({"event_id": mark.event_id, "clan_id": &""})


func check_dungeon(general: General, squads: Array[Army.Squad]) -> ExpeditionResult:
	if squads.is_empty():
		return ExpeditionResult.NO_SQUADS
	# A general takes their whole corps (GDD §50a, M24a), however big.
	if squads.size() > (maxi(Dungeon.MAX_TEAM, Army.corps_size(general)) if general != null else Dungeon.MAX_TEAM):
		return ExpeditionResult.TOO_MANY_SQUADS
	if general != null and not general_free(general):
		return ExpeditionResult.NOT_READY
	for squad in squads:
		if squad.away or not army.squads.has(squad):
			return ExpeditionResult.NOT_READY
	return ExpeditionResult.OK


## Sends the team into the dungeon at `mark`; then run_dungeon_floor, and leave_dungeon to end it.
func start_dungeon(mark: MapFinds.Mark, general: General, squads: Array[Army.Squad]) -> ExpeditionResult:
	var result := check_dungeon(general, squads)
	if result != ExpeditionResult.OK:
		return result
	dungeon = Dungeon.new()
	dungeon.coord = mark.coord
	dungeon.general = general
	if general != null:
		general.busy_turn = turn
	dungeon.squads.assign(squads)
	dungeon.stages = Dungeon.floors_for(castle_level)
	dungeon.ambushes = Dungeon.waves_for(castle_level)
	dungeon.cleared_before = finds.cleared
	return result


## Fights one floor, `accept` answering the challenger if one waits (Expedition.roll_challenge); the report also has "rewards" once the trip is over (Dungeon.run_floor).
func run_dungeon_floor(accept: bool = false) -> Dictionary:
	var report := dungeon.run_floor(self, rng, accept)
	if report.duel.get("won", false):
		count_stat("duels_won")
	for record: BattleRecord in report.battles:
		game_stats.note_battle(record, BattleRecord.ATTACKER)
	if report.finished:
		report["cleared"] = dungeon.is_cleared()
		report["rewards"] = leave_dungeon()
	else:
		army.changed.emit()
	return report


## The team comes home (Expedition.finish's rewards). A dungeon it lost in stays where it is.
func leave_dungeon() -> Dictionary:
	var trip := dungeon
	dungeon = null
	if not trip.failed:
		var mark := finds.mark_at(trip.coord)
		if mark != null:
			finds.remove(mark)
	if trip.is_cleared():
		finds.cleared += 1
	return trip.finish(self)


## The player's answer to the general barring the expedition's way (end_turn's "challenge"): the
## stage is fought now. Returns it like _advance_expedition.
func answer_challenge(accept: bool) -> Dictionary:
	return _advance_expedition(accept, turn)


## The end of a turn with an expedition out: one stage; `day`: the turn that begins.
## Returns {} without one, else the stage (Expedition.run_stage) plus "rewards" (Expedition.finish) once it is over and "cleared".
func _advance_expedition(accept: bool, day: int) -> Dictionary:
	if expedition == null:
		return {}
	var result := expedition.run_stage(self, rng, accept)
	# A general who lost a duel (M16e) has already left the expedition.
	var general: General = result.get("fallen", expedition.general)
	_count_expedition_battles(result, general)
	if result.get("duel", {}).get("won", false):
		count_stat("duels_won")
	if result.general_fate == &"dead" and general != null:
		general.away = false
		generals.dismiss(general)
		expedition.general = null
	if result.finished:
		result["rewards"] = expedition.finish(self)
		result["cleared"] = not expedition.failed
		if not expedition.failed:
			count_stat("expeditions_cleared")
			uprising.clear(board, day)
			_thank_for_expedition()
			result["relation"] = EXPEDITION_RELATION
		result["general_name"] = general.name if general != null else ""
		result["advisor_name"] = expedition.advisor.name if expedition.advisor != null else ""
		expedition = null
	return result


## The stage's battles in the statistics (GDD §41; not in the achievements' battle counts) and in
## the general's record: `duelist` fought the duel, the expedition's general (if any left) the rest.
func _count_expedition_battles(result: Dictionary, duelist: General) -> void:
	var duel_index: int = result.get("duel", {}).get("index", -1)
	for i in result.battles.size():
		var record: BattleRecord = result.battles[i]
		game_stats.note_battle(record, BattleRecord.ATTACKER)
		var general: General = duelist if i == duel_index else expedition.general
		if general != null:
			Generals.record_battle(general, record, BattleRecord.ATTACKER)


## Whether `officer` can break through their limit now (LimitBreak, M16c).
func check_limit_break(officer: Officer) -> LimitBreak.Result:
	if officer.breaks >= LimitBreak.max_breaks(officer):
		return LimitBreak.Result.NO_BREAKS_LEFT
	if officer.level < officer.max_level():
		return LimitBreak.Result.NOT_MAX_LEVEL
	if officer.away:
		return LimitBreak.Result.AWAY
	if scrolls < LimitBreak.scrolls_needed(officer):
		return LimitBreak.Result.NO_SCROLLS
	if not stockpile.can_afford(LimitBreak.cost(officer)):
		return LimitBreak.Result.NO_RESOURCES
	return LimitBreak.Result.OK


## Spends the scrolls and resources and raises the officer's caps; nothing changes unless OK.
func limit_break(officer: Officer) -> LimitBreak.Result:
	var result := check_limit_break(officer)
	if result != LimitBreak.Result.OK:
		return result
	stockpile.spend(LimitBreak.cost(officer))
	scrolls -= LimitBreak.scrolls_needed(officer)
	officer.breaks += 1
	if officer is General:
		generals.changed.emit()
	else:
		advisors.changed.emit()
	return result


## Tẩy tủy (GDD §46.2, M20e): RESET_SCROLLS Bí kíp give back every point in a general's tree.
const RESET_SCROLLS := 1

enum ResetResult { OK, EMPTY, NO_SCROLLS }


## Generals (GeneralTree) and advisors (AdvisorTree, M20f).
func check_tree_reset(officer: Officer) -> ResetResult:
	var spent := GeneralTree.spent(officer) if officer is General else AdvisorTree.spent(officer as Advisor)
	if spent <= 0:
		return ResetResult.EMPTY
	if scrolls < RESET_SCROLLS:
		return ResetResult.NO_SCROLLS
	return ResetResult.OK


## Spends the scroll and refunds the tree; nothing changes unless OK.
func reset_tree(officer: Officer) -> ResetResult:
	var result := check_tree_reset(officer)
	if result == ResetResult.OK:
		scrolls -= RESET_SCROLLS
		if officer is General:
			GeneralTree.reset(officer)
			generals.changed.emit()
		else:
			AdvisorTree.reset(officer as Advisor)
			advisors.changed.emit()
	return result


## Raises a node of an officer's tree with one level point (GeneralTree.raise / Advisors.raise_tree).
## Returns the tree's Result as an int (OK = 0 for both).
func raise_tree(officer: Officer, node: StringName) -> int:
	if officer is Advisor:
		return advisors.raise_tree(officer as Advisor, node)
	var result := GeneralTree.raise(officer as General, node)
	if result == GeneralTree.Result.OK:
		generals.changed.emit()
	return result


## Whether `general` may spar this turn (Spar, M16j); also false for a
## general no longer in the kingdom.
func check_spar(general: General) -> Spar.Result:
	if not generals.generals.has(general):
		return Spar.Result.AWAY
	if general.busy_turn == turn:
		return Spar.Result.BUSY
	return Spar.check(general, turn)


## A finished match: the cooldown starts and the general gains Spar.xp_reward. Returns
## {"xp", "levels"}, or {} when the general could not spar (nothing changes then). `bonus`
## multiplies the XP (EventSystem.REQUEST_BONUS for the general's own request).
func finish_spar(general: General, won: bool, bonus: float = 1.0) -> Dictionary:
	if check_spar(general) != Spar.Result.OK:
		return {}
	var xp := Spar.xp_reward(general, won, bonus)
	general.last_spar_turn = turn
	general.busy_turn = turn
	if won:
		count_stat("spars_won")
	var levels := general.gain_xp(xp)
	Loyalty.after_match(general, won)
	generals.changed.emit()
	return {"xp": xp, "levels": levels}


## Whether `advisor` may play the memory match this turn (MemoryMatch, M16k); also false for an
## advisor no longer in the kingdom.
func check_memory(advisor: Advisor) -> MemoryMatch.Result:
	if not advisors.advisors.has(advisor):
		return MemoryMatch.Result.AWAY
	return MemoryMatch.check(advisor, turn)


## A finished memory match: the cooldown starts and the advisor gains MemoryMatch.xp_reward.
## Returns {"xp", "levels"}, or {} when the advisor could not play (nothing changes then).
func finish_memory(advisor: Advisor, ruler_won: bool, bonus: float = 1.0) -> Dictionary:
	if check_memory(advisor) != MemoryMatch.Result.OK:
		return {}
	var xp := MemoryMatch.xp_reward(advisor, ruler_won, bonus)
	advisor.last_memory_turn = turn
	if ruler_won:
		count_stat("memories_won")
	var levels := advisor.gain_xp(xp)
	Loyalty.after_match(advisor, ruler_won)
	advisors.changed.emit()
	return {"xp": xp, "levels": levels}


## Clearing the bandits pleases every clan still standing (M16a).
func _thank_for_expedition() -> void:
	for clan_id in diplomacy.clans:
		if not diplomacy.clans[clan_id].is_gone():
			diplomacy.change_relation(clan_id, EXPEDITION_RELATION, Diplomacy.MEMORY_EXPEDITION)


## The kingdom's army led by its commander (with their bodyguard), plus the soldiers its allies
## send against `enemy_clan` (&"" for bandits). `defending`: a raid or invasion, not an attack.
func create_kingdom_side(enemy_clan: StringName, defending: bool = true, party: Array = []) -> BattleSide:
	var side: BattleSide
	if party.is_empty():
		side = RaidSystem.create_kingdom_side(self)
		generals.lead(side, board, defending)
		if defending:
			_patrol_guard(side)
	else:
		side = BattleSide.new(kingdom_name)
		side.color = player_color
		for member in party:
			for squad in army.garrison() if member == null else army.corps_of(member):
				if not squad.away:
					side.add_unit(units[squad.unit_id], squad.soldiers, squad)
		bless_army(side)
		if defending:
			_patrol_guard(side)
		var leaders := party_generals(party)
		if not leaders.is_empty():
			generals.lead_officer(side, leaders[0], defending)
		for deputy in leaders.slice(1):
			generals.add_deputy(side, deputy, defending)
	advisors.assist(side, defending)
	alliances.add_allies(side, enemy_clan, units)
	return side


## Applies a finished raid battle (see end_turn) to the kingdom. Returns RaidSystem.apply_outcome's
## report plus "allies" / "helpers" (Alliances.apply_battle) and "general" (Generals.after_battle).
func finish_raid(record: BattleRecord) -> Dictionary:
	var before := army.count_soldiers()
	var result := RaidSystem.apply_outcome(self, raid, record)
	result["lull"] = _start_lull(before) if not result.won else 0
	record_battle(record, BattleRecord.DEFENDER)
	morale_effects.after_battle(ClanOfficers.BANDITS)
	result["enemy_officers"] = clan_officers.after_battle(record, BattleRecord.ATTACKER, ClanOfficers.BANDITS, prison, turn)
	generals.survival = building_effect(&"commander_survival")
	result["general"] = general_after_battle(record, BattleRecord.DEFENDER)
	result["advisor"] = advisors.after_battle(record, BattleRecord.DEFENDER)
	if result.won:
		events.raid_won_turn = turn
		population.remember(Population.HOME_WIN)
	result.merge(alliances.apply_battle(record, BattleRecord.DEFENDER))
	result["item"] = equipment.roll_loot(false, stockpile) if result.won else {}
	return result


## After a lost home battle: the enemies stay away for a while when hardly anyone of the `before`
## soldiers is left (M29a). Returns the turns, 0 when enough of the army survived.
func _start_lull(before: int) -> int:
	if army.count_soldiers() > before * LULL_ARMY_SHARE:
		return 0
	lull = Difficulty.lull_turns(difficulty)
	events.raid_forced = false
	events.invasion_forced = &""
	return lull


## The Học quán: every general and advisor learns each turn (GDD §8 M14e).
func _teach_officers() -> void:
	var xp := roundi(building_effect(&"officer_xp"))
	if xp <= 0:
		return
	for general in generals.generals:
		general.gain_xp(xp)
	for advisor in advisors.advisors:
		advisor.gain_xp(xp)
	generals.changed.emit()
	advisors.changed.emit()

## Returns unit_id -> soldiers added.
func _replenish() -> Dictionary[StringName, int]:
	if reserve_on:
		return _refill_from_reserve()
	var added: Dictionary[StringName, int] = {}
	if not can_replenish():
		return added
	for squad in army.squads.duplicate():
		if squad.away:
			continue
		var full := units[squad.unit_id].squad_size
		var gain := population.draft(mini(ceili(full * replenish_fraction()), full - squad.soldiers), population.kept(self))
		if gain > 0:
			army.add_soldiers(squad, gain)
			added[squad.unit_id] = added.get(squad.unit_id, 0) + gain
	return added


# --- War (GDD §9.6) -----------------------------------------------------------------------

## The party of the attack being fought (start_attack), for finish_attack. Not saved.
var attack_party: Array = []

## Relation every clan gains (a fading memory) when an expedition clears the bandits (M16a).
const EXPEDITION_RELATION := 5
const THREAT_PER_ANNEXED_CLAN := 15
const THREAT_SOLDIERS_PER_POINT := 20


## How threatening the kingdom looks to the clans (GDD §9.3): annexed clans and army size
## (not territory, M29b). Every clan's wariness grows toward it (Diplomacy.wariness_target).
func get_threat() -> int:
	var annexed := 0
	for front in wars.fronts.values():
		if front.annexed:
			annexed += 1
	return annexed * THREAT_PER_ANNEXED_CLAN + army.count_soldiers() / THREAT_SOLDIERS_PER_POINT

## A clan's invading side of `soldiers`, led by its officers.
func _invaders(clan_id: StringName, soldiers: int) -> BattleSide:
	var side := wars.create_clan_side(clan_id, soldiers, units)
	clan_officers.lead(side, clan_id, wars, difficulty)
	return side


## Applies a finished invasion battle: the kingdom defended. Losing costs squads (§7.6), up to
## Wars.LAND_LOST_PER_DEFEAT cells on the board's edge facing the clan and Wars.INVASION_RESOURCE_LOSS of every
## resource. The clan loses the soldiers it lost.
## Losing with no land left outside the castle makes the castle fall: the game is lost (GDD §9b).
## Returns {"record", "won", "clan_id", "casualties", "scattered", "retreat_losses",
##          "lost_cells": Array[Vector2i], "resources_lost", "enemy_lost": int, "allies", "helpers",
##          "castle_fallen": bool}.
func finish_invasion(clan_id: StringName, record: BattleRecord) -> Dictionary:
	var won := record.winner == BattleRecord.DEFENDER
	record_battle(record, BattleRecord.DEFENDER)
	morale_effects.after_battle(clan_id)
	generals.survival = building_effect(&"commander_survival")
	var general := general_after_battle(record, BattleRecord.DEFENDER)
	var advisor := advisors.after_battle(record, BattleRecord.DEFENDER)
	population.remember(Population.HOME_WIN if won else Population.LAND_LOST)
	var castle_fallen := not won and board.count_land_outside_castle() == 0
	if castle_fallen:
		victory.lost = true
	var before := army.count_soldiers()
	var result := BattleOutcome.apply_to_army(army, record, BattleRecord.DEFENDER, false, building_effect(&"retreat_keep"))
	result["lull"] = _start_lull(before) if not won and not castle_fallen else 0
	result.merge(alliances.apply_battle(record, BattleRecord.DEFENDER))
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER)
	wars.lose_soldiers(clan_id, enemy_lost)
	var lost_cells: Array[Vector2i] = []
	var resources_lost: Dictionary[StringName, int] = {}
	if not won:
		var edge := ClanData.direction_vector(diplomacy.direction_to(clan_id))
		lost_cells = board.lose_edge_cells(edge, Wars.LAND_LOST_PER_DEFEAT)
		for resource_id in stockpile.get_all():
			var amount := floori(stockpile.get_amount(resource_id) * Wars.INVASION_RESOURCE_LOSS * (1.0 - plunder_protection()))
			if amount > 0:
				resources_lost[resource_id] = amount
		stockpile.spend(resources_lost)
	result.merge({"record": record, "won": won, "clan_id": clan_id, "lost_cells": lost_cells,
			"resources_lost": resources_lost, "enemy_lost": enemy_lost, "castle_fallen": castle_fallen,
			"general": general, "advisor": advisor, "item": equipment.roll_loot(false, stockpile) if won else {},
			"enemy_officers": clan_officers.after_battle(record, BattleRecord.ATTACKER, clan_id, prison, turn)})
	return result


## Starts the player's attack on a clan at war: the whole army (and the allies' soldiers) against
## the clan's whole army and the soldiers its friends send.
## Returns null (and changes nothing) unless Wars.check_attack() is OK.
## `party` (GDD §50a, M24a): the generals whose corps go, the first leading, and null for the
## garrison; empty = the whole army at home, as before corps.
func start_attack(clan_id: StringName, party: Array = []) -> BattleSimulator:
	if wars.check_attack(clan_id, army.count_squads() > 0 if party.is_empty() else party_ready(party)) != Wars.AttackResult.OK:
		return null
	lull = 0
	wars.mark_attacked(clan_id)
	attack_party = party.duplicate()
	for general in party_generals(party):
		general.busy_turn = turn
	return create_attack(clan_id, wars.fronts[clan_id].strength, 0, party)


## The generals of an attack party, in order (the first leads).
static func party_generals(party: Array) -> Array[General]:
	var result: Array[General] = []
	for member in party:
		if member is General:
			result.append(member)
	return result


## The party can attack: every general is ready, and someone goes (a general, or a garrison squad).
func party_ready(party: Array) -> bool:
	var anyone := false
	for member in party:
		if member == null:
			anyone = anyone or not army.garrison().is_empty()
		elif not generals.generals.has(member) or not general_free(member):
			return false
		else:
			anyone = true
	return anyone


## The kingdom's whole army against `soldiers` of the clan (plus its officers and the friends who
## help it), with the morale effects applied. Used by start_attack and the surprise attack event
## (M16e, EventBattles), where the caught-out clan also gets `enemy_morale`.
func create_attack(clan_id: StringName, soldiers: int, enemy_morale: int = 0, party: Array = []) -> BattleSimulator:
	var defenders := wars.create_clan_side(clan_id, soldiers, units)
	clan_officers.lead(defenders, clan_id, wars, difficulty)
	alliances.add_friends(defenders, clan_id, units)
	var attackers := create_kingdom_side(clan_id, false, party)
	morale_effects.apply(attackers, defenders, clan_id)
	for unit in defenders.units:
		if unit.ally == null:
			unit.morale = maxf(MoraleEffects.MIN_MORALE, unit.morale + enemy_morale)
	return place_battle(BattleSimulator.new(attackers, defenders, rng.randi()), clan_terrain(clan_id))


## Applies a finished attack. Winning loots resources and may make the clan surrender: it is
## annexed and the board grows (Wars.annex: clockwise from the top, 16 times at most). Losing costs the whole army (half of the unbroken
## squads if the player retreated) and a compensation of every resource.
## Returns {"record", "won", "clan_id", "casualties", "scattered", "retreat_losses", "enemy_lost",
##          "loot", "compensation", "annexed": bool, "expanded": Vector2i (last board side grown, ZERO = none), "expansions" (every side grown, M19a),
##          "allies", "helpers", "absorbed_by" (only when the clan went to the ally whose war we joined, M19b)}.
func finish_attack(clan_id: StringName, record: BattleRecord) -> Dictionary:
	var won := record.winner == BattleRecord.ATTACKER
	record_battle(record, BattleRecord.ATTACKER)
	morale_effects.after_battle(clan_id)
	generals.survival = building_effect(&"commander_survival")
	var leaders := party_generals(attack_party)
	attack_party = []
	var chief_title := "Chủ tướng" if not leaders.is_empty() and leaders[0] != generals.commander else ""
	var general := general_after_battle(record, BattleRecord.ATTACKER, leaders[0] if not leaders.is_empty() else null)
	if not chief_title.is_empty():
		general["title"] = chief_title
	var deputies: Array[Dictionary] = []
	for deputy in leaders.slice(1):
		var fate := generals.after_deputy(deputy, record, BattleRecord.ATTACKER)
		if fate.fate == &"dead":
			count_stat("commanders_lost")
		deputies.append(fate)
	var advisor := advisors.after_battle(record, BattleRecord.ATTACKER)
	var result := BattleOutcome.apply_to_army(army, record, BattleRecord.ATTACKER, true, building_effect(&"retreat_keep"))
	result["deputies"] = deputies
	result.merge(alliances.apply_battle(record, BattleRecord.ATTACKER))
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER)
	wars.lose_soldiers(clan_id, enemy_lost)
	# Before the clan may be gone: its officers go with it.
	var enemy_officers := clan_officers.after_battle(record, BattleRecord.DEFENDER, clan_id, prison, turn)
	var loot: Dictionary[StringName, int] = {}
	var compensation: Dictionary[StringName, int] = {}
	var annexed := false
	if won:
		for resource_id in Wars.LOOT_PER_SOLDIER:
			loot[resource_id] = Wars.LOOT_PER_SOLDIER[resource_id] * enemy_lost
		stockpile.add(loot)
		var joint_ally := wars.joined_ally(clan_id)
		if wars.should_annex(clan_id) and joint_ally != &"":
			# M19b: a war fought for an ally: the beaten clan is the ally's, the kingdom keeps the loot.
			clan_wars.absorb(self, joint_ally, clan_id, turn)
			result["absorbed_by"] = joint_ally
		elif wars.should_annex(clan_id):
			result["expanded"] = annex_clan(clan_id)
			result["expansions"] = wars.last_expansions.duplicate()
			annexed = true
			events.annexed_turn = turn
	else:
		for resource_id in stockpile.get_all():
			var amount := floori(stockpile.get_amount(resource_id) * Wars.ATTACK_DEFEAT_COMPENSATION)
			if amount > 0:
				compensation[resource_id] = amount
		stockpile.spend(compensation)
	result.merge({"record": record, "won": won, "clan_id": clan_id, "enemy_lost": enemy_lost,
			"loot": loot, "compensation": compensation, "annexed": annexed, "leader": {"clan": clan_id, "joins": clan_leaders.roll_join(self, clan_id)} if annexed else {}, "general": general, "advisor": advisor,
			"item": equipment.roll_loot(true, stockpile) if won else {},
			"enemy_officers": enemy_officers})
	return result


## The wild rows or columns BoardData.expand just added on `side` (M20b: lakes and mountains there).
func _new_strip(side: Vector2i, amount: int) -> Rect2i:
	match side:
		Vector2i.UP:
			return Rect2i(0, 0, board.width, amount)
		Vector2i.DOWN:
			return Rect2i(0, board.height - amount, board.width, amount)
		Vector2i.LEFT:
			return Rect2i(0, 0, amount, board.height)
	return Rect2i(board.width - amount, 0, amount, board.height)


## The clan joins the kingdom (Wars.annex) and the board grows on every side that annexation earned
## (several for a clan holding several squares, M19a). Returns the last side grown or ZERO.
func annex_clan(clan_id: StringName) -> Vector2i:
	renown.honor_clan(clan_id, diplomacy.clans[clan_id].squares().size())
	var last := wars.annex(clan_id)
	for side in wars.last_expansions:
		board.expand(side, Wars.ANNEX_EXPANSION)
		board.reveal_features(_new_strip(side, Wars.ANNEX_EXPANSION))
		# Growing up or left moves every coordinate (BoardData.expand).
		var moved := Vector2i(Wars.ANNEX_EXPANSION if side == Vector2i.LEFT else 0,
				Wars.ANNEX_EXPANSION if side == Vector2i.UP else 0)
		uprising.shift(board, moved)
		if finds_on:
			finds.shift(moved)
			finds.scatter(board, _new_strip(side, Wars.ANNEX_EXPANSION))
	return last


# --- Realm phase (Phân Chia Thiên Hạ, GDD §33, M18f) ----------------------------------------

## Whether the realm phase can start: the land is united and it has not started yet.
func can_start_realm() -> bool:
	return not realm.active and victory.won_path != Victory.NO_PATH and not victory.is_over()


## Starts the realm phase: every allied clan asks to join and is annexed, the bandit zone (unless
## an expedition is fighting it) is gone, up to Realm.MAX_GENERALS generals may serve, and the
## nations take their places. Returns the ids of the clans that joined.
func start_realm() -> Array[StringName]:
	var joined: Array[StringName] = []
	if realm.active:
		return joined
	for clan_id in diplomacy.clans:
		if not diplomacy.clans[clan_id].is_gone() and diplomacy.clans[clan_id].is_allied():
			annex_clan(clan_id)
			joined.append(clan_id)
	if uprising.is_active() and expedition == null:
		uprising.clear(board, turn)
	generals.max_generals = Realm.MAX_GENERALS
	advisors.max_advisors = Realm.MAX_ADVISORS
	realm.start(self)
	generals.changed.emit()
	return joined


## The siege of `town` by the armies of `group` together (Realm.create_siege); null when it cannot
## happen now.
func start_siege(group: Array, town: int) -> BattleSimulator:
	return realm.create_siege(self, group, town)


func finish_siege(group: Array, town: int, record: BattleRecord) -> Dictionary:
	return realm.finish_siege(self, group, town, record)


## The revolt waiting at the start of the turn (Realm.create_revolt); null without one.
func start_revolt() -> BattleSimulator:
	return realm.create_revolt(self)


func finish_revolt(record: BattleRecord) -> Dictionary:
	return realm.finish_revolt(self, record)


## The first attack of a nation on a town of ours (Realm.create_enemy_attack); null without one.
func start_enemy_attack() -> BattleSimulator:
	return realm.create_enemy_attack(self)


func finish_enemy_attack(record: BattleRecord) -> Dictionary:
	return realm.finish_enemy_attack(self, record)


## Our armies of `group` intercepting an enemy army (Realm.create_intercept); null when they cannot.
func start_intercept(group: Array, army_id: int) -> BattleSimulator:
	return realm.create_intercept(self, group, army_id)


func finish_intercept(group: Array, army_id: int, record: BattleRecord) -> Dictionary:
	return realm.finish_intercept(self, group, army_id, record)


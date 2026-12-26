class_name Realm
extends RefCounted
## The realm phase "Phân Chia Thiên Hạ" (GDD §33, M18f-a), after the 35 clans are united: the
## kingdom and five nations, five towns each, on RealmMap. Owned by KingdomState (`realm`); takes
## the state as an argument instead of holding it, like Victory.
##
## - Towns: every nation town has a garrison (GARRISON_BY_DISTANCE, ×CAPITAL_GARRISON for a
##   capital, × the difficulty) that regrows GARRISON_REGEN of its maximum a turn.
## - Armies (Force): one general and at most their Army.corps_size squads (M30b), formed at the kingdom's capital;
##   general and squads are `away` (no home battles, posts or home replenishment). An army moves
##   one road a turn; entering an enemy town is a siege (create_siege / finish_siege) where the
##   defenders get the walls' bonus. A won siege takes the town (and its loot); taking a nation's
##   capital destroys the nation and hands over its other towns.
## - Armies standing on a kingdom town regain a share of every squad's full size each turn
##   (end_turn, replenish_share): half the kingdom's own share (KingdomState.replenish_fraction)
##   up to TOWN_REPLENISH_CAP, the whole share up to CAPITAL_REPLENISH_CAP on a capital.
## - Several armies ordered against the same town fight its siege together (M18g).
## - Captured towns pay TOWN_YIELD, add squads to the kingdom's capacity and replenishment.
## - The nations' armies (NationArmy, RealmWar, M18f-b1): each nation raises armies from a
##   treasury, announces an attack a turn ahead and carries it out when the next turn ends; against
##   a town of ours it is fought at the start of the turn after (pending_attacks), between nations
##   it is simulated at once. Our armies can intercept an army that announced an attack.
## - Revolts (end_turn, M18g): a captured town may rise (revolt_chance: less with an army there,
##   much less once its nation is gone). Without an army it is lost at once; with one the rebels
##   attack at the start of the next turn (pending_revolt). A lost town goes back to its nation, or
##   to the rebels (REBELS) when the nation is gone.

enum Result { OK, NOT_ACTIVE, NO_GENERAL, GENERAL_BUSY, NO_SQUADS, TOO_MANY_SQUADS, SQUAD_BUSY, NOT_AT_CAPITAL,
		ALREADY_MOVED, NOT_NEIGHBOR, ENEMY_TOWN, OWN_TOWN, GENERAL_WOUNDED, ALREADY_HOME, ALREADY_THERE, NO_ROUTE, NO_ORDER, NO_ENEMY_ARMY, NOT_MARCHING,
		NOT_CONQUERED, ALREADY_VASSAL, IS_COMMANDER, NOT_AT_WAR, ADVISOR_BUSY, NO_ADVISOR, ROAD_FLOODED, TRUCE }

## Army orders (GDD §34, M18g): given during the turn, carried out when it ends (a march, a step of
## the way home) or at the start of the next one (a siege, after the turn's raid or expedition).
const MOVE: StringName = &"move"
const SIEGE: StringName = &"siege"
const HOME: StringName = &"home"
## Attacking an enemy army that announced an attack, in the open (M18f-b1): `target` is its town,
## `army` its id; fought at the start of the next turn like a siege.
const INTERCEPT: StringName = &"intercept"
## A march of several turns to any town (M30d); toward an enemy town it stops next to it. HOLD: the army stays
## where it is until told otherwise, and nobody reminds the player of it.
const MARCH: StringName = &"march"
const HOLD: StringName = &"hold"
## Save format of the realm: 2 = halved garrisons and nation armies (M18f-b1).
## 3 = the 3 × 3 map of 45 towns (M19b); older realms are refused by SaveSystem.
const SAVE_VERSION := 4

const PLAYER: StringName = &"player"
## The owner of a town that rose against us after its nation was destroyed.
const REBELS: StringName = &"rebels"
## The horde from beyond the border (Hordes, M27e).
const HORDE: StringName = &"horde"
const REBEL_NAME := "Quân nổi loạn"
const REBEL_COLOR := Color(0.42, 0.36, 0.3)
const OUTSIDER_NAMES: Dictionary[StringName, String] = {REBELS: REBEL_NAME, HORDE: "Man tộc"}
const OUTSIDER_COLORS: Dictionary[StringName, Color] = {REBELS: REBEL_COLOR, HORDE: Color(0.42, 0.24, 0.1)}
const HOME_CAPITAL := RealmMap.HOME_REGION * RealmMap.TOWNS_PER_REGION + RealmMap.CAPITAL
## Generals the kingdom may keep in the realm phase (GDD §33: 3 → 9; 12 from M19b).
const MAX_GENERALS := 12
## Advisors who may serve in the realm phase (GDD §46.5, M20g): three posts at home and strategists.
const MAX_ADVISORS := 9
## Each army's own flag color (Force.flag), told apart on the map and in the lists; MAX_GENERALS of them.
const FLAG_COLORS: Array[Color] = [Color(0.96, 0.78, 0.12), Color(0.12, 0.78, 0.88), Color(0.95, 0.4, 0.75),
		Color(0.5, 0.85, 0.2), Color(0.98, 0.52, 0.1), Color(0.97, 0.97, 0.95), Color(0.28, 0.4, 0.98),
		Color(0.6, 0.3, 0.9), Color(0.2, 0.2, 0.24), Color(0.85, 0.15, 0.15), Color(0.55, 0.35, 0.15),
		Color(0.55, 0.9, 0.75)]
## Garrison soldiers of a town by its region's distance from the kingdom (1 … 3; farther = 3; 0: a town
## of our own land in enemy hands).
const GARRISON_BY_DISTANCE: Array[int] = [110, 110, 160, 220]
## How much of the difficulty's enemy scale the garrisons feel (M30b: the difficulty is in the number of
## armies and their soldiers' experience).
const GARRISON_SCALE := 0.3
const CAPITAL_GARRISON := 2.5
const GARRISON_REGEN := 0.1
## The walls: defenders' defense multiplier and morale (capitals more).
const WALL_DEFENSE := 0.15
const CAPITAL_WALL_DEFENSE := 0.3
const WALL_MORALE := 2.0
const CAPITAL_WALL_MORALE := 4.0
## The kingdom's own capital (GDD §40): the nations may strike it, its walls are the strongest,
## and losing it loses the game.
const HOME_WALL_DEFENSE := 0.5
const HOME_WALL_MORALE := 6.0
## M31b: capitals start with this many fortress levels more, and the chance that the defenders of a town
## stay behind their wall by our share of all the soldiers.
const CAPITAL_FORT := 2
const HOLD_CHANCES: Array = [[0.7, 1.1], [0.6, 0.7], [0.5, 0.5], [0.0, 0.25]]
## The share of a squad's full size an army regains a turn on a town of ours: the kingdom's own
## replenishment × TOWN_REPLENISH_SHARE up to TOWN_REPLENISH_CAP, on a capital (ours or taken) the
## whole of it up to CAPITAL_REPLENISH_CAP. TOWN_REPLENISH per captured town is added to the
## kingdom's own replenishment.
const TOWN_REPLENISH_SHARE := 0.5
const TOWN_REPLENISH_CAP := 0.15
const CAPITAL_REPLENISH_CAP := 0.3
const TOWN_REPLENISH := 0.01
## Squads every town of ours (the five home towns too) adds to the kingdom's capacity.
const TOWN_SQUADS := 5
## What a captured town pays a turn (a capital CAPITAL_YIELD times that).
const TOWN_YIELD: Dictionary[StringName, int] = {&"food": 15, &"wood": 10, &"stone": 10, &"ore": 3,
		&"hardwood": 3, &"horses": 3}
const CAPITAL_YIELD := 2
## Taken once when a town falls (a capital CAPITAL_LOOT times that).
const CAPTURE_LOOT: Dictionary[StringName, int] = {&"food": 120, &"wood": 120, &"stone": 120, &"ore": 40,
		&"hardwood": 40, &"horses": 40}
const CAPITAL_LOOT := 3
## A captured town's own defenders: MILITIA_BASE peasants; a town of the united clans has
## HOME_MILITIA (M18f-b1: the nations' armies can attack it).
const MILITIA_BASE := 40
## A captured town's militia grows by MILITIA_GROWTH a turn we hold it, up to MILITIA_MAX (M30c).
const MILITIA_GROWTH := 10
const MILITIA_MAX := 120
const HOME_MILITIA := 300
const MILITIA_UNITS: Dictionary[StringName, float] = {&"spearman": 1.0, &"archer": 1.0}
## The fewest rebels that rise in a town.
const REBEL_MIN := 40
## Revolts: chance a turn for a captured town left alone, with an army in it, and once its nation
## is destroyed; none in the first REVOLT_GRACE turns. The
## rebels number REBEL_SHARE of the town's usual garrison.
const REVOLT_CHANCE := 0.20
const REVOLT_GUARDED := 0.12
const REVOLT_PACIFIED := 0.02
const REVOLT_GRACE := 2
const REBEL_SHARE := 0.4
## Pacifying a destroyed nation's land (GDD §36, M18f-b2a): REVOLT_PACIFIED until a vassal king is
## crowned there, then PACIFY_STEP less a turn for PACIFY_TURNS turns (2% → 1%), minus
## VASSAL_COMMAND_CUT per point of the king's own Thống suất (never below 0).
const PACIFY_STEP := 0.002
const PACIFY_TURNS := 5
const VASSAL_COMMAND_CUT := 0.0005
## A vassal's soldiers guarding every town of its land: VASSAL_GUARD_BASE + VASSAL_GUARD_PER_MIGHT
## per point of the king's own Võ lực (items go back to us when crowned).
const VASSAL_GUARD_BASE := 40
const VASSAL_GUARD_PER_MIGHT := 5
## Tribute a turn: TRIBUTE_BASIC_PER_STAR × the king's stars of food, wood and stone; from
## TRIBUTE_RARE_FROM stars also TRIBUTE_RARE_PER_STAR × (stars − TRIBUTE_RARE_FROM + 1) of ore,
## hardwood and horses (4★ 2, 5★ 4, 6★ 6).
const TRIBUTE_BASIC_PER_STAR := 5
const TRIBUTE_BASIC: Array[StringName] = [&"food", &"wood", &"stone"]
const TRIBUTE_RARE_FROM := 4
const TRIBUTE_RARE_PER_STAR := 2
const TRIBUTE_RARE: Array[StringName] = [&"ore", &"hardwood", &"horses"]
## A weak neighbor asking to submit (GDD §38, M18f-b2c): at most SUBMIT_MAX_TOWNS towns, power at
## most SUBMIT_POWER_SHARE of ours, bordering our land; SUBMIT_CHANCE + SUBMIT_PER_DIPLOMACY per
## point of the Ngoại giao post holder a turn; refused, it asks again SUBMIT_REFUSE_WAIT turns later.
const SUBMIT_MAX_TOWNS := 2
const SUBMIT_POWER_SHARE := 0.5
const SUBMIT_CHANCE := 0.2
const SUBMIT_PER_DIPLOMACY := 0.02
const SUBMIT_REFUSE_WAIT := 5
## The same with the tide on our side: TIDE_TOWNS towns, ours and our vassals'.
const TIDE_TOWNS := 23
const TIDE_MAX_TOWNS := 5
const TIDE_POWER_SHARE := 1.0
const TIDE_CHANCE := 0.2
## A submitted nation's king: the stars of its nation's generals + this.
const SUBMIT_KING_STARS := 0
## Loyalty of a vassal (0..LOYALTY_MAX; a nation that bowed to us starts at LOYALTY_START,
## a king we crowned with the loyalty they had as our general, M27d; at 0 it breaks away).
const LOYALTY_START := 50
const LOYALTY_MAX := 100
const LOYALTY_STRONGER := -5
const LOYALTY_TOWN_LOST := -10
const LOYALTY_CAPITAL_LOST := -20
const LOYALTY_WIN := 3
const LOYALTY_VISIT := 10
## Loyalty at or under this shows as a warning.
const LOYALTY_LOW := 20
## The relation with us of a nation breaking away.
const BREAKAWAY_MEMORY := -30.0


class Town:
	extends RefCounted
	var id: int
	var name: String
	## The nation the town belonged to at the start (PLAYER for the kingdom's region).
	var nation: StringName
	var owner: StringName
	var garrison := 0
	var max_garrison := 0
	var captured_turn := -100
	## The fortress level (M31b, SiegeSimulator); our own capital's is the main castle's (fort_level).
	var fort := 1

	func is_capital() -> bool:
		return RealmMap.is_capital(id)

	## Taken from a nation (not one of the kingdom's own towns).
	func is_captured() -> bool:
		return owner == PLAYER and nation != PLAYER


## M27d (GDD §53d). Two vassals both below PLOT_BELOW loyalty (and not watched) plot together: each
## turn PLOT_CHANCE that they rise at once, whatever loyalty they have left.
const PLOT_BELOW := 25
const PLOT_CHANCE := 0.15
## Years of service: a vassal reaches the next rank after SERVICE_RANKS turns: more tribute, larger
## armies, its nation's gift to our kingdom (PERKS) and RANK_LOYALTY.
const SERVICE_RANKS: Array[int] = [5, 15, 30]
const RANK_NAMES: Array[String] = ["Tân phiên", "Phiên thần", "Phên dậu", "Trụ cột"]
const RANK_TRIBUTE: Array[float] = [1.0, 1.25, 1.5, 2.0]
const RANK_ARMY: Array[float] = [1.0, 1.1, 1.2, 1.3]
const RANK_LOYALTY := 5
## nation id -> [KingdomState.modifier effect, its value at ranks 1–3, its text].
const PERKS: Dictionary[StringName, Array] = {
	&"xich_viem": [&"melee", [0.02, 0.04, 0.06], "tấn công cận chiến của quân ta"],
	&"bac_mac": [&"charge", [0.05, 0.1, 0.15], "xung kích của quân ta"],
	&"thuong_lan": [&"bow", [0.03, 0.06, 0.1], "sát thương cung nỏ của quân ta"],
	&"hoang_tho": [&"gun", [0.04, 0.08, 0.12], "sát thương hỏa khí của quân ta"],
	&"tu_van": [&"morale", [1.0, 2.0, 3.0], "nhuệ khí của quân ta"],
	&"thanh_khau": [&"defense", [0.02, 0.04, 0.06], "phòng thủ của quân ta"],
	&"hac_phong": [&"replenish", [0.05, 0.1, 0.15], "tốc độ bổ sung quân"],
	&"bach_ngoc": [&"attack", [0.01, 0.02, 0.04], "mọi sát thương của quân ta"],
}
## The reach of our own rule: captured towns outside a vassal's land beyond DIRECT_LIMIT cost every
## one of them DIRECT_YIELD of its yield (at most DIRECT_YIELD_MOST) and add DIRECT_REVOLT to its
## revolt chance, each.
const DIRECT_LIMIT := 8
const DIRECT_YIELD := 0.05
const DIRECT_YIELD_MOST := 0.5
const DIRECT_REVOLT := 0.003
## A nation at war with a neighbor PROTECT_RATIO times its strength, weaker than us and next to our
## side, asks for our protection: PROTECT_CHANCE + PROTECT_PER_DIPLOMACY per point of the Ngoại
## giao post a turn.
const PROTECT_RATIO := 1.5
const PROTECT_CHANCE := 0.1
const PROTECT_PER_DIPLOMACY := 0.01


class Nation:
	extends RefCounted
	var id: StringName
	var name: String
	var region: int
	var color: Color
	var destroyed := false
	## The vassal king ruling its land for us once it is destroyed (GDD §36), else null; crowned on
	## `vassal_turn`.
	var vassal: General = null
	var vassal_turn := 0
	## A living nation that asked to be our vassal (GDD §38): keeps its towns, follows our wars, pays
	## tribute; `loyalty` 0 → it breaks away. `submit_after`: it may ask again from this turn.
	var submitted := false
	var loyalty := 0
	var submit_after := 0
	## M27d: the king's character (VassalCouncil.Temper), turns served as our vassal, turns the
	## tribute is let off (`relief`, its share) and turns it is watched (cannot plot).
	var temper := 0
	var service := 0
	var relief_turns := 0
	var relief := 0.0
	var watched := 0
	## We may demand its submission again from this turn.
	var demand_after := 0

	## 0–3 (RANK_NAMES).
	func rank() -> int:
		var result := 0
		for turns in SERVICE_RANKS:
			result += int(service >= turns)
		return result

	func capital() -> int:
		return RealmMap.town_id(region, RealmMap.CAPITAL)

	func distance() -> int:
		return RealmMap.region_distance(region)


class Force:
	extends RefCounted
	var general: General
	## The strategist (quân sư, M20g): their stratagems, passive and Mưu lược work in this army's
	## battles; away from any post while they follow it. null = none.
	var advisor: Advisor
	var squads: Array[Army.Squad] = []
	var town := HOME_CAPITAL
	## The standing order: &"" (none), MOVE / SIEGE / MARCH `target`, HOME (to the capital) or HOLD.
	var order: StringName = &""
	var target := -1
	## The turn the order was given (a siege is fought on a later turn's start).
	var order_turn := 0
	## The enemy army an INTERCEPT order is against (NationArmy.id), else -1.
	var army := -1
	## Index in FLAG_COLORS (also shown as number flag + 1).
	var flag := 0

	func has_order() -> bool:
		return order != &""

	func soldiers() -> int:
		var total := 0
		for squad in squads:
			total += squad.soldiers
		return total


var active := false
var towns: Array[Town] = []
var nations: Dictionary[StringName, Nation] = {}
var forces: Array[Force] = []
## The nations' armies, their treasuries (nation id -> points) and the next army id.
var armies: Array[NationArmy] = []
var treasury: Dictionary[StringName, float] = {}
var next_army_id := 1
## Attacks on towns of ours waiting for the start of the turn: [{"town", "armies": [army ids]}]
## (end_turn → create_enemy_attack / finish_enemy_attack, first one first); saved.
var pending_attacks: Array[Dictionary] = []
## The nations act at the end of a turn (tests turn it off to keep the map still).
var ai_enabled := true
## National policies' burdens (Policies, M21d; set by KingdomState): the nations' armies and
## garrisons regrow this much faster, captured towns revolt this much more often.
var enemy_regen := 0.0
var unrest := 0.0
## Oán than lasted too long (M21g): this end of turn one captured town revolts for certain. Not saved.
var forced_revolt := false
## The revolt waiting to be fought at the start of the turn: {"town", "rebels"} (end_turn →
## create_revolt / finish_revolt); saved.
var pending_revolt := {}
## Town id -> the turn the player sees a battle or revolt there (note_battle): the realm map shows
## it burning that turn (M22c); saved.
var battles: Dictionary[int, int] = {}
var rng := RandomNumberGenerator.new()
## Pacts and relations between the kingdom and the nations (GDD §37, M18f-b2b).
var diplomacy := RealmDiplomacy.new()
## The nation asking to submit at the start of the turn (GDD §38), &"" for none; saved.
var pending_submission: StringName = &""
## The strong nation a pending submission asks protection from (M27d), &"" for none; saved.
var pending_protection: StringName = &""
## The player has been told about the tide (has_tide).
var tide_known := false
## The turn, for what grows with time (militia_soldiers).
var now := 0
## The vassals' council (M27d, GDD §53d).
var council := VassalCouncil.new()
## Disasters, contested thrones and the tournament (M27e, GDD §53e).
var events := RealmEvents.new()


## Starts the phase: the nations take shuffled regions, every town gets its name and garrison.
func start(state: KingdomState) -> void:
	active = true
	now = state.turn
	tide_known = false
	towns.clear()
	nations.clear()
	forces.clear()
	armies.clear()
	treasury.clear()
	pending_attacks.clear()
	battles.clear()
	next_army_id = 1
	var ids: Array = RealmMap.NATIONS.map(func(data: Dictionary) -> StringName: return data.id)
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: StringName = ids[i]
		ids[i] = ids[j]
		ids[j] = swap
	for i in ids.size():
		var data := RealmMap.nation_data(ids[i])
		var nation := Nation.new()
		nation.id = ids[i]
		nation.name = data.name
		nation.region = i + 1
		nation.color = RealmMap.nation_color(nation.id, state.player_color)
		nations[nation.id] = nation
	var home_names := _home_names(state)
	for id in RealmMap.TOWN_COUNT:
		var town := Town.new()
		town.id = id
		var region := RealmMap.region_of(id)
		if region == RealmMap.HOME_REGION:
			town.nation = PLAYER
			town.owner = PLAYER
			town.name = state.kingdom_name if town.is_capital() else home_names[_ring_index(id)]
		else:
			var nation := nation_in(region)
			town.nation = nation.id
			town.owner = nation.id
			town.name = town_name(nation.id, id)
			town.max_garrison = garrison_for(id, state.wars.enemy_scale)
			town.garrison = town.max_garrison
		town.fort = fort_for(id)
		towns.append(town)
	for nation in RealmWar.live_nations(self):
		for i in RealmWar.start_armies(state.difficulty):
			RealmWar.raise_army(self, state, nation)
	diplomacy.start(self, state)
	events.start(state.turn)


## The four non-capital slots in order (N, W, E, S) → 0..3.
static func _ring_index(town: int) -> int:
	var slot := RealmMap.slot_of(town)
	return slot if slot < RealmMap.CAPITAL else slot - 1


## The kingdom's other four towns are named after the strongest clans it united.
static func _home_names(state: KingdomState) -> Array[String]:
	var clans: Array = state.diplomacy.clans.values()
	clans.sort_custom(func(a, b) -> bool: return a.data.military_strength > b.data.military_strength)
	var names: Array[String] = []
	for clan in clans.slice(0, 4):
		names.append(clan.data.display_name)
	while names.size() < 4:
		names.append("Trấn %d" % (names.size() + 1))
	return names


static func town_name(nation_id: StringName, town: int) -> String:
	var data := RealmMap.nation_data(nation_id)
	return data.capital if RealmMap.is_capital(town) else data.towns[_ring_index(town)]


## A town's fortress at the start: stronger the farther from home, capitals CAPITAL_FORT more.
static func fort_for(town: int) -> int:
	return clampi(RealmMap.region_distance(RealmMap.region_of(town)), 1, 3) + (CAPITAL_FORT if RealmMap.is_capital(town) else 0)


## The fortress level our attackers or the enemy's meet at `town` now.
func fort_level(town: Town, castle_level: int) -> int:
	return castle_level if town.id == HOME_CAPITAL and town.owner == PLAYER else town.fort


static func garrison_for(town: int, scale: float) -> int:
	var distance := mini(RealmMap.region_distance(RealmMap.region_of(town)), GARRISON_BY_DISTANCE.size() - 1)
	var base := GARRISON_BY_DISTANCE[distance] * (1.0 + (scale - 1.0) * GARRISON_SCALE)
	return roundi(base * (CAPITAL_GARRISON if RealmMap.is_capital(town) else 1.0))


func nation_in(region: int) -> Nation:
	for nation in nations.values():
		if nation.region == region:
			return nation
	return null


func owner_color(town: Town, player_color: Color) -> Color:
	return player_color if town.owner == PLAYER else nations[town.owner].color


func owner_name(town: Town, kingdom_name: String) -> String:
	return kingdom_name if town.owner == PLAYER else nations[town.owner].name


## The rebels and the horde: no nation of the map, at war with everyone, no throne, no treaties.
static func is_outsider(id: StringName) -> bool:
	return id == REBELS or id == HORDE


## The rebels or the horde as a nation (made the first time one is needed).
func outsider(id: StringName) -> Nation:
	if not nations.has(id):
		var nation := Nation.new()
		nation.id = id
		nation.name = OUTSIDER_NAMES[id]
		nation.region = -1
		nation.color = OUTSIDER_COLORS[id]
		nations[id] = nation
	return nations[id]


func _rebels() -> Nation:
	return outsider(REBELS)


func captured_towns() -> Array[Town]:
	return towns.filter(func(town: Town) -> bool: return town.is_captured())


func count_owned(owner: StringName) -> int:
	return towns.filter(func(town: Town) -> bool: return town.owner == owner).size()


func forces_at(town: int) -> Array[Force]:
	return forces.filter(func(force: Force) -> bool: return force.town == town)


func armies_at(town: int) -> Array[NationArmy]:
	return armies.filter(func(army: NationArmy) -> bool: return army.town == town)


func armies_of(nation_id: StringName) -> Array[NationArmy]:
	return armies.filter(func(army: NationArmy) -> bool: return army.nation == nation_id)


func army_by_id(id: int) -> NationArmy:
	for army in armies:
		if army.id == id:
			return army
	return null


## Enemy armies whose announced attack is on `town`.
func armies_targeting(town: int) -> Array[NationArmy]:
	return armies.filter(func(army: NationArmy) -> bool: return army.target == town)


## The army is gone (beaten): it leaves the map and any attack waiting for it.
func remove_army(army: NationArmy) -> void:
	armies.erase(army)
	for entry in pending_attacks:
		entry.armies.erase(army.id)
	pending_attacks.assign(pending_attacks.filter(func(entry: Dictionary) -> bool: return not entry.armies.is_empty()))


## Takes `lost` soldiers from an enemy town's garrison and its owner's armies there, in proportion.
func spread_town_losses(town: Town, lost: int) -> void:
	var here := armies_at(town.id)
	var total := town.garrison
	for army in here:
		total += army.soldiers
	if total <= 0:
		return
	town.garrison = maxi(0, town.garrison - roundi(float(lost) * town.garrison / total))
	for army in here:
		army.soldiers = maxi(0, army.soldiers - roundi(float(lost) * army.soldiers / total))
		if army.soldiers <= 0:
			remove_army(army)


## Soldiers defending an enemy town: its garrison and its owner's armies in it; on a town of ours
## the vassal's guard and armies there.
func town_soldiers(town: Town) -> int:
	var total := town.garrison + vassal_guard(town)
	for army in armies_at(town.id):
		total += army.soldiers
	return total


# --- Armies -------------------------------------------------------------------------------

func check_form(state: KingdomState, general: General, squads: Array[Army.Squad]) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if general == null:
		return Result.NO_GENERAL
	if not state.generals.generals.has(general) or not general.is_ready():
		return Result.GENERAL_BUSY
	return _check_squads(state, general, squads, null)


func _check_squads(state: KingdomState, general: General, squads: Array[Army.Squad], force: Force) -> Result:
	if squads.is_empty():
		return Result.NO_SQUADS
	if general != null and squads.size() > Army.corps_size(general):
		return Result.TOO_MANY_SQUADS
	for squad in squads:
		if not state.army.squads.has(squad) or (squad.away and (force == null or not force.squads.has(squad))):
			return Result.SQUAD_BUSY
	return Result.OK


## A new army at the kingdom's capital. Nothing changes unless check_form is OK.
func form(state: KingdomState, general: General, squads: Array[Army.Squad]) -> Result:
	var result := check_form(state, general, squads)
	if result != Result.OK:
		return result
	var force := Force.new()
	force.general = general
	force.flag = free_flag()
	forces.append(force)
	_set_away(general, true, "dẫn đạo quân")
	_assign_squads(state, force, squads)
	state.generals.changed.emit()
	return Result.OK


## The first flag color no army uses.
func free_flag() -> int:
	var used := {}
	for force in forces:
		used[force.flag] = true
	for i in FLAG_COLORS.size():
		if not used.has(i):
			return i
	return forces.size() % FLAG_COLORS.size()


static func flag_color(force: Force) -> Color:
	return FLAG_COLORS[posmod(force.flag, FLAG_COLORS.size())]


## Changes the squads of an army standing at the kingdom's capital.
func check_regroup(state: KingdomState, force: Force, squads: Array[Army.Squad]) -> Result:
	if force.town != HOME_CAPITAL:
		return Result.NOT_AT_CAPITAL
	return _check_squads(state, force.general, squads, force)


func regroup(state: KingdomState, force: Force, squads: Array[Army.Squad]) -> Result:
	var result := check_regroup(state, force, squads)
	if result == Result.OK:
		_assign_squads(state, force, squads)
	return result


func _assign_squads(state: KingdomState, force: Force, squads: Array[Army.Squad]) -> void:
	for squad in force.squads:
		_set_away(squad, false)
		squad.force = null
	force.squads.assign(squads)
	for squad in squads:
		_set_away(squad, true, "theo đạo quân %s" % force.general.name)
		squad.force = force
	state.army.changed.emit()


## Sends the army's squads and general home (at the capital only, unless `anywhere`).
func disband(state: KingdomState, force: Force, anywhere: bool = false) -> Result:
	if not anywhere and force.town != HOME_CAPITAL:
		return Result.NOT_AT_CAPITAL
	for squad in force.squads:
		_set_away(squad, false)
		squad.force = null
	if force.general != null:
		_set_away(force.general, false)
	if force.advisor != null:
		_set_away(force.advisor, false)
		force.advisor = null
		state.advisors.changed.emit()
	forces.erase(force)
	state.army.changed.emit()
	state.generals.changed.emit()
	return Result.OK


# --- Strategists (M20g, GDD §46.5) -------------------------------------------------------------

## The army `advisor` follows, or null.
func strategist_of(advisor: Advisor) -> Force:
	for force in forces:
		if force.advisor == advisor:
			return force
	return null


## Whether `advisor` may follow `force`: at the kingdom's capital, a ready advisor of the kingdom
## (wounded, away on other duty or following another army: ADVISOR_BUSY).
func check_strategist(state: KingdomState, force: Force, advisor: Advisor) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if not state.advisors.advisors.has(advisor):
		return Result.NO_ADVISOR
	if force.town != HOME_CAPITAL:
		return Result.NOT_AT_CAPITAL
	if force.advisor == advisor:
		return Result.OK
	if advisor.away or advisor.wounded_turns > 0:
		return Result.ADVISOR_BUSY
	return Result.OK


## `advisor` leaves their post and follows `force` (the army's old strategist comes home).
## Nothing changes unless check_strategist is OK.
func set_strategist(state: KingdomState, force: Force, advisor: Advisor) -> Result:
	var result := check_strategist(state, force, advisor)
	if result != Result.OK or force.advisor == advisor:
		return result
	if force.advisor != null:
		_set_away(force.advisor, false)
	force.advisor = advisor
	advisor.post = Advisor.NO_POST
	_set_away(advisor, true, strategist_duty(force))
	state.advisors.changed.emit()
	return Result.OK


## The strategist of an army at the capital comes home (no post until given one).
func check_recall_strategist(force: Force) -> Result:
	if force.advisor == null:
		return Result.NO_ADVISOR
	return Result.OK if force.town == HOME_CAPITAL else Result.NOT_AT_CAPITAL


func recall_strategist(state: KingdomState, force: Force) -> Result:
	var result := check_recall_strategist(force)
	if result == Result.OK:
		_set_away(force.advisor, false)
		force.advisor = null
		state.advisors.changed.emit()
	return result


static func strategist_duty(force: Force) -> String:
	return "quân sư đạo quân %s" % force.general.name if force.general != null else "quân sư"


## The strategist of `force` after a battle (Advisors.after_battle_of): XP, maybe wounded (they
## stay with the army; a wounded strategist does not help until healed).
func _advisor_after(state: KingdomState, force: Force, record: BattleRecord, side: int) -> Dictionary:
	if force == null or force.advisor == null or record.sides[side].advisor_name != force.advisor.name:
		return {"name": "", "fate": &"none", "xp": 0, "levels": 0}
	return state.advisors.after_battle_of(force.advisor, record, side)


static func _set_away(who: Object, away: bool, duty: String = "") -> void:
	who.away = away
	who.duty = duty if away else ""


## Marching to a neighboring town of the kingdom (enemy towns are taken by check_siege).
func check_move(force: Force, town: int) -> Result:
	var basic := _check_step(force, town)
	if basic != Result.OK:
		return basic
	return Result.OK if is_friendly(towns[town]) else Result.ENEMY_TOWN


## Ours, or a submitted vassal's: our armies march through it and rest there (M30c), so a vassal's land
## never shuts us in.
func is_friendly(town: Town) -> bool:
	return town.owner == PLAYER or (nations.has(town.owner) and nations[town.owner].submitted)


## Our armies in a town that is friendly no more fall back.
func _leave_lost_towns() -> void:
	for force in forces:
		if not is_friendly(towns[force.town]):
			force.town = _fallback(force.town)
			_set_order(force, &"", -1, 0)


func _check_step(force: Force, town: int) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if not RealmMap.are_neighbors(force.town, town):
		return Result.NOT_NEIGHBOR
	if events.road_cut(force.town, town):
		return Result.ROAD_FLOODED
	return Result.OK


## Orders the army to `town`: a march to a town of ours, a siege of an enemy one. Replaces any
## order it had; nothing happens until the turn ends (GDD §34).
func order(force: Force, town: int, turn: int) -> Result:
	var result := check_move(force, town)
	if result == Result.ENEMY_TOWN:
		result = check_siege(force, town)
		if result == Result.OK:
			_set_order(force, SIEGE, town, turn)
		return result
	if result == Result.OK:
		_set_order(force, MOVE, town, turn)
	return result


## Orders the army home to the capital, one road a turn through towns of ours.
func check_home(force: Force) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if force.town == HOME_CAPITAL:
		return Result.ALREADY_HOME
	return Result.OK if not route(force.town, HOME_CAPITAL).is_empty() else Result.NO_ROUTE


func order_home(force: Force, turn: int) -> Result:
	var result := check_home(force)
	if result == Result.OK:
		_set_order(force, HOME, HOME_CAPITAL, turn)
	return result


## A march to a town farther away: one road a turn through friendly land (M30d).
func check_march(force: Force, town: int) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if force.town == town or _beside_enemy(force.town, town):
		return Result.ALREADY_THERE
	return Result.OK if not march_path(force.town, town).is_empty() else Result.NO_ROUTE


func order_march(force: Force, town: int, turn: int) -> Result:
	var result := check_march(force, town)
	if result == Result.OK:
		_set_order(force, MARCH, town, turn)
	return result


func order_hold(force: Force, turn: int) -> void:
	_set_order(force, HOLD, force.town, turn)


## The towns an army walks from `from` toward `to`: all the way to a friendly town, up to the nearest
## friendly town next to an enemy one. Empty when it is there already or no way is open.
func march_path(from: int, to: int) -> Array[int]:
	if is_friendly(towns[to]):
		return route(from, to)
	var best: Array[int] = []
	if _beside_enemy(from, to):
		return best
	for id in events.open_neighbors(to):
		if is_friendly(towns[id]):
			var path := route(from, id)
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
	return best


func _beside_enemy(from: int, to: int) -> bool:
	return not is_friendly(towns[to]) and RealmMap.are_neighbors(from, to)


func cancel_order(force: Force) -> Result:
	if not force.has_order():
		return Result.NO_ORDER
	_set_order(force, &"", -1, 0)
	return Result.OK


func _set_order(force: Force, kind: StringName, town: int, turn: int) -> void:
	force.order = kind
	force.target = town
	force.order_turn = turn
	force.army = -1


## The shortest way from `from` to `to` along roads through towns of ours (both ends excluded
## from the check of `from`): the towns to walk, `to` last; empty when there is none.
func route(from: int, to: int) -> Array[int]:
	var came_from := {from: -1}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var town: int = queue.pop_front()
		if town == to:
			var path: Array[int] = []
			while town != from:
				path.push_front(town)
				town = came_from[town]
			return path
		for next in events.open_neighbors(town):
			if not came_from.has(next) and is_friendly(towns[next]):
				came_from[next] = town
				queue.append(next)
	return []


## The town the army's order takes it to next (-1 without one): the target, or the next step of a long way.
func next_town(force: Force) -> int:
	match force.order:
		MOVE, SIEGE:
			return force.target
		HOME:
			var path := route(force.town, HOME_CAPITAL)
			return path[0] if not path.is_empty() else -1
		MARCH:
			var way := march_path(force.town, force.target)
			return way[0] if not way.is_empty() else -1
	return -1


## Armies whose siege is due at the start of `turn` (ordered on an earlier turn).
func due_sieges(turn: int) -> Array[Force]:
	var result: Array[Force] = []
	for force in forces:
		if force.order == SIEGE and force.order_turn < turn:
			result.append(force)
	return result


## The due sieges grouped by their town: armies ordered against the same town fight it together.
## [[Force, …], …] in the order of the first army of each group.
func due_siege_groups(turn: int) -> Array[Array]:
	var groups: Array[Array] = []
	var by_town := {}
	for force in due_sieges(turn):
		if not by_town.has(force.target):
			by_town[force.target] = groups.size()
			groups.append([])
		groups[by_town[force.target]].append(force)
	return groups


## Every army with a siege order against `town` (due or not).
func besiegers(town: int) -> Array[Force]:
	return forces.filter(func(force: Force) -> bool: return force.order == SIEGE and force.target == town)


## The army whose general leads a joint siege: the most stars, then the most soldiers.
static func leader_of(group: Array) -> Force:
	var best: Force = null
	for force: Force in group:
		if force.general == null:
			continue
		if best == null or force.general.stars > best.general.stars \
				or (force.general.stars == best.general.stars and force.soldiers() > best.soldiers()):
			best = force
	return best


func check_siege(force: Force, town: int) -> Result:
	var basic := _check_step(force, town)
	if basic != Result.OK:
		return basic
	if towns[town].owner == PLAYER:
		return Result.OWN_TOWN
	if not diplomacy.at_war(PLAYER, towns[town].owner):
		return Result.NOT_AT_WAR
	if events.truce_with(towns[town].owner):
		return Result.TRUCE
	if force.general == null or force.general.wounded_turns > 0:
		return Result.GENERAL_WOUNDED
	return Result.OK


## The siege battle: the armies of `group` attack the town's garrison behind its walls, led by
## leader_of(group). Null unless check_siege is OK for every one of them.
func create_siege(state: KingdomState, group: Array, town_id: int) -> BattleSimulator:
	if group.is_empty():
		return null
	for force: Force in group:
		if check_siege(force, town_id) != Result.OK:
			return null
	var town := towns[town_id]
	var attackers := group_side(state, group)
	var defenders := BattleSide.new("%s (%s)" % [town.name, nations[town.owner].name])
	defenders.color = nations[town.owner].color
	add_nation_units(defenders, nations[town.owner], town_soldiers(town), state)
	RealmWar.drill(self, state, defenders, armies_at(town.id), town_soldiers(town))
	var guard := RealmWar.leader_of(armies_at(town.id))
	if guard != null:
		state.generals.lead_officer(defenders, guard.general, true)
	var level := fort_level(town, state.castle_level)
	var holds := holds_wall(attackers.start_total(), defenders.start_total(), rng.randf())
	var simulator: BattleSimulator = SiegeSimulator.new(attackers, defenders, rng.randi(), level) if holds \
			else BattleSimulator.new(attackers, defenders, rng.randi())
	simulator.record.siege = {"style": town.nation, "capital": town.is_capital(), "level": level, "sally": not holds,
			"color": nations[town.owner].color}
	return state.place_battle(simulator, BattleField.Terrain.PLAIN if holds else town_terrain(town.id))


## Whether a town's defenders stay behind their wall (GDD §58b) or come out: the more we are, the more
## they stay. `roll` 0 … 1.
static func holds_wall(ours: int, theirs: int, roll: float) -> bool:
	var share := float(ours) / maxi(1, ours + theirs)
	for step in HOLD_CHANCES:
		if share >= step[0]:
			return roll < step[1]
	return false


## The army as a battle side, led by its general.
func force_side(state: KingdomState, force: Force) -> BattleSide:
	return group_side(state, [force])


## One battle side for several armies together: every squad, blessed once, led by the leader's general.
func group_side(state: KingdomState, group: Array) -> BattleSide:
	var leader := leader_of(group)
	var title := "Đạo quân %s" % leader.general.name if leader != null and leader.general != null else state.kingdom_name
	if group.size() > 1:
		title = "Liên quân %d đạo" % group.size()
	var side := BattleSide.new(title)
	side.color = state.player_color
	for force: Force in group:
		for squad in force.squads:
			side.add_unit(state.units[squad.unit_id], squad.soldiers, squad)
	state.bless_army(side)
	if leader != null and leader.general != null and leader.general.wounded_turns <= 0:
		state.generals.lead_officer(side, leader.general)
	# The leading army's strategist (M20g) works like the Quân sự post.
	if leader != null and leader.advisor != null and leader.advisor.wounded_turns <= 0:
		state.advisors.assist_officer(side, leader.advisor, leader.advisor.power_for(&"military"),
				state.advisors.officer_effect(leader.advisor, &"military", &"stratagem"))
	return side


## The nation's soldiers: half its own favored units, half the usual ones of its strength.
func add_nation_units(side: BattleSide, nation: Nation, soldiers: int, state: KingdomState) -> void:
	if nation.id == REBELS:
		_add_rebels(side, soldiers, state)
		return
	if nation.id == HORDE:
		var total := 0.0
		for unit_id in Hordes.UNITS:
			total += Hordes.UNITS[unit_id]
		var shares := {}
		for unit_id in Hordes.UNITS:
			shares[unit_id] = Hordes.UNITS[unit_id] / total
		_add_weighted(side, shares, soldiers, state)
		return
	var tier := clampi(nation.distance(), 1, ClanLayout.ARMY_TIERS.size() - 1)
	var data := RealmMap.nation_data(nation.id)
	var weights := {}
	var usual: Dictionary = ClanLayout.ARMY_TIERS[tier]
	var special: Dictionary = data.special[clampi(nation.distance() - 1, 0, data.special.size() - 1)]
	for pair in [[usual, 0.5], [special, 0.5]]:
		var table: Dictionary = pair[0]
		var total := 0.0
		for unit_id in table:
			total += table[unit_id]
		for unit_id in table:
			weights[StringName(unit_id)] = weights.get(StringName(unit_id), 0.0) + table[unit_id] / total * pair[1]
	_add_weighted(side, weights, soldiers, state)


## Rebels: peasants and the weakest clan troops.
static func _add_rebels(side: BattleSide, soldiers: int, state: KingdomState) -> void:
	var weights := {}
	var table: Dictionary = ClanLayout.ARMY_TIERS[1]
	var total := 0.0
	for unit_id in table:
		total += table[unit_id]
	for unit_id in table:
		weights[StringName(unit_id)] = table[unit_id] / total * 0.5
	for unit_id in MILITIA_UNITS:
		weights[unit_id] = weights.get(unit_id, 0.0) + MILITIA_UNITS[unit_id] / MILITIA_UNITS.size() * 0.5
	_add_weighted(side, weights, soldiers, state)


static func _add_weighted(side: BattleSide, weights: Dictionary, soldiers: int, state: KingdomState) -> void:
	var ids := weights.keys()
	var remaining := soldiers
	var shares: Array = []
	for i in ids.size():
		var unit: UnitData = state.units.get(ids[i])
		if unit == null:
			continue
		var share := remaining if i == ids.size() - 1 else mini(remaining, roundi(soldiers * weights[ids[i]]))
		remaining -= share
		shares.append([unit, share])
	# At most Wars.MAX_ENEMY_UNITS units, bigger squads for a big army (the battle's cost).
	state.wars.add_squads(side, shares)


## The walls: every defender (lent or not) fights better and holds longer.
static func man_walls(side: BattleSide, town: Town) -> void:
	for unit in side.units:
		unit.defense_mult += wall_defense(town)
		unit.morale += HOME_WALL_MORALE if town.id == HOME_CAPITAL else (CAPITAL_WALL_MORALE if town.is_capital() else WALL_MORALE)


## The defense multiplier `town`'s walls add: our own capital most, then capitals, then towns.
static func wall_defense(town: Town) -> float:
	if town.id == HOME_CAPITAL:
		return HOME_WALL_DEFENSE
	return CAPITAL_WALL_DEFENSE if town.is_capital() else WALL_DEFENSE


## The kingdom's squads in no army and on no mission: they guard the capital (GDD §40).
static func home_squads(state: KingdomState) -> Array[Army.Squad]:
	var result: Array[Army.Squad] = []
	for squad in state.army.squads:
		if not squad.away and squad.soldiers > 0:
			result.append(squad)
	return result


## Applies a finished siege by the armies of `group`. Returns BattleOutcome.apply_to_army's report
## plus {"record", "won", "town", "enemy_lost", "general" (the leader's Generals.after_battle_of),
## "loot", "destroyed" (nation id or &""), "gained": town ids handed over with a destroyed nation,
## "disbanded": armies that broke up, "armies": how many fought}. Won: every army moves in.
func finish_siege(state: KingdomState, group: Array, town_id: int, record: BattleRecord) -> Dictionary:
	note_battle(town_id, state, false)
	var town := towns[town_id]
	var won := record.winner == BattleRecord.ATTACKER
	state.record_battle(record, BattleRecord.ATTACKER)
	var result := BattleOutcome.apply_to_army(state.army, record, BattleRecord.ATTACKER, false,
			state.building_effect(&"retreat_keep"))
	# Once: a general killed here leaves the army, which would change the leader.
	var leader := leader_of(group)
	var general := _general_after(state, leader, record, BattleRecord.ATTACKER)
	var advisor := _advisor_after(state, leader, record, BattleRecord.ATTACKER)
	var enemy_general := _enemy_general_after(state, RealmWar.leader_of(armies_at(town_id)), record,
			BattleRecord.DEFENDER)
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER)
	var loot: Dictionary[StringName, int] = {}
	var destroyed: StringName = &""
	var gained: Array[int] = []
	var holdouts: Array[int] = []
	var spoils: Dictionary[StringName, int] = {}
	diplomacy.note_player_attack(self, town.owner)
	if not won:
		spread_town_losses(town, enemy_lost)
		RealmWar.note_win(self, armies_at(town_id))
	else:
		var old_owner := town.owner
		if old_owner == HORDE:
			spoils = Hordes.spoils(state, armies_at(town_id).size())
		for army in armies_at(town_id):
			remove_army(army)
		diplomacy.note_capture(PLAYER, old_owner, state.turn)
		loot = capture(state, town)
		state.game_stats.add("towns_taken")
		state.note_deed(&"town_taken")
		change_loyalty(LOYALTY_WIN)
		if town.is_capital() and old_owner != PLAYER and not is_outsider(old_owner) \
				and nations[old_owner].capital() == town_id:
			destroyed = old_owner
			gained = destroy_nation(state, old_owner, holdouts)
		if old_owner == HORDE:
			events.hordes.note_freed(self, town_id)
	var disbanded := 0
	for force: Force in group:
		_drop_lost_squads(state, force)
		_set_order(force, &"", -1, 0)
		if won:
			force.town = town_id
		if force.squads.is_empty() or force.general == null:
			disband(state, force, true)
			disbanded += 1
	result.merge({"record": record, "won": won, "town": town_id, "enemy_lost": enemy_lost, "general": general, "advisor": advisor,
			"enemy_general": enemy_general, "spoils": spoils, "seal_news": events.seal.sync(self),
			"loot": loot, "destroyed": destroyed, "gained": gained, "holdouts": holdouts, "disbanded": disbanded, "armies": group.size(),
			"item": state.equipment.roll_loot(true, state.stockpile) if won else {}})
	return result


## The general of `force` after a battle: Generals.after_battle_of; a dead general leaves the army.
func _general_after(state: KingdomState, force: Force, record: BattleRecord, side: int) -> Dictionary:
	if force == null or force.general == null:
		return {"name": "", "fate": &"none", "xp": 0, "levels": 0}
	state.generals.survival = state.building_effect(&"commander_survival")
	var general := force.general
	var result := state.generals.after_battle_of(general, record, side)
	if result.fate == &"dead":
		state.count_stat("commanders_lost")
		general.away = false
		general.duty = ""
		force.general = null
	return result


static func _drop_lost_squads(state: KingdomState, force: Force) -> void:
	force.squads.assign(force.squads.filter(func(squad: Army.Squad) -> bool: return state.army.squads.has(squad)))


## The town becomes the kingdom's: its garrison is gone and its loot taken. Returns the loot.
func capture(state: KingdomState, town: Town) -> Dictionary[StringName, int]:
	now = state.turn
	town.owner = PLAYER
	town.garrison = 0
	town.max_garrison = 0
	town.captured_turn = state.turn
	var loot: Dictionary[StringName, int] = {}
	for resource_id in CAPTURE_LOOT:
		loot[resource_id] = CAPTURE_LOOT[resource_id] * (CAPITAL_LOOT if town.is_capital() else 1)
	state.stockpile.add(loot)
	return loot


## The nation falls with its capital: its other towns are handed over, except the towns its
## armies stand in, which their soldiers hold as rebels (garrison = those soldiers); the armies
## break up. Returns the ids handed over; the rebel towns are appended to `holdouts`.
func destroy_nation(state: KingdomState, nation_id: StringName, holdouts: Array[int] = []) -> Array[int]:
	nations[nation_id].destroyed = true
	state.note_deed(&"nation_fallen")
	diplomacy.remove(nation_id)
	treasury.erase(nation_id)
	var left := {}
	for army in armies_of(nation_id):
		if towns[army.town].owner == nation_id:
			left[army.town] = left.get(army.town, 0) + army.soldiers
		remove_army(army)
	var gained: Array[int] = []
	for town in towns:
		if town.owner == nation_id and left.has(town.id):
			_rebels()
			town.owner = REBELS
			town.max_garrison = left[town.id]
			town.garrison = left[town.id]
			holdouts.append(town.id)
		elif town.owner == nation_id:
			town.owner = PLAYER
			town.garrison = 0
			town.max_garrison = 0
			town.captured_turn = state.turn
			gained.append(town.id)
	return gained


# --- What towns give ----------------------------------------------------------------------

func town_yield(town: Town) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if not town.is_captured():
		return result
	var factor := float(CAPITAL_YIELD if town.is_capital() else 1)
	if vassal_of(town) == null:
		factor *= 1.0 - minf(DIRECT_YIELD_MOST, DIRECT_YIELD * over_reach())
	factor *= events.yield_share(town.id)
	for resource_id in TOWN_YIELD:
		var amount := roundi(TOWN_YIELD[resource_id] * factor)
		if amount > 0:
			result[resource_id] = amount
	return result


func total_yield() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for town in captured_towns():
		Economy.add_into(total, town_yield(town))
	return total


## Captured towns we rule ourselves (no vassal over them, M27d).
func direct_towns() -> int:
	return captured_towns().filter(func(town: Town) -> bool: return vassal_of(town) == null).size()


func over_reach() -> int:
	return maxi(0, direct_towns() - DIRECT_LIMIT)


func squad_bonus() -> int:
	return TOWN_SQUADS * count_owned(PLAYER) if active else 0


func replenish_bonus() -> float:
	return TOWN_REPLENISH * captured_towns().size()


func militia_soldiers(town: Town) -> int:
	if not town.is_captured():
		return HOME_MILITIA
	return mini(MILITIA_MAX, MILITIA_BASE + MILITIA_GROWTH * maxi(0, now - town.captured_turn))


## The share of a squad's full size an army standing in `town_id` regains a turn, from the
## kingdom's own share `home_share` (0 on an enemy town).
func replenish_share(town_id: int, home_share: float) -> float:
	var town := towns[town_id]
	if not is_friendly(town) or home_share <= 0.0 or not events.recovers(town_id):
		return 0.0
	if town.is_capital():
		return minf(home_share, CAPITAL_REPLENISH_CAP)
	return minf(home_share * TOWN_REPLENISH_SHARE, TOWN_REPLENISH_CAP)


## Soldiers a squad of `full` soldiers regains a turn at `share` (rounded up, 0 at no share).
static func replenish_gain(full: int, share: float) -> int:
	return ceili(full * share) if share > 0.0 else 0


## The chance a turn that a captured town revolts (0 for our own towns and new conquests).
func revolt_chance(town: Town, turn: int) -> float:
	if not town.is_captured() or turn - town.captured_turn < REVOLT_GRACE:
		return 0.0
	if nations[town.nation].destroyed:
		var stretched := DIRECT_REVOLT * over_reach() if vassal_of(town) == null else 0.0
		return (pacified_chance(nations[town.nation], turn) + stretched) * (1.0 + unrest) * events.unrest_at(town.id) \
				* events.seal.unrest()
	return ((REVOLT_GUARDED if not forces_at(town.id).is_empty() else REVOLT_CHANCE) + DIRECT_REVOLT * over_reach()) \
			* (1.0 + unrest) * events.unrest_at(town.id) * events.seal.unrest()


func rebels_for(town: Town, scale: float) -> int:
	return maxi(REBEL_MIN, roundi(garrison_for(town.id, scale) * REBEL_SHARE))


# --- Vassals (GDD §36, M18f-b2a) ------------------------------------------------------------

## The chance a turn that a town of the destroyed `nation` revolts: REVOLT_PACIFIED without a
## vassal, falling PACIFY_STEP a turn after the crowning, minus the king's command.
func pacified_chance(nation: Nation, turn: int) -> float:
	if nation.vassal == null:
		return REVOLT_PACIFIED
	var steps := clampi(turn - nation.vassal_turn - 1, 0, PACIFY_TURNS)
	return maxf(0.0, REVOLT_PACIFIED - PACIFY_STEP * steps - VASSAL_COMMAND_CUT * nation.vassal.command)


## The vassal ruling the land `town` belongs to, while the town is ours; else null.
func vassal_of(town: Town) -> Nation:
	if town.owner != PLAYER or town.nation == PLAYER or not nations.has(town.nation):
		return null
	var nation := nations[town.nation]
	return nation if nation.vassal != null and not nation.submitted else null


func vassals() -> Array[Nation]:
	var result: Array[Nation] = []
	for nation: Nation in nations.values():
		if nation.vassal != null:
			result.append(nation)
	return result


## The vassal's soldiers guarding `town` (0 outside a vassal's land).
func vassal_guard(town: Town) -> int:
	var vassal := vassal_of(town)
	if vassal == null:
		return 0
	return roundi(guard_for(vassal.vassal) * (RealmEvents.CRISIS_GARRISON if events.in_crisis(vassal.id) else 1.0))


static func guard_for(king: General) -> int:
	return VASSAL_GUARD_BASE + VASSAL_GUARD_PER_MIGHT * king.might


## An army of a vassal of ours (not an enemy).
func is_ally(army: NationArmy) -> bool:
	return nations.has(army.nation) and nations[army.nation].vassal != null


## The towns of `region` we hold.
func region_towns(region: int) -> Array[Town]:
	var result: Array[Town] = []
	for slot in RealmMap.TOWNS_PER_REGION:
		var town := towns[region * RealmMap.TOWNS_PER_REGION + slot]
		if town.owner == PLAYER:
			result.append(town)
	return result


## Tribute a vassal king pays a turn (by stars).
static func tribute_of(king: General) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in TRIBUTE_BASIC:
		result[resource_id] = TRIBUTE_BASIC_PER_STAR * king.stars
	if king.stars >= TRIBUTE_RARE_FROM:
		for resource_id in TRIBUTE_RARE:
			result[resource_id] = TRIBUTE_RARE_PER_STAR * (king.stars - TRIBUTE_RARE_FROM + 1)
	return result


## What `nation` pays a turn now: its king's tribute, more with years of service, less while let off.
func tribute_from(nation: Nation) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var share := RANK_TRIBUTE[nation.rank()] * (1.0 - (nation.relief if nation.relief_turns > 0 else 0.0))
	var full := tribute_of(nation.vassal)
	for resource_id in full:
		var amount := roundi(full[resource_id] * share)
		if amount > 0:
			result[resource_id] = amount
	return result


## Every vassal's tribute together (part of the kingdom's income).
func tribute() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for nation in vassals():
		Economy.add_into(total, tribute_from(nation))
	return total


## What our vassals add to `effect` of the kingdom (PERKS; part of KingdomState.modifier).
func vassal_perk(effect: StringName) -> float:
	var total := 0.0
	for nation in vassals():
		var perk: Array = PERKS.get(nation.id, [])
		if nation.rank() > 0 and not perk.is_empty() and perk[0] == effect:
			total += perk[1][nation.rank() - 1]
	return total


## "+4% xung kích của quân ta" at `rank` (1–3), "" for a nation without one.
static func perk_text(nation_id: StringName, rank: int) -> String:
	var perk: Array = PERKS.get(nation_id, [])
	if perk.is_empty() or rank < 1:
		return ""
	var value: float = perk[1][rank - 1]
	return "+%s %s" % ["%d" % roundi(value) if value >= 1.0 else "%d%%" % roundi(value * 100.0), perk[2]]


## Whether `general` may be crowned king of the destroyed `nation_id`'s land.
func check_crown(state: KingdomState, nation_id: StringName, general: General) -> Result:
	if not active:
		return Result.NOT_ACTIVE
	if not nations.has(nation_id) or is_outsider(nation_id):
		return Result.NOT_CONQUERED
	var nation := nations[nation_id]
	if nation.vassal != null:
		return Result.ALREADY_VASSAL
	if not nation.destroyed or towns[nation.capital()].owner != PLAYER:
		return Result.NOT_CONQUERED
	if general == null or not state.generals.generals.has(general):
		return Result.NO_GENERAL
	if general == state.generals.commander:
		return Result.IS_COMMANDER
	if not general.is_ready():
		return Result.GENERAL_BUSY
	return Result.OK


## Crowns `general` king of the land: they leave our generals for good (their items come back to
## the storage), the pacifying starts and the vassal raises its first army.
func crown(state: KingdomState, nation_id: StringName, general: General) -> Result:
	var result := check_crown(state, nation_id, general)
	if result != Result.OK:
		return result
	var nation := nations[nation_id]
	state.equipment.take_back(general)
	state.generals.dismiss(general)
	nation.vassal = general
	nation.vassal_turn = state.turn
	_begin_service(nation, general.loyalty)
	treasury[nation_id] = 0.0
	RealmVassals.raise_army(self, state, nation)
	sync_followers()
	return Result.OK


func _begin_service(nation: Nation, loyalty: int) -> void:
	nation.loyalty = loyalty
	nation.temper = rng.randi() % VassalCouncil.TEMPER_NAMES.size()
	nation.service = 0
	nation.relief_turns = 0
	nation.watched = 0


## Vassals whose whole land is lost fall: the king is gone, their armies break up. Returns the
## fallen nations' names.
func check_vassals() -> Array[String]:
	var fallen: Array[String] = []
	for nation in vassals():
		if land_of(nation).is_empty() or (nation.submitted and nation.destroyed):
			nation.vassal = null
			nation.submitted = false
			treasury.erase(nation.id)
			for army in armies_of(nation.id):
				remove_army(army)
			fallen.append(nation.name)
	sync_followers()
	return fallen


## The towns a vassal rules: a submitted nation's own towns, or the towns we hold in a crowned
## vassal's region.
func land_of(nation: Nation) -> Array[Town]:
	if not nation.submitted:
		return region_towns(nation.region)
	var result: Array[Town] = []
	for town in towns:
		if town.owner == nation.id:
			result.append(town)
	return result


## Tells the diplomacy which nations fight on our side (every vassal).
func sync_followers() -> void:
	diplomacy.followers.clear()
	for nation in vassals():
		diplomacy.followers[nation.id] = true


func submitted_nations() -> Array[Nation]:
	return vassals().filter(func(nation: Nation) -> bool: return nation.submitted)


# --- Submission (GDD §38, M18f-b2c) ------------------------------------------------------------

## Whether `nation` is weak enough and close enough to ask to submit this turn (the roll aside).
## The strong neighbor `nation` would ask our protection from this turn, or null (M27d).
func protection_from(state: KingdomState, nation: Nation, turn: int) -> Nation:
	if nation.destroyed or nation.submitted or is_outsider(nation.id) or turn < nation.submit_after \
			or diplomacy.in_bloc(nation.id) or not borders_us(nation.id):
		return null
	var theirs := RealmDiplomacy.power(self, state, nation.id)
	if RealmDiplomacy.power(self, state, PLAYER) <= theirs:
		return null
	var worst: Nation = null
	var most := theirs * PROTECT_RATIO
	for other in RealmWar.live_nations(self):
		# Never against someone we have a treaty with: taking them in means war.
		if other == nation or events.in_crisis(other.id) or not diplomacy.at_war(nation.id, other.id) \
				or diplomacy.pact(PLAYER, other.id) not in [RealmDiplomacy.Pact.WAR, RealmDiplomacy.Pact.NEUTRAL] \
				or not RealmDiplomacy.borders(self, nation.id, other.id):
			continue
		var power := RealmDiplomacy.power(self, state, other.id)
		if power >= most:
			most = power
			worst = other
	return worst


## Whether `nation_id`'s land touches ours or a vassal's.
func borders_us(nation_id: StringName) -> bool:
	if RealmDiplomacy.borders(self, nation_id, PLAYER):
		return true
	return submitted_nations().any(func(vassal: Nation) -> bool: return RealmDiplomacy.borders(self, nation_id, vassal.id))


## The tide (Đại thế, M30c): we and our vassals hold more than half the map, and weak nations give in sooner.
func has_tide() -> bool:
	return towns.filter(is_friendly).size() >= TIDE_TOWNS


func can_submit(state: KingdomState, nation: Nation, turn: int) -> bool:
	if nation.destroyed or nation.submitted or is_outsider(nation.id) or turn < nation.submit_after or events.in_crisis(nation.id):
		return false
	var tide := has_tide()
	if count_owned(nation.id) > (TIDE_MAX_TOWNS if tide else SUBMIT_MAX_TOWNS) or not borders_us(nation.id):
		return false
	return RealmDiplomacy.power(self, state, nation.id) <= RealmDiplomacy.power(self, state, PLAYER) * (TIDE_POWER_SHARE if tide else SUBMIT_POWER_SHARE)


static func submission_chance(state: KingdomState) -> float:
	return SUBMIT_CHANCE + SUBMIT_PER_DIPLOMACY * state.advisors.post_stat(&"diplomacy") + state.realm.events.seal.submission_bonus() \
			+ (TIDE_CHANCE if state.realm.has_tide() else 0.0)


## The stars of the king a submitting nation would have.
static func king_stars(nation: Nation, difficulty: int) -> int:
	return mini(RealmWar.MAX_STARS, RealmWar.general_stars(nation, difficulty) + SUBMIT_KING_STARS)


## Accepts the pending offer: the nation becomes our vassal with its own king.
func accept_submission(state: KingdomState) -> Result:
	var nation_id := pending_submission
	var enemy := pending_protection
	pending_submission = &""
	pending_protection = &""
	if not nations.has(nation_id) or nations[nation_id].destroyed or nations[nation_id].submitted:
		return Result.NOT_CONQUERED
	submit(state, nations[nation_id])
	if nations.has(enemy) and not nations[enemy].destroyed:
		diplomacy.player_declares(self, state, enemy)
	return Result.OK


func refuse_submission(state: KingdomState) -> void:
	if nations.has(pending_submission):
		nations[pending_submission].submit_after = state.turn + SUBMIT_REFUSE_WAIT
	pending_submission = &""
	pending_protection = &""


## `nation` becomes our vassal: a king of its own, loyalty LOYALTY_START, out of the bloc, every
## order between it and us called off; from now on it fights our wars.
func submit(state: KingdomState, nation: Nation) -> void:
	nation.vassal = state.generals.generate(king_stars(nation, state.difficulty))
	nation.vassal_turn = state.turn
	nation.submitted = true
	state.note_deed(&"nation_submitted")
	_begin_service(nation, LOYALTY_START)
	diplomacy.remove(nation.id)
	diplomacy.set_pact(self, state, PLAYER, nation.id, RealmDiplomacy.Pact.NEUTRAL)
	for army in armies_of(nation.id):
		army.target = -1
	sync_followers()


func add_loyalty(nation: Nation, amount: int) -> void:
	nation.loyalty = clampi(nation.loyalty + amount, 0, LOYALTY_MAX)


func change_loyalty(amount: int) -> void:
	for nation in vassals():
		add_loyalty(nation, amount)


## A king we crowned takes the land with them (M27d): the old nation stands again with the towns we
## held there, our armies in them fall back. Without the old capital there is nothing to stand on:
## the towns fall to rebels and the vassal is gone.
func _restore(state: KingdomState, nation: Nation) -> void:
	var land := region_towns(nation.region)
	var standing := towns[nation.capital()].owner == PLAYER
	if not standing:
		_rebels()
	for town in land:
		town.owner = nation.id if standing else REBELS
		town.max_garrison = garrison_for(town.id, state.wars.enemy_scale)
		town.garrison = town.max_garrison
	for town in land:
		var fallback := _fallback(town.id)
		for force in forces_at(town.id):
			force.town = fallback
			_set_order(force, &"", -1, 0)
	nation.destroyed = not standing
	if not standing:
		treasury.erase(nation.id)
		for army in armies_of(nation.id):
			remove_army(army)
	pending_attacks.assign(pending_attacks.filter(func(entry: Dictionary) -> bool:
		return towns[entry.town].owner == PLAYER))
	if not pending_revolt.is_empty() and towns[pending_revolt.town].owner != PLAYER:
		pending_revolt = {}


## `nation` breaks away: no longer our vassal, at war with us, at peace with no one else.
func break_away(state: KingdomState, nation: Nation) -> void:
	if not nation.submitted:
		_restore(state, nation)
	for army in armies_of(nation.id):
		if towns[army.town].owner != nation.id and towns[nation.capital()].owner == nation.id:
			army.town = nation.capital()
			army.target = -1
	nation.submitted = false
	nation.vassal = null
	nation.loyalty = 0
	nation.submit_after = state.turn + SUBMIT_REFUSE_WAIT
	sync_followers()
	if nation.destroyed:
		return
	for id in RealmDiplomacy.parties(self):
		if id != nation.id and id != PLAYER:
			diplomacy.set_pact(self, state, nation.id, id, RealmDiplomacy.Pact.NEUTRAL)
	diplomacy.set_pact(self, state, PLAYER, nation.id, RealmDiplomacy.Pact.WAR)
	diplomacy.add_memory(PLAYER, nation.id, BREAKAWAY_MEMORY)


## End of a turn for the vassals: another turn of service, loyalty falls while they are as strong as we
## are; at 0 they break away, and two shaky ones may rise together (PLOT_CHANCE). Then one weak
## neighbor may ask to submit, or one hard pressed ask for protection. Returns
## {"news": [String], "broke_away": [names]}.
func _submission_turn(state: KingdomState) -> Dictionary:
	var news: Array[String] = []
	var broke: Array[String] = []
	var ours := RealmDiplomacy.power(self, state, PLAYER)
	for nation in vassals():
		var rank := nation.rank()
		nation.service += 1
		if nation.rank() > rank:
			add_loyalty(nation, RANK_LOYALTY)
			news.append("Chư hầu %s phụng sự đủ %d lượt, lên bậc %s." % [nation.name, nation.service, RANK_NAMES[nation.rank()]])
		nation.relief_turns = maxi(0, nation.relief_turns - 1)
		nation.watched = maxi(0, nation.watched - 1)
		if RealmDiplomacy.power(self, state, nation.id) >= ours and not has_tide():
			nation.loyalty = maxi(0, nation.loyalty + LOYALTY_STRONGER)
			news.append("Chư hầu %s thấy mình không kém ta, lòng trung thành giảm (còn %d)." % [nation.name, nation.loyalty])
		elif nation.loyalty <= LOYALTY_LOW:
			news.append("Chư hầu %s có lòng trung thành thấp (%d): nên cử mưu sĩ thăm hỏi." % [nation.name, nation.loyalty])
		if nation.loyalty <= 0:
			break_away(state, nation)
			broke.append(nation.name)
			news.append("Chư hầu %s ly khai và tuyên chiến với ta!" % nation.name)
	var plotters := vassals().filter(func(nation: Nation) -> bool: return nation.loyalty < PLOT_BELOW and nation.watched == 0)
	if plotters.size() >= 2:
		plotters.sort_custom(func(a: Nation, b: Nation) -> bool: return a.loyalty < b.loyalty)
		var pair_names := "%s và %s" % [plotters[0].name, plotters[1].name]
		if rng.randf() < PLOT_CHANCE:
			for nation: Nation in plotters.slice(0, 2):
				break_away(state, nation)
				broke.append(nation.name)
			news.append("Chư hầu %s kéo bè cùng nổi dậy chống ta!" % pair_names)
		else:
			news.append("Có tin chư hầu %s ngầm qua lại với nhau." % pair_names)
	pending_submission = &""
	pending_protection = &""
	if has_tide() != tide_known:
		tide_known = not tide_known
		if tide_known:
			news.append("Đại thế đã về ta: quá nửa thiên hạ theo cờ của ta, các nước yếu dao động.")
	var chance := submission_chance(state)
	for nation in RealmWar.live_nations(self):
		if can_submit(state, nation, state.turn + 1) and rng.randf() < chance:
			pending_submission = nation.id
			break
	if pending_submission == &"":
		var plea := PROTECT_CHANCE + PROTECT_PER_DIPLOMACY * state.advisors.post_stat(&"diplomacy")
		for nation in RealmWar.live_nations(self):
			var enemy := protection_from(state, nation, state.turn + 1)
			if enemy != null and rng.randf() < plea:
				pending_submission = nation.id
				pending_protection = enemy.id
				break
	council.end_turn(self, state)
	now = state.turn + 1
	return {"news": news, "broke_away": broke}


## The vassal's share of a battle for `town`: its armies there lose their share of the defenders'
## losses (all of them when the town falls); the guard comes back every turn.
func _vassal_losses(town: Town, record: BattleRecord, won: bool) -> void:
	var here := armies_at(town.id).filter(func(army: NationArmy) -> bool: return is_ally(army))
	if here.is_empty():
		return
	if not won:
		for army: NationArmy in here:
			remove_army(army)
		return
	var lost := BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER)
	var ours := 0
	for army: NationArmy in here:
		ours += army.soldiers
	var total := ours + vassal_guard(town) + militia_soldiers(town)
	for force in forces_at(town.id):
		total += force.soldiers()
	RealmWar.spread_losses(self, here, roundi(float(lost) * ours / maxf(1.0, total)))


# --- Turns --------------------------------------------------------------------------------

## End of a turn: garrisons regrow, armies on kingdom towns regain soldiers, marches are carried
## out, the nations act (RealmWar.run_turn) and captured towns may revolt. Returns {"replenished":
## soldiers regained, "marched": [{general, from, to} (+ {goal, left, there} for MARCH)], "news": [String] fights between nations,
## "threats": [{army, town}] attacks on our towns announced for next turn, "attacks": the pending
## attacks, "revolted": [{town, to}] towns lost to a revolt with no army there, "revolt": the
## pending revolt ({} without one)}.
func end_turn(state: KingdomState) -> Dictionary:
	pending_revolt = {}
	pending_attacks.clear()
	if not active:
		return {"replenished": 0, "marched": [], "news": [], "threats": [], "attacks": [], "revolted": [],
				"revolt": {}, "broke_away": [], "submission": &""}
	# Squads that deserted (unpaid upkeep) or were lost elsewhere leave their army; an empty army
	# breaks up.
	for force in forces.duplicate():
		_drop_lost_squads(state, force)
		if force.squads.is_empty() or force.general == null or not state.generals.generals.has(force.general):
			disband(state, force, true)
	events.strike(self, state)
	for town in towns:
		if town.owner != PLAYER and town.garrison < town.max_garrison and events.recovers(town.id) \
				and not events.in_crisis(town.owner):
			town.garrison = mini(town.max_garrison, town.garrison + ceili(town.max_garrison * GARRISON_REGEN * (1.0 + enemy_regen)))
	var regained := 0
	var home_share := state.replenish_fraction()
	for force in forces:
		var share := replenish_share(force.town, home_share)
		for squad in force.squads:
			var full: int = state.units[squad.unit_id].squad_size
			var gain := state.draft_soldiers(mini(replenish_gain(full, share), full - squad.soldiers))
			if gain > 0:
				state.army.add_soldiers(squad, gain)
				regained += gain
	var marched: Array[Dictionary] = []
	for force in forces:
		var from := force.town
		var note := {}
		match force.order:
			MARCH:
				var next := next_town(force)
				if next >= 0:
					force.town = next
				note = {"goal": force.target, "left": march_path(force.town, force.target).size(),
						"there": force.town == force.target or _beside_enemy(force.town, force.target)}
				if note.there or next < 0:
					_set_order(force, &"", -1, 0)
			MOVE:
				if check_move(force, force.target) == Result.OK:
					force.town = force.target
				_set_order(force, &"", -1, 0)
			HOME:
				var step := next_town(force)
				if step < 0:
					_set_order(force, &"", -1, 0)
				else:
					force.town = step
					if step == HOME_CAPITAL:
						_set_order(force, &"", -1, 0)
		if force.town != from or not note.is_empty():
			note.merge({"general": force.general.name if force.general != null else "", "from": from,
					"to": force.town})
			marched.append(note)
	var news: Array[String] = []
	news.append_array(RealmVassals.run_turn(self, state))
	news.append_array(diplomacy.end_turn(self, state))
	var war := {"news": [], "threats": []}
	if ai_enabled:
		war = RealmWar.run_turn(self, state)
	news.append_array(war.news)
	var raid := events.hordes.run_turn(self, state)
	news.append_array(raid.news)
	war.threats.append_array(raid.threats)
	var attacked := {}
	for entry in pending_attacks:
		attacked[entry.town] = true
	var revolted: Array[Dictionary] = []
	var forced_town := -1
	if forced_revolt:
		forced_revolt = false
		var restless := captured_towns().filter(func(town: Town) -> bool:
			return not attacked.has(town.id) and revolt_chance(town, state.turn + 1) > 0.0)
		if not restless.is_empty():
			forced_town = restless[rng.randi() % restless.size()].id
	for town in captured_towns():
		if attacked.has(town.id):
			continue
		var chance := revolt_chance(town, state.turn + 1)
		if chance <= 0.0 or (town.id != forced_town and rng.randf() >= chance):
			continue
		var rebels := rebels_for(town, state.wars.enemy_scale)
		if forces_at(town.id).is_empty():
			_lose_town(state, town, rebels, true)
			note_battle(town.id, state, true)
			revolted.append({"town": town.id, "to": town.owner})
		elif pending_revolt.is_empty():
			pending_revolt = {"town": town.id, "rebels": rebels}
	for name in check_vassals():
		news.append("Chư hầu %s sụp đổ: vùng đất đã mất hết." % name)
	var submission := _submission_turn(state)
	news.append_array(submission.news)
	news.append_array(events.end_turn(self, state))
	_leave_lost_towns()
	return {"replenished": regained, "marched": marched, "news": news, "threats": war.threats,
			"attacks": pending_attacks.duplicate(true), "revolted": revolted, "revolt": pending_revolt,
			"broke_away": submission.broke_away, "submission": pending_submission}


## A battle or revolt at `town`. `at_turn_end`: fought inside end_turn, so it is the coming turn's news.
func note_battle(town: int, state: KingdomState, at_turn_end: bool) -> void:
	battles[town] = state.turn + (1 if at_turn_end else 0)


# --- Enemy attacks on our towns and interceptions (M18f-b1) -----------------------------------

## The armies of the first pending attack still on the map.
func attack_armies(entry: Dictionary) -> Array[NationArmy]:
	var result: Array[NationArmy] = []
	for id in entry.armies:
		var army := army_by_id(int(id))
		if army != null:
			result.append(army)
	return result


## The first pending attack's battle: the nation's armies against the town's armies and militia
## behind its walls. Null (and the attack dropped) when none of its armies is left.
func create_enemy_attack(state: KingdomState) -> BattleSimulator:
	while not pending_attacks.is_empty():
		var entry: Dictionary = pending_attacks[0]
		var group := attack_armies(entry)
		var town := towns[entry.town]
		if group.is_empty() or town.owner != PLAYER:
			for army in group:
				army.target = -1
			pending_attacks.pop_front()
			continue
		var title := "Quân %s" if RealmWar.nations_of(group).size() == 1 else "Liên quân %s"
		var attackers := RealmWar.army_side(self, state, group, title % RealmWar.names_of(self, group))
		return state.place_battle(BattleSimulator.new(attackers, town_defenders(state, town), rng.randi()),
				town_terrain(town.id))
	return null


## Applies the first pending attack's battle. Lost: the town goes to the attacking nation, its
## armies move in and ours fall back. Returns apply_to_army's report plus {"record", "won",
## "town", "nation" (the attacker's id), "enemy_lost", "general", "lost_town", "retreated_to"}.
func finish_enemy_attack(state: KingdomState, record: BattleRecord) -> Dictionary:
	var entry: Dictionary = pending_attacks.pop_front()
	var group := attack_armies(entry)
	var town := towns[entry.town]
	var nation: StringName = RealmWar.nations_of(group)[0] if not group.is_empty() else town.nation
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER)
	var enemy_general := _enemy_general_after(state, RealmWar.leader_of(group), record, BattleRecord.ATTACKER)
	var result := _finish_town_battle(state, town, record, enemy_lost, false, nation)
	result["enemy_general"] = enemy_general
	if town.id == HOME_CAPITAL and not result.won:
		# The capital fell: the game is lost (GDD §40).
		state.victory.lost = true
	for army in group:
		army.target = -1
	RealmWar.spread_losses(self, group, enemy_lost)
	if result.won:
		RealmWar.note_beaten(self, group)
	else:
		RealmWar.note_win(self, group)
	if not result.won:
		if nation == HORDE:
			town.garrison = 0
			for army in group:
				if armies.has(army):
					army.town = town.id
		else:
			# Allies who fought along stay where they were.
			RealmWar.hold(self, state, town, group.filter(func(army: NationArmy) -> bool: return army.nation == nation))
	if nation == HORDE:
		# This turn has begun already, so it counts as one of their turns of rest.
		events.hordes.after_attack(self, group, town, PLAYER, state.turn + Hordes.REST - 1)
		result["spoils"] = Hordes.spoils(state, group.filter(func(army: NationArmy) -> bool: return not armies.has(army)).size())
	result["seal_news"] = events.seal.sync(self)
	result["nation"] = nation
	return result


## Intercepting `army` (an enemy army that announced an attack) from a neighboring town.
func check_intercept(force: Force, army: NationArmy) -> Result:
	if army != null and is_ally(army):
		return Result.NO_ENEMY_ARMY
	if army == null or not armies.has(army) or not diplomacy.at_war(PLAYER, army.nation):
		return Result.NO_ENEMY_ARMY
	if events.truce_with(army.nation):
		return Result.TRUCE
	var basic := _check_step(force, army.town)
	if basic != Result.OK:
		return basic
	if not army.has_target():
		return Result.NOT_MARCHING
	if force.general == null or force.general.wounded_turns > 0:
		return Result.GENERAL_WOUNDED
	return Result.OK


func order_intercept(force: Force, army: NationArmy, turn: int) -> Result:
	var result := check_intercept(force, army)
	if result == Result.OK:
		_set_order(force, INTERCEPT, army.town, turn)
		force.army = army.id
	return result


## Interceptions due at the start of `turn`, grouped by the enemy army: [[Force, …], …].
func due_intercept_groups(turn: int) -> Array[Array]:
	var groups: Array[Array] = []
	var by_army := {}
	for force in forces:
		if force.order != INTERCEPT or force.order_turn >= turn:
			continue
		if not by_army.has(force.army):
			by_army[force.army] = groups.size()
			groups.append([])
		groups[by_army[force.army]].append(force)
	return groups


## The interception battle in the open: our armies of `group` against that one army (no walls,
## no garrison). Null when it can no longer happen (the army is gone or has moved).
func create_intercept(state: KingdomState, group: Array, army_id: int) -> BattleSimulator:
	var army := army_by_id(army_id)
	if army == null or group.is_empty():
		return null
	for force: Force in group:
		if check_intercept(force, army) != Result.OK:
			return null
	var defenders := RealmWar.army_side(self, state, [army], "Đạo quân %s (%s)" % [army.general.name,
			nations[army.nation].name])
	return state.place_battle(BattleSimulator.new(group_side(state, group), defenders, rng.randi()),
			town_terrain(army.town))


## Applies an interception. Won: the enemy army breaks up and its attack is off. Our armies stay
## where they were. Returns apply_to_army's report plus {"record", "won", "enemy_lost", "general",
## "disbanded", "armies", "nation"}.
func finish_intercept(state: KingdomState, group: Array, army_id: int, record: BattleRecord) -> Dictionary:
	var army := army_by_id(army_id)
	var won := record.winner == BattleRecord.ATTACKER
	state.record_battle(record, BattleRecord.ATTACKER)
	var result := BattleOutcome.apply_to_army(state.army, record, BattleRecord.ATTACKER, false,
			state.building_effect(&"retreat_keep"))
	# Once: a general killed here leaves the army, which would change the leader.
	var leader := leader_of(group)
	var general := _general_after(state, leader, record, BattleRecord.ATTACKER)
	var advisor := _advisor_after(state, leader, record, BattleRecord.ATTACKER)
	var enemy_general := _enemy_general_after(state, army, record, BattleRecord.DEFENDER)
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER)
	var nation: StringName = army.nation if army != null else &""
	if army != null:
		note_battle(army.town, state, false)
		if won:
			remove_army(army)
			change_loyalty(LOYALTY_WIN)
			state.note_deed(&"intercept_won")
		else:
			RealmWar.spread_losses(self, [army], enemy_lost)
			RealmWar.note_win(self, [army])
	if won and nation == HORDE:
		result["spoils"] = Hordes.spoils(state, 1)
	var disbanded := 0
	for force: Force in group:
		_drop_lost_squads(state, force)
		_set_order(force, &"", -1, 0)
		if force.squads.is_empty() or force.general == null:
			disband(state, force, true)
			disbanded += 1
	result.merge({"record": record, "won": won, "enemy_lost": enemy_lost, "general": general, "advisor": advisor,
			"disbanded": disbanded, "armies": group.size(), "nation": nation, "enemy_general": enemy_general,
			"item": state.equipment.roll_loot(true, state.stockpile) if won else {}})
	return result


## M26a: the leading enemy general fell in a battle we won (`enemy` = their side): captured, killed
## or escaped; a captured or killed one is replaced at once by a new general of the same stars.
## Returns {"name", "fate"} (fate &"none" when nothing happened).
func _enemy_general_after(state: KingdomState, army: NationArmy, record: BattleRecord, enemy: int) -> Dictionary:
	var result := {"name": "", "fate": &"none"}
	if army == null or army.general == null or record.winner == enemy:
		return result
	var side := record.sides[enemy]
	if not side.general_fallen or side.general_name != army.general.name:
		return result
	result.name = army.general.name
	var fate := state.prison.roll_fate()
	if fate == &"captured" and state.prison.capture(army.general,
			Prison.REBELS if is_outsider(army.nation) else Prison.NATION, army.nation, state.turn):
		result.fate = &"captured"
	elif fate == &"dead":
		result.fate = &"dead"
	else:
		result.fate = &"wounded"
		return result
	Honors.clear(army.general)
	army.general = state.generals.generate(army.general.stars)
	army.max_soldiers = RealmWar.army_size(army.general) if not is_outsider(army.nation) else army.max_soldiers
	army.soldiers = mini(army.soldiers, army.max_soldiers)
	return result


## A town of ours under attack: every army in it, its militia, behind its walls.
func town_defenders(state: KingdomState, town: Town) -> BattleSide:
	var here := forces_at(town.id)
	var defenders: BattleSide
	if not here.is_empty():
		defenders = group_side(state, here)
	else:
		defenders = BattleSide.new("Dân binh %s" % town.name)
		defenders.color = state.player_color
	if town.id == HOME_CAPITAL:
		# Every squad at home holds the capital's walls with the armies there (GDD §40).
		var guards := BattleSide.new("")
		for squad in home_squads(state):
			guards.add_unit(state.units[squad.unit_id], squad.soldiers, squad)
		state.bless_army(guards)
		defenders.units.append_array(guards.units)
		if here.is_empty() and not guards.units.is_empty():
			defenders.display_name = "Kinh đô %s" % town.name
	var militia := {}
	for unit_id in MILITIA_UNITS:
		militia[unit_id] = MILITIA_UNITS[unit_id] / MILITIA_UNITS.size()
	_add_weighted(defenders, militia, militia_soldiers(town), state)
	var vassal := vassal_of(town)
	if vassal != null:
		var soldiers := vassal_guard(town)
		for army in armies_at(town.id):
			soldiers += army.soldiers
		add_nation_units(defenders, vassal, soldiers, state)
	man_walls(defenders, town)
	return defenders


## The pending revolt's battle: the rebels attack, the town's armies and militia defend.
## The ground around a town (M21b): the same every battle there.
static func town_terrain(town_id: int) -> int:
	return BattleField.terrain_of_key("town_%d" % town_id)


func create_revolt(state: KingdomState) -> BattleSimulator:
	if pending_revolt.is_empty():
		return null
	var town := towns[pending_revolt.town]
	var attackers := BattleSide.new("%s ở %s" % [REBEL_NAME, town.name])
	attackers.color = REBEL_COLOR
	_add_rebels(attackers, pending_revolt.rebels, state)
	return state.place_battle(BattleSimulator.new(attackers, town_defenders(state, town), rng.randi()),
			town_terrain(town.id))


## Applies the revolt's battle: a lost town goes to its nation or the rebels (_finish_town_battle).
func finish_revolt(state: KingdomState, record: BattleRecord) -> Dictionary:
	var town := towns[pending_revolt.town]
	var rebels: int = pending_revolt.rebels
	pending_revolt = {}
	return _finish_town_battle(state, town, record, rebels, true)


## A battle for a town of ours: losses, the general, a lost town (to `to`, else its nation or the
## rebels) and our armies there. Returns apply_to_army's report plus {"record", "won", "town",
## "nation", "enemy_lost", "general", "lost_town", "retreated_to", "owner"}.
func _finish_town_battle(state: KingdomState, town: Town, record: BattleRecord, attackers: int,
		revolt: bool, to: StringName = &"") -> Dictionary:
	note_battle(town.id, state, false)
	var won := record.winner == BattleRecord.DEFENDER
	state.record_battle(record, BattleRecord.DEFENDER)
	var here := forces_at(town.id)
	var result := BattleOutcome.apply_to_army(state.army, record, BattleRecord.DEFENDER, false,
			state.building_effect(&"retreat_keep"))
	var leader := leader_of(here)
	var general := _general_after(state, leader, record, BattleRecord.DEFENDER)
	var advisor := _advisor_after(state, leader, record, BattleRecord.DEFENDER)
	var enemy_lost := BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER)
	var retreated_to := -1
	_vassal_losses(town, record, won)
	if won and not revolt:
		change_loyalty(LOYALTY_WIN)
	if not won:
		retreated_to = _lose_town(state, town, maxi(1, attackers - enemy_lost), revolt, to)
	for force in here:
		_drop_lost_squads(state, force)
		if force.squads.is_empty() or force.general == null:
			disband(state, force, true)
	result.merge({"record": record, "won": won, "town": town.id, "nation": town.nation, "enemy_lost": enemy_lost,
			"general": general, "advisor": advisor, "lost_town": not won, "retreated_to": retreated_to, "owner": town.owner,
			"vassals_fallen": check_vassals()})
	return result


## The town is no longer ours: it goes back to its nation (or, after a revolt in a destroyed
## nation's land, to the rebels) holding `holders` soldiers; armies there fall back to a
## neighboring town of ours (or the capital) and drop their orders. Returns where they went.
func _lose_town(state: KingdomState, town: Town, holders: int, revolt: bool, to: StringName = &"") -> int:
	change_loyalty(LOYALTY_CAPITAL_LOST if town.is_capital() else LOYALTY_TOWN_LOST)
	state.note_deed(&"town_lost")
	if to != &"":
		town.owner = to
		town.max_garrison = garrison_for(town.id, state.wars.enemy_scale)
	elif revolt and nations[town.nation].destroyed:
		_rebels()
		town.owner = REBELS
		town.max_garrison = rebels_for(town, state.wars.enemy_scale)
	else:
		town.owner = town.nation
		town.max_garrison = garrison_for(town.id, state.wars.enemy_scale)
	town.garrison = mini(town.max_garrison, holders)
	var retreated_to := _fallback(town.id)
	for force in forces_at(town.id):
		force.town = retreated_to
		_set_order(force, &"", -1, 0)
	return retreated_to


## Gives `town` of ours to `nation_id` with `share` of its usual garrison; our armies there fall back.
func hand_over(state: KingdomState, town: Town, nation_id: StringName, share: float) -> void:
	town.owner = nation_id
	town.max_garrison = garrison_for(town.id, state.wars.enemy_scale)
	town.garrison = roundi(town.max_garrison * share)
	var retreated_to := _fallback(town.id)
	for force in forces_at(town.id):
		force.town = retreated_to
		_set_order(force, &"", -1, 0)


## A kingdom town next to `town_id`, else the capital.
func _fallback(town_id: int) -> int:
	for id in RealmMap.neighbors(town_id):
		if towns[id].owner == PLAYER:
			return id
	return HOME_CAPITAL


static func describe(result: Result) -> String:
	match result:
		Result.NOT_ACTIVE:
			return "Chưa bắt đầu Phân Chia Thiên Hạ."
		Result.NO_GENERAL:
			return "Đạo quân cần một tướng dẫn đầu."
		Result.GENERAL_BUSY:
			return "Tướng này đang bận hoặc bị thương."
		Result.NO_SQUADS:
			return "Chọn ít nhất một đơn vị lính."
		Result.TOO_MANY_SQUADS:
			return "Nhiều đơn vị hơn số tướng này dẫn được."
		Result.SQUAD_BUSY:
			return "Có đơn vị đang ở nơi khác."
		Result.NOT_AT_CAPITAL:
			return "Đạo quân phải ở kinh đô."
		Result.ALREADY_MOVED:
			return "Đạo quân đã hành quân lượt này."
		Result.ALREADY_HOME:
			return "Đạo quân đang ở kinh đô."
		Result.NO_ROUTE:
			return "Không có đường đi qua các trấn của ta và chư hầu."
		Result.ALREADY_THERE:
			return "Đạo quân đã ở đó."
		Result.NO_ORDER:
			return "Đạo quân chưa có lệnh nào."
		Result.NOT_NEIGHBOR:
			return "Chỉ đi được tới trấn kề bên theo đường."
		Result.ENEMY_TOWN:
			return "Trấn của địch: phải công thành."
		Result.OWN_TOWN:
			return "Trấn này đã là của ta."
		Result.GENERAL_WOUNDED:
			return "Tướng đang bị thương, chưa công thành được."
		Result.NO_ENEMY_ARMY:
			return "Đạo quân địch này không còn."
		Result.NOT_MARCHING:
			return "Chỉ đánh chặn được đạo quân địch đang chuẩn bị tấn công."
		Result.NOT_CONQUERED:
			return "Chỉ phong vương ở nước đã bị diệt khi kinh đô cũ đang trong tay ta."
		Result.ALREADY_VASSAL:
			return "Vùng này đã có chư hầu."
		Result.IS_COMMANDER:
			return "Không phong vương Tổng tướng được: đổi Tổng tướng trước."
		Result.NOT_AT_WAR:
			return "Không chiến tranh với nước này (đang có hòa ước / hiệp ước)."
		Result.TRUCE:
			return "Đang đình chiến tới khi nước này có vua mới."
		Result.ROAD_FLOODED:
			return "Lũ cắt đường, chưa đi được."
	return ""


# --- Save (GDD §10.1) ---------------------------------------------------------------------

func to_save(state: KingdomState) -> Dictionary:
	if not active:
		return {}
	var town_saves: Array = []
	for town in towns:
		town_saves.append({"name": town.name, "nation": String(town.nation), "owner": String(town.owner),
				"garrison": town.garrison, "max": town.max_garrison, "captured_turn": town.captured_turn, "fort": town.fort})
	var nation_saves := {}
	for nation in nations.values():
		var entry := {"region": nation.region, "destroyed": nation.destroyed}
		if nation.vassal != null:
			entry["vassal"] = nation.vassal.to_save()
			entry["vassal_turn"] = nation.vassal_turn
			entry["loyalty"] = nation.loyalty
			entry["temper"] = nation.temper
			entry["service"] = nation.service
			entry["relief_turns"] = nation.relief_turns
			entry["relief"] = nation.relief
			entry["watched"] = nation.watched
		if nation.submitted:
			entry["submitted"] = true
		if nation.demand_after > 0:
			entry["demand_after"] = nation.demand_after
		if nation.submit_after > 0:
			entry["submit_after"] = nation.submit_after
		nation_saves[String(nation.id)] = entry
	var force_saves: Array = []
	for force in forces:
		force_saves.append({"general": state.generals.generals.find(force.general), "town": force.town,
				"advisor": state.advisors.advisors.find(force.advisor),
				"order": String(force.order), "target": force.target, "order_turn": force.order_turn, "army": force.army, "flag": force.flag,
				"squads": force.squads.map(func(squad: Army.Squad) -> int: return state.army.squads.find(squad))})
	var treasury_saves := {}
	for nation_id in treasury:
		treasury_saves[String(nation_id)] = treasury[nation_id]
	var battle_saves := {}
	for town in battles:
		battle_saves[str(town)] = battles[town]
	return {"v": SAVE_VERSION, "battles": battle_saves, "towns": town_saves, "nations": nation_saves, "forces": force_saves,
			"revolt": pending_revolt, "armies": armies.map(func(army: NationArmy) -> Dictionary: return army.to_save()),
			"treasury": treasury_saves, "next_army": next_army_id, "attacks": pending_attacks,
			"diplomacy": diplomacy.to_save(state), "submission": String(pending_submission),
			"tide": tide_known, "protection": String(pending_protection), "council": council.to_save(), "events": events.to_save(state)}


static func _officer_from(state: KingdomState, ref: Dictionary) -> Officer:
	var index := int(ref.get("index", -1))
	var list: Array = state.generals.generals if ref.get("kind", "") == "general" else state.advisors.advisors \
			if ref.get("kind", "") == "advisor" else []
	return list[index] if index >= 0 and index < list.size() else null


## Restores the phase; officers and squads by their index in the state (loaded before).
func load_save(data: Dictionary, state: KingdomState) -> void:
	active = not data.is_empty()
	towns.clear()
	nations.clear()
	forces.clear()
	pending_revolt = {}
	armies.clear()
	treasury.clear()
	pending_attacks.clear()
	battles.clear()
	pending_submission = &""
	pending_protection = &""
	council.load_save(data.get("council", {}))
	events.clear()
	diplomacy.followers.clear()
	next_army_id = 1
	if not active:
		return
	pending_submission = StringName(data.get("submission", ""))
	pending_protection = StringName(data.get("protection", ""))
	tide_known = bool(data.get("tide", false))
	now = state.turn
	var revolt: Dictionary = data.get("revolt", {})
	if not revolt.is_empty():
		pending_revolt = {"town": int(revolt.town), "rebels": int(revolt.rebels)}
	for nation_id: String in data.nations:
		var entry: Dictionary = data.nations[nation_id]
		var nation := Nation.new()
		nation.id = StringName(nation_id)
		nation.name = OUTSIDER_NAMES[nation.id] if is_outsider(nation.id) else RealmMap.nation_data(nation.id).name
		nation.region = int(entry.region)
		nation.destroyed = bool(entry.destroyed)
		var vassal_data: Dictionary = entry.get("vassal", {})
		if not vassal_data.is_empty():
			nation.vassal = General.from_save(vassal_data)
			nation.vassal_turn = int(entry.get("vassal_turn", 0))
		nation.submitted = bool(entry.get("submitted", false)) and nation.vassal != null
		# Before M27d a crowned king had no loyalty and no one counted the turns served.
		nation.loyalty = int(entry.get("loyalty", nation.vassal.loyalty if nation.vassal != null else 0))
		nation.service = int(entry.get("service", maxi(0, state.turn - nation.vassal_turn) if nation.vassal != null else 0))
		nation.temper = int(entry.get("temper", nation_id.length() % VassalCouncil.TEMPER_NAMES.size()))
		nation.relief_turns = int(entry.get("relief_turns", 0))
		nation.relief = float(entry.get("relief", 0.0))
		nation.watched = int(entry.get("watched", 0))
		nation.demand_after = int(entry.get("demand_after", 0))
		nation.submit_after = int(entry.get("submit_after", 0))
		nation.color = OUTSIDER_COLORS[nation.id] if is_outsider(nation.id) else RealmMap.nation_color(nation.id, state.player_color)
		nations[nation.id] = nation
	for i in data.towns.size():
		var entry: Dictionary = data.towns[i]
		var town := Town.new()
		town.id = i
		town.name = entry.name
		town.nation = StringName(entry.nation)
		town.owner = StringName(entry.owner)
		town.garrison = int(entry.garrison)
		town.max_garrison = int(entry.max)
		town.captured_turn = int(entry.captured_turn)
		town.fort = int(entry.get("fort", fort_for(i)))
		# Governors were removed in M18g: one saved before comes home.
		var governor := _officer_from(state, entry.get("governor", {}))
		if governor != null:
			_set_away(governor, false)
		towns.append(town)
	for entry: Dictionary in data.forces:
		var index := int(entry.general)
		if index < 0 or index >= state.generals.generals.size():
			continue
		var force := Force.new()
		force.general = state.generals.generals[index]
		force.town = int(entry.town)
		force.order = StringName(entry.get("order", ""))
		force.target = int(entry.get("target", -1))
		force.order_turn = int(entry.get("order_turn", 0))
		force.army = int(entry.get("army", -1))
		force.flag = int(entry.get("flag", -1))
		if force.flag < 0:
			force.flag = free_flag()
		for squad_index in entry.squads:
			if int(squad_index) >= 0 and int(squad_index) < state.army.squads.size():
				force.squads.append(state.army.squads[int(squad_index)])
		_set_away(force.general, true, "dẫn đạo quân")
		for squad in force.squads:
			_set_away(squad, true, "theo đạo quân %s" % force.general.name)
			squad.force = force
		var advisor_index := int(entry.get("advisor", -1))
		if advisor_index >= 0 and advisor_index < state.advisors.advisors.size():
			force.advisor = state.advisors.advisors[advisor_index]
			_set_away(force.advisor, true, strategist_duty(force))
		forces.append(force)
	for entry: Dictionary in data.get("armies", []):
		armies.append(NationArmy.from_save(entry))
	var saved_treasury: Dictionary = data.get("treasury", {})
	for nation_id: String in saved_treasury:
		treasury[StringName(nation_id)] = float(saved_treasury[nation_id])
	next_army_id = int(data.get("next_army", 1))
	var saved_battles: Dictionary = data.get("battles", {})
	for town: String in saved_battles:
		battles[int(town)] = int(saved_battles[town])
	for entry: Dictionary in data.get("attacks", []):
		pending_attacks.append({"town": int(entry.town), "armies": entry.armies.map(func(id) -> int: return int(id))})
	if int(data.get("v", 1)) < 2:
		# Before M18f-b1: garrisons were twice as big and the nations had no armies.
		for town in towns:
			if town.owner != PLAYER:
				town.max_garrison = roundi(town.max_garrison * 0.5)
				town.garrison = mini(town.garrison, town.max_garrison)
		for nation in RealmWar.live_nations(self):
			RealmWar.raise_army(self, state, nation)
	if int(data.get("v", 1)) < 4:
		# Before M30b a nation had fewer armies of 200–380 soldiers, whatever its general could lead.
		for army in armies:
			if army.nation != HORDE:
				army.max_soldiers = RealmWar.army_size(army.general)
				army.soldiers = mini(army.soldiers, army.max_soldiers)
		for town in towns:
			if nations.has(town.owner) and not is_outsider(town.owner) and town.max_garrison > 0:
				town.max_garrison = garrison_for(town.id, state.wars.enemy_scale)
				town.garrison = mini(town.garrison, town.max_garrison)
		for nation in RealmWar.live_nations(self):
			while towns[nation.capital()].owner == nation.id and armies_of(nation.id).size() < RealmWar.start_armies(state.difficulty):
				RealmWar.raise_army(self, state, nation)
	# Before M18f-b2b there was no diplomacy: at war with everyone, the bloc formed now.
	if data.has("diplomacy"):
		diplomacy.load_save(data.diplomacy, state)
	else:
		diplomacy.start(self, state)
	sync_followers()
	events.load_save(data.get("events", {}), self, state)

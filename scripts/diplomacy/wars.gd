class_name Wars
extends RefCounted
## War and peace between the kingdom and the clans (GDD §9.6, campaign rules §15): declarations,
## clan armies that regrow and grow stronger over time, invasions, peace talks and annexation.
## Only clans bordering the kingdom's territory on the campaign map (Diplomacy.borders) go to war
## with it; the kingdom also reaches farther clans through an ally's land (a passage it asks for) or
## by joining an ally's clan war (M19b, GDD §43). Pure logic, owned by KingdomState.

signal changed
## The player's own war and the peace the player asked for (the decree on screen).
signal war_declared(clan_id: StringName)
signal peace_made(clan_id: StringName)

enum DeclareResult { OK, ANNEXED, NOT_NEIGHBOR, ALREADY_AT_WAR, TRUCE, NEEDS_PASSAGE }
enum AttackResult { OK, ANNEXED, NOT_AT_WAR, ALREADY_ATTACKED, NO_ARMY, NO_PATH }
enum PassageResult { OK, DECLINED, NOT_POSSIBLE, COOLDOWN, CANNOT_AFFORD }
enum PeaceResult { OK, DECLINED, NOT_AT_WAR, ASKED_THIS_TURN, CANNOT_AFFORD }

## Relation the target drops to (at most) when the player declares war.
const DECLARE_RELATION := -60
const DECLARE_RELATION_DROP := 40
## Every other clan's relation change when the player declares war.
const DECLARE_OTHERS_PENALTY := -5
## Instead of DECLARE_OTHERS_PENALTY for the target's friends (ClanData.friends).
const DECLARE_FRIEND_PENALTY := -15
## Added to every other clan's change when the player breaks a treaty by declaring war (GDD §9.7).
const BETRAY_ALLY_PENALTY := -20
const BREAK_PACT_PENALTY := -20
## Chance per turn that a hostile neighbour declares war, by personality:
## PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED.
const AI_DECLARE_CHANCE: Array[float] = [0.02, 0.15, 0.05, 0.05]
## Same, for clans that are only Tense: only aggressive clans go to war that early.
const AI_DECLARE_CHANCE_TENSE: Array[float] = [0.0, 0.05, 0.0, 0.0]
## Share of its (current) maximum a clan's army regrows every turn.
const STRENGTH_REGEN_SHARE := 0.1
## M19a: regrowth is multiplied by this while the clan fights another clan.
const CLAN_WAR_REGEN := 0.5
## Every clan's maximum grows by this share of its starting strength per turn, up to MAX_GROWTH more.
const GROWTH_PER_TURN := 0.005
const MAX_GROWTH := 0.6
const INVASION_CHANCE := 0.25
const INVASION_COOLDOWN := 3
## Share of its current soldiers a clan sends to invade (M20a: all of them; was 60%).
const INVASION_SHARE := 1.0
## M20a (GDD §45a): a clan only invades when its side's power (BattleSide.power) is at least this
## many times the kingdom's defenders' (they fight at home and only need to hold out).
const INVADE_MARGIN := 1.2
## M29c: from this ratio up to INVADE_MARGIN the clan hesitates and comes with HESITANT_CHANCE (on the
## kingdom, and between clans: ClanWars).
const HESITANT_MARGIN := 1.1
const HESITANT_CHANCE := 0.5
## Early in the game (turn ≤ EARLY_INVASION_TURNS by difficulty: Dễ 40, Bình thường 30, Khó 20,
## Huyền thoại 10 turns to get ready) a clan comes only at EARLY_INVADE_MARGIN and
## brings no more than EARLY_POWER_CAP times the defenders' power (M20a: the neighbours were
## 1.7–2.1 times our starting army with all their soldiers).
const EARLY_INVASION_TURNS: Array[int] = [40, 30, 20, 10]
const EARLY_INVADE_MARGIN := 1.5
const EARLY_POWER_CAP := 1.9
## Owned cells lost on the clan's edge when an invasion wins.
const LAND_LOST_PER_DEFEAT := 6
## Share of each resource the invaders carry off when they win (bandits take 30%).
const INVASION_RESOURCE_LOSS := 0.4
## Loot per enemy soldier lost when the player's attack wins.
const LOOT_PER_SOLDIER: Dictionary[StringName, int] = {&"food": 1, &"wood": 1, &"stone": 1}
## Share of each resource paid when the player's attack fails.
const ATTACK_DEFEAT_COMPENSATION := 0.25
## A clan whose army falls below this share of its maximum surrenders and is annexed.
const ANNEX_THRESHOLD := 0.15
## Rows/columns of wild land the kingdom board gains for every CLANS_PER_EXPANSION annexations,
## on the sides in EXPANSION_ORDER (clockwise from the top) whatever the clans' direction,
## EXPANSION_LIMIT times at most (3 rounds: 12×12 → 24×24, after 24 annexations; M18e).
const ANNEX_EXPANSION := 2
const CLANS_PER_EXPANSION := 2
const EXPANSION_ORDER: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const EXPANSION_LIMIT := 12
## M19a (GDD §42): every square a clan absorbs makes it this much stronger (added to its maximum; its
## soldiers grow into it).
const SQUARE_GROWTH := 0.06
## The most those squares add, and the turns a clan rests after absorbing another before it starts a
## new war (on a clan or on the kingdom), by Difficulty.Level (M29c, GDD §55c).
const MAX_SQUARE_GROWTH: Array[float] = [0.24, 0.48, 0.6, 0.9]
const REST_TURNS: Array[int] = [12, 10, 8, 6]
const PEACE_BASE_CHANCE := 0.1
const PEACE_LOSSES_WEIGHT := 0.8
const PEACE_TRIBUTE_PER_POINT := 100.0
const PEACE_MAX_CHANCE := 0.95
const PEACE_MIN_RELATION := -30
const TRUCE_TURNS := 10
## M19b: chance an ally lets the army through = BASE + (relation - 40) / RELATION_SCALE + tribute
## value / TRIBUTE_PER_POINT + envoy + origin; asking again only after RETRY_TURNS.
const PASSAGE_BASE_CHANCE := 0.3
const PASSAGE_RELATION_FROM := 40
const PASSAGE_RELATION_SCALE := 100.0
const PASSAGE_TRIBUTE_PER_POINT := 100.0
const PASSAGE_MAX_CHANCE := 0.95
const PASSAGE_RETRY_TURNS := 3
## Most units one AI army brings to a battle (a clan's, a nation's, a town's defenders), and the
## troops one helping clan lends; bigger armies come in bigger squads (add_squads).
const MAX_ENEMY_UNITS := 12
const MAX_LENT_UNITS := 6


## The kingdom's standing with one clan.
class Front:
	extends RefCounted
	var clan_id: StringName
	var at_war := false
	var annexed := false
	var strength: int
	var max_strength: int
	var truce_turns := 0
	var turns_since_invasion := 0
	var attacked_this_turn := false
	var peace_offered_this_turn := false
	## M19b: the ally whose clan war the kingdom joined (the beaten clan goes to it), or &"".
	var joined_ally: StringName = &""
	## M19b: the ally that lets the kingdom's army through its land, or &"".
	var passage_ally: StringName = &""
	var passage_cooldown := 0
	## Turns before it may start a war again after absorbing a clan (REST_TURNS).
	var rest_turns := 0
	## M26b: the relation when the war began; the leader is likelier to serve us if it was good.
	var war_relation := 0

	func losses_share() -> float:
		return 1.0 - float(strength) / max_strength if max_strength > 0 else 1.0


## Clans regrow this much faster (a national policy's burden, Policies M21d; set by KingdomState).
var regen_bonus := 0.0
var fronts: Dictionary[StringName, Front] = {}
## Board sides grown by the last annex() (not saved).
var last_expansions: Array[Vector2i] = []
## Clans at war the kingdom can no longer reach since the last end_turn(): the ally left (not saved).
var lost_paths: Array[StringName] = []
## Soldiers per clan unit and in each clan's army against the standard squad (Difficulty, M14h).
var enemy_scale := 1.0
## Difficulty.Level, set by KingdomState together with enemy_scale.
var difficulty := 1

## How strong a clan is now (GDD §15 M14h), from its strength without the difficulty's scale:
## weak below MEDIUM_FROM, strong from STRONG_FROM. Clan officers follow it (ClanOfficers).
enum Tier { WEAK, MEDIUM, STRONG }
const MEDIUM_FROM := 150
const STRONG_FROM := 400
var _diplomacy: Diplomacy


func _init(diplomacy: Diplomacy) -> void:
	_diplomacy = diplomacy
	for clan_id in diplomacy.clans:
		var data := diplomacy.clans[clan_id].data
		var front := Front.new()
		front.clan_id = clan_id
		front.strength = data.military_strength
		front.max_strength = data.military_strength
		fronts[clan_id] = front


func at_war_with(clan_id: StringName) -> bool:
	return fronts[clan_id].at_war


## Next to the kingdom's territory on the campaign map (and not annexed).
func is_neighbor(clan_id: StringName) -> bool:
	return _diplomacy.borders(clan_id)


## The clan's maximum strength on `turn`: its starting strength, GROWTH_PER_TURN more every turn,
## and SQUARE_GROWTH more for every square it took from another clan, up to MAX_SQUARE_GROWTH; the
## two add up (M29c).
func max_strength_at(clan_id: StringName, turn: int) -> int:
	var clan := _diplomacy.clans[clan_id]
	var grown := minf(MAX_GROWTH, GROWTH_PER_TURN * maxi(0, turn - 1))
	var conquered := minf(MAX_SQUARE_GROWTH[difficulty], SQUARE_GROWTH * clan.extra_squares.size())
	return roundi(clan.data.military_strength * enemy_scale * (1.0 + grown + conquered))


## Annexed by the kingdom or absorbed by another clan (M19a).
func is_gone(clan_id: StringName) -> bool:
	return _diplomacy.clans[clan_id].is_gone()


## A new game's difficulty: every clan starts at its scaled strength.
func set_enemy_scale(scale: float, turn: int = 1) -> void:
	enemy_scale = scale
	for clan_id in fronts:
		fronts[clan_id].max_strength = max_strength_at(clan_id, turn)
		fronts[clan_id].strength = fronts[clan_id].max_strength


func tier(clan_id: StringName) -> Tier:
	var strength := fronts[clan_id].strength / maxf(0.01, enemy_scale)
	if strength >= STRONG_FROM:
		return Tier.STRONG
	return Tier.MEDIUM if strength >= MEDIUM_FROM else Tier.WEAK


## Soldiers in one full clan or bandit unit of `unit` at this difficulty.
func squad_size(unit: UnitData) -> int:
	return maxi(1, roundi(unit.squad_size * enemy_scale))


## Squares the kingdom took from clans (a clan that had absorbed others brings all of them, M19a).
func count_annexed() -> int:
	var total := 0
	for clan_id in fronts:
		if fronts[clan_id].annexed:
			total += _diplomacy.clans[clan_id].squares().size()
	return total


# --- Declaring war ------------------------------------------------------------------------

func check_declare(clan_id: StringName) -> DeclareResult:
	var front := fronts[clan_id]
	if is_gone(clan_id):
		return DeclareResult.ANNEXED
	if front.at_war:
		return DeclareResult.ALREADY_AT_WAR
	if front.truce_turns > 0:
		return DeclareResult.TRUCE
	if not is_neighbor(clan_id) and joinable_ally(clan_id) == &"":
		return DeclareResult.NOT_NEIGHBOR if passage_options(clan_id).is_empty() else DeclareResult.NEEDS_PASSAGE
	return DeclareResult.OK


## The player declares war: the target turns hostile and every other clan trusts the kingdom less,
## its friends most. Breaking an alliance or a non-aggression pact costs extra with everyone.
## `join`: fight at the side of the ally already at war with it (joinable_ally; always so for a clan
## the kingdom does not border, M19b): the ally sends more soldiers and takes the beaten clan.
func declare_war(clan_id: StringName, join: bool = false) -> DeclareResult:
	var result := check_declare(clan_id)
	if result != DeclareResult.OK:
		return result
	_declare(clan_id, joinable_ally(clan_id) if join or not is_neighbor(clan_id) else &"", &"")
	return DeclareResult.OK


func _declare(clan_id: StringName, joined: StringName, passage: StringName) -> void:
	var clan := _diplomacy.clans[clan_id]
	var before := clan.relation
	_diplomacy.change_relation(clan_id, mini(clan.relation - DECLARE_RELATION_DROP, DECLARE_RELATION) - clan.relation,
			Diplomacy.MEMORY_WAR)
	var common_enemy := _diplomacy.enemy_in_clan_war(clan_id)
	for other in _diplomacy.clans:
		if other == clan_id or _diplomacy.clans[other].is_gone():
			continue
		# M19a: the clan it is fighting welcomes the help instead (GDD §42).
		if other == common_enemy:
			_diplomacy.change_relation(other, ClanWars.COMMON_ENEMY_RELATION, Diplomacy.MEMORY_COMMON_ENEMY)
		# M19b: the ally that opened its land agreed to this war.
		elif other != passage:
			_diplomacy.change_relation(other, declare_penalty(clan_id, other), Diplomacy.MEMORY_AGGRESSION)
	_start_war(clan_id)
	fronts[clan_id].war_relation = before
	fronts[clan_id].joined_ally = joined
	fronts[clan_id].passage_ally = passage
	changed.emit()
	war_declared.emit(clan_id)


# --- Through an ally (M19b, GDD §43) --------------------------------------------------------

## The ally fighting `clan_id` in a clan war now, whose war the kingdom can join, or &"".
func joinable_ally(clan_id: StringName) -> StringName:
	var enemy := _diplomacy.enemy_in_clan_war(clan_id)
	return enemy if _is_standing_ally(enemy) else &""


## The ally at whose side the kingdom fights `clan_id`, or &"" (also once that alliance is over).
func joined_ally(clan_id: StringName) -> StringName:
	var ally := fronts[clan_id].joined_ally
	return ally if _is_standing_ally(ally) else &""


## The ally whose land the kingdom's army crosses to reach `clan_id`, or &"".
func passage_ally(clan_id: StringName) -> StringName:
	var ally := fronts[clan_id].passage_ally
	return ally if _is_standing_ally(ally) else &""


## Whether the kingdom's army can reach the clan: a common border, a joined war or a passage.
func has_path(clan_id: StringName) -> bool:
	return is_neighbor(clan_id) or joined_ally(clan_id) != &"" or passage_ally(clan_id) != &""


func _is_standing_ally(clan_id: StringName) -> bool:
	return clan_id != &"" and _diplomacy.clans.has(clan_id) and not _diplomacy.clans[clan_id].is_gone() \
			and _diplomacy.clans[clan_id].is_allied()


## Allies bordering `clan_id` that could let the army through, in id order: not its friends, and not
## one fighting it already (join that war instead) unless the kingdom is at war with it too.
func passage_options(clan_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	if is_gone(clan_id) or has_path(clan_id):
		return result
	var ids := fronts.keys()
	ids.sort()
	for ally: StringName in ids:
		if ally == clan_id or not _is_standing_ally(ally) or _diplomacy.clan_distance(ally, clan_id) != 1:
			continue
		if _diplomacy.clans[ally].data.friends.has(clan_id) or _diplomacy.clans[clan_id].data.friends.has(ally):
			continue
		if _diplomacy.enemy_in_clan_war(ally) == clan_id and not fronts[clan_id].at_war:
			continue
		result.append(ally)
	return result


func passage_chance(ally: StringName, tribute: Dictionary[StringName, int]) -> float:
	var chance := PASSAGE_BASE_CHANCE + (_diplomacy.clans[ally].relation - PASSAGE_RELATION_FROM) / PASSAGE_RELATION_SCALE \
			+ _diplomacy.value_of(tribute) / PASSAGE_TRIBUTE_PER_POINT \
			+ _diplomacy.envoy * Diplomacy.ENVOY_CHANCE + _diplomacy.origin_chance
	return clampf(chance, 0.0, PASSAGE_MAX_CHANCE)


func check_passage(stockpile: Stockpile, ally: StringName, clan_id: StringName,
		tribute: Dictionary[StringName, int]) -> PassageResult:
	if not passage_options(clan_id).has(ally):
		return PassageResult.NOT_POSSIBLE
	if not fronts[clan_id].at_war and check_declare(clan_id) != DeclareResult.NEEDS_PASSAGE:
		return PassageResult.NOT_POSSIBLE
	if fronts[clan_id].passage_cooldown > 0:
		return PassageResult.COOLDOWN
	if not stockpile.can_afford(tribute):
		return PassageResult.CANNOT_AFFORD
	return PassageResult.OK


## Asks `ally` to let the army through to `clan_id`. Accepted: the tribute is paid, war is declared
## (unless it runs already) and the way stays open as long as the war and the alliance last.
## Refused: nothing is paid, no asking for PASSAGE_RETRY_TURNS turns.
func ask_passage(rng: RandomNumberGenerator, stockpile: Stockpile, ally: StringName, clan_id: StringName,
		tribute: Dictionary[StringName, int]) -> PassageResult:
	var result := check_passage(stockpile, ally, clan_id, tribute)
	if result != PassageResult.OK:
		return result
	var front := fronts[clan_id]
	if rng.randf() >= passage_chance(ally, tribute):
		front.passage_cooldown = PASSAGE_RETRY_TURNS
		changed.emit()
		return PassageResult.DECLINED
	stockpile.spend(tribute)
	if front.at_war:
		front.passage_ally = ally
		changed.emit()
	else:
		_declare(clan_id, &"", ally)
	return PassageResult.OK


## The war with the clan is over, with how the army reached it; `truce` turns of peace follow.
func end_war(clan_id: StringName, truce: int = 0) -> void:
	var front := fronts[clan_id]
	front.at_war = false
	front.joined_ally = &""
	front.passage_ally = &""
	front.truce_turns = truce


## An ally left or fell: the wars it opened the way to go on without it. Fills lost_paths.
func _drop_lost_paths() -> void:
	lost_paths.clear()
	for clan_id in fronts:
		var front := fronts[clan_id]
		if not front.at_war or (front.joined_ally == &"" and front.passage_ally == &""):
			continue
		var reached := front.joined_ally != joined_ally(clan_id) or front.passage_ally != passage_ally(clan_id)
		front.joined_ally = joined_ally(clan_id)
		front.passage_ally = passage_ally(clan_id)
		if reached and not has_path(clan_id):
			lost_paths.append(clan_id)


## Relation change for `other` if the player declared war on `clan_id` now.
func declare_penalty(clan_id: StringName, other: StringName) -> int:
	var clan := _diplomacy.clans[clan_id]
	var penalty := DECLARE_FRIEND_PENALTY if clan.data.friends.has(other) else DECLARE_OTHERS_PENALTY
	if clan.is_allied():
		penalty += BETRAY_ALLY_PENALTY
	if clan.has_pact():
		penalty += BREAK_PACT_PENALTY
	return penalty


func _start_war(clan_id: StringName) -> void:
	var front := fronts[clan_id]
	front.at_war = true
	front.war_relation = _diplomacy.clans[clan_id].relation
	front.turns_since_invasion = 0
	_diplomacy.clans[clan_id].alliance_turns = 0
	_diplomacy.clans[clan_id].pact_turns = 0
	_diplomacy.remove_agreement(clan_id)
	changed.emit()


## The clan declares war on the kingdom on its own (an event); false when it cannot right now
## (also never during a non-aggression pact, nor while it keeps the peace for a tribute, M18c).
func clan_declares_war(clan_id: StringName) -> bool:
	var clan := _diplomacy.clans[clan_id]
	if not is_neighbor(clan_id) or check_declare(clan_id) != DeclareResult.OK or clan.has_pact() \
			or _diplomacy.keeps_peace(clan_id) or (peaceful and _diplomacy.get_tier(clan_id) != Diplomacy.Tier.HOSTILE):
		return false
	_start_war(clan_id)
	return true


## No clan declares war on us while the player has not been shown diplomacy yet (Unlocks, M23d).
var calm := false
## The policy Hòa hiếu at its last stage (M30a): only Hostile clans declare war. Set by KingdomState.
var peaceful := false


## End of turn (`turn` is the turn that ends): armies grow stronger and regrow, truces count
## down, wars keep relations hostile, and hostile neighbours may declare war. Returns the clans
## that declared war this turn.
func end_turn(rng: RandomNumberGenerator, turn: int = 1) -> Array[StringName]:
	var declared: Array[StringName] = []
	_drop_lost_paths()
	for clan_id in fronts:
		var front := fronts[clan_id]
		if is_gone(clan_id):
			continue
		front.max_strength = max_strength_at(clan_id, turn + 1)
		var regen := STRENGTH_REGEN_SHARE * (CLAN_WAR_REGEN if _diplomacy.in_clan_war(clan_id) else 1.0) \
				* (1.0 + regen_bonus)
		front.strength = mini(front.max_strength, front.strength + ceili(front.max_strength * regen))
		front.truce_turns = maxi(0, front.truce_turns - 1)
		front.passage_cooldown = maxi(0, front.passage_cooldown - 1)
		front.rest_turns = maxi(0, front.rest_turns - 1)
		front.turns_since_invasion += 1
		front.attacked_this_turn = false
		front.peace_offered_this_turn = false
		var clan := _diplomacy.clans[clan_id]
		if front.at_war:
			if clan.relation > DECLARE_RELATION:
				_diplomacy.change_relation(clan_id, DECLARE_RELATION - clan.relation, Diplomacy.MEMORY_WAR)
		elif not calm and is_neighbor(clan_id) and check_declare(clan_id) == DeclareResult.OK and _declare_chance(clan_id) > 0.0 \
				and rng.randf() < _declare_chance(clan_id):
			_start_war(clan_id)
			declared.append(clan_id)
	changed.emit()
	return declared


## Chance this turn that the clan declares war on its own (0 unless Tense or Hostile, and never
## during a non-aggression pact).
func _declare_chance(clan_id: StringName) -> float:
	if _diplomacy.clans[clan_id].has_pact() or _diplomacy.keeps_peace(clan_id) or fronts[clan_id].rest_turns > 0:
		return 0.0
	var personality := _diplomacy.clans[clan_id].data.personality
	match _diplomacy.get_tier(clan_id):
		Diplomacy.Tier.HOSTILE:
			return AI_DECLARE_CHANCE[personality]
		Diplomacy.Tier.TENSE:
			return 0.0 if peaceful else AI_DECLARE_CHANCE_TENSE[personality]
	return 0.0


# --- Battles ------------------------------------------------------------------------------

## The clan (if any) that invades at the start of this turn; resets its invasion cooldown.
func pick_invader(rng: RandomNumberGenerator) -> StringName:
	var ids := fronts.keys()
	ids.sort()
	for clan_id: StringName in ids:
		var front := fronts[clan_id]
		if front.at_war and is_neighbor(clan_id) and front.strength > 0 \
				and front.turns_since_invasion >= INVASION_COOLDOWN and rng.randf() < INVASION_CHANCE:
			front.turns_since_invasion = 0
			return clan_id
	return &""


func invasion_size(clan_id: StringName) -> int:
	return roundi(fronts[clan_id].strength * INVASION_SHARE)


## Whether `turn` is still in the early part of the game at `difficulty` (Difficulty.Level).
static func is_early(turn: int, difficulty: int) -> bool:
	return turn <= EARLY_INVASION_TURNS[clampi(difficulty, 0, EARLY_INVASION_TURNS.size() - 1)]


## Whether a clan with these invaders dares to attack these defenders (M20a): otherwise it stays
## home and regrows. `rng` rolls for one that hesitates (HESITANT_MARGIN); without it, it stays.
static func dares_invade(invaders: BattleSide, defenders: BattleSide, early: bool = false,
		rng: RandomNumberGenerator = null) -> bool:
	var power := invaders.power()
	if early:
		return power >= defenders.power() * EARLY_INVADE_MARGIN
	if power >= defenders.power() * INVADE_MARGIN:
		return true
	return rng != null and power >= defenders.power() * HESITANT_MARGIN and rng.randf() < HESITANT_CHANCE


## Soldiers to send so that the invaders' power stays under EARLY_POWER_CAP × `defenders`' early in
## the game; `power_of(soldiers)` gives the power of a side of that many soldiers.
static func early_invasion_size(soldiers: int, defenders: float, early: bool, power_of: Callable) -> int:
	if not early or defenders <= 0.0:
		return soldiers
	var cap := defenders * EARLY_POWER_CAP
	# A few steps: the officers' bodyguard does not shrink with the soldiers.
	for i in 8:
		var power: float = power_of.call(soldiers)
		if power <= cap or soldiers <= 1:
			break
		soldiers = maxi(1, mini(soldiers - 1, floori(soldiers * cap / power)))
	return soldiers


## The clan's soldiers as battle units, split by its army_units weights into squads.
func create_clan_side(clan_id: StringName, soldiers: int, units: Dictionary[StringName, UnitData]) -> BattleSide:
	var side := BattleSide.new(_diplomacy.clans[clan_id].data.display_name)
	side.color = _diplomacy.clans[clan_id].data.color
	add_clan_units(side, clan_id, soldiers, units)
	return side


## Adds `soldiers` of the clan to `side`. `lent` marks them as sent to help another army
## (BattleSide.Unit.ally), so their losses come out of this clan's strength.
func add_clan_units(side: BattleSide, clan_id: StringName, soldiers: int, units: Dictionary[StringName, UnitData],
		lent: bool = false) -> void:
	var data := _diplomacy.clans[clan_id].data
	var total_weight := 0.0
	for unit_id in data.army_units:
		total_weight += data.army_units[unit_id]
	if total_weight <= 0.0:
		return
	var remaining := soldiers
	var ids := data.army_units.keys()
	var shares: Array = []
	for i in ids.size():
		var unit: UnitData = units.get(ids[i])
		if unit == null:
			continue
		var share := remaining if i == ids.size() - 1 else roundi(soldiers * data.army_units[ids[i]] / total_weight)
		share = mini(share, remaining)
		remaining -= share
		shares.append([unit, share])
	add_squads(side, shares, MAX_LENT_UNITS if lent else MAX_ENEMY_UNITS, data if lent else null)


## Adds each [UnitData, soldiers] of `shares` to `side` in squads, at most `max_units` units in all:
## the usual squad_size, every squad grown alike when there are more soldiers than that fits (a big
## army on Hard / Legendary made 50+ units and the battle lagged, since its cost grows with the square
## of the units; the soldiers and the strength stay the same, only gathered into fewer units).
func add_squads(side: BattleSide, shares: Array, max_units: int = MAX_ENEMY_UNITS, ally: ClanData = null) -> void:
	var sizes := bulk_squads(shares, max_units)
	for i in shares.size():
		var unit: UnitData = shares[i][0]
		var share: int = shares[i][1]
		while share > 0:
			var squad := mini(share, sizes[i])
			side.add_unit(unit, squad, null, ally)
			share -= squad


## Soldiers per squad for each [UnitData, soldiers] of `shares` so they make at most `max_units`
## units (more only when there are more kinds of troops than that).
func bulk_squads(shares: Array, max_units: int = MAX_ENEMY_UNITS) -> Array[int]:
	var growth := 1.0
	while true:
		var sizes: Array[int] = []
		var count := 0
		for pair in shares:
			var size := maxi(1, ceili(squad_size(pair[0]) * growth))
			sizes.append(size)
			if pair[1] > 0:
				count += ceili(float(pair[1]) / size)
		if count <= max_units or growth > 1000.0:
			return sizes
		growth *= 1.1
	return []


func lose_soldiers(clan_id: StringName, amount: int) -> void:
	var front := fronts[clan_id]
	front.strength = maxi(0, front.strength - amount)
	changed.emit()


## `has_army`: whether the kingdom has at least one squad.
func check_attack(clan_id: StringName, has_army: bool) -> AttackResult:
	var front := fronts[clan_id]
	if is_gone(clan_id):
		return AttackResult.ANNEXED
	if not front.at_war:
		return AttackResult.NOT_AT_WAR
	if not has_path(clan_id):
		return AttackResult.NO_PATH
	if front.attacked_this_turn:
		return AttackResult.ALREADY_ATTACKED
	if not has_army:
		return AttackResult.NO_ARMY
	return AttackResult.OK


func mark_attacked(clan_id: StringName) -> void:
	fronts[clan_id].attacked_this_turn = true
	changed.emit()


# --- Annexation ---------------------------------------------------------------------------

func should_annex(clan_id: StringName) -> bool:
	var front := fronts[clan_id]
	return front.at_war and front.strength < front.max_strength * ANNEX_THRESHOLD


## The clan surrenders and joins the kingdom with every square it holds; the clans around them now
## border the kingdom. The board grows on every CLANS_PER_EXPANSION-th square taken (EXPANSION_ORDER,
## clockwise from the top, EXPANSION_LIMIT times at most): `last_expansions` lists the sides grown
## by this annexation (several for a clan holding several squares, M19a). Returns the last of them,
## or Vector2i.ZERO when the board does not grow.
func annex(clan_id: StringName) -> Vector2i:
	var front := fronts[clan_id]
	var before := count_annexed()
	front.annexed = true
	end_war(clan_id)
	_diplomacy.clans[clan_id].annexed = true
	_diplomacy.clans[clan_id].alliance_turns = 0
	_diplomacy.remove_agreement(clan_id)
	changed.emit()
	last_expansions.clear()
	for index in range(before / CLANS_PER_EXPANSION, count_annexed() / CLANS_PER_EXPANSION):
		if expansion_side(index) != Vector2i.ZERO:
			last_expansions.append(expansion_side(index))
	return last_expansions.back() if not last_expansions.is_empty() else Vector2i.ZERO


## Annexations still needed before the board next grows (0 once it has grown EXPANSION_LIMIT times).
func annexations_to_expand() -> int:
	var annexed := count_annexed()
	if annexed / CLANS_PER_EXPANSION >= EXPANSION_LIMIT:
		return 0
	return CLANS_PER_EXPANSION - annexed % CLANS_PER_EXPANSION


## The board side the `index`-th expansion (0-based) adds land to, or ZERO past EXPANSION_LIMIT.
static func expansion_side(index: int) -> Vector2i:
	if index >= EXPANSION_LIMIT:
		return Vector2i.ZERO
	return EXPANSION_ORDER[index % EXPANSION_ORDER.size()]


# --- Peace --------------------------------------------------------------------------------

func peace_chance(clan_id: StringName, tribute: Dictionary[StringName, int]) -> float:
	var front := fronts[clan_id]
	var chance := PEACE_BASE_CHANCE + PEACE_LOSSES_WEIGHT * front.losses_share() \
			+ _diplomacy.clans[clan_id].relation / 200.0 + _diplomacy.value_of(tribute) / PEACE_TRIBUTE_PER_POINT \
			+ _diplomacy.envoy * Diplomacy.ENVOY_CHANCE + _diplomacy.origin_chance
	return clampf(chance, 0.0, PEACE_MAX_CHANCE)


func check_peace(stockpile: Stockpile, clan_id: StringName, tribute: Dictionary[StringName, int]) -> PeaceResult:
	var front := fronts[clan_id]
	if not front.at_war:
		return PeaceResult.NOT_AT_WAR
	if front.peace_offered_this_turn:
		return PeaceResult.ASKED_THIS_TURN
	if not stockpile.can_afford(tribute):
		return PeaceResult.CANNOT_AFFORD
	return PeaceResult.OK


## Offers peace (with optional tribute, paid only if accepted). Accepting ends the war, lifts the
## relation to at least Tense and starts a truce. One offer per clan per turn.
func propose_peace(rng: RandomNumberGenerator, stockpile: Stockpile, clan_id: StringName,
		tribute: Dictionary[StringName, int]) -> PeaceResult:
	var result := check_peace(stockpile, clan_id, tribute)
	if result != PeaceResult.OK:
		return result
	var front := fronts[clan_id]
	front.peace_offered_this_turn = true
	if rng.randf() >= peace_chance(clan_id, tribute):
		changed.emit()
		return PeaceResult.DECLINED
	stockpile.spend(tribute)
	end_war(clan_id, TRUCE_TURNS)
	var relation := _diplomacy.clans[clan_id].relation
	if relation < PEACE_MIN_RELATION:
		_diplomacy.change_relation(clan_id, PEACE_MIN_RELATION - relation, Diplomacy.MEMORY_WAR)
	changed.emit()
	peace_made.emit(clan_id)
	return PeaceResult.OK


static func describe_declare(result: DeclareResult) -> String:
	match result:
		DeclareResult.OK:
			return "Đã tuyên chiến!"
		DeclareResult.ANNEXED:
			return "Gia tộc này đã bị sáp nhập."
		DeclareResult.NOT_NEIGHBOR:
			return "Không giáp biên, chưa thể gây chiến."
		DeclareResult.ALREADY_AT_WAR:
			return "Đang chiến tranh."
		DeclareResult.TRUCE:
			return "Đang trong thời gian đình chiến."
		DeclareResult.NEEDS_PASSAGE:
			return "Không giáp biên: phải xin đồng minh cho mượn đường."
	return ""


static func describe_attack(result: AttackResult) -> String:
	match result:
		AttackResult.OK:
			return "Sẵn sàng tấn công."
		AttackResult.ANNEXED:
			return "Gia tộc này đã bị sáp nhập."
		AttackResult.NOT_AT_WAR:
			return "Phải tuyên chiến trước khi tấn công."
		AttackResult.ALREADY_ATTACKED:
			return "Lượt này đã tấn công họ rồi."
		AttackResult.NO_ARMY:
			return "Bạn không có quân để tấn công."
		AttackResult.NO_PATH:
			return "Không có đường tới họ: phải giáp biên hoặc mượn đường đồng minh."
	return ""


static func describe_passage(result: PassageResult) -> String:
	match result:
		PassageResult.OK:
			return "Họ đồng ý cho mượn đường. Đã tuyên chiến!"
		PassageResult.DECLINED:
			return "Họ từ chối cho mượn đường. Hỏi lại sau %d lượt." % PASSAGE_RETRY_TURNS
		PassageResult.NOT_POSSIBLE:
			return "Không có đồng minh nào mở được đường tới gia tộc này."
		PassageResult.COOLDOWN:
			return "Vừa bị từ chối cho mượn đường, cần đợi thêm."
		PassageResult.CANNOT_AFFORD:
			return "Không đủ tài nguyên để cống nạp."
	return ""


static func describe_peace(result: PeaceResult) -> String:
	match result:
		PeaceResult.OK:
			return "Họ chấp nhận nghị hòa! Đình chiến %d lượt." % TRUCE_TURNS
		PeaceResult.DECLINED:
			return "Họ từ chối nghị hòa. Hãy thử lại vào lượt sau."
		PeaceResult.NOT_AT_WAR:
			return "Không có chiến tranh."
		PeaceResult.ASKED_THIS_TURN:
			return "Lượt này đã đề nghị hòa rồi."
		PeaceResult.CANNOT_AFFORD:
			return "Không đủ tài nguyên để bồi thường."
	return ""


# --- Save (GDD §10.1) ---------------------------------------------------------------------

## Front fields written as they are (ints and bools). max_strength comes from the clan data and
## the turn (max_strength_at) so rebalancing applies to old saves.
const SAVED_FRONT_FIELDS: Array[StringName] = [&"at_war", &"annexed", &"strength", &"truce_turns",
		&"turns_since_invasion", &"attacked_this_turn", &"peace_offered_this_turn", &"passage_cooldown", &"war_relation", &"rest_turns"]
## Clan ids, &"" = none (M19b).
const SAVED_FRONT_ALLIES: Array[StringName] = [&"joined_ally", &"passage_ally"]


func to_save() -> Dictionary:
	var result := {}
	for clan_id in fronts:
		var entry := {}
		for field in SAVED_FRONT_FIELDS:
			entry[String(field)] = fronts[clan_id].get(field)
		for field in SAVED_FRONT_ALLIES:
			entry[String(field)] = String(fronts[clan_id].get(field))
		result[String(clan_id)] = entry
	return result


func load_save(data: Dictionary, turn: int = 1) -> void:
	for clan_id in fronts:
		fronts[clan_id].max_strength = max_strength_at(clan_id, turn)
	for clan_name: String in data:
		var front: Front = fronts.get(StringName(clan_name))
		if front == null:
			continue
		var entry: Dictionary = data[clan_name]
		for field in SAVED_FRONT_FIELDS:
			if entry.has(String(field)):
				front.set(field, Diplomacy._plain(entry[String(field)], front.get(field)))
		for field in SAVED_FRONT_ALLIES:
			front.set(field, StringName(entry.get(String(field), "")))
		front.strength = mini(front.strength, front.max_strength)
	changed.emit()

class_name ClanWars
extends RefCounted
## Wars between the AI clans on the 6×6 map (GDD §42, M19a): bordering clans that are not friends
## fight now and then, each side wearing the other down every turn (no battle is played), until the
## loser is absorbed (the winner takes its squares and may grow Wars.SQUARE_GROWTH stronger for each) or the
## two agree to a truce. Pure logic, owned by KingdomState (rng seed + 12).

## At most this many clan wars at once on the map; a clan fights one war at a time.
const MAX_WARS := 3
## No clan war before this turn.
const FIRST_TURN := 10
## Chance per turn that a clan starts a war, by personality: PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED.
const DECLARE_CHANCE: Array[float] = [0.005, 0.04, 0.01, 0.0]
## A clan only attacks a neighbor it outnumbers this many times; every step beyond raises the
## chance (×ratio / MIN_RATIO, at most ×MAX_WEAKNESS_FACTOR). From Wars.HESITANT_MARGIN on it may
## already, at Wars.HESITANT_CHANCE of the chance (M29c).
const MIN_RATIO := 1.2
const MAX_WEAKNESS_FACTOR := 3.0
## Each war turn a side loses this share of the other side's strength × a roll in DAMAGE_ROLL.
const DAMAGE_SHARE := 0.08
const DAMAGE_ROLL := Vector2(0.5, 1.5)
## After TRUCE_AFTER turns of war, TRUCE_CHANCE a turn that both sides stop; then TRUCE_TURNS of peace.
const TRUCE_AFTER := 15
const TRUCE_CHANCE := 0.1
const TRUCE_TURNS := 10
## Relation with the kingdom when it helps a defender (EventBattles.CLAN_AID) or refuses to.
const AID_WON_RELATION := 15
const AID_LOST_RELATION := 4
const AID_REFUSED_RELATION := -5
## The attacker's share of strength met by the kingdom's detachment, and lost when it wins.
const AID_ENEMY_SHARE := 0.3
const AID_WIN_DAMAGE := 0.25
## Relation the attacker's enemy gives the kingdom for attacking it (GDD §42 "kẻ thù chung").
const COMMON_ENEMY_RELATION := 10
## M19b (GDD §43): a clan out of the kingdom's reach that hates it turns on the kingdom's ally next
## to it. Feud (0 … −100) drop per turn by the hater's relation tier with the kingdom, recovery when
## the reason is gone, and the level at which it declares war on the ally.
const FEUD_HOSTILE_DROP := 10
const FEUD_TENSE_DROP := 5
const FEUD_RECOVERY := 5
const FEUD_WAR := -60
## Feuds from here on are shown to the player.
const FEUD_WARNING := -20
## The hater waits while it has less than this share of the ally's soldiers.
const FEUD_MIN_RATIO := 0.8
## After such a war starts, the feud falls back to this.
const FEUD_AFTER_WAR := -20
## Refusing the ally's call to arms ends the alliance and costs this relation.
const CALL_REFUSED_RELATION := -20


## One war between two clans: the attacker started it.
class ClanWar:
	extends RefCounted
	var attacker: StringName
	var defender: StringName
	var turns := 0
	## Started over the defender's alliance with the kingdom (M19b); one such war at a time.
	var feud := false

	func has(clan_id: StringName) -> bool:
		return attacker == clan_id or defender == clan_id

	func enemy_of(clan_id: StringName) -> StringName:
		return defender if clan_id == attacker else attacker


var wars: Array[ClanWar] = []
## Truces: key(a, b) -> turns left.
var truces: Dictionary[String, int] = {}
## M19b: "hater>ally" -> how their relation fell over the kingdom (negative; missing = 0).
var feuds: Dictionary[String, int] = {}
## M19b: an ally attacked over its alliance with the kingdom calls for help: {"ally", "enemy"}, or {}.
var pending_call: Dictionary = {}
var rng := RandomNumberGenerator.new()


static func key(a: StringName, b: StringName) -> String:
	return "%s|%s" % [a, b] if String(a) < String(b) else "%s|%s" % [b, a]


func war_of(clan_id: StringName) -> ClanWar:
	for war in wars:
		if war.has(clan_id):
			return war
	return null


func at_war_any(clan_id: StringName) -> bool:
	return war_of(clan_id) != null


func at_war(a: StringName, b: StringName) -> bool:
	var war := war_of(a)
	return war != null and war.has(b)


## The clan fighting `clan_id` now, or &"".
func enemy_of(clan_id: StringName) -> StringName:
	var war := war_of(clan_id)
	return war.enemy_of(clan_id) if war != null else &""


## Clans `clan_id` has absorbed, in clan order.
static func absorbed_by(diplomacy: Diplomacy, clan_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for other in diplomacy.clans:
		if diplomacy.clans[other].absorbed_by == clan_id:
			result.append(other)
	return result


## Whether `attacker` could start a war on `defender` now (rolls aside).
func can_attack(state: KingdomState, attacker: StringName, defender: StringName) -> bool:
	var diplomacy := state.diplomacy
	if attacker == defender or diplomacy.clans[attacker].is_gone() or diplomacy.clans[defender].is_gone():
		return false
	if state.wars.fronts[attacker].rest_turns > 0 or at_war_any(attacker) or at_war_any(defender) or truces.has(key(attacker, defender)):
		return false
	if diplomacy.clans[attacker].data.friends.has(defender) or diplomacy.clans[defender].data.friends.has(attacker):
		return false
	if diplomacy.clan_distance(attacker, defender) != 1:
		return false
	return state.wars.fronts[attacker].strength >= state.wars.fronts[defender].strength * Wars.HESITANT_MARGIN


## Chance this turn that `attacker` starts a war on `defender` (0 when it cannot).
func declare_chance(state: KingdomState, attacker: StringName, defender: StringName) -> float:
	if not can_attack(state, attacker, defender):
		return 0.0
	var base: float = DECLARE_CHANCE[state.diplomacy.clans[attacker].data.personality]
	var ratio := float(state.wars.fronts[attacker].strength) / maxf(1.0, state.wars.fronts[defender].strength)
	if ratio < MIN_RATIO:
		return base * Wars.HESITANT_CHANCE
	return base * clampf(ratio / MIN_RATIO, 1.0, MAX_WEAKNESS_FACTOR)


func start_war(attacker: StringName, defender: StringName) -> ClanWar:
	var war := ClanWar.new()
	war.attacker = attacker
	war.defender = defender
	wars.append(war)
	return war


## End of turn (`turn` is the turn that ends): truces count down, every war wears both sides down
## and may end in an absorption or a truce, then clans may start new wars. Returns
## {"declared": [[attacker, defender]], "truces": [[a, b]], "absorbed": [{"winner", "loser",
## "squares", "allied", "neighbor" (the loser was the kingdom's ally / bordered it)}],
## "joint_ended": [clan] (wars the kingdom had joined that ended with the ally's truce),
## "feud_wars": [[attacker, ally]]} (empty arrays when nothing happened).
func end_turn(state: KingdomState, turn: int) -> Dictionary:
	var report := {"declared": [], "truces": [], "absorbed": [], "joint_ended": [], "feud_wars": []}
	for pair in truces.keys():
		truces[pair] -= 1
		if truces[pair] <= 0:
			truces.erase(pair)
	for war in wars.duplicate():
		if state.diplomacy.clans[war.attacker].is_gone() or state.diplomacy.clans[war.defender].is_gone():
			wars.erase(war)
			continue
		war.turns += 1
		_fight(state, war)
		var loser := _loser(state, war)
		if loser != &"":
			var winner: StringName = war.enemy_of(loser)
			var allied := state.diplomacy.clans[loser].is_allied()
			var neighbor := state.diplomacy.borders(loser)
			report.absorbed.append({"winner": winner, "loser": loser, "allied": allied, "neighbor": neighbor,
					"squares": absorb(state, winner, loser, turn)})
		elif war.turns >= TRUCE_AFTER and rng.randf() < TRUCE_CHANCE:
			wars.erase(war)
			truces[key(war.attacker, war.defender)] = TRUCE_TURNS
			report.truces.append([war.attacker, war.defender])
			# The kingdom's joined war ends with the ally's (M19b).
			for enemy: StringName in [war.attacker, war.defender]:
				if state.wars.at_war_with(enemy) and state.wars.joined_ally(enemy) == war.enemy_of(enemy):
					state.wars.end_war(enemy, Wars.TRUCE_TURNS)
					report.joint_ended.append(enemy)
	_grow_feuds(state)
	if turn >= FIRST_TURN:
		_feud_wars(state, report)
		_declarations(state, report)
	return report


## Each side loses DAMAGE_SHARE of the other's strength (taken before either loses), × a roll.
func _fight(state: KingdomState, war: ClanWar) -> void:
	var fronts := state.wars.fronts
	var hit_defender := roundi(fronts[war.attacker].strength * DAMAGE_SHARE * rng.randf_range(DAMAGE_ROLL.x, DAMAGE_ROLL.y))
	var hit_attacker := roundi(fronts[war.defender].strength * DAMAGE_SHARE * rng.randf_range(DAMAGE_ROLL.x, DAMAGE_ROLL.y))
	fronts[war.defender].strength = maxi(0, fronts[war.defender].strength - hit_defender)
	fronts[war.attacker].strength = maxi(0, fronts[war.attacker].strength - hit_attacker)


## The side that fell below Wars.ANNEX_THRESHOLD of its maximum (the weaker share if both), or &"".
func _loser(state: KingdomState, war: ClanWar) -> StringName:
	var fronts := state.wars.fronts
	var attacker_share := fronts[war.attacker].strength / maxf(1.0, fronts[war.attacker].max_strength)
	var defender_share := fronts[war.defender].strength / maxf(1.0, fronts[war.defender].max_strength)
	if minf(attacker_share, defender_share) >= Wars.ANNEX_THRESHOLD:
		return &""
	return war.attacker if attacker_share < defender_share else war.defender


## `winner` absorbs `loser`: every square of the loser becomes the winner's, whose maximum
## strength grows with them (its soldiers follow by regrowing) and who rests Wars.REST_TURNS, the loser is gone with its officers, and
## every treaty or war the kingdom had with it ends. Returns the number of squares taken.
func absorb(state: KingdomState, winner: StringName, loser: StringName, turn: int) -> int:
	var diplomacy := state.diplomacy
	var taken := diplomacy.clans[loser].squares()
	diplomacy.clans[winner].extra_squares.append_array(taken)
	var lost := diplomacy.clans[loser]
	lost.extra_squares.clear()
	lost.absorbed_by = winner
	lost.alliance_turns = 0
	lost.pact_turns = 0
	lost.tribute_peace = 0
	diplomacy.remove_agreement(loser)
	var front := state.wars.fronts[loser]
	state.wars.end_war(loser)
	front.strength = 0
	var gainer := state.wars.fronts[winner]
	gainer.max_strength = state.wars.max_strength_at(winner, turn + 1)
	gainer.rest_turns = Wars.REST_TURNS[state.wars.difficulty]
	for war in wars.duplicate():
		if war.has(loser):
			wars.erase(war)
	for pair in truces.keys():
		if pair.split("|").has(String(loser)):
			truces.erase(pair)
	for pair in feuds.keys():
		if pair.split(">").has(String(loser)):
			feuds.erase(pair)
	state.clan_officers.staffs.erase(loser)
	state.wars.changed.emit()
	diplomacy.changed.emit()
	return taken.size()


## Clans in id order roll to attack their weakest neighbor they may attack, while fewer than
## MAX_WARS wars run.
func _declarations(state: KingdomState, report: Dictionary) -> void:
	var ids: Array = state.diplomacy.clans.keys()
	ids.sort()
	for attacker: StringName in ids:
		if wars.size() >= MAX_WARS:
			return
		var target := &""
		for defender: StringName in ids:
			if can_attack(state, attacker, defender) and (target == &""
					or state.wars.fronts[defender].strength < state.wars.fronts[target].strength):
				target = defender
		if target != &"" and rng.randf() < declare_chance(state, attacker, target):
			start_war(attacker, target)
			report.declared.append([attacker, target])


# --- Feuds over the kingdom's alliances (M19b, GDD §43) -------------------------------------

static func feud_key(hater: StringName, ally: StringName) -> String:
	return "%s>%s" % [hater, ally]


func feud(hater: StringName, ally: StringName) -> int:
	return feuds.get(feud_key(hater, ally), 0)


## How much the feud of `hater` with `ally` grows this turn (0 when it has no reason to): the hater
## is Tense or Hostile toward the kingdom, does not border it, stands next to its ally and is not
## that ally's friend.
func feud_drop(state: KingdomState, hater: StringName, ally: StringName) -> int:
	var diplomacy := state.diplomacy
	var clan := diplomacy.clans[hater]
	if hater == ally or clan.is_gone() or clan.is_allied() or clan.has_pact() or diplomacy.borders(hater) \
			or diplomacy.clans[ally].is_gone() or not diplomacy.clans[ally].is_allied():
		return 0
	if clan.data.friends.has(ally) or diplomacy.clans[ally].data.friends.has(hater) \
			or diplomacy.clan_distance(hater, ally) != 1:
		return 0
	match diplomacy.get_tier(hater):
		Diplomacy.Tier.HOSTILE:
			return FEUD_HOSTILE_DROP
		Diplomacy.Tier.TENSE:
			return FEUD_TENSE_DROP
	return 0


## Feuds bad enough to show, worst first: [{"hater", "ally", "value"}].
func visible_feuds() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for pair in feuds:
		if feuds[pair] <= FEUD_WARNING:
			var names: PackedStringArray = pair.split(">")
			result.append({"hater": StringName(names[0]), "ally": StringName(names[1]), "value": feuds[pair]})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.value < b.value)
	return result


func _grow_feuds(state: KingdomState) -> void:
	for pair in feuds.keys():
		var names: PackedStringArray = pair.split(">")
		if feud_drop(state, StringName(names[0]), StringName(names[1])) == 0:
			feuds[pair] += FEUD_RECOVERY
			if feuds[pair] >= 0:
				feuds.erase(pair)
	for ally in state.alliances.allies():
		for hater in state.diplomacy.clans:
			var drop := feud_drop(state, hater, ally)
			if drop > 0 and not at_war(hater, ally):
				feuds[feud_key(hater, ally)] = maxi(-100, feud(hater, ally) - drop)


## The worst feud past FEUD_WAR becomes a war on the kingdom's ally, which calls the kingdom to arms
## (pending_call) unless the kingdom fights that clan already. One feud war at a time; it does not
## count toward MAX_WARS.
func _feud_wars(state: KingdomState, report: Dictionary) -> void:
	if wars.any(func(war: ClanWar) -> bool: return war.feud):
		return
	for entry in visible_feuds():
		var hater: StringName = entry.hater
		var ally: StringName = entry.ally
		if entry.value > FEUD_WAR:
			return
		if feud_drop(state, hater, ally) == 0 or at_war_any(hater) or at_war_any(ally) or truces.has(key(hater, ally)):
			continue
		if state.wars.fronts[hater].truce_turns > 0 or state.wars.fronts[hater].rest_turns > 0 \
				or state.wars.fronts[hater].strength < state.wars.fronts[ally].strength * FEUD_MIN_RATIO:
			continue
		start_war(hater, ally).feud = true
		feuds[feud_key(hater, ally)] = FEUD_AFTER_WAR
		report.declared.append([hater, ally])
		report.feud_wars.append([hater, ally])
		if not state.wars.at_war_with(hater):
			pending_call = {"ally": ally, "enemy": hater}
		return


## Whether the call to arms still stands (the ally is an ally and still fights that clan).
func call_holds(state: KingdomState) -> bool:
	return not pending_call.is_empty() and state.wars.joinable_ally(pending_call.enemy) == pending_call.ally \
			and state.wars.check_declare(pending_call.enemy) == Wars.DeclareResult.OK


## The kingdom answers the call: it joins the ally's war, or loses the alliance and
## CALL_REFUSED_RELATION.
func answer_call(state: KingdomState, accepted: bool) -> void:
	if not call_holds(state):
		pending_call = {}
		return
	var ally: StringName = pending_call.ally
	var enemy: StringName = pending_call.enemy
	pending_call = {}
	if accepted:
		state.wars.declare_war(enemy, true)
		return
	state.diplomacy.clans[ally].alliance_turns = 0
	state.diplomacy.change_relation(ally, CALL_REFUSED_RELATION, Diplomacy.MEMORY_TREATY)


## The kingdom's detachment helped the defender of `attacker`'s war and won: the attacker loses
## AID_WIN_DAMAGE of its strength.
func aid_won(state: KingdomState, attacker: StringName) -> void:
	var front := state.wars.fronts[attacker]
	front.strength = maxi(0, front.strength - roundi(front.strength * AID_WIN_DAMAGE))
	state.wars.changed.emit()


func to_save() -> Dictionary:
	var saved_wars := []
	for war in wars:
		saved_wars.append({"attacker": String(war.attacker), "defender": String(war.defender), "turns": war.turns,
				"feud": war.feud})
	var saved_call := {}
	for field: String in pending_call:
		saved_call[field] = String(pending_call[field])
	return {"wars": saved_wars, "truces": truces.duplicate(), "feuds": feuds.duplicate(), "call": saved_call}


## {} (older saves): no wars, no truces. Wars naming clans no longer in the data are dropped.
func load_save(data: Dictionary, diplomacy: Diplomacy) -> void:
	wars.clear()
	truces.clear()
	feuds.clear()
	pending_call = {}
	for entry: Dictionary in data.get("wars", []):
		var attacker := StringName(entry.attacker)
		var defender := StringName(entry.defender)
		if diplomacy.clans.has(attacker) and diplomacy.clans.has(defender):
			var war := start_war(attacker, defender)
			war.turns = int(entry.turns)
			war.feud = bool(entry.get("feud", false))
	var saved: Dictionary = data.get("truces", {})
	for pair: String in saved:
		truces[pair] = int(saved[pair])
	var saved_feuds: Dictionary = data.get("feuds", {})
	for pair: String in saved_feuds:
		var names: PackedStringArray = pair.split(">")
		if names.size() == 2 and diplomacy.clans.has(StringName(names[0])) and diplomacy.clans.has(StringName(names[1])):
			feuds[pair] = int(saved_feuds[pair])
	var saved_call: Dictionary = data.get("call", {})
	if diplomacy.clans.has(StringName(saved_call.get("ally", ""))) and diplomacy.clans.has(StringName(saved_call.get("enemy", ""))):
		pending_call = {"ally": StringName(saved_call.ally), "enemy": StringName(saved_call.enemy)}

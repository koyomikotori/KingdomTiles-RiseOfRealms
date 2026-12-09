class_name ClanWars
extends RefCounted
## Wars between the AI clans on the 6×6 map (GDD §42, M19a): bordering clans that are not friends
## fight now and then, each side wearing the other down every turn (no battle is played), until the
## loser is absorbed (the winner takes its squares and grows SQUARE_GROWTH stronger for each) or the
## two agree to a truce. Pure logic, owned by KingdomState (rng seed + 12).

## At most this many clan wars at once on the map; a clan fights one war at a time.
const MAX_WARS := 3
## No clan war before this turn.
const FIRST_TURN := 10
## Chance per turn that a clan starts a war, by personality: PEACEFUL, AGGRESSIVE, MERCHANT, ISOLATED.
const DECLARE_CHANCE: Array[float] = [0.005, 0.04, 0.01, 0.0]
## A clan only attacks a neighbor it outnumbers this many times; every step beyond raises the
## chance (×ratio / MIN_RATIO, at most ×MAX_WEAKNESS_FACTOR).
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


## One war between two clans: the attacker started it.
class ClanWar:
	extends RefCounted
	var attacker: StringName
	var defender: StringName
	var turns := 0

	func has(clan_id: StringName) -> bool:
		return attacker == clan_id or defender == clan_id

	func enemy_of(clan_id: StringName) -> StringName:
		return defender if clan_id == attacker else attacker


var wars: Array[ClanWar] = []
## Truces: key(a, b) -> turns left.
var truces: Dictionary[String, int] = {}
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
	if at_war_any(attacker) or at_war_any(defender) or truces.has(key(attacker, defender)):
		return false
	if diplomacy.clans[attacker].data.friends.has(defender) or diplomacy.clans[defender].data.friends.has(attacker):
		return false
	if diplomacy.clan_distance(attacker, defender) != 1:
		return false
	return state.wars.fronts[attacker].strength >= state.wars.fronts[defender].strength * MIN_RATIO


## Chance this turn that `attacker` starts a war on `defender` (0 when it cannot).
func declare_chance(state: KingdomState, attacker: StringName, defender: StringName) -> float:
	if not can_attack(state, attacker, defender):
		return 0.0
	var base: float = DECLARE_CHANCE[state.diplomacy.clans[attacker].data.personality]
	var ratio := float(state.wars.fronts[attacker].strength) / maxf(1.0, state.wars.fronts[defender].strength)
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
## "squares", "allied", "neighbor" (the loser was the kingdom's ally / bordered it)}]} (empty arrays
## when nothing happened).
func end_turn(state: KingdomState, turn: int) -> Dictionary:
	var report := {"declared": [], "truces": [], "absorbed": []}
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
	if turn >= FIRST_TURN:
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


## `winner` absorbs `loser`: every square of the loser becomes the winner's, the winner's strength
## grows SQUARE_GROWTH per square (current and maximum), the loser is gone with its officers, and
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
	front.at_war = false
	front.truce_turns = 0
	front.strength = 0
	var gainer := state.wars.fronts[winner]
	gainer.max_strength = state.wars.max_strength_at(winner, turn + 1)
	gainer.strength = mini(gainer.max_strength, roundi(gainer.strength * pow(Wars.SQUARE_GROWTH, taken.size())))
	for war in wars.duplicate():
		if war.has(loser):
			wars.erase(war)
	for pair in truces.keys():
		if pair.split("|").has(String(loser)):
			truces.erase(pair)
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


## The kingdom's detachment helped the defender of `attacker`'s war and won: the attacker loses
## AID_WIN_DAMAGE of its strength.
func aid_won(state: KingdomState, attacker: StringName) -> void:
	var front := state.wars.fronts[attacker]
	front.strength = maxi(0, front.strength - roundi(front.strength * AID_WIN_DAMAGE))
	state.wars.changed.emit()


func to_save() -> Dictionary:
	var saved_wars := []
	for war in wars:
		saved_wars.append({"attacker": String(war.attacker), "defender": String(war.defender), "turns": war.turns})
	return {"wars": saved_wars, "truces": truces.duplicate()}


## {} (older saves): no wars, no truces. Wars naming clans no longer in the data are dropped.
func load_save(data: Dictionary, diplomacy: Diplomacy) -> void:
	wars.clear()
	truces.clear()
	for entry: Dictionary in data.get("wars", []):
		var attacker := StringName(entry.attacker)
		var defender := StringName(entry.defender)
		if diplomacy.clans.has(attacker) and diplomacy.clans.has(defender):
			start_war(attacker, defender).turns = int(entry.turns)
	var saved: Dictionary = data.get("truces", {})
	for pair: String in saved:
		truces[pair] = int(saved[pair])

class_name Tournament
extends SparMatch
## The tournament of the realm (M27e, GDD §53e): eight fighters, three knockout rounds. The player
## fights every match of the general they send by hand (SparScreen with `match_spar`); the others are
## decided by strength and luck. Each round the rival is harder: better timing is needed, they bear
## and hit more, and the finalist fights with feints and double blows. Pure rules; owned by
## RealmEvents.tournament.

const FIGHTERS := 8
const ROUNDS := 3
const ROUND_NAMES: Array[String] = ["Tứ kết", "Bán kết", "Chung kết"]
## Our side by round: the Spar difficulty tier, the rival's health and the share of their damage.
const TIERS: Array[int] = [1, 2, 3]
const RIVAL_HP: Array[int] = [100, 120, 140]
const DAMAGE: Array[float] = [1.0, 1.1, 1.2]
## From the semi-final on every rival feints; the finalist also strikes twice and turns our misses.
const FEINTS: Array[float] = [0.0, 0.25, 0.4]
const FINAL_DAMAGE := 17
const FINAL_BORROW := 1.4
const NAMES: Array[String] = ["Trúc Phong", "Thiết Sơn", "Bạch Vân", "Hồng Liên", "Độc Cô", "Mộ Dung", "Lãnh Nguyệt",
		"Cuồng Lang", "Vô Ảnh", "Thanh Hạc"]

## The champion's prize.
const LOYALTY := 15
const XP_SHARE := 1.0
const PRIZE: Dictionary[StringName, int] = {&"ore": 60, &"hardwood": 60, &"horses": 60}

## [{"name", "kind" (Spar.RIVALS), "from": nation id, "strength"}]; ours is OURS once `general` is sent.
var fighters: Array[Dictionary] = []
const OURS := 0
var general: General
## Who is left before each round, in bracket order: [[8 indexes], [4], [2], [1]].
var rounds: Array[Array] = []
## Knocked out, or the champion.
var over := false
## The champion's prize once won: {"item", "refund", "goods"}.
var prize := {}
var rng := RandomNumberGenerator.new()


## Seven fighters from the nations; the first place is kept for our general.
func gather(realm: Realm, random: RandomNumberGenerator) -> void:
	rng.seed = random.randi()
	var homes: Array[StringName] = []
	for nation: Realm.Nation in realm.nations.values():
		if not Realm.is_outsider(nation.id):
			homes.append(nation.id)
	fighters = [{"name": "", "kind": &"", "from": Realm.PLAYER, "strength": 0.0}]
	var names := NAMES.duplicate()
	for i in FIGHTERS - 1:
		fighters.append({"name": names.pop_at(rng.randi() % names.size()),
				"kind": Spar.RIVALS[(i + rng.randi() % 2) % Spar.RIVALS.size()].kind,
				"from": homes[i % homes.size()], "strength": rng.randf_range(1.0, 3.0)})
	rounds = [range(FIGHTERS)]


## The round being fought, from 0.
func round_index() -> int:
	return mini(rounds.size() - 1, ROUNDS - 1)


## A general fit to go: at home, unhurt, and not used this turn.
static func check(state: KingdomState, candidate: General) -> bool:
	return state.generals.generals.has(candidate) and state.general_free(candidate)


func enter(state: KingdomState, candidate: General) -> bool:
	if general != null or not check(state, candidate):
		return false
	general = candidate
	general.busy_turn = state.turn
	fighters[OURS].name = general.name
	return true


## Our rival this round, as an index into `fighters`.
func rival_index() -> int:
	var left: Array = rounds.back()
	return left[left.find(OURS) ^ 1]


func match_title() -> String:
	return "Đại hội tỉ võ, %s" % ROUND_NAMES[round_index()].to_lower()


## This round's match.
func match_spar() -> Spar:
	var index := round_index()
	var fighter := fighters[rival_index()]
	var spar := Spar.new(general, rng.randi(), fighter.kind)
	spar.tier = TIERS[index]
	spar.rival_max_hp = RIVAL_HP[index]
	spar.rival_hp = spar.rival_max_hp
	var rival := spar.rival
	rival.title = fighter.name
	rival.damage = roundi(rival.damage * DAMAGE[index])
	if FEINTS[index] > 0.0:
		rival.feint = maxf(rival.get("feint", 0.0), FEINTS[index])
	if index == ROUNDS - 1:
		rival.blows = 2
		rival.damage = FINAL_DAMAGE
		rival.borrow = maxf(rival.get("borrow", 1.0), FINAL_BORROW)
	return spar


## Our match of this round is over: the general learns from it, the other matches are decided, and
## the champion gets the prize. Returns {"xp", "levels"}.
func finish_match(state: KingdomState, won: bool) -> Dictionary:
	if general == null or over:
		return {}
	var left: Array = rounds.back()
	var next: Array[int] = []
	for i in range(0, left.size(), 2):
		var a: int = left[i]
		var b: int = left[i + 1]
		if a == OURS or b == OURS:
			next.append(OURS if won else (b if a == OURS else a))
		else:
			next.append(a if rng.randf() * (fighters[a].strength + fighters[b].strength) < fighters[a].strength else b)
	rounds.append(next)
	var xp := Spar.xp_reward(general, won)
	if won:
		state.count_stat("spars_won")
	Loyalty.after_match(general, won)
	if not won:
		over = true
	elif next.size() == 1:
		over = true
		xp += ceili(general.xp_to_next() * XP_SHARE)
		Loyalty.change(general, LOYALTY)
		prize = state.equipment.receive(state.equipment.create_random(Item.Rarity.LEGENDARY), state.stockpile)
		prize["goods"] = PRIZE.duplicate()
		state.stockpile.add(PRIZE)
	var levels := general.gain_xp(xp)
	state.generals.changed.emit()
	return {"xp": xp, "levels": levels}


func is_champion() -> bool:
	return not prize.is_empty()


func to_save(state: KingdomState) -> Dictionary:
	var data := {"general": state.generals.generals.find(general), "over": over, "rounds": rounds.duplicate(true),
			"fighters": fighters.map(func(fighter: Dictionary) -> Dictionary:
				return {"name": fighter.name, "kind": String(fighter.kind), "from": String(fighter.from), "strength": fighter.strength})}
	if is_champion():
		data["prize"] = prize.item.to_save()
	return data


static func from_save(data: Dictionary, state: KingdomState) -> Tournament:
	var result := Tournament.new()
	result.rng.randomize()
	for entry: Dictionary in data.fighters:
		result.fighters.append({"name": entry.name, "kind": StringName(entry.kind), "from": StringName(entry.from),
				"strength": float(entry.strength)})
	for entry: Array in data.rounds:
		result.rounds.append(entry.map(func(index) -> int: return int(index)))
	var index := int(data.general)
	if index >= 0 and index < state.generals.generals.size():
		result.general = state.generals.generals[index]
	elif result.rounds.size() > 1:
		result.over = true
	result.over = result.over or bool(data.over)
	if data.has("prize"):
		result.prize = {"item": Item.from_save(data.prize), "refund": {}, "goods": PRIZE.duplicate()}
	return result

class_name Duel
extends RefCounted
## Two generals alone (GDD §57, M30e): the rules, without any drawing. Side 0 is ours, 1 the foe.
## Before the first charge each picks a move (choose): Công beats Nhử, Nhử beats Thủ, Thủ beats Công. The
## winner of that pass lands the blow and gains more rage; it is an edge, no more. Then they fight
## blow by blow (strike): only a hit costs life. Full rage lets a side use its weapon's art (skill).
## Under UNHORSE_AT a heavy hit throws a rider off, the other dismounts, and they fight on foot to
## the end. Same seed + same calls = same duel. DuelScreen shows it; simulate() runs one at once.

enum Phase { STANCE, MOUNTED, FOOT, OVER }

const OURS := 0
const FOE := 1
const NOBODY := -1

const ATTACK := &"attack"
const FEINT := &"feint"
const GUARD := &"guard"
const MOVES: Array[StringName] = [ATTACK, FEINT, GUARD]
const MOVE_NAMES: Dictionary[StringName, String] = {ATTACK: "Công", FEINT: "Nhử", GUARD: "Thủ"}
const BEATS: Dictionary[StringName, StringName] = {ATTACK: FEINT, FEINT: GUARD, GUARD: ATTACK}
## How often the foe plays the move they like best; the other two share the rest.
const FAVOURITE_CHANCE := 0.5
## How often the foe's bearing shows the move they really play, by GameArt.officer_tier.
const HONEST: Array[float] = [0.85, 0.7, 0.55]

const HIT := &"hit"
const BLOCK := &"block"
const DODGE := &"dodge"
const HIT_CHANCE := 0.5
const BLOCK_CHANCE := 0.32

## Shares of a full life, before the generals' strength.
const PASS_DAMAGE := 0.08
const DRAW_DAMAGE := 0.04
const HIT_DAMAGE := 0.075
const HEAVY := 1.6
const SKILL_DAMAGE := 0.2
const SPREAD := 0.2
const UNHORSE_AT := 1.0 / 3.0
## A rider never dies in the saddle: they fall off with this much left.
const LAST_BREATH := 0.05
## How strongly the generals' numbers weigh on the damage.
const STRENGTH := 1.1

const FULL_RAGE := 100.0
const PASS_RAGE := 45.0
const PASS_LOST_RAGE := 25.0
const DRAW_RAGE := 35.0
const HIT_RAGE := 7.0
const HURT_RAGE := 11.0
const BLOCK_RAGE := 4.0

## Blows in a row by one side: [fewest, most].
const COMBO := [2, 4]
const FOOT_COMBO := [3, 5]
## No duel goes on for ever: the last blow decides.
const MOST_BLOWS := 400

var sides: Array[BattleSide] = []
var phase := Phase.STANCE
var hp: Array[float] = [1.0, 1.0]
var rage: Array[float] = [0.0, 0.0]
var moves: Array[StringName] = [&"", &""]
## The move the foe's bearing hints at.
var tell: StringName
## Who won the first pass (NOBODY: neither).
var pass_winner := NOBODY
var winner := NOBODY
var blows := 0
## Our side's place in the record (BattleRecord.ATTACKER or DEFENDER).
var record_side := BattleRecord.ATTACKER
var terrain: int = BattleField.Terrain.PLAIN
var weather: int = BattleField.Weather.SUNNY
var _rng := RandomNumberGenerator.new()
var _might: Array[float] = [1.0, 1.0]
var _shock: Array[float] = [1.0, 1.0]
var _attacker := NOBODY
var _combo_left := 0


## The sides come from Generals.duel_side.
func _init(ours: BattleSide, theirs: BattleSide, seed_value: int, our_side: int = BattleRecord.ATTACKER) -> void:
	sides = [ours, theirs]
	record_side = our_side
	_rng.seed = seed_value
	var us: BattleSide.Unit = ours.units[0]
	var them: BattleSide.Unit = theirs.units[0]
	_might = _edge(_power(us, them, us.attack_mult), _power(them, us, them.attack_mult))
	_shock = _edge(_power(us, them, us.charge_mult), _power(them, us, them.charge_mult))
	moves[FOE] = _foe_move()
	tell = moves[FOE]
	if _rng.randf() >= HONEST[GameArt.officer_tier(theirs.general_stars) - 1]:
		tell = BEATS[tell] if _rng.randf() < 0.5 else BEATS[BEATS[tell]]


static func _power(unit: BattleSide.Unit, target: BattleSide.Unit, mult: float) -> float:
	return mult / maxf(0.1, target.defense_mult * (1.0 - minf(0.8, unit.defense_pierce)))


## Both damage factors from the two powers: equals fight at 1 each, whatever their level.
static func _edge(ours: float, theirs: float) -> Array[float]:
	var edge := pow(ours / theirs, STRENGTH)
	return [edge, 1.0 / edge]


## A general always likes the same move best.
func _foe_move() -> StringName:
	var favourite := absi(sides[FOE].general_name.hash()) % MOVES.size()
	if _rng.randf() < FAVOURITE_CHANCE:
		return MOVES[favourite]
	return MOVES[(favourite + 1 + _rng.randi() % 2) % MOVES.size()]


## Our move for the first charge (&"": the general picks alone). Returns the pass: {"winner",
## "damage": [ours, foe's]}.
func choose(move: StringName = &"") -> Dictionary:
	if phase != Phase.STANCE:
		return {}
	moves[OURS] = move if move in MOVES else MOVES[_rng.randi() % MOVES.size()]
	phase = Phase.MOUNTED
	var damage: Array[float] = [0.0, 0.0]
	if moves[OURS] == moves[FOE]:
		for side in 2:
			damage[side] = DRAW_DAMAGE * _shock[1 - side]
			rage[side] = DRAW_RAGE
	else:
		pass_winner = OURS if BEATS[moves[OURS]] == moves[FOE] else FOE
		damage[1 - pass_winner] = PASS_DAMAGE * _shock[pass_winner] * _spread()
		rage[pass_winner] = PASS_RAGE
		rage[1 - pass_winner] = PASS_LOST_RAGE
	for side in 2:
		hp[side] = maxf(LAST_BREATH, hp[side] - damage[side])
	return {"winner": pass_winner, "damage": damage}


func is_over() -> bool:
	return phase == Phase.OVER


func can_use_skill(side: int) -> bool:
	return rage[side] >= FULL_RAGE and phase in [Phase.MOUNTED, Phase.FOOT]


## The next blow: {"by", "result": HIT / BLOCK / DODGE, "heavy", "first": a new exchange begins,
## "last": the exchange ends with it, "damage", "unhorsed", "over"}.
func strike() -> Dictionary:
	if not phase in [Phase.MOUNTED, Phase.FOOT]:
		return {}
	var first := _combo_left <= 0
	if first:
		var span: Array = FOOT_COMBO if phase == Phase.FOOT else COMBO
		_combo_left = _rng.randi_range(span[0], span[1])
		# Mostly they take turns.
		_attacker = _rng.randi() % 2 if _attacker == NOBODY or _rng.randf() < 0.3 else 1 - _attacker
	_combo_left -= 1
	blows += 1
	var by := _attacker
	var heavy := _combo_left == 0
	var roll := _rng.randf()
	var result := HIT if roll < HIT_CHANCE else BLOCK if roll < HIT_CHANCE + BLOCK_CHANCE else DODGE
	var blow := {"by": by, "result": result, "heavy": heavy, "first": first, "last": heavy, "damage": 0.0, "unhorsed": false,
			"over": false}
	if result == HIT:
		rage[by] = minf(FULL_RAGE, rage[by] + HIT_RAGE)
		_hurt(blow, HIT_DAMAGE * _might[by] * _spread() * (HEAVY if heavy else 1.0))
	elif result == BLOCK:
		rage[1 - by] = minf(FULL_RAGE, rage[1 - by] + BLOCK_RAGE)
	if blow.unhorsed or blow.over:
		blow.last = true
		_combo_left = 0
	return blow


## The weapon's art of `side`: always hits, and hard. Same answer as strike().
func skill(side: int) -> Dictionary:
	if not can_use_skill(side):
		return {}
	rage[side] = 0.0
	_combo_left = 0
	_attacker = side
	var blow := {"by": side, "result": HIT, "heavy": true, "first": true, "last": true, "damage": 0.0, "unhorsed": false,
			"over": false, "skill": true}
	_hurt(blow, SKILL_DAMAGE * _might[side] * _spread())
	return blow


func _hurt(blow: Dictionary, damage: float) -> void:
	var target: int = 1 - blow.by
	var before := hp[target]
	hp[target] -= damage
	rage[target] = minf(FULL_RAGE, rage[target] + HURT_RAGE)
	if phase == Phase.MOUNTED and (hp[target] <= 0.0 or (hp[target] < UNHORSE_AT and blow.heavy)):
		hp[target] = maxf(minf(LAST_BREATH, before * 0.5), hp[target])
		blow.unhorsed = true
		phase = Phase.FOOT
	elif hp[target] <= 0.0 or blows >= MOST_BLOWS:
		hp[target] = 0.0
		winner = blow.by
		blow.over = true
		phase = Phase.OVER
	blow.damage = before - hp[target]


func _spread() -> float:
	return _rng.randf_range(1.0 - SPREAD, 1.0 + SPREAD)


## Who may use their art now; when both may, the one who did not strike last (NOBODY: neither).
func eager() -> int:
	if can_use_skill(OURS) and can_use_skill(FOE):
		return 1 - _attacker if _attacker != NOBODY else _rng.randi() % 2
	return OURS if can_use_skill(OURS) else FOE if can_use_skill(FOE) else NOBODY


## Fights the rest without the player: both use their arts as soon as they can.
func finish() -> void:
	if phase == Phase.STANCE:
		choose()
	while not is_over():
		var side := eager()
		if side != NOBODY:
			skill(side)
		else:
			strike()


## The duel as a battle's record, for the reports, the statistics and what follows from it.
func to_record() -> BattleRecord:
	var record := BattleRecord.new(sides[record_side], sides[1 - record_side])
	record.terrain = terrain
	record.weather = weather
	record.weather_before = weather
	record.winner = record_side if winner == OURS else 1 - record_side
	record.end_reason = BattleRecord.EndReason.ALL_BROKEN
	record.duration = blows
	for side in 2:
		var unit: BattleSide.Unit = sides[side].units[0]
		unit.soldiers = ceilf(unit.start_soldiers * hp[side])
		unit.broken = side != winner
		sides[side].general_fallen = side != winner
	for side in 2:
		var unit: BattleSide.Unit = sides[side].units[0]
		var down: float = sides[1 - side].units[0].start_soldiers - sides[1 - side].units[0].soldiers
		unit.kills = down
		unit.kills_by[&"melee"] = down
	return record


static func simulate(ours: BattleSide, theirs: BattleSide, seed_value: int, our_side: int = BattleRecord.ATTACKER) -> BattleRecord:
	var duel := Duel.new(ours, theirs, seed_value, our_side)
	duel.finish()
	return duel.to_record()

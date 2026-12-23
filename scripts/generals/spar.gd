class_name Spar
extends RefCounted
## One sparring match between a general and a wandering fighter (GDD §26, M16j). Pure rules: the
## SparScreen feeds it the needle position on a strike and the key / time of a dodge; this class
## keeps the health, the round and the phase. Nobody is hurt for real: only XP comes out of it
## (KingdomState.finish_spar).
##
## A round is one strike by the general (ATTACK) then the rival's blow or blows (DEFEND). After
## ROUNDS rounds, or once one side has no health left, the match is DONE.
##
## M22b (GDD §48b): a closing ring times each blow. Outside the green band it is too early, inside
## the band the right key DODGES (no damage, the next strike is a counter), past the band it only
## BLOCKS (less damage). Every rival fights in their own way (RIVALS).

enum Phase { ATTACK, DEFEND, DONE }
enum Grade { MISS, GOOD, PERFECT }
## How a blow was answered. EARLY, WRONG and LATE all take the full damage.
enum Answer { DODGE, BLOCK, EARLY, WRONG, LATE }
enum Result { OK, LOW_STARS, AWAY, WOUNDED, MAX_LEVEL, COOLDOWN, BUSY }

const MIN_STARS := 3
## Turns between two matches of the same general.
const COOLDOWN_TURNS := 5
const ROUNDS := 5
const MAX_HP := 100
const PERFECT_DAMAGE := 20
const GOOD_DAMAGE := 12
## Each point of Võ lực (items included) adds this share to the general's damage.
const MIGHT_FACTOR := 0.04
## A blocked blow hurts this much less.
const BLOCK_CUT := 0.3
## After a dodge the next strike is this much stronger; dodging twice does not add up.
const COUNTER_BONUS := 0.3
## XP as a share of what the general's current level needs.
const WIN_SHARE := 0.4
const LOSS_SHARE := 0.15
## Difficulty by the general's stars, from MIN_STARS (3★) to 6★: seconds for the needle to cross
## the bar once, the half widths of the perfect and good zones (bar = 0..1), the seconds the ring
## takes to close, and the last parts of that time: the dodge band, then the block window.
const SWEEP_TIME: Array[float] = [1.4, 1.15, 0.95, 0.8]
const PERFECT_HALF: Array[float] = [0.05, 0.04, 0.03, 0.025]
const GOOD_HALF: Array[float] = [0.15, 0.12, 0.1, 0.08]
const DODGE_TIME: Array[float] = [1.2, 1.05, 0.9, 0.8]
const DODGE_WINDOW: Array[float] = [0.3, 0.24, 0.18, 0.13]
const BLOCK_WINDOW: Array[float] = [0.35, 0.3, 0.25, 0.2]
## Each point of Thống suất (items included) lengthens the ring (the windows with it), up to
## COMMAND_DODGE_MAX seconds.
const COMMAND_DODGE := 0.02
const COMMAND_DODGE_MAX := 0.3
## The rival's blow comes from one of these (the keys W / A / S / D or the arrows).
const DIRECTIONS: Array[StringName] = [&"up", &"left", &"down", &"right"]
const DIRECTION_KEYS := {&"up": "W", &"left": "A", &"down": "S", &"right": "D"}
const GRADE_NAMES := {Grade.MISS: "Trượt", Grade.GOOD: "Trúng", Grade.PERFECT: "Chí mạng!"}
## The wandering fighters a general may meet (sprites npc_<kind>, tools/art/foot_art.py NPC_FIGHTERS)
## and how they fight: `damage` of a blow, and optionally `blows` in a row, `pace` (× the ring's
## time), `feint` (chance that a blow first shows another direction), `borrow` (× the next blow after
## our strike missed), `distance` (the strike zone moves every round), `pierce` (blocking is useless).
const RIVALS: Array[Dictionary] = [
	{"kind": &"ronin", "title": "Kiếm sĩ nón tre", "damage": 12, "blows": 2},
	{"kind": &"mace", "title": "Võ sư cầm chùy", "damage": 28, "pace": 1.25},
	{"kind": &"fist", "title": "Lão võ sư", "damage": 16, "feint": 0.5, "borrow": 1.5},
	{"kind": &"heroine", "title": "Nữ hiệp", "damage": 16, "pace": 0.85},
	{"kind": &"spear", "title": "Thương Lãng Khách", "damage": 18, "distance": true, "pierce": true},
]
## A feint turns to its real direction after this share of the time before the band.
const FEINT_SHARE := 0.4
## The moving strike zone stays in here, at least ZONE_STEP from its last place.
const ZONE_RANGE := Vector2(0.2, 0.8)
const ZONE_STEP := 0.2

var general: General
## The opponent: their RIVALS entry with "sprite", picked at random (pick_rival).
var rival: Dictionary
var hp := MAX_HP
var rival_hp := MAX_HP
var rival_max_hp := MAX_HP
## The difficulty tier (index into the tables by stars); -1 = by the general's stars. A tournament
## (M27e) sets it by round.
var tier := -1
## 1 .. ROUNDS.
var round_number := 1
var phase := Phase.ATTACK
## The rival's blow during DEFEND: its real direction, the one shown first (the same unless it is a
## feint), and its number in this round, from 1.
var direction: StringName = &"up"
var feint_direction: StringName = &"up"
var blow := 1
## The last dodge made the next strike a counter.
var counter := false
## The middle of the strike zones on the bar.
var target := 0.5
## Our last strike missed a rival who turns that against us.
var _borrowed := false
var rng := RandomNumberGenerator.new()


## `kind` picks a certain rival (tests, previews); otherwise a random one.
func _init(sparring: General, seed_value: int = 0, kind: StringName = &"") -> void:
	general = sparring
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	rival = pick_rival(rng)
	for entry in RIVALS:
		if entry.kind == kind:
			rival = _with_sprite(entry)
	_move_target()



## A random wandering fighter, known by a short title only.
static func pick_rival(random: RandomNumberGenerator) -> Dictionary:
	return _with_sprite(RIVALS[random.randi_range(0, RIVALS.size() - 1)])


static func _with_sprite(entry: Dictionary) -> Dictionary:
	var result := entry.duplicate()
	result.sprite = StringName("npc_%s" % entry.kind)
	return result


## "Kiếm sĩ nón tre".
func rival_label() -> String:
	return rival.title


## Whether `general` may spar on `turn` (OK first: the button shows the first reason it may not).
static func check(general: General, turn: int) -> Result:
	if general.stars < MIN_STARS:
		return Result.LOW_STARS
	if general.away:
		return Result.AWAY
	if general.wounded_turns > 0:
		return Result.WOUNDED
	if general.level >= general.max_level():
		return Result.MAX_LEVEL
	if turns_left(general, turn) > 0:
		return Result.COOLDOWN
	return Result.OK


## Turns before `general` may spar again (0 = now).
static func turns_left(general: General, turn: int) -> int:
	return maxi(0, general.last_spar_turn + COOLDOWN_TURNS - turn)


static func describe(result: Result, general: General = null, turn: int = 0) -> String:
	match result:
		Result.LOW_STARS:
			return "Chỉ tướng từ %d★ mới được tỉ thí." % MIN_STARS
		Result.AWAY:
			return "Đang đi thảo phạt."
		Result.WOUNDED:
			return "Đang bị thương."
		Result.BUSY:
			return "Lượt này đã ra trận."
		Result.MAX_LEVEL:
			return "Đã đạt cấp tối đa."
		Result.COOLDOWN:
			return "Còn %d lượt nữa mới tỉ thí lại được." % turns_left(general, turn) if general != null \
					else "Chưa hết thời gian nghỉ."
	return ""


func _tier() -> int:
	if tier >= 0:
		return mini(tier, SWEEP_TIME.size() - 1)
	return clampi(general.stars - MIN_STARS, 0, SWEEP_TIME.size() - 1)


func sweep_time() -> float:
	return SWEEP_TIME[_tier()]


func perfect_half() -> float:
	return PERFECT_HALF[_tier()]


func good_half() -> float:
	return GOOD_HALF[_tier()]


## The share of the ring's time before a dodge counts (too early = hit).
func dodge_open_share() -> float:
	return 1.0 - (DODGE_WINDOW[_tier()] + BLOCK_WINDOW[_tier()]) / DODGE_TIME[_tier()]


## The share of the ring's time after which it is too late to dodge, only to block.
func block_open_share() -> float:
	return 1.0 - BLOCK_WINDOW[_tier()] / DODGE_TIME[_tier()]


## Seconds the ring takes to close: by the stars, the general's command and the rival's pace.
func dodge_time() -> float:
	var command := minf(COMMAND_DODGE_MAX, COMMAND_DODGE * general.total_command() * Loyalty.scale(general))
	return (DODGE_TIME[_tier()] + command) * float(rival.get("pace", 1.0))


## Blows the rival strikes in a row each round.
func blows() -> int:
	return rival.get("blows", 1)


## What the coming blow costs unanswered.
func blow_damage() -> int:
	var share := 1.0 - (ItemSet.SAINT_DUEL if ItemSet.has(general, ItemSet.WAR_SAINT) else 0.0)
	return roundi(rival.damage * (float(rival.borrow) if _borrowed else 1.0) * share)


func is_borrowed() -> bool:
	return _borrowed


func can_block() -> bool:
	return not rival.get("pierce", false)


func is_feint() -> bool:
	return feint_direction != direction


## The direction the blow seems to come from `elapsed` seconds in.
func shown_direction(elapsed: float) -> StringName:
	return feint_direction if elapsed < dodge_time() * dodge_open_share() * FEINT_SHARE else direction


## The needle's place on the bar (0..1) `time` seconds into the attack: back and forth.
func needle_at(time: float) -> float:
	var t := fmod(time / sweep_time(), 2.0)
	return t if t <= 1.0 else 2.0 - t


func grade(position: float) -> Grade:
	var off := absf(position - target)
	if off <= perfect_half():
		return Grade.PERFECT
	if off <= good_half():
		return Grade.GOOD
	return Grade.MISS


func damage_of(hit: Grade, countering: bool = false) -> int:
	var base := PERFECT_DAMAGE if hit == Grade.PERFECT else GOOD_DAMAGE if hit == Grade.GOOD else 0
	return roundi(base * (1.0 + MIGHT_FACTOR * general.total_might() * Loyalty.scale(general))
			* (1.0 + COUNTER_BONUS if countering else 1.0)
			* (1.0 + (ItemSet.SAINT_DUEL if ItemSet.has(general, ItemSet.WAR_SAINT) else 0.0)))


## The general strikes with the needle at `position`. Returns {"grade", "damage", "counter"}; the
## rival's first blow comes next unless the match is over. A counter is spent even by a miss.
func strike(position: float) -> Dictionary:
	if phase != Phase.ATTACK:
		return {}
	var hit := grade(position)
	var countering := counter
	counter = false
	var damage := damage_of(hit, countering)
	_borrowed = hit == Grade.MISS and rival.has("borrow")
	rival_hp = maxi(0, rival_hp - damage)
	if rival_hp <= 0:
		phase = Phase.DONE
	else:
		phase = Phase.DEFEND
		blow = 1
		_aim()
	return {"grade": hit, "damage": damage, "counter": countering and hit != Grade.MISS}


## The rival picks where the next blow comes from, and whether it starts as a feint.
func _aim() -> void:
	var index := rng.randi_range(0, DIRECTIONS.size() - 1)
	direction = DIRECTIONS[index]
	feint_direction = direction
	if rival.has("feint") and rng.randf() < rival.feint:
		feint_direction = DIRECTIONS[(index + rng.randi_range(1, DIRECTIONS.size() - 1)) % DIRECTIONS.size()]


## A rival who keeps their distance moves the strike zone before every strike.
func _move_target() -> void:
	if not rival.get("distance", false):
		return
	var last := target
	while absf(target - last) < ZONE_STEP:
		target = rng.randf_range(ZONE_RANGE.x, ZONE_RANGE.y)


## How pressing `key` (one of DIRECTIONS, or &"" when the ring closed) `elapsed` seconds into the
## rival's blow answers it.
func answer_of(key: StringName, elapsed: float) -> Answer:
	var time := dodge_time()
	if key == &"" or elapsed > time:
		return Answer.LATE
	if key != direction:
		return Answer.WRONG
	if elapsed < time * dodge_open_share():
		return Answer.EARLY
	return Answer.DODGE if elapsed < time * block_open_share() else Answer.BLOCK


## The general answers the rival's blow. Returns {"answer", "damage"}; the rival's next blow, the next
## round or the end follows.
func defend(key: StringName, elapsed: float) -> Dictionary:
	if phase != Phase.DEFEND:
		return {}
	var answer := answer_of(key, elapsed)
	var damage := blow_damage()
	if answer == Answer.DODGE:
		damage = 0
		counter = true
	elif answer == Answer.BLOCK and can_block():
		damage = roundi(damage * (1.0 - BLOCK_CUT))
	hp = maxi(0, hp - damage)
	if hp > 0 and blow < blows():
		blow += 1
		_aim()
	elif hp <= 0 or round_number >= ROUNDS:
		phase = Phase.DONE
	else:
		round_number += 1
		phase = Phase.ATTACK
		_move_target()
	return {"answer": answer, "damage": damage}


func is_over() -> bool:
	return phase == Phase.DONE


## The general wins by knocking the rival down, or with more health left after the last round.
func won() -> bool:
	if rival_hp <= 0:
		return true
	if hp <= 0:
		return false
	return hp * rival_max_hp > rival_hp * MAX_HP


static func xp_reward(general: General, won_match: bool, bonus: float = 1.0) -> int:
	return ceili(general.xp_to_next() * (WIN_SHARE if won_match else LOSS_SHARE) * bonus)

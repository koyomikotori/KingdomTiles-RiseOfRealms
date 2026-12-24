class_name BattleDecision
extends RefCounted
## Mid-battle decisions (GDD §51c, M25c): in big battles the player's side meets up to
## MAX_PER_BATTLE situations, each once, and picks one of two answers. A skipped battle or the
## "always let the machine choose" setting takes the SAFE answer at AUTO_POWER. A situation whose
## condition is met shows up only with APPEAR_CHANCE (rolled once); an answer works with its
## SUCCESS chance (not shown to the player), the risky one is RISKY_POWER stronger, and a failed
## one costs every unit of ours FAIL_MORALE. The general in the field makes an answer likelier to work
## (nerve): Thống suất the safe one, Võ lực the risky one; an order of the player's own that works
## also lifts everyone by CHEER_MORALE. Numbers only; BattleSimulator detects the situations
## and applies the answers.

const FRONT_SHAKEN := &"front_shaken"
const FLANKED := &"flanked"
const ENEMY_BREAKING := &"enemy_breaking"
const GENERAL_FALLEN := &"general_fallen"
## Checked in this order each tick.
const SITUATIONS: Array[StringName] = [GENERAL_FALLEN, FLANKED, FRONT_SHAKEN, ENEMY_BREAKING]
const MAX_PER_BATTLE := 2
## The machine's answer: always the first (safe) one, weaker.
const SAFE := 0
const AUTO_POWER := 0.7
const APPEAR_CHANCE := 0.5
## Success chance per answer: the safe one, the risky one.
const SUCCESS: Array[float] = [0.85, 0.6]
const RISKY_POWER := 4.0 / 3.0
const FAIL_MORALE := 1.0
const CHEER_MORALE := 1.0
const NERVE_PER_POINT := 0.01
const MAX_NERVE := 0.2

## The front line's condition (Unit morale / soldiers share) at which it counts as shaken.
const SHAKEN_SHARE := 0.4
## The enemy's fighting soldiers left (share of the start) at which it is breaking.
const BREAKING_SHARE := 0.5

const EFFECT_TIME := 10.0
const WALL_TIME := 15.0
const HOLD_TIME := 10.0
const SUPPORT_RANGE := 0.3
const WALL_DEFENSE := 0.4
## Bắn tập trung: each enemy rider in our rear loses this share per ranged unit of ours, capped.
const FOCUS_SHARE_PER_UNIT := 0.06
const FOCUS_MAX_SHARE := 0.3
const FOCUS_MORALE := 2.0
const PURSUE_ATTACK := 0.2
const PRESS_MORALE := 3.0
const STEADY_MORALE := 2.0
const REVENGE_ATTACK := 0.25
const REVENGE_MORALE := 1.0

const TITLES: Dictionary[StringName, String] = {
	FRONT_SHAKEN: "Tiền quân lung lay!",
	FLANKED: "Kỵ binh địch vòng ra sau!",
	ENEMY_BREAKING: "Quân địch sắp vỡ!",
	GENERAL_FALLEN: "Tướng ta đã ngã!",
}
const CHOICES: Dictionary[StringName, Array] = {
	FRONT_SHAKEN: ["Tử thủ", "Hậu quân yểm trợ"],
	FLANKED: ["Dựng trận chống kỵ", "Bắn tập trung"],
	ENEMY_BREAKING: ["Truy kích", "Ép hàng"],
	GENERAL_FALLEN: ["Giữ vững hàng ngũ", "Báo thù cho tướng"],
}


static func choice_name(situation: StringName, choice: int) -> String:
	return CHOICES[situation][choice]


## Added to the success chance by the general still in the field.
static func nerve(side: BattleSide, choice: int) -> float:
	var general := side.general_officer
	if general == null or side.general_fallen:
		return 0.0
	return minf(MAX_NERVE, NERVE_PER_POINT * (general.total_might() if choice == 1 else general.total_command()))


## The strength of an answer chosen by the player (the risky one is stronger).
static func power_of(choice: int) -> float:
	return RISKY_POWER if choice == 1 else 1.0


## What an answer does, at `power` (default: the player's own choice).
static func describe(situation: StringName, choice: int, power: float = -1.0) -> String:
	if power < 0.0:
		power = power_of(choice)
	match [situation, choice]:
		[FRONT_SHAKEN, 0]:
			return "Tiền quân không mất nhuệ khí trong %d giây." % roundi(HOLD_TIME * power)
		[FRONT_SHAKEN, 1]:
			return "Quân bắn xa +%d%% sức bắn trong %d giây." % [roundi(SUPPORT_RANGE * power * 100), roundi(EFFECT_TIME)]
		[FLANKED, 0]:
			return "Hàng sau +%d%% phòng thủ trong %d giây." % [roundi(WALL_DEFENSE * power * 100), roundi(WALL_TIME)]
		[FLANKED, 1]:
			return "Dồn tên vào kỵ binh địch phía sau, càng nhiều cung nỏ càng mạnh."
		[ENEMY_BREAKING, 0]:
			return "Toàn quân +%d%% sức công trong %d giây." % [roundi(PURSUE_ATTACK * power * 100), roundi(EFFECT_TIME)]
		[ENEMY_BREAKING, 1]:
			return "Quân địch −%s nhuệ khí ngay." % _number(PRESS_MORALE * power)
		[GENERAL_FALLEN, 0]:
			return "Toàn quân hồi %s nhuệ khí." % _number(STEADY_MORALE * power)
		[GENERAL_FALLEN, 1]:
			return "Toàn quân +%d%% sức công trong %d giây, nhưng −%s nhuệ khí." % [
					roundi(REVENGE_ATTACK * power * 100), roundi(EFFECT_TIME), _number(REVENGE_MORALE)]
	return ""


static func _number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value

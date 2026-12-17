class_name GeneralSkill
extends RefCounted
## A general's battle skill (GDD §45d, M20d): one per weapon type, used once a battle while the
## general stands. The striking skills grow with Võ lực (might), the army-wide ones with Thống
## suất (command). Pure numbers and texts; BattleSimulator.use_skill applies them.

const BLOOD: StringName = &"blood"      # Đao: Huyết chiến
const CHARGE: StringName = &"charge"    # Thương: Đột kích
const HOLD: StringName = &"hold"        # Kiếm: Kiên thủ
const SWEEP: StringName = &"sweep"      # Kích: Hoành tảo
const TERROR: StringName = &"terror"    # Chùy: Chấn nhiếp
const RALLY: StringName = &"rally"      # no weapon: Cổ vũ

const BY_WEAPON: Dictionary[StringName, StringName] = {&"dao": BLOOD, &"thuong": CHARGE, &"kiem": HOLD,
		&"kich": SWEEP, &"chuy": TERROR, &"": RALLY}
const NAMES: Dictionary[StringName, String] = {BLOOD: "Huyết chiến", CHARGE: "Đột kích", HOLD: "Kiên thủ",
		SWEEP: "Hoành tảo", TERROR: "Chấn nhiếp", RALLY: "Cổ vũ"}
## Skills that grow with might; the rest grow with command.
const MIGHT_SKILLS: Array[StringName] = [BLOOD, CHARGE, SWEEP]

## Huyết chiến: the front row's melee attack +BLOOD_BASE + BLOOD_PER_POINT × might for BLOOD_TIME s.
const BLOOD_BASE := 0.2
const BLOOD_PER_POINT := 0.02
const BLOOD_TIME := 10.0
## Đột kích: the bodyguard and every rider charge again, the charge stronger by this share.
const CHARGE_BASE := 0.3
const CHARGE_PER_POINT := 0.04
## Kiên thủ: every unit's defense +HOLD_BASE + HOLD_PER_POINT × command for HOLD_TIME s, and losses
## cost no morale meanwhile.
const HOLD_BASE := 0.2
const HOLD_PER_POINT := 0.02
const HOLD_TIME := 10.0
## Hoành tảo: the bodyguard strikes every enemy front-row unit in full for SWEEP_BASE +
## SWEEP_PER_POINT × might seconds (instead of splitting its blows).
const SWEEP_BASE := 6.0
const SWEEP_PER_POINT := 0.4
## Chấn nhiếp: the enemy front row loses TERROR_BASE + TERROR_PER_POINT × command morale at once.
const TERROR_BASE := 2.0
const TERROR_PER_POINT := 0.2
## Cổ vũ: every unit of ours gains RALLY_BASE + RALLY_PER_POINT × command morale.
const RALLY_BASE := 1.0
const RALLY_PER_POINT := 0.2


## The skill `general` brings: their weapon's. Our own generals without a weapon rally; enemy
## generals (no items) get a weapon picked from their name, so they differ but stay the same.
static func of(general: General, ours: bool) -> StringName:
	var weapon := general.weapon_type()
	if weapon == &"" and not ours:
		var choices: Array[StringName] = Item.WEAPON_TYPES.duplicate()
		choices.append(&"")
		weapon = choices[absi(hash(general.name)) % choices.size()]
	return BY_WEAPON[weapon]


## The skill's strength for a general with this might and command (see the constants).
static func power(skill: StringName, might: int, command: int) -> float:
	match skill:
		BLOOD:
			return BLOOD_BASE + BLOOD_PER_POINT * might
		CHARGE:
			return CHARGE_BASE + CHARGE_PER_POINT * might
		HOLD:
			return HOLD_BASE + HOLD_PER_POINT * command
		SWEEP:
			return SWEEP_BASE + SWEEP_PER_POINT * might
		TERROR:
			return TERROR_BASE + TERROR_PER_POINT * command
		RALLY:
			return RALLY_BASE + RALLY_PER_POINT * command
	return 0.0


static func skill_name(skill: StringName) -> String:
	return NAMES.get(skill, "")


## One line on what the skill does at `amount` (power()).
static func describe(skill: StringName, amount: float) -> String:
	match skill:
		BLOOD:
			return "Hàng Tiền +%d%% sát thương cận chiến trong %d giây." % [roundi(amount * 100), roundi(BLOOD_TIME)]
		CHARGE:
			return "Cận vệ và mọi kỵ binh xung kích lại, xung kích +%d%%." % roundi(amount * 100)
		HOLD:
			return "Cả quân +%d%% phòng thủ trong %d giây, nhuệ khí không giảm vì thương vong." % [
					roundi(amount * 100), roundi(HOLD_TIME)]
		SWEEP:
			return "Cận vệ chém mọi đơn vị hàng Tiền địch cùng lúc trong %s giây." % _number(amount)
		TERROR:
			return "Hàng Tiền địch mất ngay %s nhuệ khí." % _number(amount)
		RALLY:
			return "Cả quân +%s nhuệ khí." % _number(amount)
	return ""


## Which stat raises the skill, for the officer window.
static func stat_hint(skill: StringName) -> String:
	return "theo Võ lực" if skill in MIGHT_SKILLS else "theo Thống suất"


static func _number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")

class_name GeneralSkill
extends RefCounted
## A general's battle skill (GDD §45d, M20d): one per weapon type, used once a battle while the
## general stands (twice with Vô song). It grows with its rank on the skill tree (M20e). Pure
## numbers and texts; BattleSimulator.use_skill applies them.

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
## M20e (GDD §46.3): the strength comes from the skill's rank on the tree (GeneralTree.SKILL,
## 1–3), not from the stats. Amounts at ranks 1 / 2 / 3:
## Huyết chiến: the front row's melee attack for BLOOD_TIME s.
## Đột kích: the bodyguard and every rider charge again, the charge stronger by this share.
## Kiên thủ: every unit's defense for HOLD_TIME s, and losses cost no morale meanwhile.
## Hoành tảo: seconds the bodyguard strikes every enemy front-row unit in full.
## Chấn nhiếp: morale the enemy front row loses at once.
## Cổ vũ: morale every unit of ours gains.
const POWER: Dictionary[StringName, Array] = {BLOOD: [0.25, 0.35, 0.45], CHARGE: [0.4, 0.6, 0.8],
		HOLD: [0.25, 0.35, 0.45], SWEEP: [7.0, 9.0, 11.0], TERROR: [2.5, 3.5, 4.5], RALLY: [1.5, 2.0, 3.0]}
const BLOOD_TIME := 10.0
const HOLD_TIME := 10.0


## The skill `general` brings: their weapon's. Our own generals without a weapon rally; enemy
## generals (no items) get a weapon picked from their name, so they differ but stay the same.
static func of(general: General, ours: bool) -> StringName:
	var weapon := general.weapon_type()
	if weapon == &"" and not ours:
		var choices: Array[StringName] = Item.WEAPON_TYPES.duplicate()
		choices.append(&"")
		weapon = choices[absi(hash(general.name)) % choices.size()]
	return BY_WEAPON[weapon]


## The skill's strength at `rank` (1–3, see POWER).
static func power(skill: StringName, rank: int) -> float:
	var values: Array = POWER.get(skill, [0.0, 0.0, 0.0])
	return float(values[clampi(rank, 1, 3) - 1])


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


static func _number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.1f" % value).replace(".", ",")

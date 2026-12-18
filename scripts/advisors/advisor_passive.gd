class_name AdvisorPassive
extends RefCounted
## An advisor's passive (nội tại, GDD §46.4, M20f): one per advisor, random when they appear,
## ranks 1–3 on their tree (AdvisorTree.PASSIVE). Battle passives work in the battles the advisor
## follows; the others while the advisor is at home and able to work (Advisors.passive_amount),
## Biện tài in the Ngoại giao post and Trị thủy in the Nội chính post.

const HONEST: StringName = &"honest"              # Liêm chính
const CALCULATOR: StringName = &"calculator"      # Thần toán
const FIRE_MASTER: StringName = &"fire_master"    # Hỏa công sư
const ELOQUENT: StringName = &"eloquent"          # Biện tài
const SCHOLAR: StringName = &"scholar"            # Bác học
const BENEVOLENT: StringName = &"benevolent"      # Nhân đức
const ASTRONOMER: StringName = &"astronomer"      # Thiên văn
const MERCHANT: StringName = &"merchant"          # Phú thương
const WATER_MASTER: StringName = &"water_master"  # Trị thủy
const DIVINE_PLAN: StringName = &"divine_plan"    # Thần cơ

const IDS: Array[StringName] = [HONEST, CALCULATOR, FIRE_MASTER, ELOQUENT, SCHOLAR, BENEVOLENT, ASTRONOMER,
		MERCHANT, WATER_MASTER, DIVINE_PLAN]
const NAMES: Dictionary[StringName, String] = {HONEST: "Liêm chính", CALCULATOR: "Thần toán",
		FIRE_MASTER: "Hỏa công sư", ELOQUENT: "Biện tài", SCHOLAR: "Bác học", BENEVOLENT: "Nhân đức",
		ASTRONOMER: "Thiên văn", MERCHANT: "Phú thương", WATER_MASTER: "Trị thủy", DIVINE_PLAN: "Thần cơ"}
## The passive's amount at ranks 1 / 2 / 3.
const VALUES: Dictionary[StringName, Array] = {
	HONEST: [0.03, 0.05, 0.07],        # squads' and generals' upkeep cut (own upkeep halved too)
	CALCULATOR: [0.05, 0.08, 0.12],    # chance of each periodic stratagem
	FIRE_MASTER: [0.3, 0.5, 0.7],      # Hỏa công stronger
	ELOQUENT: [0.03, 0.05, 0.07],      # every diplomatic proposal's chance (Ngoại giao post)
	SCHOLAR: [0.1, 0.15, 0.2],         # XP of every officer
	BENEVOLENT: [0.5, 1.0, 1.5],       # morale of the army they follow
	ASTRONOMER: [0.05, 0.1, 0.15],     # defense of the army they follow when defending
	MERCHANT: [0.1, 0.15, 0.2],        # black market prices
	WATER_MASTER: [0.05, 0.08, 0.12],  # food from production buildings (Nội chính post)
	DIVINE_PLAN: [0.2, 0.35, 0.5],     # situational stratagems stronger (and used once more)
}
## Liêm chính: the advisor's own upkeep is cut by this share.
const HONEST_OWN_UPKEEP := 0.5
## Thần cơ: situational stratagems may be used this many more times.
const DIVINE_EXTRA_USES := 1


static func random(rng: RandomNumberGenerator) -> StringName:
	return IDS[rng.randi_range(0, IDS.size() - 1)]


## A passive picked from the name, for advisors saved before M20f.
static func from_name(name: String) -> StringName:
	return IDS[absi(hash(name)) % IDS.size()]


static func passive_name(id: StringName) -> String:
	return NAMES.get(id, "")


static func value(id: StringName, rank: int) -> float:
	var values: Array = VALUES.get(id, [])
	if values.is_empty() or rank <= 0:
		return 0.0
	return float(values[clampi(rank, 1, values.size()) - 1])


static func describe(id: StringName, rank: int) -> String:
	var amount := value(id, rank)
	var percent := "%d%%" % roundi(amount * 100)
	match id:
		HONEST:
			return "Phí nuôi bản thân −%d%%; phí nuôi quân và tướng −%s." % [roundi(HONEST_OWN_UPKEEP * 100), percent]
		CALCULATOR:
			return "Mưu kế định kỳ +%s cơ hội mỗi lần thử." % percent
		FIRE_MASTER:
			return "Hỏa công mạnh hơn %s; luôn biết Hỏa công." % percent
		ELOQUENT:
			return "Giữ chức Ngoại giao: mọi đề nghị +%s cơ hội." % percent
		SCHOLAR:
			return "Mọi tướng sĩ nhận thêm %s kinh nghiệm." % percent
		BENEVOLENT:
			return "Đạo quân mình theo +%s nhuệ khí." % GeneralPassive._number(amount)
		ASTRONOMER:
			return "Khi phòng thủ, đạo quân mình theo +%s phòng thủ." % percent
		MERCHANT:
			return "Chợ đen giảm giá %s." % percent
		WATER_MASTER:
			return "Giữ chức Nội chính: lương thực từ công trình +%s." % percent
		DIVINE_PLAN:
			return "Mưu kế theo tình huống mạnh hơn %s và dùng thêm %d lần." % [percent, DIVINE_EXTRA_USES]
	return ""

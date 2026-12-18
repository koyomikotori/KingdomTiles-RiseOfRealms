class_name GeneralPassive
extends RefCounted
## A general's own passive (nội tại, GDD §46.3, M20e): one per general, rolled when they appear,
## ranks 1–3 (rank 1 comes free; GeneralTree raises it). Replaces the old traits (Đặc tính).
## Pure data and texts; Generals.lead_officer and the simulator apply the effects.

const DUELIST: StringName = &"duelist"          # Chiến thần tay đôi
const UNSTOPPABLE: StringName = &"unstoppable"  # Không thể cản phá
const IRON_CAVALRY: StringName = &"iron_cavalry"
const VANGUARD: StringName = &"vanguard"
const CASTLE_KEEPER: StringName = &"castle_keeper"
const MOUNTAIN_BORN: StringName = &"mountain_born"
const FOREST_HUNTER: StringName = &"forest_hunter"
const FARMER_GENERAL: StringName = &"farmer_general"
const PIERCER: StringName = &"piercer"          # Bách bộ xuyên dương
const UNYIELDING: StringName = &"unyielding"    # Bất khuất
const AWE: StringName = &"awe"                  # Uy chấn
const BREAKER: StringName = &"breaker"          # Phá trận
const SECOND_WIND: StringName = &"second_wind"  # Hồi khí
const SWIFT_FEET: StringName = &"swift_feet"    # Thần hành
const LUCKY: StringName = &"lucky"              # Phúc tướng
const RENOWNED: StringName = &"renowned"        # Danh tướng
const PROTECTOR: StringName = &"protector"      # Hộ chủ
const INSPIRING: StringName = &"inspiring"      # Khích tướng

const IDS: Array[StringName] = [DUELIST, UNSTOPPABLE, IRON_CAVALRY, VANGUARD, CASTLE_KEEPER, MOUNTAIN_BORN,
		FOREST_HUNTER, FARMER_GENERAL, PIERCER, UNYIELDING, AWE, BREAKER, SECOND_WIND, SWIFT_FEET, LUCKY,
		RENOWNED, PROTECTOR, INSPIRING]

const NAMES: Dictionary[StringName, String] = {
	DUELIST: "Chiến thần tay đôi", UNSTOPPABLE: "Không thể cản phá", IRON_CAVALRY: "Thiết kỵ",
	VANGUARD: "Tiên phong", CASTLE_KEEPER: "Giữ thành", MOUNTAIN_BORN: "Sinh ra trên núi",
	FOREST_HUNTER: "Thợ săn rừng", FARMER_GENERAL: "Tướng đồn điền", PIERCER: "Bách bộ xuyên dương",
	UNYIELDING: "Bất khuất", AWE: "Uy chấn", BREAKER: "Phá trận", SECOND_WIND: "Hồi khí",
	SWIFT_FEET: "Thần hành", LUCKY: "Phúc tướng", RENOWNED: "Danh tướng", PROTECTOR: "Hộ chủ",
	INSPIRING: "Khích tướng",
}

## The amount at ranks 1 / 2 / 3 (shares, morale points, seconds or soldiers; see describe()).
const VALUES: Dictionary[StringName, Array] = {
	DUELIST: [0.2, 0.3, 0.4],
	UNSTOPPABLE: [0.5, 1.0, 1.5],
	IRON_CAVALRY: [0.2, 0.3, 0.4],
	VANGUARD: [0.1, 0.15, 0.2],
	CASTLE_KEEPER: [1.0, 2.0, 3.0],
	MOUNTAIN_BORN: [0.1, 0.15, 0.2],
	FOREST_HUNTER: [0.15, 0.25, 0.35],
	FARMER_GENERAL: [1.0, 1.5, 2.0],
	PIERCER: [0.1, 0.2, 0.3],
	UNYIELDING: [0.0, 0.1, 0.2],
	AWE: [1.0, 1.5, 2.0],
	BREAKER: [0.25, 0.5, 0.75],
	SECOND_WIND: [0.5, 1.0, 1.5],
	SWIFT_FEET: [3.0, 5.0, 7.0],
	LUCKY: [0.3, 0.5, 0.7],
	RENOWNED: [0.2, 0.35, 0.5],
	PROTECTOR: [2.0, 3.0, 4.0],
	INSPIRING: [0.5, 1.0, 1.5],
}
## Giữ thành also gives this defense per rank (with its morale).
const CASTLE_KEEPER_DEFENSE: Array[float] = [0.05, 0.1, 0.15]
## Thần hành: seconds a row swap takes at ranks 1 / 2 / 3 (BattleSimulator.SWAP_TIME is 2).
const SWIFT_SWAP_TIME: Array[float] = [1.5, 1.0, 0.5]
## Phúc tướng: wounds this many turns shorter.
const LUCKY_WOUND_CUT: Array[int] = [1, 1, 2]
## The old traits (Đặc tính, saves before M20e) become the passive of the same name.
const FROM_TRAIT: Dictionary[StringName, StringName] = {&"castle_keeper": CASTLE_KEEPER,
		&"farmer_general": FARMER_GENERAL, &"forest_hunter": FOREST_HUNTER, &"iron_cavalry": IRON_CAVALRY,
		&"mountain_born": MOUNTAIN_BORN, &"vanguard": VANGUARD}


static func random(rng: RandomNumberGenerator) -> StringName:
	return IDS[rng.randi_range(0, IDS.size() - 1)]


## A passive that never changes for this name (generals saved without one).
static func from_name(general_name: String) -> StringName:
	return IDS[absi(hash(general_name)) % IDS.size()]


static func passive_name(id: StringName) -> String:
	return NAMES.get(id, "")


## The amount at `rank` (1–3), `scale` times (Bách chiến doubles it).
static func value(id: StringName, rank: int, scale := 1.0) -> float:
	var values: Array = VALUES.get(id, [0.0, 0.0, 0.0])
	return float(values[clampi(rank, 1, 3) - 1]) * scale


static func _percent(amount: float) -> String:
	return "%d%%" % roundi(amount * 100)


static func _number(amount: float) -> String:
	return str(roundi(amount)) if is_equal_approx(amount, roundf(amount)) else ("%.1f" % amount).replace(".", ",")


## What the passive does at `rank`, `scale` times.
static func describe(id: StringName, rank: int, scale := 1.0) -> String:
	var amount := value(id, rank, scale)
	var r := clampi(rank, 1, 3) - 1
	match id:
		DUELIST:
			return "Đấu tay đôi +%s sát thương." % _percent(amount)
		UNSTOPPABLE:
			return "Xung kích của cận vệ +%s." % _percent(amount)
		IRON_CAVALRY:
			return "Kỵ binh xung kích +%s." % _percent(amount)
		VANGUARD:
			return "Hàng Tiền +%s tấn công cận chiến." % _percent(amount)
		CASTLE_KEEPER:
			return "Khi phòng thủ: +%s nhuệ khí, +%s phòng thủ." % [_number(amount), _percent(CASTLE_KEEPER_DEFENSE[r] * scale)]
		MOUNTAIN_BORN:
			return "Cả quân +%s phòng thủ." % _percent(amount)
		FOREST_HUNTER:
			return "Cung thủ, nỏ và hỏa khí +%s sát thương bắn." % _percent(amount)
		FARMER_GENERAL:
			return "Cả quân +%s nhuệ khí." % _number(amount)
		PIERCER:
			return "Đòn bắn và cận chiến xuyên thêm %s phòng thủ địch." % _percent(amount)
		UNYIELDING:
			if amount <= 0.0:
				return "Cận vệ không vỡ vì nhuệ khí (chỉ ngã khi hết người)."
			return "Cận vệ không vỡ vì nhuệ khí, cận vệ +%s phòng thủ." % _percent(amount)
		AWE:
			return "Địch mất %s nhuệ khí lúc vào trận." % _number(amount)
		BREAKER:
			return "Kỵ binh đánh vòng xung kích +%s." % _percent(amount)
		SECOND_WIND:
			return "Hồi nhuệ khí khi nghỉ nhanh hơn %s." % _percent(amount)
		SWIFT_FEET:
			return "Hồi đổi hàng ít đi %s giây, đổi hàng chỉ mất %s giây." % [_number(amount), _number(SWIFT_SWAP_TIME[r])]
		LUCKY:
			return "Khả năng tử trận −%s, bị thương ít đi %d lượt." % [_percent(amount), LUCKY_WOUND_CUT[r]]
		RENOWNED:
			return "Kinh nghiệm nhận được +%s." % _percent(amount)
		PROTECTOR:
			return "Cận vệ +%s người." % _number(amount)
		INSPIRING:
			return "Khi dùng kỹ năng vũ khí, cả quân +%s nhuệ khí." % _number(amount)
	return ""

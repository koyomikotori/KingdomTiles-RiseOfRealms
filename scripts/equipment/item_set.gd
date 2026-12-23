class_name ItemSet
extends RefCounted
## Item sets (M27f, GDD §53f): three pieces, one per slot. Hiếm and Sử thi items belong to one of the
## ordinary sets of their kind (Item.set_id, rolled when made); the two legendary sets are made of
## named legendaries. Two pieces give a small bonus, three something of the set's own. Read from what
## an officer wears; the ones nobody plays wear nothing.

const PIECES := 3
const SMALL := 2

## Generals.
const IRON_RIDERS: StringName = &"iron_riders"
const GUARDIAN: StringName = &"guardian"
const TIGER: StringName = &"tiger"
const MARKSMAN: StringName = &"marksman"
const WAR_SAINT: StringName = &"war_saint"
## Advisors.
const GOOD_MINISTER: StringName = &"good_minister"
const PERSUADER: StringName = &"persuader"
const SCHEMER: StringName = &"schemer"
const SLEEPING_DRAGON: StringName = &"sleeping_dragon"

const GENERAL_SETS: Array[StringName] = [IRON_RIDERS, GUARDIAN, TIGER, MARKSMAN]
const ADVISOR_SETS: Array[StringName] = [GOOD_MINISTER, PERSUADER, SCHEMER]
## Legendary item id -> its set.
const LEGENDARIES: Dictionary[StringName, StringName] = {
	&"thanh_long_dao": WAR_SAINT, &"thiet_lan_giap": WAR_SAINT, &"ho_phu_tin_lang": WAR_SAINT,
	&"quat_long_ngoa_long": SLEEPING_DRAGON, &"bat_quai_dao_bao": SLEEPING_DRAGON, &"ngoc_ty_truyen_quoc": SLEEPING_DRAGON,
}
## Name, what two pieces give, what three give (on top).
const TEXTS: Dictionary[StringName, Array] = {
	IRON_RIDERS: ["Thiết Kỵ", "Cận vệ xung kích +10%", "Kỵ binh vòng sườn nhanh hơn 1,5 giây, đòn vòng sườn +25%"],
	GUARDIAN: ["Trấn Thủ", "Phòng thủ toàn quân +3%", "Khi giữ thành, giữ trấn: toàn quân hồi 1 sĩ khí mỗi 5 giây"],
	TIGER: ["Hổ Uy", "Tấn công toàn quân +3%", "Kỹ năng tướng mạnh hơn 30%"],
	MARKSMAN: ["Thần Xạ", "Sát thương bắn +3%", "Cung, nỏ nạp tên nhanh hơn 15%"],
	WAR_SAINT: ["Võ Thánh", "Võ lực, Thống suất +2",
			"Không thể tử trận, sĩ khí toàn quân +5, kỹ năng tướng mạnh hơn 50%, đấu solo +10% công và thủ"],
	GOOD_MINISTER: ["Hiền Thần", "Giữ Nội chính: sản lượng +3%", "Giữ Nội chính: xây và nâng cấp nhanh hơn 1 lượt"],
	PERSUADER: ["Thuyết Khách", "Giữ Ngoại giao: quà tặng thêm 10% quan hệ",
			"Giữ Ngoại giao: giá mua bán tốt hơn 5%. Đi giúp việc thiên hạ về sớm 1 lượt"],
	SCHEMER: ["Quỷ Mưu", "Mưu kế dễ thành hơn 3%", "Mưu kế đầu tiên thất bại trong trận được thử lại"],
	SLEEPING_DRAGON: ["Ngọa Long", "Nội chính, Ngoại giao, Mưu lược +2",
			"Giữ chức nào cũng được: dân tăng nhanh hơn 20%, lòng dân +5, ngoại giao dễ thành hơn 5%. Mưu kế dùng được 2 lần mỗi trận, trừ mưu kế mở trận"],
}

## Item effects (ItemEffectData ids) two pieces add; advisors' only in the effect's post.
const SMALL_EFFECTS: Dictionary[StringName, Dictionary] = {
	GUARDIAN: {&"army_defense": 0.03}, TIGER: {&"army_attack": 0.03}, GOOD_MINISTER: {&"admin_yield": 0.03},
	PERSUADER: {&"relation_gain": 0.1}, SCHEMER: {&"stratagem": 0.03},
}
## Stats two pieces add.
const SMALL_STATS: Dictionary[StringName, Dictionary] = {
	WAR_SAINT: {&"might": 2, &"command": 2}, SLEEPING_DRAGON: {&"admin": 2, &"diplomacy": 2, &"strategy": 2},
}
const RIDERS_CHARGE := 0.1
const RIDERS_FLANK_CUT := 1.5
const RIDERS_FLANK_CHARGE := 0.25
const GUARDIAN_MORALE := 1.0
const TIGER_SKILL := 0.3
const MARKSMAN_RANGE := 0.03
const MARKSMAN_RELOAD := 0.15
const SAINT_MORALE := 5.0
const SAINT_SKILL := 0.5
const SAINT_DUEL := 0.1
const MINISTER_TURNS := 1
const PERSUADER_PRICE := 0.05
const PERSUADER_TURNS := 1
const SCHEMER_RETRIES := 1
const DRAGON_GROWTH := 0.2
const DRAGON_ORDER := 5
const DRAGON_DIPLOMACY := 0.05
const DRAGON_USES := 2


static func ordinary(kind: StringName) -> Array[StringName]:
	return ADVISOR_SETS if kind == &"advisor" else GENERAL_SETS


## Whether random items of this rarity belong to a set.
static func covers(rarity: int) -> bool:
	return rarity == Item.Rarity.RARE or rarity == Item.Rarity.EPIC


static func title_of(id: StringName) -> String:
	return TEXTS[id][0] if TEXTS.has(id) else ""


## What `pieces` (SMALL or PIECES) of the set give.
static func describe(id: StringName, pieces: int) -> String:
	return TEXTS[id][2 if pieces >= PIECES else 1] if TEXTS.has(id) else ""


## How many pieces of the set `officer` wears.
static func count(officer: Officer, id: StringName) -> int:
	var total := 0
	if officer != null and id != &"":
		for slot in officer.items:
			total += int(officer.items[slot].set_id == id)
	return total


static func has(officer: Officer, id: StringName, pieces: int = PIECES) -> bool:
	return count(officer, id) >= pieces


## What two pieces add to a stat / an item effect.
static func stat_bonus(officer: Officer, stat: StringName) -> int:
	return int(_small(officer, SMALL_STATS, stat))


static func effect_bonus(officer: Officer, effect_id: StringName) -> float:
	return _small(officer, SMALL_EFFECTS, effect_id)


static func _small(officer: Officer, table: Dictionary[StringName, Dictionary], key: StringName) -> float:
	var total := 0.0
	if officer.items.size() < SMALL:
		return total
	for id in table:
		if table[id].has(key) and has(officer, id, SMALL):
			total += table[id][key]
	return total


## The general's battle skill counts this many times.
static func skill_scale(general: General) -> float:
	return 1.0 + (TIGER_SKILL if has(general, TIGER) else 0.0) + (SAINT_SKILL if has(general, WAR_SAINT) else 0.0)


static func cannot_die(officer: Officer) -> bool:
	return has(officer, WAR_SAINT)


## What the leading general's set does for the army they lead (GDD §53f).
static func lead(side: BattleSide, general: General, defending: bool) -> void:
	if general.items.size() < SMALL:
		return
	var marksman := count(general, MARKSMAN)
	var saint := cannot_die(general)
	for unit in side.units:
		if unit.ally != null:
			continue
		if marksman >= SMALL:
			unit.range_mult += MARKSMAN_RANGE
		if marksman >= PIECES:
			unit.reload_cut += MARKSMAN_RELOAD
		if saint:
			unit.morale += SAINT_MORALE
	if has(general, IRON_RIDERS):
		side.flank_time_cut += RIDERS_FLANK_CUT
		side.flank_charge_bonus += RIDERS_FLANK_CHARGE
	if defending and has(general, GUARDIAN):
		side.steady_morale = GUARDIAN_MORALE

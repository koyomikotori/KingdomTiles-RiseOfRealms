class_name UnitTraits
extends RefCounted
## Veteran traits (GDD §53b, M27b): a squad that reaches Tinh nhuệ picks one of its unit type's
## two paths; step 1 comes with the pick, steps 2 and 3 when the general whose corps it is in
## reaches honor levels 2 and 3 (Honors). The path stays when the level drops; a merge keeps the
## path of the bigger squad (Army.merge).

## Squad.trait_path when none is chosen yet.
const NONE := -1

## Per UnitData.Type: two paths {name, steps: three effect dictionaries}.
const PATHS := {
	UnitData.Type.SWORD: [
		{"name": "Cuồng chiến", "steps": [{&"attack": 3}, {&"attack": 3}, {&"rout_morale": 8}]},
		{"name": "Kiên giáp", "steps": [{&"defense": 3}, {&"defense": 3}, {&"steady": 1}]},
	],
	UnitData.Type.SPEAR: [
		{"name": "Phá kỵ", "steps": [{&"charge_resist": 0.3}, {&"charge_resist": 0.3}, {&"cavalry_bonus": 0.5}]},
		{"name": "Tiến thương", "steps": [{&"attack": 3}, {&"defense": 2}, {&"charge_flat": 6}]},
	],
	UnitData.Type.SHIELD: [
		{"name": "Thuẫn tường", "steps": [{&"ranged_cut": 0.25}, {&"ranged_cut": 0.25}, {&"fire_immune": 1}]},
		{"name": "Đột trận", "steps": [{&"attack": 3}, {&"defense_pierce": 0.15}, {&"rout_front_morale": 5}]},
	],
	UnitData.Type.CAVALRY: [
		{"name": "Trọng kỵ", "steps": [{&"charge_mult": 0.25}, {&"charge_mult": 0.25}, {&"charge_morale": 8}]},
		{"name": "Khinh kỵ", "steps": [{&"flank_cut": 2}, {&"flank_cut": 2}, {&"flank_shock": 10}]},
	],
	UnitData.Type.BOW: [
		{"name": "Bách bộ", "steps": [{&"range": 3}, {&"range": 3}, {&"shot_mult": 0.25}]},
		{"name": "Tốc xạ", "steps": [{&"reload_cut": 0.15}, {&"reload_cut": 0.15}, {&"opening_volley": 1}]},
	],
	UnitData.Type.CROSSBOW: [
		{"name": "Xuyên giáp", "steps": [{&"armor_pierce": 0.15}, {&"armor_pierce": 0.15}, {&"shot_morale": 2}]},
		{"name": "Liên nỏ", "steps": [{&"reload_cut": 0.15}, {&"reload_cut": 0.15}, {&"weatherproof": 1}]},
	],
	UnitData.Type.FIREARM: [
		{"name": "Pháo thủ", "steps": [{&"shot_mult": 0.2}, {&"shot_mult": 0.2}, {&"shot_morale": 5}]},
		{"name": "Tinh binh", "steps": [{&"defense": 3}, {&"attack": 3}, {&"extra_gun": 1}]},
	],
	UnitData.Type.HORSE_ARCHER: [
		{"name": "Du kích", "steps": [{&"range": 3}, {&"extra_volleys": 1}, {&"unblockable": 1}]},
		{"name": "Xạ kỵ", "steps": [{&"reload_cut": 0.15}, {&"range": 3}, {&"stay_back": 1}]},
	],
	UnitData.Type.MONK: [
		{"name": "Kim cương", "steps": [{&"defense": 3}, {&"defense": 3}, {&"hold_time": 15}]},
		{"name": "La hán", "steps": [{&"attack": 3}, {&"attack": 3}, {&"rout_morale": 10}]},
	],
}


static func paths_of(type: int) -> Array:
	return PATHS.get(type, [])


## A squad at Tinh nhuệ with no path chosen yet (the army tab's "!").
static func is_pending(squad: Army.Squad, data: UnitData) -> bool:
	return squad.trait_path == NONE and data != null and not paths_of(data.unit_type).is_empty() \
			and squad.level() >= Experience.ELITE_LEVEL


static func can_choose(squad: Army.Squad, data: UnitData, path: int) -> bool:
	return is_pending(squad, data) and path >= 0 and path < paths_of(data.unit_type).size()


static func choose(squad: Army.Squad, data: UnitData, path: int) -> bool:
	if not can_choose(squad, data, path):
		return false
	squad.trait_path = path
	return true


## Steps the squad has: 1 with a path, +1 at each of its general's honor levels 2 and 3.
static func steps(squad: Army.Squad) -> int:
	if squad == null or squad.trait_path == NONE:
		return 0
	var honor := Honors.level(squad.leader())
	return 1 + (1 if honor >= 2 else 0) + (1 if honor >= 3 else 0)


## The squad's effects summed over its open steps: effect id -> amount.
static func effects(squad: Army.Squad, data: UnitData) -> Dictionary:
	var total := {}
	var count := steps(squad)
	if count == 0 or data == null:
		return total
	var paths := paths_of(data.unit_type)
	if squad.trait_path >= paths.size():
		return total
	var path_steps: Array = paths[squad.trait_path].steps
	for i in mini(count, path_steps.size()):
		for id: StringName in path_steps[i]:
			total[id] = total.get(id, 0.0) + float(path_steps[i][id])
	return total


static func path_name(squad: Army.Squad, data: UnitData) -> String:
	var paths := paths_of(data.unit_type) if data != null else []
	if squad.trait_path < 0 or squad.trait_path >= paths.size():
		return ""
	return paths[squad.trait_path].name


## Sets a battle unit's fields from its squad's traits.
static func apply(unit: BattleSide.Unit, squad: Army.Squad) -> void:
	var data := unit.data
	for id: StringName in effects(squad, data):
		var amount: float = effects(squad, data)[id]
		match id:
			&"attack":
				unit.attack_bonus += roundi(amount)
			&"defense":
				unit.defense_bonus += roundi(amount)
			&"range":
				unit.range_bonus += roundi(amount)
			&"charge_mult":
				unit.charge_mult += amount
			&"charge_flat":
				unit.charge_flat += amount
			&"charge_resist":
				unit.charge_resist_bonus += amount
			&"cavalry_bonus":
				unit.cavalry_bonus += amount
			&"rout_morale":
				unit.rout_morale += amount
			&"rout_front_morale":
				unit.rout_front_morale += amount
			&"steady":
				unit.steady = true
			&"ranged_cut":
				unit.ranged_cut += amount
			&"fire_immune":
				unit.fire_immune = true
			&"defense_pierce":
				unit.defense_pierce += amount
			&"armor_pierce":
				unit.pierce_bonus += amount
			&"flank_cut":
				unit.flank_cut += amount
			&"flank_shock":
				unit.flank_shock += amount
			&"charge_morale":
				unit.charge_morale += amount
			&"shot_mult":
				unit.shot_mult += amount
			&"reload_cut":
				unit.reload_cut += amount
			&"opening_volley":
				unit.opening_volley = true
			&"weatherproof":
				unit.weatherproof = true
			&"shot_morale":
				unit.shot_morale += amount
			&"extra_gun":
				unit.gun_shots += roundi(amount)
			&"extra_volleys":
				unit.extra_volleys += roundi(amount)
			&"unblockable":
				unit.unblockable = true
			&"stay_back":
				unit.stay_back = true
			&"hold_time":
				unit.unbreakable_until = amount


## One step's effects as a line of text.
static func describe(step: Dictionary) -> String:
	var parts: Array[String] = []
	for id: StringName in step:
		var amount := float(step[id])
		var percent := roundi(amount * 100.0)
		match id:
			&"attack":
				parts.append("Công +%d" % amount)
			&"defense":
				parts.append("Thủ +%d" % amount)
			&"range":
				parts.append("Bắn +%d" % amount)
			&"charge_mult":
				parts.append("Xung kích +%d%%" % percent)
			&"charge_flat":
				parts.append("Tự xung kích mạnh như kỵ binh nhẹ (xung kích +%d)" % amount)
			&"charge_resist":
				parts.append("Giảm %d%% xung kích của địch" % percent)
			&"cavalry_bonus":
				parts.append("Gây thêm %d%% sát thương lên kỵ binh" % percent)
			&"rout_morale":
				parts.append("Mỗi đơn vị địch vỡ trận: nhuệ khí +%d" % amount)
			&"rout_front_morale":
				parts.append("Mỗi đơn vị địch vỡ trận: cả hàng trước +%d nhuệ khí" % amount)
			&"steady":
				parts.append("Không mất nhuệ khí khi tướng ngã hay trúng mưu kế địch")
			&"ranged_cut":
				parts.append("Giảm %d%% sát thương tên đạn" % percent)
			&"fire_immune":
				parts.append("Không dính hỏa công")
			&"defense_pierce":
				parts.append("Phá %d%% phòng thủ địch khi giáp chiến" % percent)
			&"armor_pierce":
				parts.append("Phá %d%% giáp" % percent)
			&"flank_cut":
				parts.append("Bọc hậu sớm hơn %d giây" % amount)
			&"flank_shock":
				parts.append("Hàng bị bọc hậu mất %d nhuệ khí" % amount)
			&"charge_morale":
				parts.append("Đơn vị trúng xung kích mất %d nhuệ khí" % amount)
			&"shot_mult":
				parts.append("Mỗi loạt bắn +%d%% sát thương" % percent)
			&"reload_cut":
				parts.append("Nạp nhanh hơn %d%%" % percent)
			&"opening_volley":
				parts.append("Bắn ngay một loạt khi trận vừa bắt đầu")
			&"weatherproof":
				parts.append("Mưa, gió, sương mù không làm giảm sát thương")
			&"shot_morale":
				parts.append("Đơn vị trúng đạn mất %d nhuệ khí mỗi loạt" % amount)
			&"extra_gun":
				parts.append("Thêm một loạt bắn")
			&"extra_volleys":
				parts.append("Bắn thêm 1 loạt trước khi xông vào")
			&"unblockable":
				parts.append("Xung kích không bị chặn")
			&"stay_back":
				parts.append("Chỉ bắn, không xông vào giáp chiến")
			&"hold_time":
				parts.append("Không vỡ trận trong %d giây đầu" % amount)
	return ", ".join(parts)

class_name UnitCard
extends VBoxContainer
## A unit type's battle profile for the recruit window (GDD §47a, M21a): stat bars against the
## strongest player unit, role tags, and "Mạnh với / Yếu với" unit types worked out from the battle
## rules (charge resistance, armor piercing, flanking riders, armor against arrows), never typed in
## by hand. The text helpers are static so tests can check them without a window.

const NAME_WIDTH := 92
const BAR_WIDTH := 150
const BAR_HEIGHT := 12
## Armor at or above this counts as heavy (arrows bounce, crossbows pierce it); at or below
## LIGHT_ARMOR arrows hurt a lot.
const HEAVY_ARMOR := 7
const LIGHT_ARMOR := 3
## A charge this strong earns the "Xung kích mạnh" tag.
const STRONG_CHARGE := 10
const TAG_COLOR := Color("8a5a1e")

## Stat id -> label, in the card's order. &"range_attack" shows only for units that shoot.
const STATS: Array[StringName] = [&"melee_attack", &"melee_defense", &"armor", &"charge_attack", &"range_attack",
		&"morale"]
const STAT_NAMES: Dictionary[StringName, String] = {&"melee_attack": "Cận chiến", &"melee_defense": "Phòng thủ",
		&"armor": "Giáp", &"charge_attack": "Xung kích", &"range_attack": "Sức bắn", &"morale": "Sĩ khí"}


func setup(unit: UnitData, units: Array) -> void:
	add_theme_constant_override("separation", 4)
	var most := maxima(units)
	for stat in STATS:
		var value: int = unit.get(stat)
		if stat == &"range_attack" and value <= 0:
			continue
		add_child(_bar_row(STAT_NAMES[stat], value, most[stat]))
	var tags := roles(unit)
	if not tags.is_empty():
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 4)
		for tag in tags:
			flow.add_child(_tag(tag))
		add_child(flow)
	var strong := type_names(strong_against(unit, units))
	var weak := type_names(weak_against(unit, units))
	if strong != "":
		add_child(_line("Mạnh với: " + strong, UiPalette.GOOD))
	if weak != "":
		add_child(_line("Yếu với: " + weak, UiPalette.WARNING))


## The highest value of every STATS entry among `units` (at least 1, so bars never divide by 0).
static func maxima(units: Array) -> Dictionary[StringName, int]:
	var most: Dictionary[StringName, int] = {}
	for stat in STATS:
		most[stat] = 1
	for unit: UnitData in units:
		for stat in STATS:
			most[stat] = maxi(most[stat], int(unit.get(stat)))
	return most


## Short tags for the unit's own battle rules, with their numbers.
static func roles(unit: UnitData) -> Array[String]:
	var tags: Array[String] = []
	if unit.is_cavalry:
		tags.append("Kỵ binh")
	if unit.charge_attack >= STRONG_CHARGE:
		tags.append("Xung kích mạnh")
	if unit.charge_resist > 0.0:
		tags.append("Chống kỵ %d%%" % roundi(unit.charge_resist * 100))
	if unit.armor_pierce > 0.0:
		tags.append("Phá giáp %d%%" % roundi(unit.armor_pierce * 100))
	if unit.armor >= HEAVY_ARMOR:
		tags.append("Giáp dày")
	if unit.volley_all_rows:
		tags.append("Bắn mọi hàng")
	elif unit.attack_kind == UnitData.AttackKind.GUN:
		tags.append("Một loạt đầu trận")
	if unit.melee_after_volley:
		tags.append("Bắn xong lên hàng trước")
	if unit.charge_after_volleys > 0:
		tags.append("Bắn %d loạt rồi xông vào" % unit.charge_after_volleys)
	if unit.steadfast:
		tags.append("Tĩnh tâm")
	return tags


## Unit types (UnitData.Type) this unit does well against, by the battle rules.
static func strong_against(unit: UnitData, units: Array) -> Array[int]:
	var result: Array[int] = []
	for type in UnitData.Type.values():
		if type == unit.unit_type:
			continue
		var of_type := _of_type(units, type)
		if of_type.is_empty():
			continue
		var beats := (unit.charge_resist > 0.0 and _any(of_type, func(u: UnitData) -> bool: return u.is_cavalry)) \
				or (unit.armor_pierce > 0.0 and _average_armor(of_type) >= HEAVY_ARMOR) \
				or (_flanker(unit) and _all(of_type, func(u: UnitData) -> bool: return u.row == UnitData.Row.BACK)) \
				or (unit.armor >= HEAVY_ARMOR and _all(of_type, func(u: UnitData) -> bool: return _plain_shooter(u)))
		if beats:
			result.append(type)
	return result


## Unit types that do well against this unit, by the same rules seen from the other side.
static func weak_against(unit: UnitData, units: Array) -> Array[int]:
	var result: Array[int] = []
	for type in UnitData.Type.values():
		if type == unit.unit_type:
			continue
		var of_type := _of_type(units, type)
		if of_type.is_empty():
			continue
		var loses := (unit.is_cavalry and _any(of_type, func(u: UnitData) -> bool: return u.charge_resist > 0.0)) \
				or (unit.armor >= HEAVY_ARMOR and _any(of_type, func(u: UnitData) -> bool: return u.armor_pierce > 0.0)) \
				or (unit.row == UnitData.Row.BACK and _any(of_type, func(u: UnitData) -> bool: return _flanker(u))) \
				or (unit.armor <= LIGHT_ARMOR and _all(of_type, func(u: UnitData) -> bool: return u.range_attack > 0)
						and not unit.is_cavalry)
		if loses:
			result.append(type)
	return result


static func type_names(types: Array[int]) -> String:
	var names: Array[String] = []
	for type in types:
		names.append(UnitData.TYPE_NAMES[type])
	return ", ".join(names)


## Melee riders, who may go round and fight the enemy's rear row (M20c).
static func _flanker(unit: UnitData) -> bool:
	return unit.is_cavalry and unit.attack_kind == UnitData.AttackKind.MELEE


## Shoots arrows that armor stops (no piercing, not every row).
static func _plain_shooter(unit: UnitData) -> bool:
	return unit.attack_kind == UnitData.AttackKind.BOW and unit.armor_pierce <= 0.0


static func _of_type(units: Array, type: int) -> Array:
	return units.filter(func(u: UnitData) -> bool: return u.unit_type == type)


static func _any(units: Array, test: Callable) -> bool:
	return units.any(test)


static func _all(units: Array, test: Callable) -> bool:
	return units.all(test)


static func _average_armor(units: Array) -> float:
	var total := 0.0
	for unit: UnitData in units:
		total += unit.armor
	return total / units.size()


func _bar_row(text: String, value: int, most: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label := _label(text, UiPalette.TEXT)
	name_label.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	row.add_child(name_label)
	var bar := ProgressBar.new()
	bar.max_value = most
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(_label(str(value), UiPalette.TEXT))
	return row


func _tag(text: String) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	var label := _label(text, TAG_COLOR)
	panel.add_child(label)
	return panel


func _line(text: String, color: Color) -> Label:
	var label := _label(text, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	return label

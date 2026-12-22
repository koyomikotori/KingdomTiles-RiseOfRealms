class_name RecruitWindow
extends CatalogWindow
## The "Tuyển lính" shop (GDD §8, M12d / M13 / M13b): unit types by kind (Tất cả / Kiếm / Thương /
## Đao thuẫn / Kỵ binh / Cung / Nỏ / Hỏa khí) with their sprite, stats, special rules, cost, upkeep
## and the buildings they need. Names are colored by tier; types whose buildings are missing are
## faded. Recruiting is instant; the window stays open to recruit more. "Tuyển ×2" / "×5" recruit
## several squads at once (M18g), locked unless every one of them can be paid and housed. With
## generals, "Vào" picks the corps new squads join (GDD §50a, M24a; the garrison by default, or it
## when that corps is full).
const FIGURE_SCALE := 5
## The batch buttons beside "Tuyển".
const BATCHES: Array[int] = [2, 5]

var _batch_buttons: Dictionary[int, Button] = {}
## Where new squads go: null (the garrison) or a general; the choice is kept while the game runs.
static var _target: General = null
var _corps_option: OptionButton
var _corps_targets: Array = []

var _state: KingdomState
var _resource_types: Array[ResourceTypeData] = ResourceTypeData.load_all()


func open(state: KingdomState) -> void:
	_state = state
	var categories: Array[String] = ["Tất cả"]
	categories.append_array(UnitData.TYPE_NAMES)
	build_catalog("Tuyển lính", categories, "Tuyển ×1")
	for count in BATCHES:
		var button := add_action("Tuyển ×%d" % count, func() -> void: recruit_many(_selected, count))
		button.custom_minimum_size.x = 120
		_batch_buttons[count] = button
	if not state.generals.generals.is_empty():
		_corps_option = OptionButton.new()
		_corps_option.focus_mode = Control.FOCUS_NONE
		_corps_option.custom_minimum_size = Vector2(200, 44)
		_corps_option.item_selected.connect(func(index: int) -> void: _target = _corps_targets[index])
		_actions.add_child(_corps_option)
		_actions.move_child(_corps_option, 0)
	refresh()
	state.stockpile.changed.connect(refresh)
	state.army.changed.connect(refresh)


func _entries(index: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _state.units:
		if index == 0 or int(_state.units[id].unit_type) == index - 1:
			ids.append(id)
	return ids


func _entry_icon(id: StringName) -> Texture2D:
	var sheet := GameArt.unit_sheet(_state.units[id].get_sprite_id())
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = GameArt.unit_frame(sheet, &"stand", 0)
	return atlas


func _entry_color(id: StringName) -> Color:
	return _state.units[id].tier_color(true)


func _title_color(id: StringName) -> Color:
	return _state.units[id].tier_color(false)


func _entry_dimmed(id: StringName) -> bool:
	return not RecruitmentRules.missing_buildings(_state.board, _state.units[id]).is_empty()


func _entry_name(id: StringName) -> String:
	return _state.units[id].display_name


func _entry_text(id: StringName) -> String:
	return "%s  ×%d" % [_entry_name(id), _state.army.count_squads(id)]


func _picture(id: StringName) -> Control:
	var figure := OfficerFigure.new()
	figure.setup_unit(_state.units[id], FIGURE_SCALE)
	return figure


func _entry_details(id: StringName) -> String:
	var unit := _state.units[id]
	# Stats, rules and counters are on the UnitCard below (M21a).
	var lines: Array[String] = [
		"%s · %s · %d lính/đơn vị" % [UnitData.ROW_NAMES[unit.row], UnitData.ATTACK_KIND_NAMES[unit.attack_kind],
				unit.squad_size],
	]
	if unit.attack_kind == UnitData.AttackKind.BOW:
		lines.append("Nạp tên %s giây" % str(unit.reload_time))
	lines.append("Đang có %d đơn vị · %d lính." % [_state.army.count_squads(id), _state.army.count_soldiers(id)])
	return "\n".join(lines)


func _fill_extra(id: StringName, box: VBoxContainer) -> void:
	var card := UnitCard.new()
	card.setup(_state.units[id], _player_units())
	box.add_child(card)


## Every unit the kingdom can recruit (the card's yardstick).
func _player_units() -> Array:
	return _state.units.values()


func _fill_requirements(id: StringName, view: RequirementView) -> void:
	var unit := _state.units[id]
	view.header("Yêu cầu")
	for building_id in unit.required_buildings:
		var needed: Dictionary[StringName, int] = {building_id: unit.required_buildings[building_id]}
		view.requirement(RecruitmentRules.describe_buildings(needed, _state.buildings),
				_state.board.highest_building_level(building_id) >= needed[building_id])
	for terrain_id in unit.required_terrain:
		var terrain: TerrainData = _state.terrains.get(terrain_id)
		var owned := _state.board.count_owned_terrain(terrain_id)
		view.requirement("%d ô %s (đang có %d)" % [unit.required_terrain[terrain_id],
				terrain.display_name if terrain != null else String(terrain_id), owned], owned >= unit.required_terrain[terrain_id])
	view.requirement("Còn chỗ cho đơn vị (%d/%d)" % [_state.army.count_squads(), _state.get_squad_capacity()],
			_state.army.count_squads() < _state.get_squad_capacity())
	if KingdomState.population_on:
		view.requirement("%d dân (đang có %d)" % [unit.squad_size, _state.population.people],
				_state.population.people >= unit.squad_size)
	view.header("Chi phí")
	view.costs(_state.recruit_cost(unit.unit_id), _state.stockpile)
	view.amounts("Nuôi mỗi lượt:", unit.upkeep)


func _block_reason(id: StringName) -> String:
	var unit := _state.units[id]
	var result := _state.check_recruit(id)
	return "" if result == RecruitmentRules.Result.OK else RecruitmentRules.describe(result, unit, _state.buildings, _state.terrains)


func refresh() -> void:
	super.refresh()
	if _corps_option != null:
		_fill_corps_option()
	for count in _batch_buttons:
		var button := _batch_buttons[count]
		var fits := _selected != &"" and _block_reason(_selected) == "" and _state.affordable_recruits(_selected) >= count
		button.disabled = not fits
		button.tooltip_text = "" if fits else "Không đủ tài nguyên, dân hoặc chỗ cho %d đơn vị." % count


## Recruits `count` squads of `id` (all or nothing, KingdomState.recruit_many).
func recruit_many(id: StringName, count: int) -> void:
	if id == &"":
		return
	var unit := _state.units[id]
	var done := _state.recruit_many(id, count)
	if done == 0:
		set_status("Không đủ tài nguyên, dân hoặc chỗ cho %d đơn vị." % count, false)
		return
	set_status("Đã tuyển %d đơn vị %s (+%d lính)." % [done, unit.display_name, unit.squad_size * done] + _place_new(done))
	Sfx.play(&"recruit")
	refresh()


func _on_action(id: StringName) -> void:
	var unit := _state.units[id]
	var result := _state.recruit(id)
	if result == RecruitmentRules.Result.OK:
		set_status("Đã tuyển 1 đơn vị %s (+%d lính)." % [unit.display_name, unit.squad_size] + _place_new(1))
		Sfx.play(&"recruit")
	else:
		set_status(RecruitmentRules.describe(result, unit, _state.buildings, _state.terrains), false)
	refresh()


func _fill_corps_option() -> void:
	_corps_option.clear()
	_corps_targets = [null]
	_corps_option.add_item("Vào: Quân trấn thủ")
	for general in _state.generals.generals:
		if general.away:
			continue
		_corps_targets.append(general)
		_corps_option.add_item("Vào: Bộ %s (%d/%d)" % [general.name, _state.army.corps_of(general).size(),
				Army.corps_size(general)])
	if not _corps_targets.has(_target):
		_target = null
	_corps_option.select(_corps_targets.find(_target))


## Puts the `count` newest squads in the chosen corps while it has room; the text to add to the
## status when some stay in the garrison.
func _place_new(count: int) -> String:
	if _target == null or not _state.generals.generals.has(_target):
		return ""
	var squads := _state.army.squads
	var left := 0
	for i in count:
		if not _state.army.assign(squads[squads.size() - 1 - i], _target):
			left += 1
	return " Bộ %s đã đủ, %d đơn vị vào quân trấn thủ." % [_target.name, left] if left > 0 else ""


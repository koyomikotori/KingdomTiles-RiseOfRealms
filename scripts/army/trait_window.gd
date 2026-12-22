class_name TraitWindow
extends ModalWindow
## A squad's veteran trait paths (UnitTraits, GDD §53b, M27b): the two paths of its unit type side
## by side with their three steps. A Tinh nhuệ squad with no path yet picks one (asked again, it
## cannot be changed); otherwise the window only shows the chosen path and the open steps.

signal chosen

const WIDTH := 0.62
const STEP_NOTES: Array[String] = ["khi lên Tinh nhuệ", "tướng có danh hiệu bậc 2", "tướng có danh hiệu bậc 3"]
const OPEN_COLOR := UiPalette.GOOD

var _state: KingdomState
var _squad: Army.Squad
var _unit: UnitData


func open(state: KingdomState, squad: Army.Squad) -> void:
	_state = state
	_squad = squad
	_unit = state.units[squad.unit_id]
	var pending := UnitTraits.is_pending(squad, _unit)
	var body := build_frame("Đặc tính lão luyện · %s" % _unit.display_name, UiPalette.ACCENT, WIDTH)
	var intro := _label("Chọn một hướng cho đơn vị này. Đã chọn thì không đổi được." if pending
			else "Đơn vị đi theo hướng %s (%d/3 bước)." % [UnitTraits.path_name(squad, _unit), UnitTraits.steps(squad)], 14)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	var honor := Honors.title(squad.general) if squad.general != null else ""
	var leader := _label("Bước 2 và 3 mở theo danh hiệu của tướng giữ bộ: %s." % (
			"%s (%s)" % [squad.general.name, honor if honor != "" else "chưa có danh hiệu"] if squad.general != null
			else "đơn vị đang ở quân trấn thủ, chưa thuộc bộ tướng nào"), 13)
	leader.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leader.add_theme_color_override("font_color", MUTED_COLOR)
	body.add_child(leader)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	var paths := UnitTraits.paths_of(_unit.unit_type)
	for index in paths.size():
		columns.add_child(_path_column(paths[index], index, pending))
	body.add_child(columns)


func _path_column(path: Dictionary, index: int, pending: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"InsetPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var mine := _squad.trait_path == index
	var title := _label(path.name + ("  ✓" if mine else ""), 18)
	title.add_theme_color_override("font_color", UiPalette.ACCENT if mine else UiPalette.TEXT)
	column.add_child(title)
	var open_steps := UnitTraits.steps(_squad) if mine else 0
	for step in path.steps.size():
		var line := _label("Bước %d (%s): %s" % [step + 1, STEP_NOTES[step], UnitTraits.describe(path.steps[step])], 13)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 200
		if step < open_steps:
			line.add_theme_color_override("font_color", OPEN_COLOR)
		column.add_child(line)
	if pending:
		var button := Button.new()
		button.text = "Chọn hướng này"
		button.pressed.connect(_ask.bind(index))
		column.add_child(button)
	return panel


func _ask(index: int) -> void:
	var path: Dictionary = UnitTraits.paths_of(_unit.unit_type)[index]
	ConfirmWindow.ask(self, "Chọn hướng %s" % path.name, "Đơn vị %s sẽ đi theo hướng %s. Không đổi được nữa." % [
			_unit.display_name, path.name], _fill_first_step.bind(path), "Chọn", _choose.bind(index))


func _fill_first_step(view: RequirementView, path: Dictionary) -> void:
	view.gain("Bước 1: " + UnitTraits.describe(path.steps[0]))


func _choose(index: int) -> void:
	if UnitTraits.choose(_squad, _unit, index):
		_state.army.changed.emit()
		Sfx.play(&"complete")
		chosen.emit()
	close()

class_name NewGameWindow
extends ModalWindow
## Starting a new game (GDD §15, M14h): a picture of the kingdom at its greatest (the level-6
## castle and its soldiers) in the chosen color, the ruler ("Thay đổi" opens RulerWindow, M16h),
## the leading counselor (M16i) with the "Mở dần" box (gradual opening and tutorial, M23d), the kingdom's name, its color and, near the bottom, the difficulty; "Bắt đầu chơi" or back to
## the main menu. Legendary stays locked until a
## game was won on Normal or Hard (GameSettings.legendary_unlocked).

## The choices are made: {"difficulty", "name", "color", "ruler_preset", "ruler_name", "counselor", "tutorial", "gradual"} for
## KingdomState.setup_new_game.
signal start_requested(settings: Dictionary)

const SWATCH_SIZE := Vector2(36, 36)
## The captions of the name, the color and the difficulty, in one column.
const CAPTION_WIDTH := 90.0
## The difficulty's lines keep this room, so choosing one moves nothing.
const DESCRIPTION_HEIGHT := 60.0
## The counselors' faces next to their buttons.
const COUNSELOR_SCALE := 0.5
const CASTLE_SIZE := Vector2(128, 128)
const PREVIEW_HEIGHT := 140.0
const FIGURE_SCALE := 3
## The soldiers shown beside the castle: a new game's starting squads.
const PREVIEW_UNITS: Array[StringName] = [&"swordsman", &"spearman", &"archer"]
const PREVIEW_GRASS := Color(0.47, 0.66, 0.33)
## Achievement colors not unlocked yet (M18b).
const LOCKED_ALPHA := 0.3

var _name_edit: LineEdit
var _color := KingdomState.PLAYER_COLOR
var _difficulty: int = Difficulty.Level.NORMAL
var _castle: TextureRect
var _figures: Array[OfficerFigure] = []
var _commander: General
var _ruler := Ruler.from_preset(0)
var _ruler_label: Label
var _counselor := Counselor.LINH_NHI
var _counselor_row: HBoxContainer
var _color_row: HFlowContainer
var _difficulty_row: HBoxContainer
var _description: Label
var _gradual: CheckBox


func open() -> void:
	var body := build_frame("Ván mới", UiPalette.TEXT, 0.66, false)
	body.add_child(_build_preview())
	_ruler_label = _label("", 15, false)
	_ruler_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_row([_ruler_label, _button("Thay đổi", _open_ruler)]))
	_counselor_row = HBoxContainer.new()
	_counselor_row.add_theme_constant_override("separation", 8)
	_counselor_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Next to the counselor, who gives the tutorial and the introductions (M23d).
	_gradual = CheckBox.new()
	_gradual.text = "Mở dần cho người mới"
	_gradual.focus_mode = Control.FOCUS_NONE
	# Plain ink on the paper: the theme's button frame hides the text of a ticked box.
	for style in ["normal", "hover", "pressed", "hover_pressed"]:
		_gradual.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for part in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_gradual.add_theme_color_override(part, UiPalette.TEXT)
	_gradual.add_theme_constant_override("outline_size", 0)
	_gradual.button_pressed = GameSettings.gradual_unlock()
	body.add_child(_row([_counselor_row, _gradual]))
	_name_edit = LineEdit.new()
	_name_edit.add_theme_color_override("font_placeholder_color", MUTED_COLOR)
	_name_edit.placeholder_text = KingdomState.DEFAULT_KINGDOM_NAME
	_name_edit.max_length = KingdomState.MAX_NAME_LENGTH
	_name_edit.custom_minimum_size = Vector2(0, 40)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_captioned("Tên gia tộc:", _name_edit))
	_color_row = HFlowContainer.new()
	_color_row.add_theme_constant_override("h_separation", 6)
	_color_row.add_theme_constant_override("v_separation", 8)
	_color_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_captioned("Màu:", _color_row))
	body.add_child(HSeparator.new())
	_difficulty_row = HBoxContainer.new()
	_difficulty_row.add_theme_constant_override("separation", 8)
	body.add_child(_captioned("Độ khó:", _difficulty_row))
	_description = _label("", 14)
	_description.custom_minimum_size.y = DESCRIPTION_HEIGHT
	body.add_child(_description)
	add_action("Bắt đầu chơi", _start)
	add_action("Về màn hình chính", close)
	_refresh()


func _captioned(text: String, control: Control) -> HBoxContainer:
	var caption := _label(text, 15, false)
	caption.custom_minimum_size.x = CAPTION_WIDTH
	return _row([caption, control])


## The level-6 castle with the commander and the starting soldiers in front, on grass.
func _build_preview() -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	var grass := ColorRect.new()
	grass.color = PREVIEW_GRASS
	grass.custom_minimum_size = Vector2(0, PREVIEW_HEIGHT)
	frame.add_child(grass)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grass.add_child(row)
	_castle = TextureRect.new()
	_castle.custom_minimum_size = CASTLE_SIZE
	_castle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_castle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_castle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_castle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_castle)
	_commander = General.new()
	_commander.look = OfficerLook.from_seed("Kingdom Tiles")
	var units := {}
	for unit in UnitData.load_all():
		units[unit.unit_id] = unit
	var figures: Array[OfficerFigure] = []
	figures.append(OfficerFigure.new())
	for unit_id in PREVIEW_UNITS:
		if units.has(unit_id):
			var figure := OfficerFigure.new()
			figure.set_meta(&"unit", units[unit_id])
			figures.append(figure)
	for figure in figures:
		figure.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(figure)
	_figures = figures
	return frame


func _refresh() -> void:
	_castle.texture = GameArt.castle(6, _color)
	for figure in _figures:
		if figure.has_meta(&"unit"):
			figure.setup_unit(figure.get_meta(&"unit"), FIGURE_SCALE, _color)
		else:
			figure.setup(_commander, 2, _color)
	for row: Container in [_color_row, _difficulty_row, _counselor_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	for color in KingdomState.PLAYER_COLORS:
		_color_row.add_child(_swatch(color, ""))
	# Colors from achievements (M18b): locked ones stay faded and say how to get them.
	for entry in Achievements.with_reward("color"):
		var color := Color.html(entry.reward.color)
		var locked := not AchievementStore.is_unlocked(entry.id)
		var tip := "%s — mở khi đạt thành tựu \"%s\"" % [entry.reward.name,
				"???" if entry.hidden else entry.title] if locked else String(entry.reward.name)
		var swatch := _swatch(color, tip)
		swatch.disabled = locked
		if locked:
			swatch.modulate.a = LOCKED_ALPHA
		_color_row.add_child(swatch)
	var unlocked := GameSettings.legendary_unlocked()
	for level in Difficulty.NAMES.size():
		var button := _button(Difficulty.NAMES[level], func() -> void:
			_difficulty = level
			_refresh())
		button.toggle_mode = true
		button.button_pressed = level == _difficulty
		button.custom_minimum_size = Vector2(130, 44)
		button.disabled = level == Difficulty.Level.LEGENDARY and not unlocked
		_difficulty_row.add_child(button)
	_ruler_label.text = "Chúa công: %s (%s) · Xuất thân %s" % [_ruler.full_name(), _ruler.describe(),
			RulerOrigin.display_name(_ruler.origin())]
	_ruler_label.tooltip_text = RulerOrigin.describe(_ruler.origin())
	_counselor_row.add_child(_label("Cố vấn:", 15, false))
	for id in Counselor.IDS:
		var face := CounselorPortrait.new()
		face.setup(id, Counselor.HAPPY if id == _counselor else Counselor.NEUTRAL, COUNSELOR_SCALE)
		_counselor_row.add_child(face)
		var button := _button(Counselor.NAMES[id], func() -> void:
			_counselor = id
			_refresh())
		button.toggle_mode = true
		button.button_pressed = id == _counselor
		button.tooltip_text = Counselor.DESCRIPTIONS[id]
		button.custom_minimum_size = Vector2(110, 44)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_counselor_row.add_child(button)
	_description.text = Difficulty.DESCRIPTIONS[_difficulty]
	if not unlocked:
		_description.text += "\nHuyền thoại mở sau khi thắng một ván Bình thường hoặc Khó."


func _swatch(color: Color, tip: String) -> Button:
	var swatch := Button.new()
	swatch.custom_minimum_size = SWATCH_SIZE
	swatch.focus_mode = Control.FOCUS_NONE
	swatch.tooltip_text = tip
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_border_width_all(4 if color == _color else 1)
	box.border_color = UiPalette.TEXT if color == _color else color.darkened(0.4)
	box.set_corner_radius_all(4)
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		swatch.add_theme_stylebox_override(state_name, box)
	swatch.pressed.connect(func() -> void:
		_color = color
		_refresh())
	return swatch


func _open_ruler() -> void:
	var window := RulerWindow.new()
	get_parent().add_child(window)
	window.open(_ruler.preset, _ruler.name, _color, _ruler.honor, _ruler.frame)
	window.chosen.connect(func(preset: int, ruler_name: String, honor: String, frame: String) -> void:
		_ruler = Ruler.from_preset(preset, ruler_name)
		_ruler.honor = honor
		_ruler.frame = frame
		_refresh())


func _start() -> void:
	GameSettings.set_gradual_unlock(_gradual.button_pressed)
	start_requested.emit({"tutorial": _gradual.button_pressed, "gradual": _gradual.button_pressed,
			"difficulty": _difficulty, "name": _name_edit.text, "color": _color,
			"ruler_preset": _ruler.preset, "ruler_name": _ruler.name, "ruler_honor": _ruler.honor,
			"ruler_frame": _ruler.frame, "counselor": _counselor})


## Esc goes back to the main menu.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
	get_viewport().set_input_as_handled()

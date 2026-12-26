class_name FormationPanel
extends PanelContainer
## M20c (GDD §45c): arranging the player's lines before a battle.
## Three columns (Hậu, Trung, Tiền, as they stand on the field from the left) hold every unit we
## bring, each once: grouped by kind of soldier under a small heading, the best and fullest first.
## The icons shrink together (TILE_SIZES) until the fullest column fits without scrolling. Press and hold
## an icon (or drag it a little with the mouse) to drag it, with the other picked ones, onto a column;
## a short click shows the unit's numbers on the right; a double click (or "Chọn mọi …" there)
## picks every unit of its type, Ctrl / Shift + click picks one more. The columns keep their size
## while units move. An empty Tiền pulls Trung forward (Hậu never moves up). "Mặc định" puts
## every unit back in its type's row. `changed` fires on every move; `started` on Bắt đầu. The squads
## remember their rows (Army.Squad.row, written by apply_to_squads).

signal changed
signal started

const ROW_NAMES: Array[String] = ["Tiền", "Trung", "Hậu"]
## Columns left to right, the way the player's side stands on the field.
const COLUMN_ROWS: Array[int] = [UnitData.Row.BACK, UnitData.Row.MIDDLE, UnitData.Row.FRONT]
## Icon tiles from roomy to small, with their picture and letter sizes.
const TILE_SIZES: Array[Vector2] = [Vector2(54, 60), Vector2(40, 44), Vector2(33, 38)]
const ICON_SIZES: Array[int] = [48, 36, 30]
const FONT_SIZES: Array[int] = [13, 12, 11]
const TILE_GAP := 3
const HEADING_HEIGHT := 20
const HEADING_FONT := 13
## The panel at its largest, and what of it is not columns (frames, details; title, hint, buttons).
const MAX_SIZE := Vector2(990, 580)
const DETAILS_WIDTH := 190
const AROUND := Vector2(72, 182)
## A column's own frame and the room its scroll bar would take.
const COLUMN_FRAME := 28
const PREVIEW_ICON := 48
## Seconds a press must last to pick the icon up; moving DRAG_SLOP pixels picks it up sooner.
const HOLD_TIME := 0.22
const DRAG_SLOP := 10.0
const SIEGE_HINT := "Tiền phá cổng, Trung leo thang chiếm tường, Hậu bắn lên thành; pháo bắn một lượt mở đầu. Kỵ binh chờ ngoài, vào thành trước."
const PICKED_COLOR := Color(1.0, 0.85, 0.35)
const SHOWN_COLOR := Color(0.55, 0.85, 1.0)

## Before a town's wall (M31b) the rows have other work.
var siege := false
var _side: BattleSide
## Indexes in _side.units of the units the player may move (no commander's guard, no duelist).
var _movable: Array[int] = []
var _picked := {}
## The unit whose numbers are shown (-1 = none).
var _shown := -1
## Morale each unit starts the battle with (the "max" in the details).
var _full_morale := {}
var _columns: Array[VBoxContainer] = []
var _headers: Array[Label] = []
## Room for icons in one column.
var _room := Vector2.ZERO
var _details: Label
var _details_title: Label
var _pick_type_button: Button


## One unit's icon. Hold (or drag with the mouse) to move it; click shows it; double click picks
## every unit of its type.
class Tile:
	extends Button
	var panel: FormationPanel
	var unit_index := -1
	var _press_at := -1.0
	var _press_pos := Vector2.ZERO
	var _dragging := false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = false
				_press_at = -1.0
				if event.double_click:
					panel.pick_type(unit_index)
				elif event.ctrl_pressed or event.shift_pressed:
					panel.toggle_pick(unit_index)
				else:
					_press_at = Time.get_ticks_msec() / 1000.0
					_press_pos = event.position
			elif _press_at >= 0.0:
				_press_at = -1.0
				if not _dragging:
					panel.show_unit(unit_index)
		elif event is InputEventMouseMotion and _press_at >= 0.0 and not Touch.active \
				and event.position.distance_to(_press_pos) > DRAG_SLOP:
			_start_drag()

	func _process(_delta: float) -> void:
		if _press_at >= 0.0 and Time.get_ticks_msec() / 1000.0 - _press_at >= HOLD_TIME:
			_start_drag()

	func _start_drag() -> void:
		_press_at = -1.0
		_dragging = true
		var moved := panel.dragged_with(unit_index)
		force_drag({"formation_units": moved}, panel.drag_preview(unit_index, moved.size()))

	func _can_drop_data(at: Vector2, data: Variant) -> bool:
		var column := _column()
		return column != null and column._can_drop_data(at, data)

	func _drop_data(at: Vector2, data: Variant) -> void:
		_column()._drop_data(at, data)

	func _column() -> RowColumn:
		var node := get_parent()
		while node != null and not node is RowColumn:
			node = node.get_parent()
		return node as RowColumn


## A column: drop icons here to move them to its row.
class RowColumn:
	extends PanelContainer
	var panel: FormationPanel
	var row: int

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("formation_units")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		panel.move_units(data.formation_units, row)


static func movable_units(side: BattleSide) -> Array[int]:
	var result: Array[int] = []
	for i in side.units.size():
		var unit := side.units[i]
		if not unit.is_general_guard and unit.data.unit_id != Generals.DUELIST_ID:
			result.append(i)
	return result


## `space`: the screen area the panel may cover.
func setup(side: BattleSide, space := MAX_SIZE) -> void:
	var panel_size := space.min(MAX_SIZE)
	_room = Vector2(floorf((panel_size.x - DETAILS_WIDTH - AROUND.x) / COLUMN_ROWS.size()) - COLUMN_FRAME, panel_size.y - AROUND.y)
	_side = side
	_movable = movable_units(side)
	for i in _movable:
		_full_morale[i] = side.units[i].morale
	# Paper and ink, even inside the battle screen's dark theme.
	theme = ThemeDB.get_project_theme()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = "Xếp trận"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var hint := Label.new()
	hint.text = SIEGE_HINT if siege else "Kéo biểu tượng sang hàng khác. Bấm đúp: chọn cả loại (Ctrl / Shift + bấm: chọn thêm). Chỉ hàng Tiền đánh cận chiến."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	box.add_child(hint)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 8)
	box.add_child(middle)
	for row in COLUMN_ROWS:
		middle.add_child(_build_column(row))
	middle.add_child(_build_details())
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	var reset := Button.new()
	reset.text = "Mặc định"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var start := Button.new()
	start.text = Touch.keys("Bắt đầu trận (Space)")
	start.focus_mode = Control.FOCUS_NONE
	start.custom_minimum_size = Vector2(200, 40)
	start.pressed.connect(func() -> void: started.emit())
	buttons.add_child(start)
	_pull_forward()
	_refresh()


## The units dragged along with `unit_index`: every picked one when it is picked, else just it.
func dragged_with(unit_index: int) -> Array:
	if _picked.has(unit_index):
		return _picked.keys()
	return [unit_index]


func unit_name(unit_index: int) -> String:
	return _side.units[unit_index].data.display_name


## Picks every unit of `unit_index`'s type (or drops them when they all are picked).
func pick_type(unit_index: int) -> void:
	var id := _side.units[unit_index].data.unit_id
	var same: Array[int] = []
	for i in _movable:
		if _side.units[i].data.unit_id == id:
			same.append(i)
	var all_picked := same.all(func(i: int) -> bool: return _picked.has(i))
	for i in same:
		if all_picked:
			_picked.erase(i)
		else:
			_picked[i] = true
	_shown = unit_index
	_refresh()


## What follows the pointer while dragging: the unit's icon, with ×N for several.
func drag_preview(unit_index: int, count: int) -> Control:
	var holder := Control.new()
	var icon := TextureRect.new()
	icon.texture = ArmyDetailWindow.unit_texture(_side.units[unit_index].data)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(PREVIEW_ICON, PREVIEW_ICON)
	icon.position = -icon.size * 0.5
	icon.modulate.a = 0.9
	holder.add_child(icon)
	if count > 1:
		var label := Label.new()
		label.text = "×%d" % count
		label.add_theme_color_override("font_color", PICKED_COLOR)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		label.position = Vector2(PREVIEW_ICON * 0.3, PREVIEW_ICON * 0.1)
		holder.add_child(label)
	return holder


func toggle_pick(unit_index: int) -> void:
	if _picked.has(unit_index):
		_picked.erase(unit_index)
	else:
		_picked[unit_index] = true
	_refresh()


func show_unit(unit_index: int) -> void:
	_shown = unit_index
	_refresh()


func move_units(indexes: Array, row: int) -> void:
	for i: int in indexes:
		if _movable.has(i):
			_side.units[i].row = row as UnitData.Row
	_picked.clear()
	_pull_forward()
	_refresh()
	changed.emit()


## Each squad keeps its row for the next battle (-1 when it is its unit type's own).
func apply_to_squads() -> void:
	for i in _movable:
		var unit := _side.units[i]
		if unit.squad != null:
			unit.squad.row = -1 if unit.row == unit.data.row else int(unit.row)


## The unit's numbers for the details column.
static func describe(unit: BattleSide.Unit, full_morale: float) -> Array[String]:
	var data := unit.data
	var lines: Array[String] = [
		"%s · hàng %s" % [Experience.SQUAD_LEVEL_NAMES[clampi(unit.level, 0, 2)], ROW_NAMES[unit.row]],
		"Quân: %d/%d" % [unit.alive(), maxi(data.squad_size, unit.start_soldiers)],
		"Nhuệ khí: %d/%d" % [roundi(unit.morale), roundi(full_morale)],
		"Cận chiến %d · Phòng thủ %d" % [roundi(unit.melee_attack()), roundi(unit.melee_defense())],
		"Giáp %d · Xung kích %d" % [data.armor, data.charge_attack],
	]
	if data.is_ranged():
		lines.append("Bắn xa %d" % roundi(unit.range_attack()))
	var special: Array[String] = []
	if data.is_cavalry:
		special.append("Kỵ binh" + (" (đánh vòng được)" if not data.is_ranged() else ""))
	if data.charge_resist > 0.0:
		special.append("Chặn xung kích %d%%" % roundi(data.charge_resist * 100.0))
	if data.armor_pierce > 0.0:
		special.append("Xuyên giáp")
	if data.steadfast:
		special.append("Tĩnh tâm")
	lines.append_array(special)
	return lines


## The movable units of `row`, one array per kind of soldier in UnitData.Type order; within one the
## higher tier first, then by unit type, the fuller squads before the others.
func groups_in(row: int) -> Array:
	var by_kind := {}
	for i in _movable:
		if _side.units[i].row == row:
			by_kind.get_or_add(int(_side.units[i].data.unit_type), []).append(i)
	var kinds := by_kind.keys()
	kinds.sort()
	var groups := []
	for kind: int in kinds:
		by_kind[kind].sort_custom(_stands_before)
		groups.append(by_kind[kind])
	return groups


func _stands_before(a: int, b: int) -> bool:
	var one := _side.units[a]
	var other := _side.units[b]
	if one.data.tier() != other.data.tier():
		return one.data.tier() > other.data.tier()
	if one.data.unit_id != other.data.unit_id:
		return String(one.data.unit_id) < String(other.data.unit_id)
	if one.alive() != other.alive():
		return one.alive() > other.alive()
	return a < b


## The roomiest tile size (index in TILE_SIZES) that shows every column of `rows` whole in `room`; the
## smallest when none does (the column scrolls).
static func tile_step(rows: Array, room: Vector2) -> int:
	for step in TILE_SIZES.size():
		if rows.all(func(groups: Array) -> bool: return column_height(groups, step, room.x) <= room.y):
			return step
	return TILE_SIZES.size() - 1


static func column_height(groups: Array, step: int, width: float) -> float:
	var tile := TILE_SIZES[step]
	var per_line := maxi(1, floori((width + TILE_GAP) / (tile.x + TILE_GAP)))
	var height := 0.0
	for group: Array in groups:
		height += HEADING_HEIGHT + TILE_GAP + ceili(float(group.size()) / per_line) * (tile.y + TILE_GAP)
	return height


## Nobody in Tiền: Trung steps up (Hậu stays where it is).
func _pull_forward() -> void:
	for i in _movable:
		if _side.units[i].row == UnitData.Row.FRONT:
			return
	for i in _movable:
		if _side.units[i].row == UnitData.Row.MIDDLE:
			_side.units[i].row = UnitData.Row.FRONT


func _build_column(row: int) -> Control:
	var column := RowColumn.new()
	column.panel = self
	column.row = row
	column.theme_type_variation = &"InsetPanel"
	column.custom_minimum_size = Vector2(_room.x + COLUMN_FRAME, 0)
	var list := VBoxContainer.new()
	column.add_child(list)
	var header := Label.new()
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(header)
	_headers.append(header)
	var groups := VBoxContainer.new()
	groups.add_theme_constant_override("separation", TILE_GAP)
	groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(_fixed_scroll(groups, Vector2(0, _room.y)))
	_columns.append(groups)
	return column


## A scrolling box of one fixed size around `content` (width 0 = as wide as its parent gives).
func _fixed_scroll(content: Control, fixed: Vector2) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = fixed
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.add_child(content)
	return scroll


func _build_details() -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(DETAILS_WIDTH - 16, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_title = Label.new()
	_details_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details_title.add_theme_font_size_override("font_size", 16)
	box.add_child(_details_title)
	_details = Label.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_theme_font_size_override("font_size", 14)
	box.add_child(_details)
	_pick_type_button = Button.new()
	_pick_type_button.text = "Chọn cả loại"
	_pick_type_button.focus_mode = Control.FOCUS_NONE
	_pick_type_button.clip_text = true
	_pick_type_button.add_theme_font_size_override("font_size", 14)
	_pick_type_button.pressed.connect(func() -> void:
		if _shown >= 0:
			pick_type(_shown))
	box.add_child(_pick_type_button)
	var scroll := _fixed_scroll(box, Vector2(DETAILS_WIDTH, 32 + _room.y))
	return scroll


func _reset() -> void:
	for i in _movable:
		_side.units[i].row = _side.units[i].data.row
	_picked.clear()
	_pull_forward()
	_refresh()
	changed.emit()


func _refresh() -> void:
	var rows: Array = COLUMN_ROWS.map(groups_in)
	var step := tile_step(rows, _room)
	for c in _columns.size():
		for child in _columns[c].get_children():
			_columns[c].remove_child(child)
			child.queue_free()
		var soldiers := 0
		for group: Array in rows[c]:
			var kind := Label.new()
			kind.text = "%s · %d" % [UnitData.TYPE_NAMES[_side.units[group[0]].data.unit_type], group.size()]
			kind.add_theme_font_size_override("font_size", HEADING_FONT)
			kind.custom_minimum_size.y = HEADING_HEIGHT
			_columns[c].add_child(kind)
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", TILE_GAP)
			flow.add_theme_constant_override("v_separation", TILE_GAP)
			_columns[c].add_child(flow)
			for i: int in group:
				soldiers += _side.units[i].alive()
				flow.add_child(_tile(i, step))
		_headers[c].text = "Hàng %s" % ROW_NAMES[COLUMN_ROWS[c]] + (" · %d lính" % soldiers if soldiers > 0 else "")
	if _shown >= 0:
		var unit := _side.units[_shown]
		_details_title.text = unit.data.display_name
		_details_title.add_theme_color_override("font_color", unit.data.tier_color(false))
		_details.text = "\n".join(describe(unit, _full_morale.get(_shown, unit.morale)))
		_pick_type_button.visible = true
		_pick_type_button.text = "Chọn mọi %s" % unit.data.display_name
	else:
		_details_title.text = "Thông số"
		_details.text = "Bấm một biểu tượng để xem quân số, nhuệ khí và chỉ số của đơn vị."
		_pick_type_button.visible = false


func _tile(i: int, step: int) -> Tile:
	var unit := _side.units[i]
	var tile := Tile.new()
	tile.panel = self
	tile.unit_index = i
	tile.set_meta(&"mouse_drags", true)
	tile.icon = ArmyDetailWindow.unit_texture(unit.data)
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.add_theme_constant_override("icon_max_width", ICON_SIZES[step])
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box := get_theme_stylebox(state, &"Button").duplicate() as StyleBox
		box.set_content_margin_all(2)
		tile.add_theme_stylebox_override(state, box)
	tile.custom_minimum_size = TILE_SIZES[step]
	tile.focus_mode = Control.FOCUS_NONE
	# The soldiers over the picture's foot, the squad's level in the corner.
	var number := Label.new()
	number.text = str(unit.alive())
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	number.add_theme_font_size_override("font_size", FONT_SIZES[step])
	number.add_theme_color_override("font_color", PICKED_COLOR if _picked.has(i) else SHOWN_COLOR if i == _shown else Color.WHITE)
	number.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.04))
	number.add_theme_constant_override("outline_size", 5)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	number.offset_right = -5
	tile.add_child(number)
	var level := clampi(unit.level, 0, 2)
	if level > 0:
		var marks := Label.new()
		marks.text = Experience.SQUAD_LEVEL_MARKS[level]
		marks.add_theme_font_size_override("font_size", 9)
		marks.add_theme_color_override("font_color", PICKED_COLOR)
		marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marks.position = Vector2(4, 0)
		tile.add_child(marks)
	if _picked.has(i):
		tile.modulate = Color(1.3, 1.2, 0.75)
	return tile

class_name CorpsWindow
extends ModalWindow
## "Giao quân" (GDD §50a, M24a): the garrison in a column on the left, one row per general at
## home on the right (a list that scrolls, so up to seven generals fit; M26a), each with its squads
## as icons. Drag an icon to another column (with the mouse, or hold it with a
## finger), or click icons to pick them and click a column to send them there; a double click picks
## every squad of that type in its column. A full corps takes what fits. Changes apply at once.

const GARRISON_WIDTH := 208.0
const COLUMN_HEIGHT := 470.0
## A general's row: portrait; the info column (name, stats, jobs); the talents column (passive and
## battle skill, M29b); then the formation and the tiles.
const INFO_WIDTH := 214.0
const TALENTS_WIDTH := 256.0
const TALENT_ICON := 28
const ROW_MIN_HEIGHT := 96.0
const TILE_SIZE := Vector2(62, 68)
const ICON_SIZE := 34
const HOLD_TIME := 0.22
const DRAG_SLOP := 10.0
const PREVIEW_ICON := 48
const PICKED_COLOR := Color(1.0, 0.85, 0.35)
const FULL_COLOR := Color(0.85, 0.3, 0.25)

var _state: KingdomState
## Picked squads (Army.Squad -> true).
var _picked := {}
var _columns_box: HBoxContainer
var _garrison_holder: Control
var _rows_box: VBoxContainer
var _resting_row: HBoxContainer


## One squad's icon. Drag (mouse) or hold (finger) to move it; click picks it.
class Tile:
	extends Button
	var window: CorpsWindow
	var squad: Army.Squad
	var _press_at := -1.0
	var _press_pos := Vector2.ZERO
	var _dragging := false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = false
				_press_at = -1.0
				if event.double_click:
					window.pick_type(squad)
				else:
					_press_at = Time.get_ticks_msec() / 1000.0
					_press_pos = event.position
			elif _press_at >= 0.0:
				_press_at = -1.0
				if not _dragging:
					window.toggle_pick(squad)
			accept_event()
		elif event is InputEventMouseMotion and _press_at >= 0.0 and not Touch.active \
				and event.position.distance_to(_press_pos) > DRAG_SLOP:
			_start_drag()

	func _process(_delta: float) -> void:
		if _press_at >= 0.0 and Time.get_ticks_msec() / 1000.0 - _press_at >= HOLD_TIME:
			_start_drag()

	func _start_drag() -> void:
		_press_at = -1.0
		_dragging = true
		var moved := window.dragged_with(squad)
		force_drag({"corps_squads": moved}, window.drag_preview(squad, moved.size()))

	func _can_drop_data(at: Vector2, data: Variant) -> bool:
		if window.merge_source(squad, data) != null:
			return true
		var column := _column()
		return column != null and column._can_drop_data(at, data)

	func _drop_data(at: Vector2, data: Variant) -> void:
		var from := window.merge_source(squad, data)
		if from != null:
			window.merge(squad, from)
		else:
			_column()._drop_data(at, data)

	func _column() -> Column:
		var node := get_parent()
		while node != null and not node is Column:
			node = node.get_parent()
		return node as Column


## A column (the garrison or a general's corps): drop icons here, or click it to send the picked ones.
class Column:
	extends PanelContainer
	var window: CorpsWindow
	var general: General

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("corps_squads") and window.has_room_for(general, data.corps_squads)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		window.move_to(data.corps_squads, general)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			window.move_picked(general)


## The chosen job's button text (GDD §50c).
const JOB_COLOR := Color(1.0, 0.84, 0.35)
## A corps with a formation (GDD §51b): dark gold on paper.
const FORMATION_COLOR := Color(0.62, 0.42, 0.06)


func open(state: KingdomState) -> void:
	_state = state
	var body := build_frame("Giao quân", UiPalette.ACCENT, 0.94)
	var hint := _label("Kéo biểu tượng sang ô khác, hoặc bấm chọn rồi bấm vào ô muốn chuyển tới. Thả lên đơn vị cùng loại để gộp. Mỗi tướng làm một việc mỗi lượt.", 13)
	hint.add_theme_color_override("font_color", UiPalette.MUTED)
	body.add_child(hint)
	_resting_row = HBoxContainer.new()
	_resting_row.add_theme_constant_override("separation", 6)
	_resting_row.custom_minimum_size.y = 32
	body.add_child(_resting_row)
	_columns_box = HBoxContainer.new()
	_columns_box.add_theme_constant_override("separation", 8)
	body.add_child(_columns_box)
	flex(_columns_box, COLUMN_HEIGHT)
	_garrison_holder = MarginContainer.new()
	_garrison_holder.custom_minimum_size.x = GARRISON_WIDTH
	_columns_box.add_child(_garrison_holder)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns_box.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows_box)
	add_action("Gộp đơn vị thiếu", _merge_short)
	add_action("Tự chia", _auto_split)
	_refresh()


## The generals whose corps can change: at home, the commander first.
func generals_shown() -> Array[General]:
	var result: Array[General] = []
	for general in _state.generals.generals:
		if not general.away:
			result.append(general)
	var commander := _state.generals.commander
	if result.has(commander):
		result.erase(commander)
		result.push_front(commander)
	return result


func dragged_with(squad: Army.Squad) -> Array:
	if _picked.has(squad):
		return _picked.keys()
	return [squad]


func toggle_pick(squad: Army.Squad) -> void:
	if _picked.has(squad):
		_picked.erase(squad)
	else:
		_picked[squad] = true
	_refresh()


## Picks every squad of `squad`'s type in its column (or drops them when they all are picked).
func pick_type(squad: Army.Squad) -> void:
	var same := _squads_of(squad.general).filter(func(s: Army.Squad) -> bool: return s.unit_id == squad.unit_id)
	var all_picked := same.all(func(s: Army.Squad) -> bool: return _picked.has(s))
	for s: Army.Squad in same:
		if all_picked:
			_picked.erase(s)
		else:
			_picked[s] = true
	_refresh()


## Room for at least one of `squads` that is not already there.
func has_room_for(general: General, squads: Array) -> bool:
	if general == null:
		return true
	var coming := squads.filter(func(s: Army.Squad) -> bool: return s.general != general).size()
	return coming == 0 or _state.army.has_room(general)


func move_picked(general: General) -> void:
	if not _picked.is_empty():
		move_to(_picked.keys(), general)


func move_to(squads: Array, general: General) -> void:
	var moved := _state.army.assign_many(squads, general)
	var wanted := squads.filter(func(s: Army.Squad) -> bool: return s.general != general).size()
	if wanted > 0:
		set_status("Bộ %s đã đủ, còn %d đơn vị chưa chuyển." % [general.name, wanted], false)
	elif moved > 0:
		set_status("")
	_picked.clear()
	_refresh()


## The one dragged squad that can merge into `into` (same type, `into` not full), else null.
func merge_source(into: Army.Squad, data: Variant) -> Army.Squad:
	if not (data is Dictionary and data.has("corps_squads")) or data.corps_squads.size() != 1:
		return null
	var from: Army.Squad = data.corps_squads[0]
	return from if _state.army.can_merge(into, from, _state.units[into.unit_id].squad_size) else null


func merge(into: Army.Squad, from: Army.Squad) -> void:
	_state.army.merge(into, from, _state.units[into.unit_id].squad_size)
	set_status("")
	_picked.clear()
	_refresh()


func _merge_short() -> void:
	var gone := _state.merge_short()
	set_status("Đã gộp, bớt %d đơn vị." % gone if gone > 0 else "Không có đơn vị nào để gộp.", gone > 0)
	_picked.clear()
	_refresh()


func _auto_split() -> void:
	var moved := _state.auto_split()
	set_status("Đã chia %d đơn vị cho các tướng." % moved if moved > 0 else "Không còn tướng nào còn chỗ, hoặc hết quân trấn thủ.", moved > 0)
	_picked.clear()
	_refresh()


func drag_preview(squad: Army.Squad, count: int) -> Control:
	var holder := Control.new()
	var icon := TextureRect.new()
	icon.texture = ArmyDetailWindow.unit_texture(_state.units[squad.unit_id])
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


func _squads_of(general: General) -> Array[Army.Squad]:
	return _state.army.garrison() if general == null else _state.army.corps_of(general).filter(
			func(s: Army.Squad) -> bool: return not s.away)


func _refresh() -> void:
	for squad in _picked.keys():
		if not _state.army.squads.has(squad):
			_picked.erase(squad)
	for holder: Control in [_garrison_holder, _rows_box]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	_fill_resting()
	_garrison_holder.add_child(_column(null))
	var shown := generals_shown()
	for general in shown:
		_rows_box.add_child(_general_row(general))
	if shown.is_empty():
		var none := _label("Chưa có tướng nào ở nhà.", 14)
		none.add_theme_color_override("font_color", UiPalette.MUTED)
		_rows_box.add_child(none)


## A general's corps as one row: portrait, info and jobs, then the squads (drop target).
func _general_row(general: General) -> Column:
	var column := Column.new()
	column.window = self
	column.general = general
	column.theme_type_variation = &"InsetPanel"
	column.custom_minimum_size.y = ROW_MIN_HEIGHT
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var portrait := PortraitView.new()
	portrait.setup(general, 0.5, _state.player_color)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(portrait)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.custom_minimum_size.x = INFO_WIDTH
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var title := _label("%s %s" % [general.name, general.star_text()], 14, false)
	title.clip_text = true
	title.add_theme_color_override("font_color", general.name_color())
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(title)
	var soldiers := 0
	for squad in _squads_of(general):
		soldiers += squad.soldiers
	var count_text := "%d/%d đơn vị · %d lính" % [_state.army.corps_of(general).size(), Army.corps_size(general), soldiers]
	if general == _state.generals.commander:
		count_text = "♛ " + count_text
	var count := _label(count_text, 12, false)
	count.add_theme_color_override("font_color", FULL_COLOR if not _state.army.has_room(general) else UiPalette.MUTED)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(count)
	var stats := _label("Võ lực %d · Thống suất %d" % [general.total_might(), general.total_command()], 12, false)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(stats)
	_add_jobs(info, general)
	row.add_child(_talents(general))
	var corps := VBoxContainer.new()
	corps.add_theme_constant_override("separation", 4)
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(corps)
	_add_formation(corps, general)
	var tiles := HFlowContainer.new()
	tiles.add_theme_constant_override("h_separation", 4)
	tiles.add_theme_constant_override("v_separation", 4)
	tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(tiles)
	for squad in _squads_of(general):
		tiles.add_child(_tile(squad))
	return column


## What the general brings to the battle: the passive and the weapon's skill, each with its icon,
## name, rank and what it does now, so units can be picked to suit them.
func _talents(general: General) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.x = TALENTS_WIDTH
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var passive_rank := GeneralTree.rank(general, GeneralTree.PASSIVE)
	box.add_child(_talent(general, GeneralTree.PASSIVE, "Nội tại %s (bậc %d)" % [
			GeneralPassive.passive_name(general.passive), passive_rank],
			GeneralPassive.describe(general.passive, passive_rank, GeneralTree.passive_scale(general))))
	var skill := GeneralSkill.of(general, true)
	var skill_rank := GeneralTree.rank(general, GeneralTree.SKILL)
	box.add_child(_talent(general, GeneralTree.SKILL, "Kỹ năng %s (bậc %d)" % [GeneralSkill.skill_name(skill), skill_rank],
			GeneralSkill.describe(skill, GeneralSkill.power(skill, skill_rank) * ItemSet.skill_scale(general))))
	return box


func _talent(general: General, node: StringName, title: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = GameArt.icon(SkillTreeView.icon_id(general, node, GeneralSkill.of(general, true)))
	icon.custom_minimum_size = Vector2(TALENT_ICON, TALENT_ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	var head := _label(title, 13)
	head.add_theme_color_override("font_color", UiPalette.ACCENT)
	var body := _label(text, 12)
	for line: Label in [head, body]:
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(line)
	return row


## The garrison's column.
func _column(general: General) -> Column:
	var column := Column.new()
	column.window = self
	column.general = general
	column.theme_type_variation = &"InsetPanel"
	column.custom_minimum_size.x = GARRISON_WIDTH
	column.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(box)
	var squads := _squads_of(general)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.custom_minimum_size.y = 52
	box.add_child(head)
	if general != null:
		var portrait := PortraitView.new()
		portrait.setup(general, 0.5, _state.player_color)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(portrait)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(info)
	var title := _label("Quân trấn thủ" if general == null else "%s %s" % [general.name, general.star_text()], 14, false)
	title.clip_text = true
	title.add_theme_color_override("font_color", UiPalette.HEADER if general == null else general.name_color())
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(title)
	var soldiers := 0
	for squad in squads:
		soldiers += squad.soldiers
	var count_text := "%d đơn vị · %d lính" % [squads.size(), soldiers]
	if general != null:
		var size := Army.corps_size(general)
		count_text = "%d/%d đơn vị · %d lính" % [_state.army.corps_of(general).size(), size, soldiers]
		if general == _state.generals.commander:
			count_text = "♛ " + count_text
	var count := _label(count_text, 12, false)
	var full := general != null and not _state.army.has_room(general)
	count.add_theme_color_override("font_color", FULL_COLOR if full else UiPalette.MUTED)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(count)
	if general != null:
		_add_formation(box, general)
		_add_jobs(box, general)
	var tiles := HFlowContainer.new()
	tiles.add_theme_constant_override("h_separation", 4)
	tiles.add_theme_constant_override("v_separation", 4)
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tiles)
	for squad in squads:
		tiles.add_child(_tile(squad))
	if squads.is_empty():
		var empty := _label("(trống)", 13, false)
		empty.add_theme_color_override("font_color", UiPalette.MUTED)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(empty)
	return column


## The corps' formation (GDD §51b, M25b). No hint of what is missing: players work it out (the
## conditions are in Cách chơi).
func _add_formation(box: VBoxContainer, general: General) -> void:
	var formation := _state.corps_formation(general)
	var text := ""
	if formation != CorpsFormation.NONE:
		text = "Trận pháp %s: %s" % [CorpsFormation.NAMES[formation], CorpsFormation.describe(formation)]
	else:
		text = "Chưa có trận pháp."
	var line := _label(text, 12)
	line.add_theme_color_override("font_color", FORMATION_COLOR if formation != CorpsFormation.NONE else UiPalette.MUTED)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)


## One job for every resting general at once (M30d); empty when nobody rests, its room stays.
func _fill_resting() -> void:
	for child in _resting_row.get_children():
		_resting_row.remove_child(child)
		child.queue_free()
	var count := _state.resting_generals().size()
	if count == 0:
		return
	_resting_row.add_child(_label("%d tướng đang nghỉ, giao tất cả:" % count, 14, false))
	for job in GeneralJobs.ALL:
		if job == GeneralJobs.REST:
			continue
		var button := Button.new()
		button.text = GeneralJobs.NAMES[job]
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(110, 30)
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(func() -> void:
			_state.set_job_for_resting(job)
			_refresh())
		_resting_row.add_child(button)


## The general's job buttons (GDD §50c, M24c) and one line on what it does now.
func _add_jobs(box: VBoxContainer, general: General) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	box.add_child(row)
	for job in GeneralJobs.ALL:
		var button := Button.new()
		button.text = GeneralJobs.SHORT[job]
		button.toggle_mode = true
		button.button_pressed = general.job == job
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 26
		button.add_theme_font_size_override("font_size", 12)
		if general.job == job:
			for part in ["font_pressed_color", "font_hover_pressed_color"]:
				button.add_theme_color_override(part, JOB_COLOR)
		button.pressed.connect(func() -> void:
			_state.set_job(general, job)
			_refresh())
		row.add_child(button)
	var text := GeneralJobs.describe(general.job, general)
	if general.busy_turn == _state.turn:
		text = "Lượt này đã ra trận."
	elif general.wounded_turns > 0 and general.job != GeneralJobs.REST:
		text = "Đang bị thương: chỉ nghỉ được."
	var line := _label(text, 12)
	line.add_theme_color_override("font_color", UiPalette.MUTED)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)


func _tile(squad: Army.Squad) -> Tile:
	var unit: UnitData = _state.units[squad.unit_id]
	var tile := Tile.new()
	tile.window = self
	tile.squad = squad
	var level := squad.level()
	tile.text = "%d/%d%s" % [squad.soldiers, unit.squad_size, Experience.SQUAD_LEVEL_MARKS[level] if level > 0 else ""]
	tile.tooltip_text = "%s · %s" % [unit.display_name, Experience.SQUAD_LEVEL_NAMES[level]]
	tile.set_meta(&"mouse_drags", true)
	tile.icon = ArmyDetailWindow.unit_texture(unit)
	tile.expand_icon = true
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.add_theme_constant_override("icon_max_width", ICON_SIZE)
	tile.add_theme_font_size_override("font_size", 12)
	tile.custom_minimum_size = TILE_SIZE
	tile.focus_mode = Control.FOCUS_NONE
	if _picked.has(squad):
		tile.add_theme_color_override("font_color", PICKED_COLOR)
		tile.modulate = Color(1.2, 1.12, 0.8)
	elif squad.soldiers < unit.squad_size:
		tile.add_theme_color_override("font_color", UiPalette.WARNING_ON_WOOD)
	return tile

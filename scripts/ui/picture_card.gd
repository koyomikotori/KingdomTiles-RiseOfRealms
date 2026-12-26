class_name PictureCard
extends Button
## A paper card with a pixel scene on top, its name on a ribbon and lines of text
## under it (national policies and techniques, GDD §56, M30a). Lit in gold when `State.ACTIVE`, dimmed
## with a lock when `State.LOCKED`; the marks (stages reached) sit at the picture's top right.

enum State { PLAIN, ACTIVE, LOCKED, BUSY }

const PICTURE_SCALE := 2.0
const EDGE := 6.0
const RIBBON := 22.0
const MARK := 9.0
const PAPER := Color(0.96, 0.9, 0.76)
const PAPER_LOCKED := Color(0.84, 0.78, 0.66)
const BORDER := Color(0.42, 0.27, 0.15)
const GOLD := Color(0.95, 0.72, 0.22)
const GOLD_DARK := Color(0.62, 0.4, 0.1)
const RIBBON_COLOR := Color(0.27, 0.16, 0.1)
const ACTIVE_RIBBON := Color(0.55, 0.12, 0.09)

var _picture: Texture2D
var _title := ""
var _state := State.PLAIN
var _marks := 0
var _marks_most := 0
## Progress of what goes on (a stage growing, a technique studied), 0–1; < 0: no bar.
var _progress := -1.0
var _body: VBoxContainer
## The card is at least this tall, so cards of one page can match.
var least_height := 0.0:
	set(value):
		least_height = value
		_fit()


func setup(picture: Texture2D, title: String, state: State, marks: int = 0, marks_most: int = 0, progress: float = -1.0) -> void:
	_picture = picture
	_title = title
	_state = state
	_marks = marks
	_marks_most = marks_most
	_progress = progress
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_FILL
	for look in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER_LOCKED if state == State.LOCKED else PAPER
		if look == "hover":
			box.bg_color = box.bg_color.lightened(0.35)
		box.border_color = GOLD if state == State.ACTIVE else BORDER
		box.set_border_width_all(3 if state in [State.ACTIVE, State.BUSY] else 2)
		add_theme_stylebox_override(look, box)
	_body = VBoxContainer.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_constant_override("separation", 0)
	add_child(_body)
	_body.position = Vector2(EDGE + 2.0, EDGE + _picture_size().y + RIBBON + 3.0)
	_body.minimum_size_changed.connect(_fit)
	_fit()


func line(text: String, color: Color = UiPalette.TEXT, font_size: int = 13) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = _picture_size().x - 4.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", -2)
	_body.add_child(label)


func _picture_size() -> Vector2:
	return _picture.get_size() * PICTURE_SCALE


func _fit() -> void:
	var inside := _body.get_combined_minimum_size()
	custom_minimum_size = Vector2(_picture_size().x + EDGE * 2.0,
			maxf(least_height, EDGE * 2.0 + _picture_size().y + RIBBON + 3.0 + inside.y))
	_body.size = inside


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _body != null:
		_body.position.x = (size.x - _body.size.x) * 0.5
		queue_redraw()


func _process(_delta: float) -> void:
	if _state == State.BUSY:
		queue_redraw()


func _draw() -> void:
	if _picture == null:
		return
	var frame := Rect2(Vector2((size.x - _picture_size().x) * 0.5, EDGE), _picture_size())
	draw_rect(frame.grow(2.0).grow_side(SIDE_BOTTOM, RIBBON), GOLD_DARK if _state == State.ACTIVE else BORDER)
	draw_texture_rect(_picture, frame, false, Color(0.62, 0.58, 0.56) if _state == State.LOCKED else Color.WHITE)
	if _state == State.LOCKED:
		draw_rect(frame, Color(0.5, 0.42, 0.34, 0.35))
	var ribbon := Rect2(frame.position.x, frame.end.y, frame.size.x, RIBBON)
	draw_rect(ribbon, ACTIVE_RIBBON if _state == State.ACTIVE else RIBBON_COLOR)
	draw_rect(Rect2(ribbon.position, Vector2(ribbon.size.x, 2)), GOLD if _state == State.ACTIVE else GOLD_DARK)
	var font := get_theme_default_font()
	draw_string(font, ribbon.position + Vector2(0, 17), _title, HORIZONTAL_ALIGNMENT_CENTER, ribbon.size.x, 15,
			Color(1.0, 0.95, 0.8) if _state != State.LOCKED else Color(0.85, 0.8, 0.7))
	if _progress >= 0.0:
		var bar := Rect2(frame.position.x, frame.end.y - 4.0, frame.size.x, 4.0)
		draw_rect(bar, Color(0, 0, 0, 0.5))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_progress, 0.0, 1.0), bar.size.y)), GOLD)
	for i in _marks_most:
		var at := Vector2(frame.end.x - 12.0 - (_marks_most - 1 - i) * (MARK * 2.0 + 1.0), frame.position.y + 13.0)
		_diamond(at, MARK, Color(0.15, 0.09, 0.05, 0.85))
		_diamond(at, MARK - 2.5, GOLD if i < _marks else Color(0.45, 0.38, 0.3, 0.9))
		if i < _marks:
			_diamond(at + Vector2(-1.5, -1.5), 2.0, Color(1, 1, 0.85))
	if _state == State.BUSY:  # the frame breathes while it is studied
		var pulse := 0.45 + 0.4 * sin(Time.get_ticks_msec() / 260.0)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), Color(GOLD, pulse), false, 3.0)


func _diamond(at: Vector2, half: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -half), at + Vector2(half, 0), at + Vector2(0, half),
			at + Vector2(-half, 0)]), color)

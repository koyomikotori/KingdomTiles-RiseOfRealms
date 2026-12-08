class_name LineChart
extends Control
## A small line chart drawn in _draw (the statistics' "Diễn biến" tab, GDD §41): one series over
## the turns, the lowest and highest values on the left, the first and last turn below.

const HEIGHT := 130.0
const LEFT := 56.0
const BOTTOM := 18.0
const TOP := 6.0
const RIGHT := 10.0
const FONT_SIZE := 12
const LINE_WIDTH := 2.0

var _turns: Array[int] = []
var _values: Array = []
var _color := UiPalette.ACCENT


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(turns: Array[int], values: Array, color: Color) -> void:
	_turns = turns
	_values = values
	_color = color
	queue_redraw()


## "1,2k"-style short numbers for the axis.
static func short_number(value: int) -> String:
	if absi(value) >= 1000000:
		return "%.1fM" % (value / 1000000.0)
	if absi(value) >= 10000:
		return "%dk" % (value / 1000)
	return str(value)


## The plot's point for history index `i` inside `area`.
func point_at(i: int, area: Rect2, low: int, high: int) -> Vector2:
	var first := _turns[0]
	var span := maxf(1.0, float(_turns.back() - first))
	var x := area.position.x + area.size.x * (_turns[i] - first) / span
	var share := 0.5 if high == low else float(_values[i] - low) / (high - low)
	return Vector2(x, area.end.y - area.size.y * share)


func _draw() -> void:
	var font := get_theme_default_font()
	var area := Rect2(LEFT, TOP, maxf(10.0, size.x - LEFT - RIGHT), maxf(10.0, size.y - TOP - BOTTOM))
	draw_rect(area, UiPalette.BAR_BACKGROUND)
	if _turns.size() < 2:
		draw_string(font, area.position + Vector2(10, area.size.y / 2), "Chưa đủ dữ liệu",
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE + 2, UiPalette.MUTED)
		return
	var low: int = _values.min()
	var high: int = _values.max()
	for y in [area.position.y, area.get_center().y, area.end.y]:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), UiPalette.BAR_BACKGROUND, 1.0)
	var points := PackedVector2Array()
	for i in _turns.size():
		points.append(point_at(i, area, low, high))
	draw_polyline(points, _color, LINE_WIDTH, true)
	draw_circle(points[points.size() - 1], 3.0, _color)
	var ascent := font.get_ascent(FONT_SIZE)
	draw_string(font, Vector2(0, area.position.y + ascent), short_number(high), HORIZONTAL_ALIGNMENT_RIGHT,
			LEFT - 6, FONT_SIZE, UiPalette.MUTED)
	draw_string(font, Vector2(0, area.end.y), short_number(low), HORIZONTAL_ALIGNMENT_RIGHT,
			LEFT - 6, FONT_SIZE, UiPalette.MUTED)
	var bottom := area.end.y + ascent + 2
	draw_string(font, Vector2(area.position.x, bottom), "Lượt %d" % _turns[0], HORIZONTAL_ALIGNMENT_LEFT,
			-1, FONT_SIZE, UiPalette.MUTED)
	draw_string(font, Vector2(area.end.x - 120, bottom), "Lượt %d" % _turns.back(), HORIZONTAL_ALIGNMENT_RIGHT,
			120, FONT_SIZE, UiPalette.MUTED)

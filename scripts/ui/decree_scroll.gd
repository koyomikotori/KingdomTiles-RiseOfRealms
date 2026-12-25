class_name DecreeScroll
extends Control
## News of the battle as an old decree (GDD §51c, M27g): a silk-bordered scroll unrolls from the middle,
## a carved seal is pressed on it (red for good news, a cracked one in black ink for bad), and it rolls
## up again. How the player's order went, how a battle, a duel or a stage ended, a strategist's
## stratagem (StratagemCutIn) and the ruler's own decrees (Fanfare.decree).

const UNROLL_TIME := 0.28
const SEAL_AT := 0.34
const SEAL_TIME := 0.1
const ROLL_TIME := 0.24
const HEIGHT := 132.0
## With a picture (a national policy's, M30a): taller, the picture at PICTURE_SCALE left of the writing.
const PICTURE_HEIGHT := 162.0
const PICTURE_SCALE := 2.0
const PICTURE_GAP := 24.0
const BAND := 15.0
const ROLLER := 16.0
const KNOB := 9.0
const SEAL_SCALE := 2.75
const TITLE_SIZE := 21
const WORD_SIZE := 42
const MARGIN := 34.0
const PAPER := Color(0.95, 0.88, 0.71)
const PAPER_BAD := Color(0.84, 0.8, 0.71)
const PAPER_EDGE := Color(0.8, 0.68, 0.45)
const SILK := Color(0.5, 0.11, 0.1)
const SILK_BAD := Color(0.29, 0.3, 0.34)
const GOLD := Color(0.9, 0.71, 0.3)
const GOLD_BAD := Color(0.6, 0.6, 0.58)
const WOOD := Color(0.36, 0.19, 0.1)
const WOOD_LIGHT := Color(0.56, 0.33, 0.18)
const INK := Color(0.17, 0.11, 0.08)
const SPECKS := 14

## Where its middle is: x in pixels (NAN: the middle of the screen), y as a share of the height.
var center_x := NAN
var height_share := 0.19
var silk := SILK
var _title := ""
var _word := ""
var _seal: Texture2D
var _picture: Texture2D
var _height := HEIGHT
var _good := true
## Seconds it stays open; 0 = until its parent goes.
var _hold := 0.0
var _age := 0.0
var _width := 0.0
## The open part of the scroll: clips the paper and the writing while it unrolls.
var _sheet: Control
var _press: Control


## `seal`: &"success" (chữ Nôm "nên"), &"failure" ("vỡ"), &"royal" ("vua"), tools/art/seal_art.py,
## or &"" for none.
func setup(title: String, word: String, seal: StringName, hold: float, picture: Texture2D = null) -> void:
	_picture = picture
	_height = HEIGHT if picture == null else PICTURE_HEIGHT
	_title = title
	_word = word
	_good = seal != &"failure"
	_seal = load("res://assets/ui/seal_%s.png" % seal) if seal != &"" else null
	_hold = hold
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sheet = _layer(_draw_sheet)
	_sheet.clip_contents = true
	_press = _layer(_draw_seal)
	var font := get_theme_default_font()
	var writing := maxf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x,
			font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x)
	_width = MARGIN * 2.0 + writing + _seal_room() + _picture_room()


func _layer(draw_layer: Callable) -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(draw_layer)
	add_child(layer)
	return layer


func _seal_side() -> float:
	return _seal.get_width() * SEAL_SCALE if _seal != null else 0.0


func _picture_room() -> float:
	return _picture.get_width() * PICTURE_SCALE + PICTURE_GAP if _picture != null else 0.0


## The seal and the gap before it.
func _seal_room() -> float:
	return 30.0 + _seal_side() if _seal != null else 0.0


func _process(delta: float) -> void:
	_age += delta
	if is_over():
		queue_free()
	var open := _open_width()
	_sheet.position = center() - Vector2(open, _height) * 0.5
	_sheet.size = Vector2(open, _height)
	queue_redraw()
	_sheet.queue_redraw()
	_press.queue_redraw()


func center() -> Vector2:
	return Vector2(size.x * 0.5 if is_nan(center_x) else center_x, maxf(size.y * height_share, _height * 0.5 + 30.0)) + _jolt()


## The seal's blow shakes the scroll for a moment.
func _jolt() -> Vector2:
	var since := _age - SEAL_AT - SEAL_TIME
	return Vector2(0, sin(since * 70.0) * 5.0 * (1.0 - since / 0.2)) if _seal != null and since > 0.0 and since < 0.2 else Vector2.ZERO


## 1 while it is open, falling to 0 as it rolls up.
func closing() -> float:
	return 1.0 - clampf((_age - SEAL_AT - _hold) / ROLL_TIME, 0.0, 1.0) if _hold > 0.0 else 1.0


func is_over() -> bool:
	return _hold > 0.0 and _age >= SEAL_AT + _hold + ROLL_TIME


func full_width() -> float:
	return _width


func _open_width() -> float:
	return _width * ease(clampf(_age / UNROLL_TIME, 0.0, 1.0), 0.3) * ease(closing(), 2.0)


## The two wooden rollers with gold knobs, and the scroll's shadow.
func _draw() -> void:
	var alpha := minf(1.0, closing() * 3.0) * minf(1.0, _age * 12.0)
	var middle := center()
	var half := _open_width() * 0.5
	draw_rect(Rect2(middle - Vector2(half, _height * 0.5) + Vector2(6, 9), Vector2(half * 2.0, _height)), Color(0, 0, 0, 0.3 * alpha))
	for side: float in [-1.0, 1.0]:
		var x := middle.x + side * (half + ROLLER * 0.5)
		var rod := Rect2(x - ROLLER * 0.5, middle.y - _height * 0.5 - 6.0, ROLLER, _height + 12.0)
		draw_rect(rod.grow(2.0), Color(INK, alpha))
		draw_rect(rod, Color(WOOD, alpha))
		draw_rect(Rect2(rod.position + Vector2(3, 0), Vector2(4, rod.size.y)), Color(WOOD_LIGHT, alpha))
		var gold := GOLD if _good else GOLD_BAD
		for y: float in [rod.position.y - KNOB, rod.end.y]:
			var knob := Rect2(x - ROLLER * 0.5 + 2.0, y, ROLLER - 4.0, KNOB)
			draw_rect(knob.grow(2.0), Color(INK, alpha))
			draw_rect(knob, Color(gold, alpha))
			draw_rect(Rect2(knob.position + Vector2(2, 1), Vector2(3, KNOB - 3.0)), Color(gold.lightened(0.45), alpha))


## The paper between two bands of brocade, drawn as if fully open so nothing slides while it unrolls.
func _draw_sheet() -> void:
	var left := (_sheet.size.x - _width) * 0.5
	var gold := GOLD if _good else GOLD_BAD
	_sheet.draw_rect(Rect2(left, 0, _width, _height), PAPER if _good else PAPER_BAD)
	for i in 26:  # fibres in the paper
		var at := Vector2(left + fposmod(i * 97.3, _width), BAND + fposmod(i * 41.7, _height - BAND * 2.0))
		_sheet.draw_rect(Rect2(at, Vector2(9 + i % 4 * 4, 2)), Color(PAPER_EDGE, 0.35))
	for y: float in [0.0, _height - BAND]:
		_sheet.draw_rect(Rect2(left, y, _width, BAND), silk if _good else SILK_BAD)
		_sheet.draw_rect(Rect2(left, BAND if y == 0.0 else y - 3.0, _width, 3), gold)
		for i in int(_width / 24.0) + 1:  # key fret (chữ vạn, hồi văn) woven in gold
			var x := left + i * 24.0 + 4.0
			_sheet.draw_rect(Rect2(x, y + 3, 14, 2), gold)
			_sheet.draw_rect(Rect2(x, y + 3, 2, 8), gold)
			_sheet.draw_rect(Rect2(x, y + 9, 10, 2), gold)
			_sheet.draw_rect(Rect2(x + 8, y + 6, 2, 5), gold)
	var font := get_theme_default_font()
	var writing := _width - MARGIN * 2.0 - _seal_room() - _picture_room()
	if _picture != null:
		var frame := Rect2(Vector2(left + MARGIN, 0), _picture.get_size() * PICTURE_SCALE)
		frame.position.y = (_height - frame.size.y) * 0.5
		_sheet.draw_rect(frame.grow(5.0), INK)
		_sheet.draw_rect(frame.grow(3.0), gold)
		_sheet.draw_texture_rect(_picture, frame, false)
		left += _picture_room()
	var drop := (_height - HEIGHT) * 0.5
	var ink := INK if _good else INK.lightened(0.1)
	_sheet.draw_string(font, Vector2(left + MARGIN, 45 + drop), _title, HORIZONTAL_ALIGNMENT_CENTER, writing, TITLE_SIZE,
			Color(ink, 0.8))
	# Brush writing: a heavier stroke with a faint wet edge.
	var at := Vector2(left + MARGIN, 94 + drop)
	_sheet.draw_string_outline(font, at, _word, HORIZONTAL_ALIGNMENT_CENTER, writing, WORD_SIZE, 7, Color(ink, 0.14))
	_sheet.draw_string_outline(font, at, _word, HORIZONTAL_ALIGNMENT_CENTER, writing, WORD_SIZE, 2, ink)
	_sheet.draw_string(font, at, _word, HORIZONTAL_ALIGNMENT_CENTER, writing, WORD_SIZE, ink)


func _draw_seal() -> void:
	if _seal == null or _age < SEAL_AT:
		return
	var press := clampf((_age - SEAL_AT) / SEAL_TIME, 0.0, 1.0)
	var alpha := press * clampf(closing() * 2.0 - 1.0, 0.0, 1.0)
	var side := _seal_side()
	var at := center() + Vector2(_width * 0.5 - MARGIN * 0.6 - side * 0.5, 0)
	var ink := Color(0.7, 0.15, 0.11) if _good else Color(0.25, 0.24, 0.23)
	var since := _age - SEAL_AT - SEAL_TIME
	if since > 0.0 and since < 0.35:  # ink spat out by the blow
		for i in SPECKS:
			var way := Vector2.from_angle(i * TAU / SPECKS + sin(i * 5.0) * 0.2)
			var far := side * (0.55 + (0.25 + 0.2 * (i % 3)) * ease(since / 0.35, 0.4))
			_press.draw_rect(Rect2(at + way * far, Vector2.ONE * (3 + i % 3)), Color(ink, 1.0 - since / 0.35))
	_press.draw_set_transform(at, -0.07, Vector2.ONE * SEAL_SCALE * lerpf(2.4, 1.0, ease(press, 2.0)))
	_press.draw_texture(_seal, -_seal.get_size() * 0.5, Color(1, 1, 1, alpha))
	_press.draw_set_transform(Vector2.ZERO)

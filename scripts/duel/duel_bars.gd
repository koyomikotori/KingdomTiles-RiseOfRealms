class_name DuelBars
extends Control
## Both generals at the top of a duel: portrait, name, life (what was just lost fades behind it) and the
## rage under it, glowing once it is full (GDD §57).

const HP_SIZE := Vector2(396, 24)
const RAGE_SIZE := Vector2(330, 11)
const EDGE := 14.0
const PORTRAIT := 1.0
const FRAME := Color(0.16, 0.1, 0.06)
const EMPTY := Color(0.26, 0.17, 0.13)
const LIFE := Color(0.35, 0.72, 0.32)
const HURT := Color(0.86, 0.29, 0.2)
const LOST := Color(1.0, 0.9, 0.7)
const RAGE := Color(1.0, 0.62, 0.18)

## What is shown, set by DuelScreen as the blows land.
var hp: Array[float] = [1.0, 1.0]
var rage: Array[float] = [0.0, 0.0]
var _lagging: Array[float] = [1.0, 1.0]
var _shown_rage: Array[float] = [0.0, 0.0]
var _sides: Array[BattleSide] = []
var _portraits: Array[PortraitView] = []
var _clock := 0.0


func setup(sides: Array[BattleSide]) -> void:
	_sides = sides
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in sides:
		var portrait := PortraitView.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.setup(side.general_officer, PORTRAIT, side.color)
		portrait.size = portrait.custom_minimum_size
		add_child(portrait)
		_portraits.append(portrait)


func advance(delta: float) -> void:
	_clock += delta
	for i in 2:
		_lagging[i] = maxf(hp[i], _lagging[i] - delta * 0.35)
		_shown_rage[i] = move_toward(_shown_rage[i], rage[i], delta * 120.0)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for i in 2:
		var portrait := _portraits[i]
		var room := portrait.custom_minimum_size
		portrait.position = Vector2(EDGE if i == 0 else size.x - EDGE - room.x, EDGE)
		var scale_to := minf(1.0, (size.x * 0.5 - room.x - 60.0) / HP_SIZE.x)
		var from := EDGE + room.x + 10.0
		var name_line := "%s  %s" % [_sides[i].general_name, _sides[i].general_officer.star_text() if _sides[i].general_officer != null else ""]
		var wide := font.get_string_size(name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var at := Vector2(from if i == 0 else size.x - from - wide, EDGE + 18.0)
		draw_string_outline(font, at, name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 8, Color(0, 0, 0, 0.8))
		draw_string(font, at, name_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
		_bar(i, from, EDGE + 27.0, HP_SIZE * Vector2(scale_to, 1.0), hp[i], LIFE if hp[i] >= Duel.UNHORSE_AT else HURT, _lagging[i])
		var full := _shown_rage[i] >= Duel.FULL_RAGE - 0.5
		_bar(i, from, EDGE + 57.0, RAGE_SIZE * Vector2(scale_to, 1.0), _shown_rage[i] / Duel.FULL_RAGE,
				RAGE.lerp(Color(1.0, 0.95, 0.6), 0.5 + 0.5 * sin(_clock * 11.0)) if full else RAGE, 0.0)


## Our bar runs from the left edge inwards, the foe's from the right.
func _bar(side: int, from: float, y: float, room: Vector2, share: float, color: Color, lagging: float) -> void:
	var box := Rect2(from if side == 0 else size.x - from - room.x, y, room.x, room.y)
	draw_rect(box.grow(3.0), FRAME)
	draw_rect(box, EMPTY)
	for part: Array in [[lagging, LOST], [share, color]]:
		var wide: float = box.size.x * clampf(part[0], 0.0, 1.0)
		draw_rect(Rect2(box.position.x if side == 0 else box.end.x - wide, y, wide, room.y), part[1])
	var wide := box.size.x * clampf(share, 0.0, 1.0)
	draw_rect(Rect2(box.position.x if side == 0 else box.end.x - wide, y, wide, room.y * 0.3), Color(1, 1, 1, 0.28))

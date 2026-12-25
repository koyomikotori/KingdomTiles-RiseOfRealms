class_name DuelChoice
extends Control
## The one choice of a duel (GDD §57): Công, Nhử or Thủ on three round seals, an arrow from each to the
## one it beats, and the seconds running out as a ring in the middle. Click, tap or 1 / 2 / 3.

signal chosen(move: StringName)

const RADIUS := 50.0
const SPREAD := 92.0
const ROOM := Vector2(330, 262)
const ICONS: Dictionary[StringName, StringName] = {&"attack": &"dao", &"feint": &"general_accessory", &"guard": &"general_armor"}
const COLORS: Dictionary[StringName, Color] = {&"attack": Color(0.72, 0.17, 0.12), &"feint": Color(0.5, 0.33, 0.62),
		&"guard": Color(0.2, 0.42, 0.62)}
const GOLD := Color(1.0, 0.85, 0.4)
const RIM := Color(0.2, 0.12, 0.07)

## Share of the time left, 1–0.
var left := 1.0:
	set(value):
		left = value
		queue_redraw()
var _over: StringName


func _init() -> void:
	custom_minimum_size = ROOM
	size = ROOM
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_exited.connect(func() -> void:
		_over = &""
		queue_redraw())


func _middle() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 + 20.0)


## Công on top, then clockwise the one each beats.
func _place(move: StringName) -> Vector2:
	var turn := -PI * 0.5 + Duel.MOVES.find(move) * TAU / 3.0
	return _middle() + Vector2(cos(turn) * SPREAD * 1.2, sin(turn) * SPREAD)


func move_at(at: Vector2) -> StringName:
	for move in Duel.MOVES:
		if at.distance_to(_place(move)) <= RADIUS + 6.0:
			return move
	return &""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := move_at(event.position)
		if over != _over:
			_over = over
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var move := move_at(event.position)
		if move != &"":
			accept_event()
			chosen.emit(move)


func _draw() -> void:
	var font := get_theme_default_font()
	for move in Duel.MOVES:  # who beats whom
		var from := _place(move)
		var to := _place(Duel.BEATS[move])
		var way := (to - from).normalized()
		var tail := from + way * (RADIUS + 5.0)
		var tip := to - way * (RADIUS + 5.0)
		draw_line(tail, tip - way * 9.0, RIM, 11.0)
		draw_line(tail, tip - way * 9.0, GOLD, 5.0)
		var wing := way.orthogonal() * 13.0
		draw_colored_polygon(PackedVector2Array([tip + way * 4.0, tip - way * 17.0 + wing * 1.3, tip - way * 17.0 - wing * 1.3]), RIM)
		draw_colored_polygon(PackedVector2Array([tip, tip - way * 14.0 + wing, tip - way * 14.0 - wing]), GOLD)
	for i in Duel.MOVES.size():
		var move := Duel.MOVES[i]
		var at := _place(move)
		var radius := RADIUS + (5.0 if move == _over else 0.0)
		draw_circle(at + Vector2(0, 4), radius + 3.0, Color(0, 0, 0, 0.35))
		draw_circle(at, radius + 3.0, RIM)
		draw_circle(at, radius, GOLD)
		draw_circle(at, radius - 4.0, COLORS[move].lightened(0.15) if move == _over else COLORS[move])
		var icon := GameArt.item_icon(ICONS[move])
		if icon != null:
			var room := Vector2.ONE * 42.0
			draw_texture_rect(icon, Rect2(at - Vector2(room.x * 0.5, 38.0), room), false)
		var word := Duel.MOVE_NAMES[move]
		var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string_outline(font, at + Vector2(-wide * 0.5, 29.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, RIM)
		draw_string(font, at + Vector2(-wide * 0.5, 29.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	var seconds := str(ceili(left * DuelScreen.CHOICE_TIME))
	var middle := _middle() + Vector2(0, -2)
	draw_circle(middle, 27.0, Color(0, 0, 0, 0.55))
	draw_arc(middle, 24.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, GOLD if left > 0.34 else Color(1.0, 0.4, 0.3), 6.0)
	var wide := font.get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, middle + Vector2(-wide * 0.5, 9.0), seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

class_name OrderCard
extends Control
## One of the two orders of a mid-battle decision (GDD §51c, DecisionPanel): a wooden plaque with
## little soldiers acting the order out, its name and what it does. It rises from the bottom, lifts
## under the mouse, and flies onto the field when chosen (or drops away when the other one was).

signal chosen

const CARD_SIZE := Vector2(258, 188)
const SCENE_HEIGHT := 86.0
const RISE_TIME := 0.25
const LEAVE_TIME := 0.35
const LIFT := 10.0
const GOLD := Color(1.0, 0.85, 0.35)
const EDGE := Color(0.32, 0.2, 0.1)
const SKY := Color(0.62, 0.76, 0.8)
const GRASS := Color(0.42, 0.56, 0.3)
const GRASS_EDGE := Color(0.33, 0.46, 0.24)
const FIGURE_SCALE := 2.0
const FPS: Dictionary[StringName, float] = {&"stand": 2.0, &"walk": 7.0, &"attack": 5.0, &"cheer": 4.0, &"charge": 9.0}
const FIGURES := 3
const FOES := 2
const ARROW_FLIGHT := 0.7
## What each order looks like: our sprite and pose, the enemy's, "away": they run from us, "rear":
## they come from behind us (the left), "arrows": ours shoot, "shaking": they tremble.
const SCENES: Dictionary[StringName, Array] = {
	BattleDecision.FRONT_SHAKEN: [
		{"ours": &"shield_guard", "pose": &"stand", "foe": &"swordsman", "foe_pose": &"attack"},
		{"ours": &"archer", "pose": &"attack", "foe": &"swordsman", "foe_pose": &"walk", "arrows": true}],
	BattleDecision.FLANKED: [
		{"ours": &"spearman", "pose": &"attack", "foe": &"light_cavalry", "foe_pose": &"charge", "rear": true},
		{"ours": &"archer", "pose": &"attack", "foe": &"light_cavalry", "foe_pose": &"walk", "arrows": true, "rear": true}],
	BattleDecision.ENEMY_BREAKING: [
		{"ours": &"light_cavalry", "pose": &"charge", "foe": &"swordsman", "foe_pose": &"walk", "away": true},
		{"ours": &"shield_guard", "pose": &"walk", "foe": &"swordsman", "foe_pose": &"stand", "shaking": true}],
	BattleDecision.GENERAL_FALLEN: [
		{"ours": &"spearman", "pose": &"cheer"},
		{"ours": &"swordsman", "pose": &"charge", "foe": &"swordsman", "foe_pose": &"stand", "shaking": true}],
}

var _scene := {}
var _our_color := Color.WHITE
var _foe_color := Color.WHITE
var _stage: Control
var _age := 0.0
## Its place in the panel; the animations move it around this.
var _home := Vector2.ZERO
var _delay := 0.0
var _hover := 0.0
var _over := false
## Seconds since the answer, -1 before it.
var _leaving := -1.0
var _picked := false


func setup(situation: StringName, choice: int, our_color: Color, foe_color: Color) -> void:
	_scene = SCENES[situation][choice]
	_our_color = our_color
	_foe_color = foe_color
	_delay = choice * 0.08
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _over = true)
	mouse_exited.connect(func() -> void: _over = false)
	_stage = Control.new()
	_stage.position = Vector2(8, 8)
	_stage.size = Vector2(CARD_SIZE.x - 16, SCENE_HEIGHT)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.draw.connect(_draw_stage)
	add_child(_stage)
	add_child(_label(Touch.keys("%s (%d)" % [BattleDecision.choice_name(situation, choice), choice + 1]), 19, GOLD,
			SCENE_HEIGHT + 12, 26))
	add_child(_label(BattleDecision.describe(situation, choice), 14, UiPalette.ON_WOOD, SCENE_HEIGHT + 40, 56))


func place(at: Vector2) -> void:
	_home = at
	_pose()


## The answer is given: this card (`picked`) or the other one.
func leave(picked: bool) -> void:
	_picked = picked
	_leaving = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_gone() -> bool:
	return _leaving >= LEAVE_TIME


func advance(delta: float) -> void:
	_age += delta
	if _leaving >= 0.0:
		_leaving += delta
	_hover = move_toward(_hover, 1.0 if _over else 0.0, delta * 8.0)
	_pose()
	queue_redraw()
	_stage.queue_redraw()


func _pose() -> void:
	var rise := ease(clampf((_age - _delay) / RISE_TIME, 0.0, 1.0), 0.35)
	var at := _home + Vector2(0, (1.0 - rise) * (CARD_SIZE.y + 30.0) - _hover * LIFT)
	scale = Vector2.ONE * (1.0 + _hover * 0.03)
	modulate.a = 1.0
	if _leaving >= 0.0:
		var share := clampf(_leaving / LEAVE_TIME, 0.0, 1.0)
		modulate.a = 1.0 - share * share
		if _picked:
			at.y -= ease(share, 0.5) * 170.0
			scale = Vector2.ONE * (1.0 + share * 0.15)
		else:
			at.y += share * 120.0
	position = at


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _leaving < 0.0:
		accept_event()
		chosen.emit()


func _draw() -> void:
	if _hover > 0.0:
		draw_rect(Rect2(Vector2.ZERO, CARD_SIZE).grow(5.0), Color(GOLD, 0.45 * _hover))
	draw_rect(Rect2(Vector2(4, 6), CARD_SIZE), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(Vector2.ZERO, CARD_SIZE), EDGE)
	draw_rect(Rect2(Vector2.ZERO, CARD_SIZE).grow(-3.0), GOLD.darkened(0.25 * (1.0 - _hover)), false, 2.0)
	draw_rect(Rect2(Vector2.ZERO, CARD_SIZE).grow(-5.0), UiPalette.BACKDROP)


func _draw_stage() -> void:
	var area := _stage.size
	var ground := area.y - 12.0
	_stage.draw_rect(Rect2(Vector2.ZERO, area), SKY)
	_stage.draw_rect(Rect2(0, area.y * 0.55, area.x, area.y), GRASS)
	_stage.draw_rect(Rect2(0, area.y * 0.55, area.x, 3), GRASS_EDGE)
	var rear: bool = _scene.get("rear", false)
	# Ours look right, or left at an enemy coming from behind.
	var facing := -1.0 if rear else 1.0
	var middle := area.x * 0.5
	var moving: bool = _scene.pose in [&"walk", &"charge"]
	var drift := sin(_age * 2.4) * 7.0 if moving else 0.0
	if moving:
		for i in 5:
			var x := fposmod(i * area.x / 5.0 - _age * 90.0, area.x)
			_stage.draw_rect(Rect2(x, area.y * 0.68 + (i % 2) * 14.0, 12, 2), GRASS_EDGE)
	if _scene.has("foe"):
		for i in FOES:
			var foe_x := middle + facing * (52.0 + i * 34.0)
			if _scene.get("away", false):
				foe_x += facing * (6.0 + 6.0 * sin(_age * 3.0 + i))
			if _scene.get("shaking", false):
				foe_x += sin(_age * 40.0 + i * 2.0) * 1.5
			_figure(_scene.foe, _scene.foe_pose, Vector2(foe_x, ground - (i % 2) * 6.0),
					facing if _scene.get("away", false) else -facing, _foe_color, i)
	var lead := 0.0 if _scene.has("foe") else 34.0
	for i in range(FIGURES - 1, -1, -1):
		_figure(_scene.ours, _scene.pose, Vector2(middle + facing * (lead - 14.0 + drift - i * 34.0), ground - (i % 2) * 6.0),
				facing, _our_color, i)
	if _scene.get("arrows", false):
		for i in FIGURES:
			var share := fposmod(_age / ARROW_FLIGHT + i * 0.33, 1.0)
			var at := Vector2(middle + facing * (-20.0 - i * 16.0 + share * 120.0), ground - 30.0 - sin(share * PI) * 24.0)
			var slope := Vector2(facing, -cos(share * PI) * 0.6).normalized()
			_stage.draw_line(at, at + slope * 12.0, BattleView.ARROW_COLOR.lightened(0.3), 2.0)


func _figure(sprite: StringName, pose: StringName, foot: Vector2, facing: float, color: Color, index: int) -> void:
	_stage.draw_rect(Rect2(foot + Vector2(-13, -3), Vector2(26, 5)), Color(0, 0, 0, 0.22))
	GameArt.draw_unit(_stage, sprite, foot, 0.0, Vector2(facing * FIGURE_SCALE, FIGURE_SCALE), pose,
			GameArt.anim_frame(sprite, _age * FPS[pose] + index), GameArt.unit_tints(color))


func _label(text: String, font_size: int, color: Color, top: float, height: float) -> Label:
	var label := Label.new()
	label.text = text
	# Wrapping first: a label that does not wrap grows to its whole line.
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2(12, top)
	label.size = Vector2(CARD_SIZE.x - 24, height)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

class_name NightScene
extends Control
## M27g (GDD §53g): the night between two turns, about two seconds: the dark falls and the homes light
## up; at midnight the turn really ends (`on_midnight`) and the new turn's name shows under the moon;
## then the sun sweeps over the map. With an enemy coming, the light stops at the first grey and
## torches close in from their side. The night of a festival (GDD §53h) is held longer, before the turn
## ends: fireworks at Tết, a full moon and sky lanterns at Trung Thu. A click or a key goes straight to the morning.

signal dawned
signal finished

const FALL_TIME := 0.7
const HOLD_TIME := 0.5
const RISE_TIME := 0.8
const FEAST_TIME := 2.4
const ROCKETS := 9
const ROCKET_GAP := 0.2
const ROCKET_TIME := 1.2
const SKY_LANTERNS := 22
const ALARM_TIME := 1.3
const FADE_TIME := 0.2
## A double click on "Kết thúc lượt" must not skip the night.
const SKIP_AFTER := 0.3
const GLIMMER := 0.45
const STARS := 34
const TORCHES := 9
const MOON_COLOR := Color(1.0, 0.95, 0.75)
const TORCH_COLOR := Color(1.0, 0.5, 0.15)

enum Step { FALL, FEAST, HOLD, RISE, ALARM, DONE }

## The part of the screen where the map shows.
var area := Rect2()
var _overlay: DayOverlay
var _on_midnight: Callable
var _step := Step.FALL
var _age := 0.0
var _total := 0.0
## From on_midnight: "title", "line", "icon" and "alarm" (ClanData.Direction, absent: a quiet night).
var _news := {}
var _torches := Control.new()
var _festival: StringName = &""
var _rockets_heard := 0


## Off: the turn simply ends (the setting, or no screen to show it on).
static func wanted() -> bool:
	return GameSettings.day_night() and DisplayServer.get_name() != "headless"


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_torches.material = add
	_torches.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_torches.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_torches.draw.connect(_draw_torches)
	add_child(_torches)


func start(overlay: DayOverlay, map_area: Rect2, on_midnight: Callable, festival: StringName = &"") -> void:
	_overlay = overlay
	_festival = festival
	area = map_area
	_on_midnight = on_midnight
	Sfx.play(&"cricket", -10.0, 0.0)


func _process(delta: float) -> void:
	# Ending a turn can make one long frame: it must not eat the night.
	advance(minf(delta, 1.0 / 20.0))


func advance(delta: float) -> void:
	_age += delta
	_total += delta
	match _step:
		Step.FALL:
			_overlay.fall(_age / FALL_TIME)
			if _age >= FALL_TIME:
				if _festival != &"":
					_overlay.fall(1.0)
					_next(Step.FEAST)
				else:
					_midnight()
		Step.FEAST:
			if _festival == Festivals.TET and _rockets_heard < mini(ROCKETS, floori(_age / ROCKET_GAP) + 1):
				_rockets_heard += 1
				Sfx.play(&"firework", -8.0, 0.1)
			if _age >= FEAST_TIME:
				_midnight()
		Step.HOLD:
			if _age >= HOLD_TIME:
				_dawn()
		Step.RISE:
			_overlay.rise(smoothstep(0.0, 1.0, _age / RISE_TIME))
			if _age >= RISE_TIME:
				_finish()
		Step.ALARM:
			_overlay.glimmer(GLIMMER * minf(1.0, _age / 0.6))
			if _age >= ALARM_TIME:
				_finish()
	queue_redraw()
	_torches.queue_redraw()


## Straight to the morning; the turn still ends when it had not yet.
func skip() -> void:
	if _step == Step.FALL or _step == Step.FEAST:
		_midnight()
	if _step == Step.HOLD:
		_dawn()
	if _step != Step.DONE:
		_finish()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo() and _total >= SKIP_AFTER:
			skip()


func _midnight() -> void:
	_next(Step.HOLD)
	_overlay.fall(1.0)
	_news = _on_midnight.call()


func _dawn() -> void:
	_next(Step.ALARM if _news.has("alarm") else Step.RISE)
	dawned.emit()
	if _step == Step.ALARM:
		Sfx.play(&"horn", -6.0)
	else:
		Sfx.play(&"rooster", -8.0, 0.03)


func _finish() -> void:
	_next(Step.DONE)
	set_process(false)
	hide()
	finished.emit()
	queue_free()


func _next(step: Step) -> void:
	_step = step
	_age = 0.0


## The moon, the stars and the title: in at midnight, out with the first light.
func _title_alpha() -> float:
	match _step:
		Step.HOLD:
			return minf(1.0, _age / FADE_TIME)
		Step.RISE:
			return clampf(1.0 - (_age - 0.25) / 0.35, 0.0, 1.0)
		Step.ALARM:
			return clampf(1.0 - (_age - 0.35) / 0.35, 0.0, 1.0)
	return 0.0


func _draw() -> void:
	var middle := area.get_center()
	var sky := _title_alpha()
	if _step == Step.FALL:
		sky = clampf(_age / FALL_TIME * 2.0 - 1.0, 0.0, 1.0)
	elif _step == Step.FEAST:
		sky = 1.0
	if sky <= 0.0:
		return
	var local := RandomNumberGenerator.new()
	local.seed = 12
	for i in STARS:
		var at := area.position + Vector2(local.randf(), local.randf() * 0.55) * area.size
		var twinkle := 0.55 + 0.45 * sin(_total * local.randf_range(2.0, 6.0) + i)
		draw_rect(Rect2(at.round(), Vector2.ONE * local.randf_range(2.0, 4.0)), Color(1, 1, 0.9, sky * twinkle))
	# No moon on the night of Tết, a full one at Trung Thu.
	if _festival == Festivals.MOON:
		_draw_full_moon(middle + Vector2(0, -130.0), 62.0, sky)
	elif _festival == &"":
		_draw_moon(middle + Vector2(0, -92.0), 34.0, sky)
	if _step == Step.FEAST:
		_text(Festivals.NAMES[_festival], 46, middle, MOON_COLOR, minf(1.0, minf(_age, FEAST_TIME - _age) / 0.25))
		return
	var alpha := _title_alpha()
	if alpha <= 0.0 or _news.is_empty():
		return
	_text(_news.title, 46, middle + Vector2(0, 0), MOON_COLOR, alpha)
	var line: String = _news.line
	var width := get_theme_default_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	_text(line, 26, middle + Vector2(18, 40), Color(1, 1, 1), alpha)
	var icon: Texture2D = _news.get("icon")
	if icon != null:
		draw_texture_rect(icon, Rect2(middle + Vector2(-width * 0.5 - 20.0, 14.0), Vector2.ONE * 32.0), false, Color(1, 1, 1, alpha))


func _draw_full_moon(at: Vector2, radius: float, alpha: float) -> void:
	for i in 5:
		draw_circle(at, radius * (1.15 + i * 0.22), Color(MOON_COLOR, 0.06 * alpha))
	draw_circle(at, radius, Color(MOON_COLOR, alpha))
	for spot: Vector3 in [Vector3(-0.35, -0.2, 0.2), Vector3(0.25, 0.3, 0.26), Vector3(0.35, -0.4, 0.12), Vector3(-0.2, 0.5, 0.1)]:
		draw_circle(at + Vector2(spot.x, spot.y) * radius, spot.z * radius, Color(0.93, 0.85, 0.6, 0.6 * alpha))


## Rocket `i`: a ring of sparks opening, falling and fading.
func _draw_rocket(i: int) -> void:
	var age := _age - i * ROCKET_GAP
	if age < 0.0 or age > ROCKET_TIME:
		return
	var local := RandomNumberGenerator.new()
	local.seed = 71 + i
	var at := area.position + area.size * Vector2(local.randf_range(0.12, 0.88), local.randf_range(0.12, 0.45))
	var color: Color = Fanfare.ROCKET_COLORS[i % Fanfare.ROCKET_COLORS.size()]
	var open := ease(clampf(age / 0.8, 0.0, 1.0), 0.35)
	var radius := 150.0 * open
	_torches.draw_texture_rect(DayOverlay.glow_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
			Color(color, 0.35 * (1.0 - age / ROCKET_TIME)))
	for spark in 44:
		var way := Vector2.from_angle(local.randf() * TAU) * local.randf_range(35.0, 125.0)
		_torches.draw_rect(Rect2(at + way * open + Vector2(0, 45.0 * age * age) - Vector2.ONE * 2.5, Vector2.ONE * 5.0),
				Color(color, 1.0 - age / ROCKET_TIME))


## Paper lanterns let go into the sky all over the map.
func _draw_sky_lantern(i: int) -> void:
	var local := RandomNumberGenerator.new()
	local.seed = 131 + i
	var age := _age - local.randf_range(-0.8, 0.9)
	if age < 0.0:
		return
	var alpha := minf(1.0, age / 0.4) * minf(1.0, (FEAST_TIME - _age) / 0.3)
	var far := local.randf_range(0.6, 1.2)
	var at := area.position + area.size * Vector2(local.randf(), local.randf_range(0.45, 1.0)) \
			+ Vector2(sin(age * 1.4 + i) * 12.0, -age * 85.0 * far)
	var radius := 40.0 * far
	_torches.draw_texture_rect(DayOverlay.glow_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
			Color(TORCH_COLOR, 0.55 * alpha))
	var wide := 14.0 * far
	_torches.draw_colored_polygon(PackedVector2Array([at + Vector2(-wide * 0.4, -wide), at + Vector2(wide * 0.4, -wide),
			at + Vector2(wide * 0.6, -wide * 0.3), at + Vector2(wide * 0.4, wide * 0.5), at + Vector2(-wide * 0.4, wide * 0.5),
			at + Vector2(-wide * 0.6, -wide * 0.3)]), Color(1.0, 0.62, 0.25, 0.9 * alpha))
	_torches.draw_rect(Rect2(at + Vector2(-wide * 0.2, wide * 0.1), Vector2(wide * 0.4, wide * 0.4)), Color(1.0, 0.95, 0.6, alpha))


func _draw_moon(at: Vector2, radius: float, alpha: float) -> void:
	for i in 4:
		draw_circle(at, radius * (1.3 + i * 0.3), Color(MOON_COLOR, 0.05 * alpha))
	# A crescent: the outer edge down the left, the inner one back up.
	var points := PackedVector2Array()
	for i in 25:
		points.append(at + Vector2.from_angle(lerpf(-PI * 0.4, -PI * 1.6, i / 24.0)) * radius)
	var tip := Vector2.from_angle(-PI * 0.4) * radius
	var inner := Vector2(radius * 0.55, 0)
	var from := (Vector2(tip.x, -tip.y) - inner).angle()
	var to := (tip - inner).angle()
	for i in range(1, 24):
		points.append(at + inner + Vector2.from_angle(lerpf(from, to + TAU, i / 24.0)) * (tip - inner).length())
	draw_colored_polygon(points, Color(MOON_COLOR, alpha))


func _text(text: String, font_size: int, middle: Vector2, color: Color, alpha: float) -> void:
	var font := get_theme_default_font()
	var at := middle - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, Color(0.06, 0.07, 0.16, 0.85 * alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))


## Where torch `i` stands: along the edge the enemy comes from, closing in.
func torch_position(i: int, direction: int, share: float) -> Vector2:
	var along := (i + 0.5) / TORCHES
	var depth := 26.0 + 60.0 * share + 26.0 * absf(sin(i * 2.4))
	match direction:
		ClanData.Direction.NORTH:
			return area.position + Vector2(area.size.x * along, depth)
		ClanData.Direction.SOUTH:
			return area.position + Vector2(area.size.x * along, area.size.y - depth)
		ClanData.Direction.EAST:
			return area.position + Vector2(area.size.x - depth, area.size.y * along)
	return area.position + Vector2(depth, area.size.y * along)


func _draw_torches() -> void:
	if _step == Step.FEAST:
		for i in (ROCKETS if _festival == Festivals.TET else SKY_LANTERNS):
			if _festival == Festivals.TET:
				_draw_rocket(i)
			else:
				_draw_sky_lantern(i)
	if _step != Step.ALARM:
		return
	var shown := minf(1.0, _age / 0.3)
	for i in TORCHES:
		var at := torch_position(i, _news.alarm, _age / ALARM_TIME) + Vector2(0, -absf(sin(_total * 9.0 + i)) * 3.0)
		var flicker := 0.8 + 0.2 * sin(_total * 17.0 + i * 2.1)
		var radius := 62.0 * flicker
		_torches.draw_texture_rect(DayOverlay.glow_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
				Color(TORCH_COLOR, 0.9 * shown))
		for flame in 3:
			var wide := 9.0 - flame * 3.0
			_torches.draw_rect(Rect2(at + Vector2(-wide * 0.5, -flame * 6.0 * flicker), Vector2(wide, 7.0)),
					Color(1.0, 0.55 + flame * 0.2, 0.2 + flame * 0.2, shown))

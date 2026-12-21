class_name Fanfare
extends Control
## The big moments of the kingdom (M22d, GDD §48d), over everything for a few seconds: an officer of
## MIN_STARS or more joining (light rays, the portrait, the stars one by one) and the ruler's new
## rank (a silk banner). Several wait their turn; any key or click skips the one on screen.

const MIN_STARS := 5
const OFFICER_TIME := 3.4
const RANK_TIME := 2.8
const FADE_TIME := 0.25
## A click this soon was meant for what was there before.
const SKIP_AFTER := 0.25
const PORTRAIT_SCALE := 3.0
const PORTRAIT_AT := 0.3
const NAME_AT := 0.7
const FIRST_STAR_AT := 0.95
const STAR_GAP := 0.14
const RAYS := 14
const DESIGN_HEIGHT := 640.0
const BANNER := Vector2(660, 138)
const BANNER_COLOR := Color(0.55, 0.12, 0.1)
const GOLD := Color(1.0, 0.85, 0.35)
const CONFETTI := 46

## Waiting and current: {"officer": Officer} or {"rank": String, "line": String}.
var _queue: Array[Dictionary] = []
var _age := 0.0
var _stars_heard := 0
var _portrait: PortraitView


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = PortraitView.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.hide()
	add_child(_portrait)


## An officer joined; nothing for one below MIN_STARS.
func officer_joined(officer: Officer) -> void:
	if officer.stars >= MIN_STARS:
		_add({"officer": officer})


func rank_reached(rank_name: String, line: String) -> void:
	_add({"rank": rank_name, "line": line})


func is_playing() -> bool:
	return not _queue.is_empty()


## Ends the one on screen (it still fades out).
func skip() -> void:
	if is_playing():
		_age = maxf(_age, _length() - FADE_TIME)


func _add(entry: Dictionary) -> void:
	_queue.append(entry)
	if _queue.size() == 1:
		_begin()


func _begin() -> void:
	_age = 0.0
	_stars_heard = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var entry := _queue[0]
	_portrait.visible = entry.has("officer")
	if entry.has("officer"):
		_portrait.setup(entry.officer, PORTRAIT_SCALE)
		_portrait.scale = Vector2.ZERO
	Sfx.play(&"reveal" if entry.has("officer") else &"rank_up", 0.0, 0.0)
	queue_redraw()


func _length() -> float:
	return OFFICER_TIME if _queue[0].has("officer") else RANK_TIME


func _process(delta: float) -> void:
	if not is_playing():
		return
	_age += minf(delta, 1.0 / 20.0)
	if _age >= _length():
		_queue.pop_front()
		if is_playing():
			_begin()
		else:
			_portrait.hide()
			mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_playing() and _queue[0].has("officer"):
		var stars: int = _queue[0].officer.stars
		var out := mini(stars, floori((_age - FIRST_STAR_AT) / STAR_GAP) + 1)
		if out > _stars_heard:
			_stars_heard = out
			Sfx.play(&"star", -6.0, 0.02)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_playing():
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		if event.is_pressed() and not event.is_echo() and _age >= SKIP_AFTER:
			skip()
		get_viewport().set_input_as_handled()


func _fade() -> float:
	return clampf(minf(_age / 0.2, (_length() - _age) / FADE_TIME), 0.0, 1.0)


## 0 → 1 over `time` seconds from `start`, a little past 1 on the way.
func _pop(start: float, time: float) -> float:
	var share := clampf((_age - start) / time, 0.0, 1.0)
	var back := share - 1.0
	return 0.0 if share <= 0.0 else 1.0 + 2.7 * back * back * back + 1.7 * back * back


func _draw() -> void:
	if not is_playing():
		return
	modulate.a = _fade()
	var factor := minf(1.0, size.y / DESIGN_HEIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, 0.82 if _queue[0].has("officer") else 0.45))
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * factor)
	if _queue[0].has("officer"):
		_draw_officer(_queue[0].officer, factor)
	else:
		_draw_rank(_queue[0])
	draw_set_transform(Vector2.ZERO)


func _draw_officer(officer: Officer, factor: float) -> void:
	var color := Officer.star_color(officer.stars)
	var middle := Vector2(0, -62)
	var grown := clampf(_age / 0.9, 0.0, 1.0)
	for i in RAYS:
		var angle := i * TAU / RAYS + _age * 0.25
		var reach := (560.0 if i % 2 == 0 else 400.0) * ease(grown, 0.4)
		var half := TAU / RAYS * 0.24
		draw_polygon(PackedVector2Array([middle, middle + Vector2.from_angle(angle - half) * reach,
				middle + Vector2.from_angle(angle + half) * reach]),
				PackedColorArray([Color(color, 0.55), Color(color, 0.0), Color(color, 0.0)]))
	for i in 6:
		draw_circle(middle, (230.0 - i * 16.0) * grown, Color(color, 0.07))
	var pop := _pop(PORTRAIT_AT, 0.35)
	var full := PortraitView.SIZE * PORTRAIT_SCALE
	_portrait.scale = Vector2.ONE * pop * factor
	_portrait.position = size * 0.5 + (middle - Vector2.ONE * full * 0.5 * pop) * factor
	_text("Nhân tài quy thuận", 22, -236.0, UiPalette.ON_WOOD, clampf(_age / 0.4, 0.0, 1.0))
	var shown := clampf((_age - NAME_AT) / 0.25, 0.0, 1.0)
	_text(officer.name, 40, 178.0, color.lightened(0.25), shown)
	var passive := AdvisorPassive.passive_name((officer as Advisor).passive) if officer is Advisor \
			else GeneralPassive.passive_name((officer as General).passive)
	_text("%s · %s" % ["Mưu sĩ" if officer is Advisor else "Tướng quân", passive], 20, 212.0, UiPalette.ON_WOOD, shown)
	for i in officer.stars:
		var size_now := 17.0 * _pop(FIRST_STAR_AT + i * STAR_GAP, 0.25)
		if size_now > 0.5:
			var at := Vector2((i - (officer.stars - 1) * 0.5) * 42.0, 116.0)
			_star(at, size_now + 4.0, Color(0.2, 0.1, 0.03))
			_star(at, size_now, GOLD)


func _draw_rank(entry: Dictionary) -> void:
	var open := ease(clampf(_age / 0.35, 0.0, 1.0), 0.35)
	var local := RandomNumberGenerator.new()
	local.seed = 5
	for i in CONFETTI:
		var x := local.randf_range(-440.0, 440.0)
		var fall := fposmod(local.randf() * 420.0 + _age * local.randf_range(90.0, 170.0), 420.0)
		var turn := absf(sin(_age * local.randf_range(3.0, 7.0) + i))
		draw_rect(Rect2(x + sin(_age * 2.0 + i) * 10.0, fall - 210.0, 7.0 * turn + 1.0, 7.0),
				GOLD if i % 3 else BANNER_COLOR.lightened(0.35))
	var half := Vector2(BANNER.x * 0.5 * open, BANNER.y * 0.5)
	# The two tails hang behind the banner, their ends notched.
	for side: float in [-1.0, 1.0]:
		var inner := half.x - 40.0 * open
		var outer := half.x + 62.0 * open
		draw_colored_polygon(PackedVector2Array([Vector2(side * inner, -half.y + 22), Vector2(side * outer, -half.y + 22),
				Vector2(side * (outer - 26.0 * open), 22), Vector2(side * outer, half.y + 22), Vector2(side * inner, half.y + 22)]),
				BANNER_COLOR.darkened(0.35))
	draw_rect(Rect2(-half, half * 2.0), BANNER_COLOR)
	for y: float in [-half.y + 7.0, half.y - 10.0]:
		draw_rect(Rect2(-half.x, y, half.x * 2.0, 3.0), GOLD)
	var shown := clampf((_age - 0.3) / 0.2, 0.0, 1.0)
	_text("Thăng tước vị", 18, -30.0, UiPalette.ON_WOOD, shown)
	_text(entry.rank, 46, 18.0, GOLD, shown)
	_text(entry.line, 16, 45.0, UiPalette.ON_WOOD, shown)
	var icon := GameArt.icon(&"renown")
	if icon != null and shown > 0.0:
		for side: float in [-1.0, 1.0]:
			var drawn := icon.get_size() * 2.0
			draw_texture_rect(icon, Rect2(Vector2(side * 250.0, 0) - drawn * 0.5, drawn), false, Color(1, 1, 1, shown))


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI * 0.5 + i * TAU / 10.0) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, color)


## A centered line with its foot at `y` (design units from the middle).
func _text(text: String, font_size: int, y: float, color: Color, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var font := get_theme_default_font()
	var at := Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0, 0, 0, 0.8 * alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))

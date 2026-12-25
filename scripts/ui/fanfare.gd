class_name Fanfare
extends Control
## The big moments of the kingdom (M22d, GDD §48d), over everything for a few seconds: an officer of
## MIN_STARS or more joining (light rays, the portrait, the stars one by one), the ruler's new
## rank (a silk banner) and a great victory (M27c, Triumph: the army that won marches home under
## fireworks), and the ruler's decrees of war, peace and vassal kings (a sealed scroll). Several wait their turn; any key or click skips the one on screen.

const MIN_STARS := 5
const OFFICER_TIME := 3.4
const RANK_TIME := 2.8
const TRIUMPH_TIME := 5.5
const DECREE_TIME := 2.4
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
## The parade: the general in front, the strategist, then up to PARADE_UNITS squads of
## PARADE_FILES × PARADE_RANKS soldiers; it stops and cheers at PARADE_STOP.
const PARADE_UNITS := 4
const PARADE_FILES := 3
const PARADE_RANKS := 2
const PARADE_SCALE := 3.0
const PARADE_GROUND := 190.0
const PARADE_STOP := 2.6
const PARADE_SPEED := 260.0
const ROCKETS := 9
const ROCKET_FROM := 0.5
const ROCKET_GAP := 0.45
const ROCKET_COLORS: Array[Color] = [Color(1.0, 0.85, 0.35), Color(1.0, 0.45, 0.35), Color(0.5, 0.85, 1.0),
		Color(0.65, 1.0, 0.55)]

## Waiting and current: {"officer": Officer}, {"rank": String, "line": String} or
## {"triumph": String, "line": String, "side": BattleSide} or {"decree": String, "line": String}.
var _queue: Array[Dictionary] = []
## While true (the night between two turns, M27g) new ones wait.
var waiting := false:
	set(value):
		waiting = value
		if not waiting and is_playing():
			_begin()
var _age := 0.0
var _stars_heard := 0
var _rockets_heard := 0
var _portrait: PortraitView
var _scroll: DecreeScroll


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


## A great victory of `side`, the army that won it.
func triumph(title: String, line: String, side: BattleSide) -> void:
	_add({"triumph": title, "line": line, "side": side})


## A decree of the ruler (GDD §51c): `word` in capitals under `line`, with the ruler's seal.
func decree(line: String, word: String, picture: Texture2D = null) -> void:
	_add({"decree": word, "line": line, "picture": picture})


func is_playing() -> bool:
	return not _queue.is_empty()


## Ends the one on screen (it still fades out).
func skip() -> void:
	if is_playing():
		_age = maxf(_age, _length() - FADE_TIME)


func _add(entry: Dictionary) -> void:
	_queue.append(entry)
	if _queue.size() == 1 and not waiting:
		_begin()


func _begin() -> void:
	_age = 0.0
	_stars_heard = 0
	_rockets_heard = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var entry := _queue[0]
	_portrait.visible = entry.has("officer")
	_drop_scroll()
	if entry.has("officer"):
		_portrait.setup(entry.officer, PORTRAIT_SCALE)
		_portrait.scale = Vector2.ZERO
	if entry.has("decree"):
		_scroll = DecreeScroll.new()
		_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_scroll.height_share = 0.42
		add_child(_scroll)
		_scroll.setup(entry.line, entry.decree, &"royal", DECREE_TIME, entry.picture)
	Sfx.play(&"reveal" if entry.has("officer") else &"horn" if entry.has("decree") else &"rank_up", 0.0, 0.0)
	queue_redraw()


func _drop_scroll() -> void:
	if is_instance_valid(_scroll):
		_scroll.queue_free()
	_scroll = null


func _length() -> float:
	if _queue[0].has("decree"):
		return DECREE_TIME
	if _queue[0].has("triumph"):
		return TRIUMPH_TIME
	return OFFICER_TIME if _queue[0].has("officer") else RANK_TIME


func _process(delta: float) -> void:
	if not is_playing() or waiting:
		return
	_age += minf(delta, 1.0 / 20.0)
	if _age >= _length():
		_queue.pop_front()
		if is_playing():
			_begin()
		else:
			_portrait.hide()
			_drop_scroll()
			mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_playing() and _queue[0].has("officer"):
		var stars: int = _queue[0].officer.stars
		var out := mini(stars, floori((_age - FIRST_STAR_AT) / STAR_GAP) + 1)
		if out > _stars_heard:
			_stars_heard = out
			Sfx.play(&"star", -6.0, 0.02)
	if is_playing() and _queue[0].has("triumph"):
		var burst := clampi(floori((_age - ROCKET_FROM) / ROCKET_GAP) + 1, 0, ROCKETS)
		if burst > _rockets_heard:
			_rockets_heard = burst
			Sfx.play(&"firework", -8.0, 0.1)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_playing() or waiting:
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
	if not is_playing() or waiting:
		return
	modulate.a = _fade()
	var factor := minf(1.0, size.y / DESIGN_HEIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.03, 0.45 if _queue[0].has("rank") or _queue[0].has("decree") else 0.82))
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * factor)
	if _queue[0].has("officer"):
		_draw_officer(_queue[0].officer, factor)
	elif _queue[0].has("triumph"):
		_draw_triumph(_queue[0], factor)
	elif _queue[0].has("rank"):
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


func _draw_triumph(entry: Dictionary, factor: float) -> void:
	for i in ROCKETS:
		_draw_rocket(i)
	var reach := size.x * 0.5 / factor
	draw_rect(Rect2(-reach, PARADE_GROUND - 14.0, reach * 2.0, size.y), Color(0.24, 0.17, 0.12))
	draw_rect(Rect2(-reach, PARADE_GROUND - 14.0, reach * 2.0, 3.0), GOLD.darkened(0.35))
	_draw_parade(entry.side, factor)
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * factor)
	var pop := clampf(_age / 0.3, 0.0, 1.0)
	_text("KHẢI HOÀN", 58, -196.0, GOLD, pop)
	var shown := clampf((_age - 0.35) / 0.25, 0.0, 1.0)
	_text(entry.triumph, 30, -148.0, UiPalette.ON_WOOD, shown)
	_text(entry.line, 18, -116.0, UiPalette.ON_WOOD, shown)


## Rocket `i`'s burst: a ring of sparks opening, falling and fading.
func _draw_rocket(i: int) -> void:
	var age := _age - ROCKET_FROM - i * ROCKET_GAP
	if age < 0.0 or age > 1.3:
		return
	var local := RandomNumberGenerator.new()
	local.seed = 31 + i
	var side := -1.0 if i % 2 == 0 else 1.0
	var middle := Vector2(side * local.randf_range(230.0, 440.0), local.randf_range(-230.0, -60.0))
	var color := ROCKET_COLORS[i % ROCKET_COLORS.size()]
	var open := ease(clampf(age / 0.9, 0.0, 1.0), 0.35)
	for spark in 34:
		var way := Vector2.from_angle(local.randf() * TAU) * local.randf_range(30.0, 105.0)
		var at := middle + way * open + Vector2(0, 45.0 * age * age)
		draw_rect(Rect2(at - Vector2.ONE * 2.5, Vector2.ONE * 5.0), Color(color, 1.0 - age / 1.3))


## The army marching in from the left, stopping in the middle and cheering.
func _draw_parade(side: BattleSide, factor: float) -> void:
	var halted := _age >= PARADE_STOP
	var state := &"cheer" if halted else &"walk"
	var beat := _age * (BattleView.STATE_FPS[&"cheer"] if halted else BattleView.STATE_FPS[&"walk"])
	var squads: Array[BattleSide.Unit] = []
	for unit in side.units:
		if unit.alive() > 0 and not unit.is_general_guard and squads.size() < PARADE_UNITS:
			squads.append(unit)
	var step := 46.0
	var length := 130.0 + squads.size() * (PARADE_FILES * step + 26.0)
	var front := length * 0.5 - maxf(0.0, PARADE_STOP - _age) * PARADE_SPEED
	var x := front
	if side.general_look != null and not side.general_fallen:
		_draw_marcher(GameArt.officer_sprite(BattleView.GENERAL_KIND, side.general_look, side.general_weapon,
				side.general_stars), Vector2(x, PARADE_GROUND + 14.0), state, beat,
				GameArt.unit_tints(side.color, side.general_look), factor)
	x -= 90.0
	if side.advisor_look != null:
		_draw_marcher(GameArt.officer_sprite(BattleView.ADVISOR_KIND, side.advisor_look, &"", side.advisor_stars),
				Vector2(x, PARADE_GROUND + 14.0), state, beat + 0.5, GameArt.unit_tints(side.color, side.advisor_look), factor)
	x -= 60.0
	for unit in squads:
		var tints := GameArt.unit_tints(unit.ally.color if unit.ally != null else side.color)
		for rank in PARADE_RANKS:
			for file in PARADE_FILES:
				_draw_marcher(unit.data.get_sprite_id(), Vector2(x - file * step - rank * 14.0, PARADE_GROUND + rank * 26.0),
						state, beat + (file * 0.7 + rank * 0.4 if halted else 0.0), tints, factor)
		x -= PARADE_FILES * step + 26.0


## One of them, its foot at `at` (design units from the middle); draw_unit sets its own transform.
func _draw_marcher(sprite: StringName, at: Vector2, state: StringName, beat: float, tints: Dictionary,
		factor: float) -> void:
	GameArt.draw_unit(self, sprite, size * 0.5 + at * factor, 0.0, Vector2.ONE * PARADE_SCALE * factor, state,
			GameArt.anim_frame(sprite, beat), tints)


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

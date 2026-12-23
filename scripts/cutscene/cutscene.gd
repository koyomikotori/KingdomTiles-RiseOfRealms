class_name Cutscene
extends ModalWindow
## A small stage across the middle of the screen (M28c, GDD §54e), the kingdom dimmed behind it:
## pixel characters walk in, bow, cheer and speak in bubbles. It runs by itself, then stays on its
## last picture. A click (or any key) on the way jumps to that picture, the next one closes it.
## Subclasses fill `actors`, `bubbles`, `cues` and the title in _compose() and draw the set in
## _paint_set() / _paint_front(). Stage coordinates: x from the middle, y from the top, HEIGHT tall.
## Only a show: it changes nothing in the game.

const HEIGHT := 340.0
## The stage's share of the screen height.
const SCREEN_SHARE := 0.58
const OPEN_TIME := 0.25
## A click this soon was meant for what was there before.
const SKIP_AFTER := 0.3
const GOLD := Color(1.0, 0.85, 0.35)
const OFFICER_SCALE := 2.0
const SOLDIER_SCALE := 3.0
const VILLAGER_SCALE := 4.0
const RULER_SCALE := 2.5
const WALK_FPS := 6.0
const HOP := 7.0
const BUBBLE_WIDTH := 250.0
const ROCKET_GAP := 0.42
const ROCKET_LIFE := 1.3
const ROCKET_COLORS: Array[Color] = [Color(1.0, 0.85, 0.35), Color(1.0, 0.45, 0.35), Color(0.5, 0.85, 1.0),
		Color(0.65, 1.0, 0.55)]

## Seconds of the show; `time` runs on past `length` for the fireworks and the cheering.
var length := 5.0
var time := 0.0
var actors: Array[Actor] = []
## [{"actor": Actor, "text": String, "at": float}]; they stay to the end.
var bubbles: Array[Dictionary] = []
## Sounds: [{"at": float, "id": StringName}].
var cues: Array[Dictionary] = []
var title := ""
var line := ""
var title_at := 0.0
## Fireworks from this moment on; below 0 for none.
var rockets_from := -1.0
## Half the stage's width in stage units: actors come in from beyond it.
var half_width := 540.0
## The show waits while this returns true (a fanfare on screen).
var hold: Callable

var _band: Control
var _art: Control
var _words: Control


## Someone on the stage; where they are and what they do follow from the time alone.
class Actor:
	extends RefCounted
	## A unit or officer sprite (GameArt.draw_unit), or a villager strip (GameArt.map_sprite).
	var sprite: StringName
	var villager := false
	var tints: Dictionary = {}
	var art_scale := 1.0
	var place := Vector2.ZERO
	var facing := 1.0
	## [{"at", "time", "from", "to"}] in order.
	var walks: Array[Dictionary] = []
	## [from, to] seconds of a bow.
	var bow := Vector2(-1.0, -1.0)
	var kneel := Vector2(-1.0, -1.0)
	## Cheers from then on; below 0 never.
	var cheer_from := -1.0
	var phase := 0.0
	## Clothes change to these tints at `retint_at`.
	var retint_at := -1.0
	var new_tints: Dictionary = {}

	func walk_to(to: Vector2, at: float, duration: float) -> Actor:
		walks.append({"at": at, "time": duration, "from": place, "to": to})
		place = to
		return self

	func walk_at(time: float) -> Dictionary:
		for walk in walks:
			if time >= walk.at and time < walk.at + walk.time:
				return walk
		return {}

	func position_at(time: float) -> Vector2:
		var at: Vector2 = place if walks.is_empty() else walks[0].from
		for walk in walks:
			if time >= walk.at:
				at = (walk.from as Vector2).lerp(walk.to, clampf((time - walk.at) / walk.time, 0.0, 1.0))
		return at

	func facing_at(time: float) -> float:
		var walk := walk_at(time)
		if not walk.is_empty() and absf(walk.to.x - walk.from.x) > 1.0:
			return signf(walk.to.x - walk.from.x)
		return facing

	## The moment nothing about them changes any more (cheering goes on).
	func settled_at() -> float:
		var last := maxf(maxf(bow.y, kneel.y), maxf(cheer_from, retint_at))
		for walk in walks:
			last = maxf(last, walk.at + walk.time)
		return last

	func height() -> float:
		if villager:
			return 10.0 * art_scale
		return (30.0 if GameArt.is_officer_sheet(sprite) else 16.0) * art_scale


## Plays `scene` over `parent`, then calls `after`; straight on when cutscenes are switched off.
static func play(parent: Node, scene: Cutscene, after: Callable) -> void:
	if not GameSettings.cutscenes():
		scene.free()
		after.call()
		return
	parent.add_child(scene)
	scene.begin()
	scene.closed.connect(after)


func begin() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_band = Control.new()
	_band.clip_contents = true
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_art = Control.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	_band.add_child(_art)
	_words = Control.new()
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.draw.connect(_draw_words)
	_band.add_child(_words)
	resized.connect(_layout)
	_layout()
	half_width = maxf(300.0, size.x * 0.5 / _factor())
	_compose()
	visible = not _held()


## Fills the show; `half_width` is known by now.
func _compose() -> void:
	pass


## Draws the set behind the actors.
func _paint_set(_c: CanvasItem) -> void:
	pass


## Draws what is before the actors.
func _paint_front(_c: CanvasItem) -> void:
	pass


func is_finished() -> bool:
	return time >= length


## The click: to the last picture, then out.
func skip() -> void:
	if _held() or time < SKIP_AFTER:
		return
	if is_finished():
		close()
		return
	time = length
	cues.clear()
	_redraw()


func _held() -> bool:
	return hold.is_valid() and hold.call()


func _process(delta: float) -> void:
	if _held():
		return
	visible = true
	time += delta
	while not cues.is_empty() and time >= cues[0].at:
		var id: StringName = cues.pop_front().id
		Sfx.play(id, -8.0 if id == &"firework" else 0.0)
	_layout()
	_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		skip()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo():
		skip()
	get_viewport().set_input_as_handled()


func _factor() -> float:
	return maxf(0.1, size.y * SCREEN_SHARE / HEIGHT)


func _layout() -> void:
	var tall := size.y * SCREEN_SHARE
	var open := ease(clampf(time / OPEN_TIME, 0.0, 1.0), 0.4)
	_band.size = Vector2(size.x, tall * open)
	_band.position = Vector2(0, (size.y - _band.size.y) * 0.5)
	for layer: Control in [_art, _words]:
		layer.position = Vector2(size.x * 0.5, (_band.size.y - tall) * 0.5)
	_art.scale = Vector2.ONE * _factor()


func _redraw() -> void:
	_art.queue_redraw()
	_words.queue_redraw()


# --- Casting --------------------------------------------------------------------------------

func add_officer(officer: Officer, color: Color, at: Vector2, art_scale: float = OFFICER_SCALE) -> Actor:
	var actor := Actor.new()
	if officer is General:
		actor.sprite = GameArt.foot_sprite(officer.look, officer.weapon_type(), officer.stars)
	elif officer is Ruler:
		actor.sprite = GameArt.foot_sprite(officer.look, &"", 6)
	else:
		actor.sprite = GameArt.officer_sprite(&"advisor", officer.look, &"", officer.stars)
	actor.tints = GameArt.unit_tints(color, officer.look)
	return _add(actor, at, art_scale)


func add_soldier(unit_id: StringName, color: Color, at: Vector2) -> Actor:
	var actor := Actor.new()
	actor.sprite = unit_id
	actor.tints = GameArt.unit_tints(color)
	return _add(actor, at, SOLDIER_SCALE)


func add_villager(at: Vector2) -> Actor:
	var actor := Actor.new()
	actor.sprite = &"villager_a" if actors.size() % 2 == 0 else &"villager_b"
	actor.villager = true
	return _add(actor, at, VILLAGER_SCALE)


func _add(actor: Actor, at: Vector2, art_scale: float) -> Actor:
	actor.place = at
	actor.art_scale = art_scale
	actor.phase = actors.size() * 1.7
	actor.facing = 1.0 if at.x <= 0.0 else -1.0
	actors.append(actor)
	return actor


## People and soldiers running up from both sides between `from` and `to` seconds, then cheering;
## nobody stops nearer to the middle than `inner`.
func add_crowd(color: Color, from: float, to: float, inner: float) -> void:
	var places := 6
	var step := (half_width - 30.0 - inner) / places
	for side: float in [-1.0, 1.0]:
		for i in places:
			for row in 2:
				var at := Vector2(side * (inner + step * (i + 0.5 * row)), 262.0 + 20.0 * row + 5.0 * (i % 2))
				var start := Vector2(side * (half_width + 40.0 + 25.0 * row), at.y)
				var actor := add_soldier(&"spearman", color, start) if row == 0 and i % 2 == 1 else add_villager(start)
				var late := (i * 0.35 + row * 0.2) / (places * 0.35 + 0.2)
				actor.walk_to(at, lerpf(from, from + (to - from) * 0.4, late), (to - from) * 0.6)
				actor.facing = -side
				actor.cheer_from = to


## The best officers of the realm who are at home, generals first.
static func best_officers(state: KingdomState, count: int, except: Officer = null) -> Array[Officer]:
	var found: Array[Officer] = []
	for pool: Array in [state.generals.generals, state.advisors.advisors]:
		var ready := pool.filter(func(officer: Officer) -> bool: return officer != except and officer.is_ready())
		ready.sort_custom(func(a: Officer, b: Officer) -> bool: return a.stars > b.stars)
		found.append_array(ready)
	return found.slice(0, count)


func say(actor: Actor, text: String, at: float) -> void:
	bubbles.append({"actor": actor, "text": text, "at": at})


func cue(at: float, id: StringName) -> void:
	cues.append({"at": at, "id": id})
	cues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)


func start_rockets(from: float) -> void:
	rockets_from = from
	var i := 0
	while from + i * ROCKET_GAP < length:
		cue(from + i * ROCKET_GAP, &"firework")
		i += 2


# --- Drawing --------------------------------------------------------------------------------

func _draw_art() -> void:
	_paint_set(_art)
	var order := actors.duplicate()
	order.sort_custom(func(a: Actor, b: Actor) -> bool: return a.position_at(time).y < b.position_at(time).y)
	for actor: Actor in order:
		_draw_actor(actor)
	_paint_front(_art)
	if rockets_from >= 0.0:
		_draw_rockets()


func _draw_actor(actor: Actor) -> void:
	var at := actor.position_at(time)
	var facing := actor.facing_at(time)
	var walking := not actor.walk_at(time).is_empty()
	var cheering := actor.cheer_from >= 0.0 and time >= actor.cheer_from
	_art.draw_set_transform(at, 0.0, Vector2(1.0, 0.3))
	_art.draw_circle(Vector2.ZERO, actor.art_scale * (5.0 if actor.art_scale > OFFICER_SCALE else 9.0), Color(0, 0, 0, 0.28))
	_art.draw_set_transform(Vector2.ZERO)
	if cheering and not GameArt.is_officer_sheet(actor.sprite):
		at.y -= absf(sin(time * 6.0 + actor.phase)) * HOP
	if actor.villager:
		_draw_villager(actor, at, facing, walking)
		return
	var stretch := Vector2(facing, 1.0) * actor.art_scale
	var lean := 0.0
	if time >= actor.bow.x and time < actor.bow.y:
		lean = 0.5 * sin((time - actor.bow.x) / (actor.bow.y - actor.bow.x) * PI)
	if time >= actor.kneel.x and time < actor.kneel.y:
		var down := clampf(minf(time - actor.kneel.x, actor.kneel.y - time) / 0.2, 0.0, 1.0)
		lean = 0.22 * down
		stretch.y *= 1.0 - 0.28 * down
	var pose := &"walk" if walking else &"cheer" if cheering else &"stand"
	var tints := actor.new_tints if actor.retint_at >= 0.0 and time >= actor.retint_at else actor.tints
	GameArt.draw_unit(_art, actor.sprite, at, lean * facing, stretch, pose,
			GameArt.anim_frame(actor.sprite, (time + actor.phase) * (WALK_FPS if walking else 3.0)), tints)


func _draw_villager(actor: Actor, at: Vector2, facing: float, walking: bool) -> void:
	var strip := GameArt.map_sprite(actor.sprite)
	if strip == null:
		return
	var frame := Vector2(strip.get_width() * 0.5, strip.get_height())
	var step := int((time + actor.phase) * WALK_FPS) % 2 if walking else 0
	_art.draw_set_transform(at, 0.0, Vector2(facing, 1.0) * actor.art_scale)
	_art.draw_texture_rect_region(strip, Rect2(Vector2(-frame.x * 0.5, -frame.y), frame), Rect2(Vector2(frame.x * step, 0), frame))
	_art.draw_set_transform(Vector2.ZERO)


## `texture` standing on `foot`; `stretch` around that point.
func put(c: CanvasItem, texture: Texture2D, foot: Vector2, art_scale: float, stretch := Vector2.ONE,
		tint := Color.WHITE) -> void:
	if texture == null:
		return
	var tall := texture.get_size() * art_scale * stretch
	c.draw_texture_rect(texture, Rect2(foot - Vector2(tall.x * 0.5, tall.y), tall), false, tint)


## A cloud of dust over `area` that swells and thins out again within `life` seconds.
func dust(c: CanvasItem, area: Rect2, age: float, life: float) -> void:
	if age < 0.0 or age > life:
		return
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var share := age / life
	var thick := sin(share * PI)
	for i in 170:
		var at := area.position + Vector2(luck.randf(), luck.randf()) * area.size
		at += Vector2((at.x - area.get_center().x) * 0.35, -18.0) * share
		var side := roundf(luck.randf_range(20.0, 48.0) * (0.5 + 0.5 * thick) / 4.0) * 4.0
		var gray := luck.randf_range(0.72, 0.92)
		c.draw_rect(Rect2((at - Vector2.ONE * side * 0.5).round(), Vector2.ONE * side),
				Color(gray, gray * 0.93, gray * 0.8, minf(1.0, thick * 1.5)))


func _draw_rockets() -> void:
	var newest := floori((time - rockets_from) / ROCKET_GAP)
	for i in range(maxi(0, newest - 3), newest + 1):
		var age := time - rockets_from - i * ROCKET_GAP
		if age > ROCKET_LIFE:
			continue
		var luck := RandomNumberGenerator.new()
		luck.seed = 31 + i
		var side := -1.0 if i % 2 == 0 else 1.0
		var middle := Vector2(side * luck.randf_range(150.0, half_width - 60.0), luck.randf_range(40.0, 130.0))
		var open := ease(clampf(age / 0.9, 0.0, 1.0), 0.35)
		for spark in 30:
			var way := Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(18.0, 62.0)
			_art.draw_rect(Rect2(middle + way * open + Vector2(0, 28.0 * age * age), Vector2.ONE * 5.0),
					Color(ROCKET_COLORS[i % ROCKET_COLORS.size()], 1.0 - age / ROCKET_LIFE))


## Words are drawn at screen size, so they stay sharp however large the stage is.
func _draw_words() -> void:
	var factor := _factor()
	var edge := HEIGHT * factor
	_words.draw_rect(Rect2(-size.x, 0, size.x * 2.0, 3.0), GOLD.darkened(0.3))
	_words.draw_rect(Rect2(-size.x, edge - 3.0, size.x * 2.0, 3.0), GOLD.darkened(0.3))
	for bubble in bubbles:
		if time >= bubble.at:
			_draw_bubble(bubble, factor)
	if time >= title_at and title != "":
		_text(title, Vector2(0, 34) * factor, roundi(27 * factor), GOLD, clampf((time - title_at) / 0.3, 0.0, 1.0))
		_text(line, Vector2(0, 55) * factor, roundi(14 * factor), UiPalette.ON_WOOD, clampf((time - title_at - 0.3) / 0.3, 0.0, 1.0))
	if is_finished():
		_text("Bấm để tiếp tục", Vector2(half_width - 70.0, HEIGHT - 9.0) * factor, roundi(12 * factor), UiPalette.ON_WOOD,
				0.65 + 0.35 * sin(time * 4.0))


func _text(text: String, middle: Vector2, font_size: int, color: Color, alpha: float) -> void:
	if text == "" or alpha <= 0.0:
		return
	var font := get_theme_default_font()
	var at := middle - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 0)
	_words.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(4, font_size / 3), Color(0.1, 0.05, 0.03, 0.9 * alpha))
	_words.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))


func _draw_bubble(bubble: Dictionary, factor: float) -> void:
	var font := get_theme_default_font()
	var font_size := roundi(13 * factor)
	var actor: Actor = bubble.actor
	var wide := minf(BUBBLE_WIDTH * factor, font.get_string_size(bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2.0)
	var words := font.get_multiline_string_size(bubble.text, HORIZONTAL_ALIGNMENT_CENTER, wide, font_size)
	var pad := Vector2(10, 7) * factor
	var box := Vector2(wide, words.y) + pad * 2.0
	var tip := (actor.position_at(time) - Vector2(0, actor.height() + 6.0)) * factor
	var limit := maxf(0.0, half_width * factor - box.x * 0.5 - 8.0)
	var middle := clampf(tip.x, -limit, limit)
	var pop := ease(clampf((time - bubble.at) / 0.15, 0.0, 1.0), 0.5)
	var rect := Rect2(middle - box.x * 0.5, tip.y - 8.0 * factor - box.y * pop, box.x, box.y * pop)
	_words.draw_rect(rect.grow(2.0), Color(0.23, 0.14, 0.08))
	_words.draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, -9) * factor, tip + Vector2(8, -9) * factor, tip]), Color(0.23, 0.14, 0.08))
	_words.draw_rect(rect, Color(0.99, 0.95, 0.84))
	_words.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -9) * factor, tip + Vector2(5, -9) * factor, tip + Vector2(0, -3) * factor]), Color(0.99, 0.95, 0.84))
	if pop >= 1.0:
		_words.draw_multiline_string(font, rect.position + pad + Vector2(0, font.get_ascent(font_size)), bubble.text,
				HORIZONTAL_ALIGNMENT_CENTER, wide, font_size, -1, Color(0.2, 0.12, 0.07))

class_name DuelStage
extends Control
## The field of a duel (GDD §57): the two fighters large, both armies watching behind them, the
## effects (DuelFx) and the camera; then the black-and-white end. It only shows: DuelScreen tells
## everyone where to go. Stage units: 0 = the middle of the field and the ground, y up is negative.

const VIEW := Vector2(1280, 720)
const SPRITE := 5.0
const CROWD_SPRITE := 3.0
const CROWD_STEP := 62.0
const CROWD_FROM := 90.0
const CROWD_COUNT := 13
const STATE_FPS: Dictionary[StringName, float] = {&"stand": 2.0, &"walk": 10.0, &"cheer": 5.0, &"guard": 3.0, &"last": 10.0}
const GHOST_TIME := 0.32
const RUNAWAY_SPEED := 620.0
const PAPER := Color(0.97, 0.955, 0.92)
const INK := Color(0.05, 0.045, 0.05)
const VERMILION := Color(0.72, 0.13, 0.09)
const GREY_INK := Color(0.36, 0.35, 0.35)
const STAMP_TIME := 0.16
const CAVE := Color(0.1, 0.09, 0.12)

class Fighter:
	var x := 0.0
	## Height above the ground.
	var lift := 0.0
	var facing := 1.0
	var tilt := 0.0
	var mounted := true
	var riding: StringName
	var on_foot: StringName
	var tints := {}
	var stars := 1
	var pose := &"stand"
	## A frame of the pose to hold, or -1 to play it.
	var frame := -1
	var flash := 0.0
	var glow := 0.0
	var sway := 0.0
	var alpha := 1.0

	func sprite() -> StringName:
		return riding if mounted else on_foot

var fighters: Array[Fighter] = [Fighter.new(), Fighter.new()]
var terrain: int = BattleField.Terrain.PLAIN
var weather: int = BattleField.Weather.SUNNY
var dungeon := false
var camera := Vector2(0.0, 1.0)
## The ground's height on the screen, 0–1.
var ground := 0.64
## Which army cheers (Duel.NOBODY: neither).
var cheering := Duel.NOBODY
var dim := 0.0
var white := 0.0
## The end in black and white (begin_ink).
var ink := false
var ink_cut := -1.0
var ink_crowd := false
var ink_won := true
var ink_winner := Duel.OURS
var stamps := [-1.0, -1.0]
var clock := 0.0
var _colors: Array[Color] = [Color.WHITE, Color.WHITE]
var _crowd: Array[StringName] = [&"spearman", &"swordsman"]
var _effects: Array[DuelFx.Effect] = []
var _ghosts: Array[Dictionary] = []
var _horses: Array[Dictionary] = []
var _words: Array[Dictionary] = []
## {"object", "property", "from", "to", "age", "time", "curve"}.
var _moves: Array[Dictionary] = []
var _shake := 0.0


func setup(sides: Array[BattleSide], foe_crowd: StringName) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crowd[1] = foe_crowd
	for i in 2:
		var side := sides[i]
		var fighter := fighters[i]
		_colors[i] = side.color
		fighter.riding = GameArt.officer_sprite(&"general", side.general_look, side.general_weapon, side.general_stars)
		fighter.on_foot = GameArt.foot_sprite(side.general_look, side.general_weapon, side.general_stars)
		fighter.tints = GameArt.unit_tints(side.color, side.general_look)
		fighter.stars = side.general_stars
		fighter.facing = 1.0 if i == 0 else -1.0
		fighter.x = -fighter.facing * 900.0


# --- What DuelScreen asks for -------------------------------------------------------------

## Moves `property` of a fighter (or of the stage itself) to `to` over `time` seconds.
func glide(object: Object, property: StringName, to: Variant, time: float, curve: float = 1.0) -> void:
	_moves = _moves.filter(func(move: Dictionary) -> bool: return move.object != object or move.property != property)
	if time <= 0.0:
		object.set(property, to)
		return
	_moves.append({"object": object, "property": property, "from": object.get(property), "to": to, "age": 0.0, "time": time,
			"curve": curve})


func pose(fighter: Fighter, state: StringName, frame: int = -1) -> void:
	fighter.pose = state
	fighter.frame = frame


func shake(amount: float) -> void:
	if GameSettings.screen_shake():
		_shake = maxf(_shake, amount)


func add(effect: DuelFx.Effect) -> void:
	_effects.append(effect)


func burst(kind: StringName, at: Vector2, count: int, dir: float, power: float, color: Color = DuelFx.WHITE) -> void:
	_effects.append_array(DuelFx.burst(kind, at, count, dir, power, color))


## Leaves a fading image of the fighter where they stand now.
func ghost(fighter: Fighter) -> void:
	_ghosts.append({"x": fighter.x, "lift": fighter.lift, "sprite": fighter.sprite(), "pose": fighter.pose,
			"frame": maxi(0, fighter.frame), "facing": fighter.facing, "tints": fighter.tints, "age": 0.0})


## The horse runs off the field `way` (±1) without its rider.
func loose_horse(fighter: Fighter, way: float) -> void:
	_horses.append({"x": fighter.x, "way": way, "sprite": fighter.riding, "tints": fighter.tints, "age": 0.0})
	fighter.mounted = false


func say(text: String, fighter: Fighter, color: Color) -> void:
	_words.append({"text": text, "x": fighter.x, "y": -222.0, "color": color, "age": 0.0})


## The end: only paper, two shadows and the armies.
func begin_ink(winner: int) -> void:
	ink = true
	ink_winner = winner
	ink_won = winner == Duel.OURS
	_effects.clear()
	_ghosts.clear()
	_horses.clear()
	_words.clear()
	_moves.clear()
	_shake = 0.0
	dim = 0.0
	camera = Vector2(0.0, 1.4)
	ground = 0.7
	for i in 2:
		var fighter := fighters[i]
		fighter.x = -215.0 if i == 0 else 215.0
		fighter.facing = 1.0 if i == 0 else -1.0
		fighter.lift = 0.0
		fighter.tilt = 0.0
		fighter.flash = 0.0
		fighter.glow = 0.0
		fighter.sway = 0.0
		fighter.mounted = false
		pose(fighter, &"attack", 1)


func advance(delta: float) -> void:
	clock += delta
	for move in _moves:
		move.age += delta
		var share := clampf(move.age / move.time, 0.0, 1.0)
		move.object.set(move.property, lerp(move.from, move.to, ease(share, move.curve)))
	_moves = _moves.filter(func(move: Dictionary) -> bool: return move.age < move.time)
	for effect in _effects:
		DuelFx.advance(effect, delta)
	_effects = _effects.filter(func(effect: DuelFx.Effect) -> bool: return effect.age < effect.life)
	for list: Array in [_ghosts, _horses, _words]:
		for entry: Dictionary in list:
			entry.age += delta
	for horse in _horses:
		horse.x += horse.way * RUNAWAY_SPEED * delta
	_ghosts = _ghosts.filter(func(entry: Dictionary) -> bool: return entry.age < GHOST_TIME)
	_horses = _horses.filter(func(entry: Dictionary) -> bool: return entry.age < 2.5)
	_words = _words.filter(func(entry: Dictionary) -> bool: return entry.age < 1.1)
	for fighter in fighters:
		fighter.flash = maxf(0.0, fighter.flash - delta * 5.0)
	white = maxf(0.0, white - delta * 4.0)
	for i in 2:
		if stamps[i] >= 0.0:
			stamps[i] += delta


## The shake fades in real time, through the held frames too.
func settle(real_delta: float) -> void:
	_shake = move_toward(_shake, 0.0, real_delta * 34.0)
	queue_redraw()


# --- Drawing ------------------------------------------------------------------------------

func _unit() -> float:
	return minf(size.x / VIEW.x, size.y / VIEW.y) * camera.y


func _spot(x: float, y: float) -> Vector2:
	var jolt := Vector2(sin(Time.get_ticks_msec() * 0.071), cos(Time.get_ticks_msec() * 0.093)) * _shake
	return Vector2(size.x * 0.5 + (x - camera.x) * _unit(), size.y * ground + y * _unit()) + jolt


func _draw() -> void:
	if ink:
		_draw_ink()
		return
	_draw_field()
	_draw_crowd()
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.06, dim))
	var s := _unit()
	for effect in _effects:
		if DuelFx.is_low(effect):
			DuelFx.draw(self, effect, _spot(effect.at.x, effect.at.y), s)
	for horse in _horses:
		var beat := GameArt.anim_frame(horse.sprite, horse.age * STATE_FPS[&"last"])
		GameArt.draw_unit(self, horse.sprite, _spot(horse.x, -6.0), 0.0, Vector2(horse.way, 1.0) * SPRITE * s, &"last", beat, horse.tints)
	for entry in _ghosts:
		GameArt.draw_unit(self, entry.sprite, _spot(entry.x, -entry.lift), 0.0, Vector2(entry.facing, 1.0) * SPRITE * s, entry.pose,
				entry.frame, entry.tints, 0.0, 0.4 * (1.0 - entry.age / GHOST_TIME))
	# The foe rides a little further away.
	for i in [1, 0]:
		_draw_fighter(fighters[i], -10.0 if i == 1 else 8.0, s)
	for effect in _effects:
		if not DuelFx.is_low(effect):
			DuelFx.draw(self, effect, _spot(effect.at.x, effect.at.y), s)
	if not dungeon:
		WeatherDraw.draw(self, Rect2(Vector2.ZERO, size), weather, clock, clock, size.y * ground - 90.0, -1.0)
	_draw_words(s)
	if white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 0.96, minf(1.0, white)))


func _draw_fighter(fighter: Fighter, lane: float, s: float) -> void:
	var sprite := fighter.sprite()
	var foot := _spot(fighter.x + fighter.sway, lane)
	var wide := GameArt.figure_size(sprite).x * SPRITE * s * 0.42 * (1.0 - minf(0.5, fighter.lift / 500.0))
	draw_set_transform(foot, 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, wide, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	foot.y -= fighter.lift * s
	if fighter.glow > 0.0:
		var middle := foot - Vector2(0, 100.0 * s)
		for ring in 5:
			draw_circle(middle, (70.0 + ring * 24.0 + 8.0 * sin(clock * 20.0 + ring)) * s, Color(1.0, 0.78, 0.3, 0.11 * fighter.glow))
		for i in 14:
			var rise := fposmod(clock * 1.7 + i * 0.137, 1.0)
			var spark := foot + Vector2(sin(i * 2.4) * 95.0, -rise * 240.0) * s
			draw_rect(Rect2(spark, Vector2(5, 16) * s), Color(1.0, 0.86, 0.45, (1.0 - rise) * fighter.glow))
	GameArt.draw_aura(self, sprite, foot, SPRITE * s, fighter.stars, clock)
	var shown := fighter.frame if fighter.frame >= 0 else GameArt.anim_frame(sprite, clock * STATE_FPS.get(fighter.pose, 2.0))
	GameArt.draw_unit(self, sprite, foot, fighter.tilt, Vector2(fighter.facing, 1.0) * SPRITE * s, fighter.pose, shown,
			fighter.tints, 0.0, fighter.alpha)
	if fighter.flash > 0.0:  # struck: a hot shape over the sprite
		var hot := fighter.tints.duplicate()
		for layer: String in hot:
			hot[layer] = Color(4.0, 3.2, 3.0)
		GameArt.draw_unit(self, sprite, foot, fighter.tilt, Vector2(fighter.facing, 1.0) * SPRITE * s, fighter.pose, shown, hot, 0.0,
				minf(1.0, fighter.flash))
	GameArt.draw_aura_sparks(self, sprite, foot, SPRITE * s, fighter.stars, clock)


func _draw_field() -> void:
	var line := size.y * ground - 78.0 * _unit()
	if dungeon:
		draw_rect(Rect2(Vector2.ZERO, size), CAVE)
		_tiles(GameArt.battle(&"dungeon_wall"), Rect2(0, 0, size.x, line), 4.0, 0.5)
		_tiles(GameArt.battle(&"dungeon_ground"), Rect2(0, line, size.x, size.y - line), 4.0, 1.0)
		var torch := GameArt.battle(&"dungeon_torch")
		if torch != null:
			var flame := Vector2(torch.get_size().x / ExpeditionView.TORCH_FRAMES, torch.get_size().y)
			for i in 5:
				var at := Vector2(size.x * 0.5 + ((i - 2) * 300.0 - camera.x * 0.5) * _unit(), line * 0.5)
				for ring in 6:
					draw_circle(at, (40.0 + ring * 26.0) * _unit(), Color(1.0, 0.65, 0.3, 0.045))
				draw_texture_rect_region(torch, Rect2(at - flame * 2.0, flame * 4.0),
						Rect2(Vector2((int(clock * 8.0) + i) % ExpeditionView.TORCH_FRAMES * flame.x, 0), flame))
		return
	var grey := 0.6 if weather in BattleView.GREY_WEATHERS else 0.0
	for i in 8:
		draw_rect(Rect2(0, line * i / 8.0, size.x, line / 8.0 + 1.0),
				BattleView.SKY_TOP_COLOR.lerp(BattleView.SKY_HORIZON_COLOR, i / 7.0).lerp(BattleView.GREY_SKY, grey))
	var cloud := GameArt.battle(&"cloud")
	if cloud != null:
		for i in 4:
			var x := fposmod(i * size.x / 4.0 + clock * (7.0 + i * 2.0) - camera.x * 0.15, size.x + 160.0) - 130.0
			draw_texture_rect(cloud, Rect2(Vector2(x, line * (0.16 + 0.13 * (i % 3))), cloud.get_size() * 5.0), false, Color(1, 1, 1, 0.9))
	var mountains := GameArt.battle(&"mountains")
	if mountains != null:
		var tall := mountains.get_size().y * 5.0 * _unit()
		_tiles(mountains, Rect2(0, line - tall, size.x, tall), 5.0 * _unit(), 0.3)
	_tiles(GameArt.battle(&"ground_forest" if terrain == BattleField.Terrain.FOREST else &"ground"), Rect2(0, line, size.x, size.y - line),
			3.0 * _unit(), 1.0)
	if weather == BattleField.Weather.SNOW:
		draw_rect(Rect2(0, line, size.x, size.y - line), BattleView.SNOW_GROUND)
	if terrain == BattleField.Terrain.FOREST:
		var tree := GameArt.battle(&"pine")
		for i in 15:
			var at := Vector2(size.x * 0.5 + ((i - 7) * 118.0 - camera.x * 0.6) * _unit(), line + 6.0)
			var room := tree.get_size() * (4.0 + i % 3) * _unit()
			draw_texture_rect(tree, Rect2(at - room * Vector2(0.5, 1.0), room), false, Color(0.82, 0.88, 0.85))


## `texture` repeated over `area`, moving with `pace` of the camera.
func _tiles(texture: Texture2D, area: Rect2, tile_scale: float, pace: float) -> void:
	if texture == null:
		return
	var shift := fposmod(camera.x * pace * _unit(), texture.get_size().x * tile_scale)
	draw_set_transform(area.position - Vector2(shift, 0), 0.0, Vector2.ONE * tile_scale)
	draw_texture_rect(texture, Rect2(0, 0, (area.size.x + shift) / tile_scale + 1.0, area.size.y / tile_scale), true)
	draw_set_transform(Vector2.ZERO)


## Both armies in two rows behind the fighters, banners over them; the side doing well jumps.
func _draw_crowd() -> void:
	var s := _unit() * 0.86
	var base := size.y * ground - 44.0 * _unit()
	for side in 2:
		var way := -1.0 if side == 0 else 1.0
		var tints := GameArt.unit_tints(_colors[side])
		var glad := cheering == side
		for row in 2:
			for i in CROWD_COUNT:
				var x := size.x * 0.5 + (way * (CROWD_FROM + (i + row * 0.5) * CROWD_STEP) - camera.x * 0.85) * s
				if x < -60.0 or x > size.x + 60.0:
					continue
				var hop := maxf(0.0, sin(clock * 9.0 + i * 1.9 + row)) * 13.0 * s if glad else 0.0
				var foot := Vector2(x, base - (1 - row) * 25.0 * s - hop)
				if i % 5 == 2 and row == 0:
					_draw_banner(foot, way, _colors[side], s, i)
				GameArt.draw_unit(self, _crowd[side], foot, 0.0, Vector2(-way, 1.0) * CROWD_SPRITE * s,
						&"cheer" if glad else &"stand", GameArt.anim_frame(_crowd[side], clock * (5.0 if glad else 1.6) + i * 0.37), tints, 0.12)


func _draw_banner(foot: Vector2, way: float, color: Color, s: float, salt: int) -> void:
	var top := foot - Vector2(0, 118.0 * s)
	draw_rect(Rect2(top, Vector2(4.0, 118.0) * s), INK if ink else Color(0.28, 0.18, 0.1))
	for i in 7:
		var wave := sin(clock * 5.0 - i * 0.8 + salt) * 3.0 * s
		draw_rect(Rect2(top + Vector2(way * (i + 0.5) * 6.0 * s - 3.0 * s, wave + 3.0 * s), Vector2(6.5, 40.0 - i * 2.0) * s),
				color if i % 6 != 5 else color.darkened(0.3))


func _draw_words(s: float) -> void:
	var font := get_theme_default_font()
	for word in _words:
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - word.age * 9.0)
		var font_size := roundi(38.0 * s * pop)
		var wide := font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := _spot(word.x, word.y - word.age * 26.0) - Vector2(wide * 0.5, 0)
		var alpha := minf(1.0, (1.1 - word.age) * 4.0)
		draw_string_outline(font, at, word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 12, Color(0.1, 0.05, 0.03, alpha))
		draw_string(font, at, word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(word.color, alpha))


# --- The end in black and white -----------------------------------------------------------

## How far a fallen general sinks into the stroke of the ground.
const FALLEN_SINK := 11.0


func _draw_ink() -> void:
	var s := _unit()
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var line := size.y * ground
	_draw_ink_hills(line)
	if ink_cut >= 0.0:
		_draw_ink_swash(line, s)
	# The ground is one wide dry brush stroke.
	for i in 46:
		var x := size.x * i / 46.0
		var rough := 5.0 * sin(i * 1.7) + 3.0 * sin(i * 4.1)
		draw_rect(Rect2(x, line - 4.0 + rough * 0.3, size.x / 46.0 + 1.0, (16.0 + rough) * s), INK)
	for entry in _ghosts:
		GameArt.draw_unit(self, entry.sprite, _spot(entry.x, 0.0), 0.0, Vector2(entry.facing, 1.0) * SPRITE * 1.15 * s, entry.pose,
				entry.frame, entry.tints, 1.0, 0.35 * (1.0 - entry.age / GHOST_TIME))
	for fighter in fighters:
		var shown := fighter.frame if fighter.frame >= 0 else GameArt.anim_frame(fighter.on_foot, clock * STATE_FPS.get(fighter.pose, 2.0))
		if fighter.pose == &"last":
			shown = mini(3, shown) if fighter.frame < 0 else fighter.frame
		var sunk := FALLEN_SINK if fighter.pose == &"fall" else 0.0  # lying on the stroke, not above it
		GameArt.draw_unit(self, fighter.on_foot, _spot(fighter.x, sunk - fighter.lift), fighter.tilt, Vector2(fighter.facing, 1.0) * SPRITE * 1.15 * s,
				fighter.pose, shown, fighter.tints, 1.0)
	if ink_cut >= 0.0:
		var since := clock - ink_cut
		var fade := clampf(1.3 - since, 0.0, 1.0)
		if fade > 0.0:  # the cut itself, right across the paper
			var middle := _spot(0.0, -95.0 * 1.15)
			var way := Vector2(1.0, -0.16).normalized()
			var reach := size.x * 0.62 * minf(1.0, since * 14.0)
			var thick := way.orthogonal() * (9.0 * fade + 1.0) * s
			draw_colored_polygon(PackedVector2Array([middle - way * reach, middle + thick, middle + way * reach, middle - thick]),
					Color(VERMILION if since > 0.07 else INK, fade))
	for effect in _effects:
		DuelFx.draw(self, effect, _spot(effect.at.x, effect.at.y), s)
	if ink_crowd:
		_draw_ink_crowd(s)
	_draw_stamps(s)
	if white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, minf(1.0, white)))


## Far hills in two washes of thin ink.
func _draw_ink_hills(line: float) -> void:
	for layer in 2:
		var top := PackedVector2Array([Vector2(0.0, line)])
		for i in 65:
			var x := i / 64.0
			var high := 0.5 + 0.3 * sin(x * (7.0 + layer * 4.0) + 1.3 + layer * 2.2) + 0.2 * sin(x * (17.0 + layer * 5.0) + layer)
			top.append(Vector2(size.x * x, line - size.y * (0.34 - layer * 0.15) * high))
		top.append(Vector2(size.x, line))
		draw_colored_polygon(top, Color(INK, 0.05 + layer * 0.04))


## The cut stays behind them as torn strokes of a broad brush: vermilion for a win, grey for a loss.
func _draw_ink_swash(line: float, s: float) -> void:
	var open := minf(1.0, (clock - ink_cut) * 6.0)
	var way := Vector2(1.0, -0.16).normalized()
	var middle := Vector2(size.x * 0.5, line - 105.0 * s)
	var color := Color(VERMILION if ink_won else GREY_INK, 0.9 if ink_won else 0.4)
	for i in 15:
		var across := (i - 7) / 7.0
		var reach := size.x * (0.3 - 0.13 * across * across + 0.035 * sin(i * 2.9)) * open
		var shift := way * size.x * 0.03 * sin(i * 5.3)
		var from := middle + way.orthogonal() * across * 52.0 * s + shift
		draw_line(from - way * reach, from + way * reach, color, (5.0 + 3.6 * absf(sin(i * 1.9))) * s)


## Shadows of both armies along the bottom: the winner's jump with their weapons up.
func _draw_ink_crowd(s: float) -> void:
	s /= camera.y
	for side in 2:
		var way := -1.0 if side == 0 else 1.0
		var glad := side == ink_winner
		for i in 9:
			var hop := maxf(0.0, sin(clock * 8.0 + i * 2.1)) * 30.0 * s if glad else -26.0 * s
			var foot := Vector2(size.x * 0.5 + way * (40.0 + i * 74.0) * s, size.y + 4.0 * s - hop)
			if i % 4 == 2 and glad:
				_draw_banner(foot - Vector2(0, 55.0 * s), way, INK, s, i)
			GameArt.draw_unit(self, _crowd[side], foot, 0.0, Vector2(-way, 1.0) * SPRITE * 1.25 * s, &"cheer" if glad else &"stand",
					GameArt.anim_frame(_crowd[side], clock * (5.0 if glad else 0.0) + i * 0.4), GameArt.unit_tints(INK), 1.0)


func _draw_stamps(s: float) -> void:
	s /= camera.y
	var names: Array = [&"nom_chien", &"nom_thang"] if ink_won else [&"nom_bai", &"nom_tran"]
	var words: Array = ["Chiến", "Thắng"] if ink_won else ["Bại", "Trận"]
	var color := VERMILION if ink_won else GREY_INK
	var font := get_theme_default_font()
	for i in 2:
		if stamps[i] < 0.0:
			continue
		var share := clampf(stamps[i] / STAMP_TIME, 0.0, 1.0)
		var side := 208.0 * s * lerpf(2.6, 1.0, ease(share, 0.5))
		var at := Vector2(size.x * (0.14 if i == 0 else 0.86), size.y * 0.27)
		var texture := GameArt.duel(names[i])
		if texture != null:
			draw_texture_rect(texture, Rect2(at - Vector2.ONE * side * 0.5 + Vector2(5, 6) * s, Vector2.ONE * side), false, Color(INK, 0.22 * share))
			draw_texture_rect(texture, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(color, share))
		if share >= 1.0:
			var font_size := roundi(34.0 * s)
			var wide := font.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(font, at + Vector2(-wide * 0.5, 146.0 * s), words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)

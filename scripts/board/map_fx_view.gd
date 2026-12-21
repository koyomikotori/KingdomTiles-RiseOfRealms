class_name MapFxView
extends Node2D
## Draws MapFx (GDD §48a, M22a) over the BoardView it is a child of: fireworks, floating yields and
## land falling into place. Hidden, and nothing starts, while the map effects setting is off.
## The kingdom scene prepares a turn's effects with `prepare` and lets them go with `play` once every
## report, battle and event of the turn start is closed.

const FONT_SIZE := 16
const GAIN_FONT_SIZE := 14
const ICON_SIZE := 16.0
const TITLE_COLOR := Color("ffe27a")
const GAIN_COLOR := Color("ffffff")
const OUTLINE := Color(0.12, 0.07, 0.04, 0.95)
const DUST_COLOR := Color(0.87, 0.79, 0.62)
## Texts keep about the same size on screen however far the map is zoomed out or in.
const TEXT_SCALE := Vector2(0.45, 1.4)
const LAUNCH_DB := -16.0
const BURST_DB := -9.0
const COLLECT_DB := -8.0
const MATCH_DB := -7.0
## Many rockets at once still make only one bang per this many seconds.
const BANG_GAP := 0.14

var fx := MapFx.new()
var _state: KingdomState
var _board_view: BoardView
var _completed: Array = []
var _gains: Array[Dictionary] = []
var _bang_wait := 0.0
## Something was drawn last frame.
var _drawn := false


func setup(state: KingdomState, board_view: BoardView) -> void:
	_state = state
	_board_view = board_view
	z_index = 2
	state.board.resized.connect(_on_resized)


## Keeps this turn's finished buildings and production for `play`, and ends what still runs.
func prepare(completed: Array, gains: Array[Dictionary]) -> void:
	fx.clear()
	_completed = completed
	_gains = gains


## Lets the prepared effects go (once).
func play() -> void:
	if visible and _state != null:
		fx.celebrate(_state.board, MapFx.celebrations(_state.board, _completed))
		# Land lost in the turn's battle makes nothing to show.
		fx.show_gains(_state.board, _gains.filter(func(entry: Dictionary) -> bool:
			var cell := _state.board.get_cell(entry.origin)
			return cell != null and cell.has_building()))
	_completed = []
	_gains = []


func drop_land(coords: Array[Vector2i]) -> void:
	if visible:
		fx.drop(_state.board, coords)


func show_match(reward: LandMatch.Reward) -> void:
	if visible:
		fx.show_match(reward)


func show_find(coord: Vector2i, amounts: Dictionary) -> void:
	if visible:
		fx.show_find(coord, amounts)


func _on_resized(shift: Vector2i) -> void:
	fx.shift(shift)
	for entry in _gains:
		entry.origin += shift
	_completed = _completed.map(func(entry: Dictionary) -> Dictionary:
		var moved := entry.duplicate()
		if moved.has("origin"):
			moved.origin += shift
		return moved)


func _process(delta: float) -> void:
	if _state == null:
		return
	if not visible:
		fx.clear()
	var active := fx.is_active()
	if active:
		fx.update(delta)
	# Once more after the end: effects cut short by a new turn must not stay painted.
	if active or _drawn:
		queue_redraw()
	_drawn = active
	_board_view.set_falling(fx.falling_cells())
	for origin in fx.popped:
		_board_view.pop(origin)
	fx.popped.clear()
	_bang_wait -= delta
	for id in fx.sounds:
		if id == &"collect":
			Sfx.play(id, COLLECT_DB)
		elif id.begins_with("match_"):
			Sfx.play(id, MATCH_DB, 0.0)
		elif id == &"firework_up":
			Sfx.play(id, LAUNCH_DB, 0.15)
		elif _bang_wait <= 0.0:
			_bang_wait = BANG_GAP
			Sfx.play(id, BURST_DB, 0.15)
	fx.sounds.clear()


func _draw() -> void:
	var text_scale := clampf(1.0 / get_global_transform_with_canvas().get_scale().x, TEXT_SCALE.x, TEXT_SCALE.y)
	# Zoomed out, the fireworks' pixels grow so they still catch the eye.
	var dot := maxf(1.0, text_scale)
	for piece in fx.drops:
		_draw_drop(piece)
	for puff in fx.puffs:
		var t := puff.age / MapFx.PUFF_LIFE
		_square(puff.pos, 4.0 + 4.0 * t, Color(DUST_COLOR, 0.8 * (1.0 - t)))
	for rocket in fx.rockets:
		var at := rocket.pos()
		_square(at, 5.0 * dot, rocket.color)
		_square(at.lerp(rocket.from, 0.12), 3.0, Color(1.0, 0.85, 0.5, 0.7))
		_square(at.lerp(rocket.from, 0.22), 2.0, Color(1.0, 0.75, 0.4, 0.4))
	for spark in fx.sparks:
		var left := 1.0 - spark.age / spark.life
		_square(spark.pos - spark.velocity * 0.05, 2.0 * dot, Color(spark.color, left * 0.5))
		_square(spark.pos, (5.0 if left > 0.45 else 3.0) * dot, Color(spark.color, minf(1.0, left * 2.0)))
	for gain in fx.gains:
		_draw_gain(gain, text_scale)
	for show in fx.shows:
		if show.age >= 0.0:
			_draw_title(show, text_scale)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _square(at: Vector2, size: float, color: Color) -> void:
	draw_rect(Rect2((at - Vector2.ONE * size * 0.5).round(), Vector2.ONE * size), color)


func _draw_drop(piece: MapFx.Drop) -> void:
	if piece.age < 0.0:
		return
	var rect := Rect2(BoardView.cell_to_local(piece.coord), Vector2.ONE * BoardView.TILE_SIZE)
	var height := piece.height()
	draw_rect(rect.grow(-height * 0.3), Color(0, 0, 0, 0.3))
	rect.position.y -= height
	BoardView.draw_terrain(self, rect, piece.terrain_id)


func _draw_title(show: MapFx.Show, text_scale: float) -> void:
	var font := ThemeDB.fallback_font
	var fade := clampf((MapFx.SHOW_TIME - show.age) / 0.6, 0.0, 1.0)
	# The text springs up, then bobs a little.
	var grow := minf(1.0, show.age / 0.18) * (1.0 + 0.25 * maxf(0.0, 1.0 - show.age / 0.4))
	var size := roundi(FONT_SIZE * (MapFx.BIG if show.big else 1.0) * 0.9)
	var width := font.get_string_size(show.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# The castle's larger words stand above those of the homes beside it.
	var lift := 2.0 + (18.0 * text_scale if show.big else 0.0)
	draw_set_transform(show.top() + Vector2(0, sin(show.age * 4.0) * 2.0 - lift), 0.0, Vector2.ONE * text_scale * grow)
	draw_string_outline(font, Vector2(-width * 0.5, 0), show.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(OUTLINE, fade))
	draw_string(font, Vector2(-width * 0.5, 0), show.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(TITLE_COLOR, fade))


func _draw_gain(gain: MapFx.Gain, text_scale: float) -> void:
	if gain.age < 0.0:
		return
	var font := ThemeDB.fallback_font
	var t := gain.age / MapFx.GAIN_TIME
	var fade := clampf((1.0 - t) * 3.0, 0.0, 1.0)
	var text := "+%d" % gain.amount
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, GAIN_FONT_SIZE).x
	var at := BoardView.cell_to_local(gain.origin) + Vector2(gain.cells.x * BoardView.TILE_SIZE * 0.5, 22.0)
	at.y -= MapFx.GAIN_RISE * (1.0 - (1.0 - t) * (1.0 - t)) + gain.row * (ICON_SIZE + 1.0) * text_scale
	draw_set_transform(at, 0.0, Vector2.ONE * text_scale)
	var left := -(ICON_SIZE + 2.0 + width) * 0.5
	var icon := GameArt.icon(gain.resource_id)
	if icon != null:
		draw_texture_rect(icon, Rect2(Vector2(left, -ICON_SIZE + 3.0), Vector2.ONE * ICON_SIZE), false, Color(1, 1, 1, fade))
	var pen := Vector2(left + ICON_SIZE + 2.0, 0)
	draw_string_outline(font, pen, text, HORIZONTAL_ALIGNMENT_LEFT, -1, GAIN_FONT_SIZE, 5, Color(OUTLINE, fade))
	draw_string(font, pen, text, HORIZONTAL_ALIGNMENT_LEFT, -1, GAIN_FONT_SIZE, Color(GAIN_COLOR, fade))

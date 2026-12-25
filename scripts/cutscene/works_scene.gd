class_name WorksScene
extends Cutscene
## A wonder opened, or the castle grown (M28c): the building in the middle of its landscape, hidden
## in dust for a moment, then the people run up cheering under fireworks.

const FOOT := 262.0
const CASTLE_ROOM := 3.0
const GROUND := 215.0
## The landscape behind each wonder, after the land it is built on.
const LANDS: Dictionary[StringName, StringName] = {&"great_dike": &"lake", &"great_wall": &"hill",
		&"grand_temple": &"forest", &"arsenal": &"grass", &"world_pavilion": &"grass"}
const RULER_LINES: Dictionary[StringName, String] = {
		&"great_dike": "Từ nay nước dữ hoá nước lành!",
		&"great_wall": "Giặc phương nào dám vượt ải này?",
		&"grand_temple": "Cầu cho trăm họ an lạc.",
		&"arsenal": "Gươm giáo đã đủ, quân ta sợ gì ai!",
		&"world_pavilion": "Rồi thiên hạ sẽ về một mối."}

var _state: KingdomState
## The wonder, or null for the castle.
var _wonder: BuildingData
var _level := 1
var _land := &"grass"
## The dust starts, and the new building stands behind it.
var _dust_at := 1.7
var _swap_at := 2.1


static func of_wonder(state: KingdomState, wonder: BuildingData) -> WorksScene:
	var scene := WorksScene.new()
	scene._state = state
	scene._wonder = wonder
	scene._land = LANDS.get(wonder.building_id, &"grass")
	return scene


static func of_castle(state: KingdomState, level: int) -> WorksScene:
	var scene := WorksScene.new()
	scene._state = state
	scene._level = level
	return scene


## The scenes this turn's finished works deserve: the castle first, then the wonders.
## `completed`: the report's entries (KingdomState._advance_construction).
static func of_report(state: KingdomState, completed: Array) -> Array[WorksScene]:
	var scenes: Array[WorksScene] = []
	for entry: Dictionary in completed:
		if is_castle(entry):
			scenes.push_front(of_castle(state, entry.level))
		elif is_wonder(state.board, entry):
			scenes.append(of_wonder(state, state.buildings[state.board.get_cell(entry.origin).building_id]))
	return scenes


static func is_castle(entry: Dictionary) -> bool:
	return not entry.has("origin")


static func is_wonder(board: BoardData, entry: Dictionary) -> bool:
	if not entry.has("origin") or entry.upgrade:
		return false
	var cell := board.get_cell(entry.origin)
	return cell != null and BuildingData.WONDER_IDS.has(cell.building_id)


func _compose() -> void:
	var color := _state.player_color
	if _wonder == null:
		length = 5.0
		_dust_at = 1.0
		_swap_at = 1.4
		title = "Thành chính cấp %d" % _level
		title_at = 2.2
		cue(0.2, &"build")
		cue(0.8, &"build")
		cue(_swap_at, &"upgrade")
		add_crowd(color, 1.7, 3.3, 130.0)
		say(actors[actors.size() / 2], "Thành ta to thật!", 3.6)
		start_rockets(2.8)
		return
	length = 7.0
	title = _wonder.display_name
	line = " · ".join(_wonder.effect_lines(1))
	title_at = 4.2
	for x: float in [-128.0, -108.0, 108.0, 128.0]:
		var worker := add_villager(Vector2(x, FOOT + 6.0 + absf(x) * 0.05))
		worker.cheer_from = _swap_at + 0.5
	for i in 3:
		cue(0.3 + i * 0.5, &"build")
	cue(_swap_at, &"reveal")
	add_crowd(color, 2.6, 4.1, 175.0)
	# The ruler in front, up to two officers beside them.
	var guests: Array[Officer] = best_officers(_state, 2)
	if _state.ruler != null:
		guests.push_front(_state.ruler)
	var spots: Array[float] = [-140.0, 140.0, -205.0]
	for i in guests.size():
		var guest := add_officer(guests[i], color, Vector2(-half_width - 60.0 - 45.0 * i, 318.0),
				RULER_SCALE if guests[i] == _state.ruler else OFFICER_SCALE)
		guest.walk_to(Vector2(spots[i], 318.0 if i == 0 else 312.0), 2.5, 1.7)
		guest.facing = 1.0 if spots[i] <= 0.0 else -1.0
		if i > 0:
			guest.cheer_from = 4.3
	if _state.ruler != null:
		say(actors[actors.size() - guests.size()], RULER_LINES.get(_wonder.building_id, ""), 5.0)
	start_rockets(4.0)


func _paint_set(c: CanvasItem) -> void:
	_paint_land(c)
	if _wonder == null:
		var shake := roundf(sin(time * 55.0) * 3.0) if time < _swap_at else 0.0
		var texture := GameArt.castle(_level - 1 if time < _swap_at else _level, _state.player_color)
		var art_scale := 4.0 if time < _swap_at else 5.5
		# The castle's picture keeps CASTLE_ROOM empty pixels under its wall.
		put(c, texture, Vector2(shake, FOOT + CASTLE_ROOM * art_scale), art_scale, _landing())
	elif time < _swap_at:
		_paint_site(c)
	else:
		put(c, GameArt.building(_wonder.building_id), Vector2(0, FOOT), 3.0, _landing())
	dust(c, Rect2(-110, FOOT - 165, 220, 170), time - _dust_at, 1.3)


## The new building drops in and settles.
func _landing() -> Vector2:
	var age := time - _swap_at
	if age < 0.0 or age > 0.6:
		return Vector2.ONE
	var wobble := sin(age / 0.6 * TAU) * 0.08 * (1.0 - age / 0.6)
	return Vector2(1.0 - wobble, 1.0 + wobble)


## Scaffolding with the hammers' dust on it.
func _paint_site(c: CanvasItem) -> void:
	var scaffold := GameArt.construction("scaffold")
	c.draw_rect(Rect2(-90, FOOT - 6, 180, 10), Color(0.55, 0.42, 0.27))
	for row in 2:
		for x in 3 - row:
			put(c, scaffold, Vector2((x - (2 - row) * 0.5) * 60.0, FOOT - row * 56.0), 4.0)
	for i in 3:
		var age := time - 0.3 - i * 0.5
		if age >= 0.0 and age < 0.35:
			var at := Vector2([-62.0, 58.0, -4.0][i], FOOT - [30.0, 40.0, 84.0][i])
			for k in 6:
				c.draw_rect(Rect2(at + Vector2.from_angle(k * TAU / 6.0) * age * 70.0, Vector2.ONE * 5.0),
						Color(0.95, 0.88, 0.7, 1.0 - age / 0.35))


func _paint_land(c: CanvasItem) -> void:
	var wide := half_width + 40.0
	# Dusk falls for the fireworks.
	var dusk := clampf((time - rockets_from + 0.8) / 1.2, 0.0, 1.0)
	var top := Color(0.42, 0.68, 0.9).lerp(Color(0.12, 0.14, 0.34), dusk)
	var low := Color(0.83, 0.92, 0.93).lerp(Color(0.86, 0.52, 0.45), dusk)
	c.draw_polygon(PackedVector2Array([Vector2(-wide, 0), Vector2(wide, 0), Vector2(wide, GROUND), Vector2(-wide, GROUND)]),
			PackedColorArray([top, top, low, low]))
	for i in 5:
		var x := fposmod(i * 263.0 + time * 7.0, wide * 2.0 + 100.0) - wide - 50.0
		put(c, GameArt.battle(&"cloud"), Vector2(x, 62.0 + 27.0 * (i * 2 % 3)), 3.0,
				Vector2.ONE, Color.WHITE.lerp(Color(0.62, 0.5, 0.66), dusk))
	var ridge := GameArt.battle(&"mountains")
	if ridge != null:
		for i in range(-4, 5):
			put(c, ridge, Vector2(i * 191.0, GROUND + 14.0), 3.0)
	var floor_tile := GameArt.battle(&"ground_forest" if _land == &"forest" else &"ground")
	if _land == &"hill":
		for i in range(-3, 4):
			var middle := i * 210.0 + 90.0
			c.draw_set_transform(Vector2(middle, GROUND + 6.0), 0.0, Vector2(1.0, 0.42 + 0.12 * absf(i % 2)))
			c.draw_circle(Vector2.ZERO, 150.0, Color(0.47, 0.62, 0.32) if i % 2 == 0 else Color(0.41, 0.56, 0.29))
			c.draw_set_transform(Vector2.ZERO)
	if floor_tile != null:
		for x in range(floori(-wide / 64.0), ceili(wide / 64.0)):
			for y in 2:
				c.draw_texture_rect(floor_tile, Rect2(x * 64.0, GROUND + y * 64.0, 64, 64), false)
	if _land == &"lake":
		var water := Color(0.29, 0.56, 0.78)
		c.draw_rect(Rect2(-wide, GROUND - 14.0, wide * 2.0, 40.0), water)
		c.draw_rect(Rect2(-wide, GROUND + 26.0, wide * 2.0, 4.0), Color(0.86, 0.79, 0.58))
		for i in 26:
			var x := fposmod(i * 97.0 + time * 14.0, wide * 2.0) - wide
			c.draw_rect(Rect2(x, GROUND - 9.0 + (i * 13) % 32, 18.0, 2.0), water.lightened(0.35))
	else:
		_paint_trees(c, wide)


func _paint_trees(c: CanvasItem, wide: float) -> void:
	var rows := 2 if _land == &"forest" else 1
	for row in rows:
		var gap := 44.0 if _land == &"forest" else 150.0
		for i in range(floori(-wide / gap), ceili(wide / gap) + 1):
			var x := (i + 0.5 * row) * gap + 13.0 * sin(i * 5.3)
			if absf(x) < 90.0:
				continue
			put(c, GameArt.battle(&"pine" if posmod(i, 3) == 0 else &"broadleaf"), Vector2(x, GROUND + 8.0 + row * 13.0), 3.0)

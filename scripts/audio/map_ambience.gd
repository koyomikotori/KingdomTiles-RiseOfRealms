class_name MapAmbience
extends Node
## What the kingdom map sounds like (M22d, GDD §48d), on the "Ambience" volume: the season's quiet
## loop, birds, and now and then one of the buildings in
## sight (a forge, a market, a temple bell, a building site…), louder when the map is zoomed in and near the middle.

const LOOPS: Array[StringName] = [&"ambience_spring", &"ambience_summer", &"ambience_autumn", &"ambience_winter"]
const LOOP_DB: Array[float] = [-10.0, -17.0, -8.0, -10.0]
## Seconds between bird calls by season; none in winter.
const BIRD_GAPS: Array[Vector2] = [Vector2(2.5, 7.0), Vector2(7.0, 15.0), Vector2(9.0, 18.0), Vector2.ZERO]
const BIRD_DB := -12.0
## Building id -> what is heard near it.
const NEAR: Dictionary[StringName, StringName] = {&"forge": &"near_forge", &"arsenal": &"near_forge",
		&"lumber_mill": &"near_mill", &"market": &"near_market", &"temple": &"near_temple",
		&"grand_temple": &"near_temple", &"war_stable": &"near_horse",
		&"mine": &"near_mine", &"fishing_dock": &"near_water"}
const NEAR_GAP := Vector2(1.8, 4.5)
## The same sound is not heard again for this many seconds: longer for blows and bells, which tire.
const REPEAT_GAP := 7.0
const REPEAT_GAPS: Dictionary[StringName, float] = {&"near_temple": 20.0, &"near_forge": 16.0, &"near_mine": 14.0,
		&"hammer": 12.0}
## Loudness with the map zoomed out / in, and how much quieter at the edge of the screen.
const FAR_DB := -21.0
const CLOSE_DB := -6.0
const FAR_ZOOM := 0.75
const CLOSE_ZOOM := 2.5
const EDGE_DB := 7.0
const SILENT := -80.0

## Off while a battle or a mini game is on screen: nothing at all is heard.
var active := true
## Off while another map covers the kingdom: only the season is heard.
var in_sight := true
var _state: KingdomState
var _view: BoardView
var _bird := 3.0
var _near := 2.0
var _clock := 0.0
## Sound id -> when it may be heard again.
var _ready_at: Dictionary[StringName, float] = {}


func setup(state: KingdomState, view: BoardView) -> void:
	_state = state
	_view = view


func _exit_tree() -> void:
	Sfx.ambience(&"")


func _process(delta: float) -> void:
	if _state == null:
		return
	var season := Seasons.of(_state.turn)
	Sfx.ambience(LOOPS[season] if active else &"", LOOP_DB[season])
	if not active or not in_sight:
		return
	_clock += delta
	_bird -= delta
	if _bird <= 0.0 and BIRD_GAPS[season] != Vector2.ZERO:
		_bird = randf_range(BIRD_GAPS[season].x, BIRD_GAPS[season].y)
		Sfx.play(&"bird_1" if randf() < 0.5 else &"bird_2", BIRD_DB, 0.1, &"Ambience")
	_near -= delta
	if _near <= 0.0:
		_near = randf_range(NEAR_GAP.x, NEAR_GAP.y)
		_play_near()


func _play_near() -> void:
	var heard := sounds_in_sight(_state.board, _view.get_global_transform_with_canvas(), _view.get_viewport_rect().size,
			_state.castle_turns > 0)
	var ids: Array = heard.keys().filter(func(id: StringName) -> bool: return _clock >= _ready_at.get(id, 0.0))
	if ids.is_empty():
		return
	var id: StringName = ids.pick_random()
	_ready_at[id] = _clock + REPEAT_GAPS.get(id, REPEAT_GAP)
	Sfx.play(id, heard[id], 0.06, &"Ambience")


## Every sound of the buildings on the screen -> how loud its nearest one is (dB): what a working one
## makes, or the hammer on a building site.
static func sounds_in_sight(board: BoardData, to_screen: Transform2D, screen: Vector2,
		castle_rising := false) -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for cell in board.get_all_cells():
		var id: StringName = &""
		if cell.is_constructing() or (castle_rising and cell.building_id == BoardData.CASTLE_ID):
			id = &"hammer"
		elif not cell.is_idle():
			id = NEAR.get(cell.building_id, &"")
			if cell.building_id == &"farm" and cell.building_level >= MapLife.HORSE_FARM_LEVEL:
				id = &"near_horse"
		if id == &"":
			continue
		var at := to_screen * (BoardView.cell_to_local(cell.coord) + Vector2.ONE * BoardView.TILE_SIZE * 0.5)
		var loudness := loudness_at(at, to_screen.get_scale().x, screen)
		if loudness > SILENT:
			result[id] = maxf(loudness, result.get(id, SILENT))
	return result


static func loudness_at(at: Vector2, zoom: float, screen: Vector2) -> float:
	if not Rect2(Vector2.ZERO, screen).has_point(at):
		return SILENT
	var close := clampf(inverse_lerp(FAR_ZOOM, CLOSE_ZOOM, zoom), 0.0, 1.0)
	return lerpf(FAR_DB, CLOSE_DB, close) - EDGE_DB * minf(1.0, at.distance_to(screen * 0.5) / (screen.length() * 0.5))

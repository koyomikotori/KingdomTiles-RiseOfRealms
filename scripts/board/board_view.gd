class_name BoardView
extends Node2D
## Draws a BoardData with the generated pixel art (GameArt, GDD §13) and turns mouse input into
## cell coordinates: a click (press and release without moving), or a left-button drag that moves
## the map. Read-only: it never modifies the board, it only emits signals.

signal cell_hovered(coord: Vector2i)
## A press and release without moving (more than TAP_SLOP) on a cell.
signal cell_tapped(coord: Vector2i)
## A left-button drag: the map should follow (screen pixels).
signal pan_dragged(relative: Vector2)
## Touch mode (M15a): a drag that started on the ghost moves it by `step` cells instead of the map.
signal ghost_dragged(step: Vector2i)

## Cells are 48 px; buildings (16×16 art ×2) stand in their middle with room around them for the
## walkers (M13c).
const TILE_SIZE := 48
## Buildings sit this much below the center of their cells (their roofs need the room above).
const BUILDING_DROP := 4.0
## Building idle loops (GameArt.building_anim) advance this many frames per second.
const ANIM_FPS := 4.0
## The hop of a building just finished (M22a).
const POP_TIME := 0.8
const POP_STRETCH := 0.35
const OFF_BOARD := Vector2i(-1, -1)
## Screen pixels a press may move and still count as a click.
const TAP_SLOP := 12.0
const SELECTED_COLOR := Color(1.0, 0.9, 0.45)

const EMPTY_COLOR := Color(0.10, 0.11, 0.14)
## Faded wild land, woods and hills drawn around the board (SCENERY_RING cells wide, fading out) so the
## kingdom does not float in an empty dark space; purely a picture, never part of the board.
const SCENERY_RING := 8
const SCENERY_ALPHA := 0.55
const SCENERY_TINT := Color(0.55, 0.55, 0.6)
const SCENERY_TERRAINS: Array[StringName] = [&"", &"", &"", &"", &"", &"forest", &"forest", &"forest", &"hill", &"grass"]
const GRID_COLOR := Color(0, 0, 0, 0.12)
const TERRITORY_BORDER_COLOR := Color(1.0, 0.88, 0.4)
## M20b: the edge and name of a Region (Economy.regions), inset a little inside the cells.
const REGION_COLOR := Color(1.0, 0.97, 0.8, 0.9)
const REGION_INSET := 4.0
## Region names keep this size on screen however far the map is zoomed out (M30f).
const REGION_FONT_SIZE := 15
const REGION_PLATE_COLOR := Color(0.16, 0.1, 0.05, 0.82)
## Star cells rest at this strength; they shine while land or a building is held, or pointed at.
const KEY_REST_ALPHA := 0.38
const TERRITORY_SHADOW_COLOR := Color(0.17, 0.11, 0.07, 0.8)
const HOVER_COLOR := Color(1, 1, 1, 0.9)
## Land outside the kingdom is darkened (wild land already has its own dull tile).
const UNOWNED_TINT := Color(0.55, 0.55, 0.6)
## Outline of the whole board, so wild land at the edges stands out from the background.
const BOARD_EDGE_COLOR := Color(0.93, 0.85, 0.64, 0.7)
const COORD_TEXT_COLOR := Color(1, 1, 1, 0.75)
const COORD_FONT_SIZE := 8
const KEY_MARKER_COLOR := Color(1.0, 0.85, 0.2)
const MATCH_COLOR := Color(1.0, 0.86, 0.3)
const GHOST_ALPHA := 0.75
const GHOST_VALID_COLOR := Color(0.45, 1.0, 0.45)
const GHOST_INVALID_COLOR := Color(1.0, 0.3, 0.3)

## A building being upgraded shows through its scaffolding this much.
const UPGRADING_ALPHA := 0.6
## Buildings put out of work by a war event (M16b) are drawn grayed, with their turns left.
const DISABLED_TINT := Color(0.5, 0.5, 0.5)
## The soft outline of a building waiting for the player (BuildingJobs.waiting, M28b).
const PATH_COLOR := Color(1.0, 0.85, 0.3)
const JOB_COLOR := Color(0.55, 0.95, 1.0)
const WAITING_WIDTH := 2.0
const WAITING_PERIOD := 1.8
const WAITING_SHADER := "shader_type canvas_item; uniform float strength = 1.0; varying vec4 tint; void vertex() { tint = COLOR; } void fragment() { COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * strength); }"
## Turns left on the castle's upgrade (KingdomState.castle_turns), set by the kingdom scene.
var castle_turns := 0:
	set(value):
		if castle_turns != value:
			castle_turns = value
			queue_redraw()

## Origins of the buildings to light up (true: a path to choose, false: a job to do), set by the
## kingdom scene.
var waiting: Dictionary[Vector2i, bool] = {}:
	set(value):
		if waiting != value:
			waiting = value
			_glow.queue_redraw()

## Land or a building is picked to be placed (set by the kingdom scene): star cells shine.
var holding := false:
	set(value):
		if holding != value:
			holding = value
			queue_redraw()
## The cell whose information is shown (clicked with nothing selected), or OFF_BOARD.
var selected_cell := OFF_BOARD:
	set(value):
		selected_cell = value
		queue_redraw()
var _pressing := false
var _press_position := Vector2.ZERO
var _panning := false
## Touch mode: the press started on the ghost, which follows the finger cell by cell.
var _ghost_drag := false
var _ghost_drag_cell := Vector2i.ZERO

## Shows "x,y" in every cell. Toggled with G in the kingdom scene (off now that cells have art).
var show_coords := false:
	set(value):
		show_coords = value
		queue_redraw()
## The kingdom's color on the castle's roofs and banners (GameArt.team_tinted, M14h). Set by the kingdom scene.
var team_color := Color(0, 0, 0, 0):
	set(value):
		team_color = value
		queue_redraw()
## Picks the castle picture (GameArt.castle). Set by the kingdom scene.
var castle_level := 1:
	set(value):
		castle_level = value
		queue_redraw()

var _board: BoardData
var _terrains: Dictionary[StringName, TerrainData] = {}
var _hovered := OFF_BOARD
var _ghost_piece: LandPiece
var _ghost_origin := Vector2i.ZERO
var _ghost_valid := false
var _ghost_building: BuildingData
var _ghost_level := 1
var _ghost_reward: LandMatch.Reward
var _buildings: Dictionary[StringName, BuildingData] = {}
## Buildings play their idle loops (the map effects setting, M13c).
var animate := true:
	set(value):
		animate = value
		_anim_frame = 0
		queue_redraw()
var _anim_frame := 0
var _anim_time := 0.0
## Level and turns badges are drawn on this child, above the walkers (MapLifeView, z_index 0).
var _badges := Node2D.new()
## Outlines of `waiting`, just behind the buildings; pulses through its shader, without redrawing.
var _glow := Node2D.new()
var _glow_time := 0.0
## The building spotlight() rings, and the seconds left of it.
const SPOT_TIME := 2.0
var _spot := Vector2i.ZERO
var _spot_left := 0.0
## Land still dropping into place (MapFxView, M22a): drawn bare until it lands.
var _falling: Array[Vector2i] = []
## Buildings hopping for joy: origin -> seconds so far.
var _pops: Dictionary[Vector2i, float] = {}
## The ground (terrain, grid, key markers, territory border) on its own layer under the rest (M15a):
## it only redraws when the land changes, not with every building animation frame, and draws each
## kind of tile together so a phone gets a few draw calls instead of two per cell.
var _ground := Node2D.new()
## Region names [middle of the top edge, name] on their own layer over the buildings, and the zoom they are drawn for.
var _names := Node2D.new()
var _region_names: Array[Array] = []
var _names_zoom := 1.0


func _ready() -> void:
	_ground.z_index = -1
	_ground.show_behind_parent = true
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	_names.draw.connect(_draw_region_names)
	_badges.add_child(_names)
	var outline := ShaderMaterial.new()
	outline.shader = Shader.new()
	outline.shader.code = WAITING_SHADER
	_glow.material = outline
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_waiting)
	add_child(_glow)
	_badges.z_index = 1
	_badges.draw.connect(_draw_level_badges)
	_badges.draw.connect(_draw_spotlight)
	add_child(_badges)


func setup(board: BoardData, terrains: Dictionary[StringName, TerrainData],
		buildings: Dictionary[StringName, BuildingData] = {}) -> void:
	_board = board
	_terrains = terrains
	_buildings = buildings
	_board.cell_changed.connect(func(_coord: Vector2i) -> void: redraw_all())
	_board.resized.connect(func(_shift: Vector2i) -> void: redraw_all())
	redraw_all()


## Redraws the ground layer too (the land changed).
func redraw_all() -> void:
	_ground.queue_redraw()
	_glow.queue_redraw()
	queue_redraw()


func set_falling(coords: Array[Vector2i]) -> void:
	if coords == _falling:
		return
	_falling = coords
	redraw_all()


## The building at `origin` hops once (M22a, just finished).
func pop(origin: Vector2i) -> void:
	_pops[origin] = 0.0


## `rect` stretched and squashed on its foot, `time` seconds into a hop.
static func popped_rect(rect: Rect2, time: float) -> Rect2:
	var stretch := sin(time / POP_TIME * PI * 3.0) * (1.0 - time / POP_TIME) * POP_STRETCH
	var size := rect.size * Vector2(1.0 - stretch * 0.6, 1.0 + stretch)
	return Rect2(Vector2(rect.get_center().x - size.x * 0.5, rect.end.y - size.y), size)


## Rings the building at `origin` for a moment, so the eye finds it (M30d).
func spotlight(origin: Vector2i) -> void:
	_spot = origin
	_spot_left = SPOT_TIME
	_badges.queue_redraw()


func _draw_spotlight() -> void:
	if _spot_left <= 0.0 or _board == null or not _board.is_in_bounds(_spot):
		return
	var cells := _board.get_building_cells(_spot)
	if cells.is_empty():
		return
	var area := _cell_rect(_spot)
	for covered in cells:
		area = area.merge(_cell_rect(covered.coord))
	# Closes in on the building, then blinks out.
	var age := SPOT_TIME - _spot_left
	var grow := lerpf(26.0, 4.0, ease(clampf(age / 0.3, 0.0, 1.0), 0.4)) + 2.0 * sin(age * 8.0)
	var fade := minf(1.0, _spot_left / 0.4)
	_badges.draw_rect(area.grow(grow), Color(0.15, 0.08, 0.02, 0.8 * fade), false, 7.0)
	_badges.draw_rect(area.grow(grow), Color(1.0, 0.92, 0.45, fade), false, 3.0)


## Nothing is pointed at any more (the mouse went over a panel).
func clear_hover() -> void:
	if _hovered != OFF_BOARD:
		_hovered = OFF_BOARD
		cell_hovered.emit(OFF_BOARD)
		queue_redraw()


func _process(delta: float) -> void:
	# The mouse went over a panel: nothing on the map is pointed at (a held piece stays where it was).
	if _hovered != OFF_BOARD and not Touch.active and _ghost_piece == null and _ghost_building == null \
			and get_viewport().gui_get_hovered_control() != null:
		clear_hover()
	var zoom := maxf(0.1, get_global_transform_with_canvas().get_scale().x)
	if not is_equal_approx(zoom, _names_zoom):
		_names_zoom = zoom
		_names.queue_redraw()
	if _spot_left > 0.0:
		_spot_left -= delta
		_badges.queue_redraw()
	if not _pops.is_empty():
		for origin: Vector2i in _pops.keys():
			_pops[origin] += delta
			if _pops[origin] >= POP_TIME:
				_pops.erase(origin)
		queue_redraw()
	if not waiting.is_empty():
		_glow_time += delta
		_glow.material.set_shader_parameter(&"strength",
				0.55 + 0.45 * sin(_glow_time * TAU / WAITING_PERIOD) if animate else 1.0)
	if not animate or _board == null:
		return
	_anim_time += delta
	var frame := int(_anim_time * ANIM_FPS) % GameArt.BUILDING_ANIM_FRAMES
	if frame != _anim_frame:
		_anim_frame = frame
		queue_redraw()


## Where a building's picture goes: `art_size` (its texture) ×2, centered on its cells and a
## little lower (BUILDING_DROP), never past them.
static func art_rect(origin: Vector2i, cells: Vector2i, art_size: Vector2) -> Rect2:
	var bounds := Rect2(cell_to_local(origin), Vector2(cells * TILE_SIZE))
	var drawn := (art_size * GameArt.ART_SCALE).min(bounds.size)
	var pos := bounds.position + (bounds.size - drawn) * 0.5 + Vector2(0, BUILDING_DROP)
	pos.y = minf(pos.y, bounds.end.y - drawn.y)
	return Rect2(pos, drawn)


## Floor division so that positions left of / above the board map to negative cells.
static func local_to_cell(local_pos: Vector2) -> Vector2i:
	return Vector2i(floori(local_pos.x / TILE_SIZE), floori(local_pos.y / TILE_SIZE))


## Top-left corner of the cell in this node's local space.
static func cell_to_local(coord: Vector2i) -> Vector2:
	return Vector2(coord * TILE_SIZE)


## Returns null for unknown ids.
func get_terrain(terrain_id: StringName) -> TerrainData:
	return _terrains.get(terrain_id)


## Shows a translucent preview of `piece` placed at `origin`, outlined green or red.
## `reward`: what it would pay there; its matching edges light up.
func show_ghost(piece: LandPiece, origin: Vector2i, valid: bool, reward: LandMatch.Reward = null) -> void:
	_ghost_reward = reward
	_ghost_piece = piece
	_ghost_building = null
	_ghost_origin = origin
	_ghost_valid = valid
	queue_redraw()


## Shows a translucent preview of `building` with its top-left cell at `origin`.
## `level`: of a building being moved, for its picture.
func show_building_ghost(building: BuildingData, origin: Vector2i, valid: bool, level: int = 1) -> void:
	_ghost_level = level
	_ghost_building = building
	_ghost_piece = null
	_ghost_origin = origin
	_ghost_valid = valid
	queue_redraw()


func hide_ghost() -> void:
	if _ghost_piece == null and _ghost_building == null:
		return
	_ghost_piece = null
	_ghost_building = null
	queue_redraw()


## Whether the ghost (piece or building preview) covers `coord`.
func ghost_covers(coord: Vector2i) -> bool:
	if _ghost_piece != null:
		return coord in _ghost_piece.get_board_coords(_ghost_origin)
	if _ghost_building != null:
		return Rect2i(_ghost_origin, _ghost_building.size).has_point(coord)
	return false


func get_hovered_cell() -> Vector2i:
	return _hovered


func get_board_rect() -> Rect2:
	return Rect2(global_position, Vector2(_board.width, _board.height) * TILE_SIZE)


func _unhandled_input(event: InputEvent) -> void:
	if _board == null:
		return
	if event is InputEventMouseMotion:
		# A finger dragging the map hovers nothing: no info panel rebuild per move (M15a).
		if not (Touch.active and (_panning or Touch.fingers() > 1)):
			_update_hover(event.position)
		if not _pressing:
			return
		# Two fingers pinch the camera: no pan and no tap from this press (M15a).
		if Touch.fingers() > 1:
			_panning = true
			return
		if _ghost_drag:
			var cell := _cell_at(event.position)
			if cell != _ghost_drag_cell:
				ghost_dragged.emit(cell - _ghost_drag_cell)
				_ghost_drag_cell = cell
			return
		if _panning or event.position.distance_to(_press_position) > TAP_SLOP:
			_panning = true
			pan_dragged.emit(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var coord := _cell_at(event.position)
		if event.pressed:
			_pressing = true
			_press_position = event.position
			_panning = false
			_ghost_drag = Touch.active and ghost_covers(coord)
			_ghost_drag_cell = coord
		elif _pressing:
			_pressing = false
			var dragged_ghost: bool = _ghost_drag and event.position.distance_to(_press_position) > TAP_SLOP
			_ghost_drag = false
			if not _panning and not dragged_ghost and _board.is_in_bounds(coord):
				cell_tapped.emit(coord)


## The cell under a viewport position (an input event's), possibly off the board.
func _cell_at(screen_position: Vector2) -> Vector2i:
	return local_to_cell(get_global_transform_with_canvas().affine_inverse() * screen_position)


func _update_hover(screen_position: Vector2) -> void:
	var coord := _cell_at(screen_position)
	if not _board.is_in_bounds(coord):
		coord = OFF_BOARD
	if coord == _hovered:
		return
	_hovered = coord
	cell_hovered.emit(coord)
	queue_redraw()


func _draw() -> void:
	if _board == null:
		return
	_draw_key_cells(true)
	_draw_buildings()
	_draw_key_cells(false)
	_badges.queue_redraw()
	if show_coords:
		_draw_coords()
	if _ghost_piece != null:
		_draw_ghost()
	elif _ghost_building != null:
		_draw_building_ghost()
	elif _hovered != OFF_BOARD:
		draw_rect(_cell_rect(_hovered), HOVER_COLOR, false, 2.0)
	if selected_cell != OFF_BOARD and _ghost_piece == null and _ghost_building == null:
		draw_rect(_cell_rect(selected_cell).grow(-1), SELECTED_COLOR, false, 3.0)


## Tiles of the same picture go together and the grid is one line list: a few draw calls in all.
func _draw_ground() -> void:
	if _board == null:
		return
	_draw_scenery()
	var groups: Dictionary = {}
	for cell in _board.get_all_cells():
		var rect := _cell_rect(cell.coord)
		var tint := Color.WHITE if cell.owned or not cell.has_terrain() else UNOWNED_TINT
		var falling := cell.coord in _falling
		var texture := GameArt.terrain_at(&"" if falling else cell.terrain_id, cell.coord)
		if texture == null:
			_ground.draw_rect(rect, EMPTY_COLOR if not cell.has_terrain() else _terrain_color(cell.terrain_id) * tint)
		else:
			if not groups.has(texture):
				groups[texture] = []
			groups[texture].append([rect, tint])
	for texture: Texture2D in groups:
		for item: Array in groups[texture]:
			_ground.draw_texture_rect(texture, item[0], false, item[1])
	var size := Vector2(_board.width, _board.height) * TILE_SIZE
	var grid := PackedVector2Array()
	for x in _board.width + 1:
		grid.append(Vector2(x * TILE_SIZE, 0))
		grid.append(Vector2(x * TILE_SIZE, size.y))
	for y in _board.height + 1:
		grid.append(Vector2(0, y * TILE_SIZE))
		grid.append(Vector2(size.x, y * TILE_SIZE))
	_ground.draw_multiline(grid, GRID_COLOR, 1.0)
	_ground.draw_rect(Rect2(Vector2.ZERO, size).grow(1), BOARD_EDGE_COLOR, false, 2.0)
	_draw_regions()
	var border := _territory_edges()
	if not border.is_empty():
		_ground.draw_multiline(border, TERRITORY_SHADOW_COLOR, 4.0)
		_ground.draw_multiline(border, TERRITORY_BORDER_COLOR, 2.0)


## The land around the board: a ring of faded tiles, picked by a hash of the cell so it never changes.
func _draw_scenery() -> void:
	var groups: Dictionary = {}
	for y in range(-SCENERY_RING, _board.height + SCENERY_RING):
		for x in range(-SCENERY_RING, _board.width + SCENERY_RING):
			var out := maxi(maxi(-x, x - _board.width + 1), maxi(-y, y - _board.height + 1))
			if out <= 0:
				continue
			var texture := GameArt.terrain(SCENERY_TERRAINS[posmod(hash(Vector2i(x, y)), SCENERY_TERRAINS.size())])
			if texture == null:
				continue
			var fade := 1.0 - float(out - 1) / SCENERY_RING
			if not groups.has(texture):
				groups[texture] = []
			groups[texture].append([_cell_rect(Vector2i(x, y)), Color(SCENERY_TINT, SCENERY_ALPHA * fade * fade)])
	for texture: Texture2D in groups:
		for item: Array in groups[texture]:
			_ground.draw_texture_rect(texture, item[0], false, item[1])


func _draw_ghost() -> void:
	var outline := GHOST_VALID_COLOR if _ghost_valid else GHOST_INVALID_COLOR
	var coords := _ghost_piece.get_board_coords(_ghost_origin)
	for i in coords.size():
		var rect := _cell_rect(coords[i])
		var tint := Color(1, 1, 1, GHOST_ALPHA)
		if not draw_terrain(self, rect, _ghost_piece.terrains[i], tint):
			var fill := _terrain_color(_ghost_piece.terrains[i])
			fill.a = GHOST_ALPHA
			draw_rect(rect, fill)
		if _ghost_piece.is_key_cell(i):
			draw_key_marker(self, rect)
			_draw_key_frame(rect)
		draw_rect(rect.grow(-1), outline, false, 2.0)
	if _ghost_valid and _ghost_reward != null:
		_draw_matches()


## Gold bars on the edges that match, and the cells that would complete a region.
func _draw_matches() -> void:
	for cells: Array in _ghost_reward.regions.values():
		for coord: Vector2i in cells:
			draw_rect(_cell_rect(coord), Color(MATCH_COLOR, 0.28))
	for edge in _ghost_reward.edges:
		var side := Vector2(edge.side)
		var middle := _cell_rect(edge.cell).get_center() + side * TILE_SIZE * 0.5
		var half := side.orthogonal() * TILE_SIZE * 0.4
		draw_line(middle - half, middle + half, Color(0.2, 0.1, 0.03), 9.0)
		draw_line(middle - half, middle + half, MATCH_COLOR, 5.0)


func _draw_building_ghost() -> void:
	var rect := Rect2(cell_to_local(_ghost_origin), Vector2(_ghost_building.size * TILE_SIZE))
	var texture := GameArt.building(_ghost_building.sprite_at(_ghost_level))
	if texture != null:
		draw_texture_rect(texture, art_rect(_ghost_origin, _ghost_building.size, texture.get_size()), false,
				Color(1, 1, 1, GHOST_ALPHA))
	else:
		var fill := _ghost_building.color
		fill.a = GHOST_ALPHA
		draw_rect(rect.grow(-4), fill)
	draw_rect(rect.grow(-1), GHOST_VALID_COLOR if _ghost_valid else GHOST_INVALID_COLOR, false, 2.0)


## The terrain's tile stretched over `rect` (pixel art ×2). False when there is no art for it.
## Static so piece cards can share it.
static func draw_terrain(canvas: CanvasItem, rect: Rect2, terrain_id: StringName, tint: Color = Color.WHITE) -> bool:
	var texture := GameArt.terrain(terrain_id)
	if texture == null:
		return false
	canvas.draw_texture_rect(texture, rect, false, tint)
	return true


## Star cells (×2): the gold star under their building (`under`), a gold frame over it. Faint until
## they matter (M30f), so a rich field does not glitter all over.
func _draw_key_cells(under: bool) -> void:
	for cell in _board.get_all_cells():
		if not cell.is_key or cell.coord in _falling:
			continue
		var tint := Color(1, 1, 1, 1.0 if holding or cell.coord == _hovered or cell.coord == selected_cell else KEY_REST_ALPHA)
		if under:
			draw_key_marker(self, _cell_rect(cell.coord), tint)
		else:
			_draw_key_frame(_cell_rect(cell.coord), tint)


func _draw_key_frame(rect: Rect2, tint: Color = Color.WHITE) -> void:
	var frame := GameArt.key_frame()
	if frame != null:
		draw_texture_rect(frame, rect, false, tint)
	else:
		draw_rect(rect.grow(-1), KEY_MARKER_COLOR * tint, false, 2.0)


## Gold diamond over a key cell. Static so piece cards can share it.
static func draw_key_marker(canvas: CanvasItem, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var texture := GameArt.key_marker()
	if texture != null:
		canvas.draw_texture_rect(texture, rect, false, tint)
		return
	var c := rect.get_center()
	var r := rect.size.x * 0.22
	var points := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	canvas.draw_colored_polygon(points, KEY_MARKER_COLOR * tint)


func _terrain_color(terrain_id: StringName) -> Color:
	var terrain := get_terrain(terrain_id)
	return terrain.color if terrain != null else Color.MAGENTA


## Draws an edge wherever an owned cell touches a non-owned cell or the board edge.
## The kingdom's outline: pairs of points for draw_multiline.
func _draw_regions() -> void:
	_region_names.clear()
	for region in Economy.regions(_board):
		var cells := {}
		for coord: Vector2i in region.cells:
			cells[coord] = true
		var lines := PackedVector2Array()
		var top := Vector2(INF, INF)
		for coord: Vector2i in region.cells:
			var rect := _cell_rect(coord)
			var inner := rect.grow(-REGION_INSET)
			var corners := [Vector2(inner.position.x, inner.position.y), Vector2(inner.end.x, inner.position.y),
					Vector2(inner.end.x, inner.end.y), Vector2(inner.position.x, inner.end.y)]
			for i in BoardData.NEIGHBOR_OFFSETS.size():
				if not cells.has(coord + BoardData.NEIGHBOR_OFFSETS[i]):
					# Stretch the edge to meet the region's neighboring cells.
					var a: Vector2 = corners[i]
					var b: Vector2 = corners[(i + 1) % 4]
					var along := (b - a).normalized()
					if cells.has(coord + BoardData.NEIGHBOR_OFFSETS[(i + 3) % 4]):
						a -= along * REGION_INSET
					if cells.has(coord + BoardData.NEIGHBOR_OFFSETS[(i + 1) % 4]):
						b += along * REGION_INSET
					lines.append(a)
					lines.append(b)
			if rect.position.y < top.y or (rect.position.y == top.y and rect.position.x < top.x):
				top = rect.position
		_ground.draw_multiline(lines, REGION_COLOR, 2.0)
		var name: String = Economy.REGION_NAMES[region.terrain]
		# The name sits on the middle of the region's top edge.
		var edge := top + Vector2(TILE_SIZE * 0.5, REGION_INSET)
		while cells.has(local_to_cell(edge + Vector2(TILE_SIZE, 0))):
			edge.x += TILE_SIZE
		_region_names.append([Vector2((top.x + edge.x + TILE_SIZE * 0.5) * 0.5, edge.y), name])
	_names.queue_redraw()


## The region names on small dark plates, the same size on screen at every zoom.
func _draw_region_names() -> void:
	var font := ThemeDB.fallback_font
	for entry: Array in _region_names:
		_names.draw_set_transform(entry[0], 0.0, Vector2.ONE / _names_zoom)
		var width := font.get_string_size(entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, REGION_FONT_SIZE).x
		_names.draw_rect(Rect2(-width * 0.5 - 7, -11, width + 14, 22), REGION_PLATE_COLOR)
		_names.draw_string(font, Vector2(-width * 0.5, 5), entry[1], HORIZONTAL_ALIGNMENT_LEFT, -1, REGION_FONT_SIZE, REGION_COLOR)
	_names.draw_set_transform(Vector2.ZERO)


func _territory_edges() -> PackedVector2Array:
	var lines := PackedVector2Array()
	for cell in _board.get_all_cells():
		if not cell.owned:
			continue
		var top_left := cell_to_local(cell.coord)
		var corners := [
			top_left,
			top_left + Vector2(TILE_SIZE, 0),
			top_left + Vector2(TILE_SIZE, TILE_SIZE),
			top_left + Vector2(0, TILE_SIZE),
		]
		# NEIGHBOR_OFFSETS order is up, right, down, left, matching corner pairs (i, i+1).
		for i in BoardData.NEIGHBOR_OFFSETS.size():
			var neighbor := _board.get_cell(cell.coord + BoardData.NEIGHBOR_OFFSETS[i])
			if neighbor == null or not neighbor.owned:
				lines.append(corners[i])
				lines.append(corners[(i + 1) % 4])
	return lines


func _draw_buildings() -> void:
	for cell in _board.get_all_cells():
		if not cell.has_building() or cell.coord != cell.building_origin:
			continue
		var bounds := _cell_rect(cell.coord)
		for covered in _board.get_building_cells(cell.building_origin):
			bounds = bounds.merge(_cell_rect(covered.coord))
		var is_castle := cell.building_id == BoardData.CASTLE_ID
		var building: BuildingData = _buildings.get(cell.building_id)
		var sprite := building.sprite_at(cell.building_level) if building != null else cell.building_id
		var texture := GameArt.castle(castle_level, team_color) if is_castle else GameArt.building(sprite)
		var turns := castle_turns if is_castle else cell.building_turns
		var new_building := turns > 0 and not is_castle and not cell.building_upgrading
		var cells := Vector2i((bounds.size / TILE_SIZE).round())
		if new_building:
			_tile_over(cell.building_origin, GameArt.construction("foundation"))
		elif texture != null:
			var rect := art_rect(cell.building_origin, cells, texture.get_size())
			if _pops.has(cell.building_origin):
				rect = popped_rect(rect, _pops[cell.building_origin])
			var tint := Color(1, 1, 1, UPGRADING_ALPHA) if turns > 0 else Color.WHITE
			if cell.disabled_turns > 0:
				tint = DISABLED_TINT
			var anim: Texture2D = null
			if animate and turns == 0 and cell.disabled_turns == 0:
				anim = GameArt.castle_anim(castle_level, team_color) if is_castle else GameArt.building_anim(sprite)
			if anim != null:
				_draw_frame(anim, rect, _anim_frame, tint)
			else:
				draw_texture_rect(texture, rect, false, tint)
		else:
			draw_rect(bounds.grow(-8), building.color if building != null else Color.WHITE)
		if turns > 0:
			_draw_scaffold(cell.building_origin, cells)


## The pictures of the waiting buildings in one plain color, shifted every way: what shows past the
## building itself is its outline.
func _draw_waiting() -> void:
	if _board == null:
		return
	for origin in waiting:
		var cell := _board.get_cell(origin)
		var building: BuildingData = _buildings.get(cell.building_id) if cell != null else null
		var texture := GameArt.building(building.sprite_at(cell.building_level)) if building != null else null
		if texture == null:
			continue
		var rect := art_rect(origin, building.size, texture.get_size())
		for y in range(-1, 2):
			for x in range(-1, 2):
				if x != 0 or y != 0:
					_glow.draw_texture_rect(texture, Rect2(rect.position + Vector2(x, y) * WAITING_WIDTH, rect.size),
							false, PATH_COLOR if waiting[origin] else JOB_COLOR)


## Frame `frame` of a strip of GameArt.BUILDING_ANIM_FRAMES frames, stretched over `rect`.
func _draw_frame(strip: Texture2D, rect: Rect2, frame: int, tint: Color = Color.WHITE) -> void:
	var size := Vector2(strip.get_width() / float(GameArt.BUILDING_ANIM_FRAMES), strip.get_height())
	draw_texture_rect_region(strip, rect, Rect2(Vector2(size.x * frame, 0), size), tint)


## Scaffolding (with a builder hammering away, M13c) over a construction's picture: one 32 px
## piece per cell it covers.
func _draw_scaffold(origin: Vector2i, cells: Vector2i) -> void:
	var still := GameArt.construction("scaffold")
	if still == null:
		return
	var anim := GameArt.construction("scaffold_anim") if animate else null
	var area := art_rect(origin, cells, Vector2(cells * 16))
	var piece := area.size / Vector2(cells)
	for y in cells.y:
		for x in cells.x:
			var rect := Rect2(area.position + piece * Vector2(x, y), piece)
			if anim != null:
				# Neighboring pieces hammer out of step.
				_draw_frame(anim, rect, (_anim_frame + x + y) % GameArt.BUILDING_ANIM_FRAMES)
			else:
				draw_texture_rect(still, rect, false)


## `texture` drawn on every cell of the building at `origin`.
func _tile_over(origin: Vector2i, texture: Texture2D) -> void:
	if texture == null:
		return
	for covered in _board.get_building_cells(origin):
		draw_texture_rect(texture, _cell_rect(covered.coord), false)


## Each production building's level on a small plate in its bottom-right corner, and the turns
## a construction still needs in its top-left corner, drawn on `_badges` so neither the key cell
## frames nor the walkers ever hide them.
func _draw_level_badges() -> void:
	if _board == null:
		return
	for cell in _board.get_all_cells():
		if not cell.has_building() or cell.coord != cell.building_origin:
			continue
		var turns := castle_turns if cell.building_id == BoardData.CASTLE_ID else cell.building_turns
		if turns == 0:
			turns = cell.disabled_turns  # idle after a war event: turns until it works again
		var plate := GameArt.turns_badge(turns) if turns > 0 else null
		if plate != null:
			_badges.draw_texture_rect(plate, Rect2(_cell_rect(cell.coord).position + Vector2(3, 3),
					plate.get_size() * GameArt.ART_SCALE), false)
		if cell.is_constructing() and not cell.building_upgrading:
			continue
		var building: BuildingData = _buildings.get(cell.building_id)
		var badge := GameArt.level_badge(cell.building_level)
		if building == null or not building.is_upgradable() or badge == null:
			continue
		var badge_size := badge.get_size() * GameArt.ART_SCALE
		var bounds := _cell_rect(cell.coord)
		_badges.draw_texture_rect(badge, Rect2(bounds.end - badge_size - Vector2(3, 3), badge_size), false)


func _draw_coords() -> void:
	var font := ThemeDB.fallback_font
	for cell in _board.get_all_cells():
		var pos := cell_to_local(cell.coord) + Vector2(2, COORD_FONT_SIZE + 1)
		draw_string(font, pos, "%d,%d" % [cell.coord.x, cell.coord.y],
				HORIZONTAL_ALIGNMENT_LEFT, -1, COORD_FONT_SIZE, COORD_TEXT_COLOR)


func _cell_rect(coord: Vector2i) -> Rect2:
	return Rect2(cell_to_local(coord), Vector2(TILE_SIZE, TILE_SIZE))

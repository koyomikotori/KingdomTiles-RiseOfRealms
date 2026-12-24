class_name DayCycle
extends RefCounted
## M27g (GDD §53g): a turn is one day. The time of day follows the land pieces still in hand (a full
## hand is morning, an empty one dusk); ending the turn is the night (NightScene). Looks only: no rule
## depends on it. DayOverlay draws it.

enum Phase { MORNING, NOON, AFTERNOON, DUSK, NIGHT }

const LAMP_RADIUS := 0.85
const CASTLE_RADIUS := 1.1


## The time of day with `pieces_left` of a hand of `hand_size`. Gift pieces beyond it: still morning.
static func phase_of(pieces_left: int, hand_size: int) -> Phase:
	if hand_size <= 0:
		return Phase.MORNING
	var done := 1.0 - clampf(float(pieces_left) / hand_size, 0.0, 1.0)
	return floori(done * Phase.DUSK + 0.001) as Phase


## The lit homes of the board in its local pixels: x, y and the radius of the light. Building sites
## and closed buildings stay dark.
static func board_lamps(board: BoardData) -> Array[Vector3]:
	var areas: Dictionary[Vector2i, Rect2i] = {}
	for cell in board.get_all_cells():
		if cell.has_building() and not cell.is_idle():
			var part := Rect2i(cell.coord, Vector2i.ONE)
			areas[cell.building_origin] = areas[cell.building_origin].merge(part) if areas.has(cell.building_origin) else part
	var result: Array[Vector3] = []
	for origin in areas:
		var cells := areas[origin].size
		var castle := board.get_cell(origin).building_id == BoardData.CASTLE_ID
		var at := BoardView.cell_to_local(origin) + Vector2(cells) * BoardView.TILE_SIZE * Vector2(0.5, 0.68)
		result.append(Vector3(at.x, at.y,
				(CASTLE_RADIUS if castle else LAMP_RADIUS) * maxi(cells.x, cells.y) * BoardView.TILE_SIZE))
	return result

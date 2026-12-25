class_name LandMatch
extends RefCounted
## What placing a land piece pays at once (M23b, GDD §49b): EDGE_AMOUNT for every edge where its new
## land touches owned land of the same kind, and REGION_CELL_AMOUNT for every cell that becomes part
## of a full region (Economy.REGION_SIZE square), once per cell and game. Pieces left at the end of
## the turn are worth LEFTOVER_AMOUNT per cell. Pure: the preview asks before the piece is placed.

const RESOURCES: Dictionary[StringName, StringName] = {&"farmland": &"food", &"forest": &"wood", &"hill": &"stone"}
const EDGE_AMOUNT := 1
const REGION_CELL_AMOUNT := 2
const LEFTOVER_AMOUNT := 1


class Reward:
	extends RefCounted
	## Matching edges: [{"cell": of the piece, "side": toward the land it matches, "terrain"}].
	var edges: Array[Dictionary] = []
	## Cells in a region for the first time, by terrain.
	var regions: Dictionary[StringName, Array] = {}
	var amounts: Dictionary[StringName, int] = {}

	func resource_at(coord: Vector2i) -> StringName:
		for edge in edges:
			if edge.cell == coord:
				return RESOURCES[edge.terrain]
		return &""


## The reward for `piece` at `origin`; `board` is still without it.
static func of(board: BoardData, piece: LandPiece, origin: Vector2i) -> Reward:
	var reward := Reward.new()
	var laid: Dictionary[Vector2i, StringName] = {}
	var changed: Array[Vector2i] = []
	var coords := piece.get_board_coords(origin)
	for i in coords.size():
		var cell := board.get_cell(coords[i])
		if cell == null:
			return Reward.new()
		laid[coords[i]] = PlacementRules.landed_terrain(cell, piece.terrains[i])
		# The same land laid again is nothing new.
		if not cell.owned or cell.terrain_id != laid[coords[i]]:
			changed.append(coords[i])
	for coord in changed:
		var terrain_id := laid[coord]
		if not RESOURCES.has(terrain_id):
			continue
		for side in BoardData.NEIGHBOR_OFFSETS:
			if not laid.has(coord + side) and _land_at(board, laid, coord + side) == terrain_id:
				reward.edges.append({"cell": coord, "side": side, "terrain": terrain_id})
				_add(reward.amounts, terrain_id, EDGE_AMOUNT)
		for cell_coord in _new_region_cells(board, laid, coord):
			var cells: Array = reward.regions.get_or_add(terrain_id, [])
			if not cells.has(cell_coord):
				cells.append(cell_coord)
				_add(reward.amounts, terrain_id, REGION_CELL_AMOUNT)
	return reward


## Unpaid cells of every full block around `coord`.
static func _new_region_cells(board: BoardData, laid: Dictionary[Vector2i, StringName], coord: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for top in range(coord.y - Economy.REGION_SIZE + 1, coord.y + 1):
		for left in range(coord.x - Economy.REGION_SIZE + 1, coord.x + 1):
			var block: Array[Vector2i] = []
			for y in Economy.REGION_SIZE:
				for x in Economy.REGION_SIZE:
					if _land_at(board, laid, Vector2i(left + x, top + y)) == laid[coord]:
						block.append(Vector2i(left + x, top + y))
			if block.size() < Economy.REGION_SIZE * Economy.REGION_SIZE:
				continue
			for cell_coord in block:
				if not board.get_cell(cell_coord).region_paid and not result.has(cell_coord):
					result.append(cell_coord)
	return result


## The owned terrain at `coord` once the piece lies there; &"" for wild land or off the board.
static func _land_at(board: BoardData, laid: Dictionary[Vector2i, StringName], coord: Vector2i) -> StringName:
	if laid.has(coord):
		return laid[coord]
	var cell := board.get_cell(coord)
	return cell.terrain_id if cell != null and cell.owned else &""


static func _add(amounts: Dictionary[StringName, int], terrain_id: StringName, amount: int) -> void:
	amounts[RESOURCES[terrain_id]] = amounts.get(RESOURCES[terrain_id], 0) + amount


## The one of `cells` nearest to their middle.
static func middle_of(cells: Array) -> Vector2i:
	var sum := Vector2.ZERO
	for coord: Vector2i in cells:
		sum += Vector2(coord)
	var middle := sum / cells.size()
	var best: Vector2i = cells[0]
	for coord: Vector2i in cells:
		if Vector2(coord).distance_squared_to(middle) < Vector2(best).distance_squared_to(middle):
			best = coord
	return best


## What the pieces still in hand turn into at the end of the turn.
static func leftovers(pieces: Array[LandPiece]) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	for piece in pieces:
		if piece.kept:
			continue
		for terrain_id in piece.terrains:
			if RESOURCES.has(terrain_id):
				_add(amounts, terrain_id, LEFTOVER_AMOUNT)
	return amounts


## Land points for those pieces: one a cell, whatever the terrain (M29b).
static func leftover_points(pieces: Array[LandPiece]) -> int:
	var points := 0
	for piece in pieces:
		if not piece.kept:
			points += piece.offsets.size()
	return points

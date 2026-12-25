class_name Housing
extends RefCounted
## Nhà dân (GDD §47g, M21g): a one-cell house; finished houses of one level that fill a 2×2 or 3×3
## square become one bigger building, which houses +50% / +100% more and is upgraded, moved and
## demolished as a whole. A 2×2 block inside the 3×3 square joins it. The sizes are ordinary
## buildings (data/buildings/), so costs and refunds follow from their own data.

const HOUSE: StringName = &"house"
const BLOCK: StringName = &"house_block"
const QUARTER: StringName = &"house_quarter"
## Houses each one is made of (the build limit counts these).
const CELLS: Dictionary[StringName, int] = {HOUSE: 1, BLOCK: 4, QUARTER: 9}
## The merged kinds, biggest first: id -> side.
const MERGED: Dictionary[StringName, int] = {QUARTER: 3, BLOCK: 2}


static func count_houses(board: BoardData) -> int:
	var count := 0
	for id in CELLS:
		count += board.count_buildings(id, true) * CELLS[id]
	return count


## Houses people live in: no new foundations; one being upgraded counts, a merged one as all it
## is made of.
static func count_standing(board: BoardData) -> int:
	var count := 0
	for cell in board.get_all_cells():
		if CELLS.has(cell.building_id) and cell.coord == cell.building_origin \
				and (cell.building_turns == 0 or cell.building_upgrading):
			count += CELLS[cell.building_id]
	return count


## The biggest kind of house standing (one being upgraded counts); HOUSE when nothing is merged.
static func biggest(board: BoardData) -> StringName:
	var best := HOUSE
	for cell in board.get_all_cells():
		if CELLS.get(cell.building_id, 0) > CELLS[best] and (cell.building_turns == 0 or cell.building_upgrading):
			best = cell.building_id
	return best


## People the houses have room for; new foundations have none yet, one being upgraded keeps its own.
static func room(board: BoardData, buildings: Dictionary[StringName, BuildingData]) -> int:
	var total := 0
	for cell in board.get_all_cells():
		if CELLS.has(cell.building_id) and cell.coord == cell.building_origin and buildings.has(cell.building_id) \
				and (cell.building_turns == 0 or cell.building_upgrading):
			total += buildings[cell.building_id].people_at(cell.building_level)
	return total


## Joins every full square of houses. Returns the new buildings: [{"id", "origin", "level"}].
static func merge(board: BoardData, buildings: Dictionary[StringName, BuildingData]) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	for id in MERGED:
		if not buildings.has(id):
			continue
		for cell in board.get_all_cells():
			var level := _square_level(board, cell.coord, MERGED[id], id)
			if level == 0:
				continue
			var size := Vector2i.ONE * MERGED[id]
			for y in size.y:
				for x in size.x:
					var covered := board.get_cell(cell.coord + Vector2i(x, y))
					if covered.has_building():
						board.remove_building(covered.building_origin)
			board.place_building(id, cell.coord, size)
			board.set_building_level(cell.coord, level)
			made.append({"id": id, "origin": cell.coord, "level": level})
	return made


## The common level of the smaller houses filling the square at `corner`; 0 when they do not.
static func _square_level(board: BoardData, corner: Vector2i, side: int, id: StringName) -> int:
	var square := Rect2i(corner, Vector2i(side, side))
	var level := 0
	for y in side:
		for x in side:
			var cell := board.get_cell(corner + Vector2i(x, y))
			if cell == null or not CELLS.has(cell.building_id) or CELLS[cell.building_id] >= CELLS[id] \
					or cell.building_turns > 0 or cell.disabled_turns > 0:
				return 0
			var own := Rect2i(cell.building_origin, Vector2i.ONE * MERGED.get(cell.building_id, 1))
			if not square.encloses(own) or (level != 0 and cell.building_level != level):
				return 0
			level = cell.building_level
	return level

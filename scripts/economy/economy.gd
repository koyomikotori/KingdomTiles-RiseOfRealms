class_name Economy
extends RefCounted
## Per-turn production. Economy v2 (GDD §8): only production buildings produce, by level
## (BuildingData.yields_at); terrain `yields` are empty in the data now but still counted if set.
## Key cells double both. Fields (M14d): a production building also takes FIELD_YIELD of its
## BuildingData.field_resource from each owned, empty neighbor cell (the 8 around it) of its allowed
## terrain, doubled on a key cell; a cell next to two such buildings feeds both. Its own cell makes
## OWN_CELL_PENALTY less of that resource. Amount dictionaries map resource_id -> int.

const KEY_CELL_MULTIPLIER := 2
const FIELD_YIELD := 2
const OWN_CELL_PENALTY := 1
## M20b (GDD §45b): a 3×3 block of owned cells of one of these terrains is a Region (buildings on it
## count); a production building of that terrain standing in a region makes REGION_BONUS more.
const REGION_SIZE := 3
const REGION_BONUS := 0.25
const REGION_NAMES: Dictionary[StringName, String] = {&"farmland": "Đại điền", &"forest": "Cổ lâm", &"hill": "Mạch khoáng"}


static func cell_yield(terrain: TerrainData, is_key: bool) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if terrain == null:
		return result
	var multiplier := KEY_CELL_MULTIPLIER if is_key else 1
	for resource_id in terrain.yields:
		result[resource_id] = terrain.yields[resource_id] * multiplier
	return result


## Total produced by the player's territory in one turn.
static func board_yield(board: BoardData, terrains: Dictionary[StringName, TerrainData]) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for cell in board.get_all_cells():
		if cell.owned:
			add_into(total, cell_yield(terrains.get(cell.terrain_id), cell.is_key))
	return total


## What one building of `level` produces on its own cell per turn (less OWN_CELL_PENALTY of its
## field resource), doubled when its origin cell is a key cell. Fields come on top (field_yield).
static func building_yield(building: BuildingData, on_key_cell: bool, level: int = 1) -> Dictionary[StringName, int]:
	var result := building.yields_at(level)
	if result.has(building.field_resource):
		result[building.field_resource] = maxi(0, result[building.field_resource] - OWN_CELL_PENALTY)
	if on_key_cell:
		for resource_id in result:
			result[resource_id] *= KEY_CELL_MULTIPLIER
	return result


## What the building whose origin is `origin` takes from its fields: FIELD_YIELD per owned, empty
## neighbor cell of its allowed terrain, doubled on key cells.
static func field_yield(board: BoardData, building: BuildingData, origin: Vector2i) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if building.field_resource == &"":
		return result
	var amount := 0
	var extra := 0
	for coord in neighbor_coords(board, building, origin):
		var cell := board.get_cell(coord)
		amount += field_amount(building, cell.owned and not cell.has_building(), cell.terrain_id, cell.is_key)
		extra += extra_field_amount(building, cell.owned and not cell.has_building(), cell.terrain_id)
	if amount > 0:
		result[building.field_resource] = amount
	if extra > 0:
		var extra_id := extra_resource(building)
		result[extra_id] = result.get(extra_id, 0) + extra
	return result


## What a neighbor of another terrain gives (BuildingData.extra_fields, M20b): a lake by a farm.
static func extra_field_amount(building: BuildingData, usable: bool, terrain_id: StringName) -> int:
	return building.extra_fields.get(terrain_id, 0) if usable else 0


static func extra_resource(building: BuildingData) -> StringName:
	return building.extra_field_resource if building.extra_field_resource != &"" else building.field_resource


## What one cell gives a neighboring building with fields: FIELD_YIELD (doubled on a key cell) when
## it is usable (owned, no building on it) and of the building's terrain.
static func field_amount(building: BuildingData, usable: bool, terrain_id: StringName, is_key: bool) -> int:
	if not usable or building.field_resource == &"" or not building.allowed_terrains.has(terrain_id):
		return 0
	var per_cell := building.field_per_cell if building.field_per_cell > 0 else FIELD_YIELD
	return per_cell * (KEY_CELL_MULTIPLIER if is_key else 1)


## The cells in bounds around a building's footprint (the 8 around a 1×1 building).
static func neighbor_coords(board: BoardData, building: BuildingData, origin: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var footprint := Rect2i(origin, building.size)
	for y in range(origin.y - 1, origin.y + building.size.y + 1):
		for x in range(origin.x - 1, origin.x + building.size.x + 1):
			var coord := Vector2i(x, y)
			if not footprint.has_point(coord) and board.is_in_bounds(coord):
				result.append(coord)
	return result


## Everything a working building makes per turn: its own cell plus its fields, REGION_BONUS more in
## a region of its terrain, and the season's share for farms (M20b).
static func production(board: BoardData, building: BuildingData, cell: CellData) -> Dictionary[StringName, int]:
	var result := building_yield(building, cell.is_key, cell.building_level)
	add_into(result, field_yield(board, building, cell.building_origin))
	if in_own_region(board, building, cell.building_origin):
		for resource_id in result:
			result[resource_id] = roundi(result[resource_id] * (1.0 + REGION_BONUS))
	Seasons.apply(board.season, building.building_id, result)
	return result


## A production building of a region terrain whose origin cell lies in a region of that terrain.
static func in_own_region(board: BoardData, building: BuildingData, origin: Vector2i) -> bool:
	if building.field_resource == &"" or building.allowed_terrains.is_empty():
		return false
	var terrain_id := building.allowed_terrains[0]
	return REGION_NAMES.has(terrain_id) and in_region(board, origin, terrain_id)


## Whether `coord` is inside some REGION_SIZE × REGION_SIZE block of owned `terrain_id` cells.
static func in_region(board: BoardData, coord: Vector2i, terrain_id: StringName) -> bool:
	for top in range(coord.y - REGION_SIZE + 1, coord.y + 1):
		for left in range(coord.x - REGION_SIZE + 1, coord.x + 1):
			if _is_block(board, Vector2i(left, top), terrain_id):
				return true
	return false


static func _is_block(board: BoardData, corner: Vector2i, terrain_id: StringName) -> bool:
	for y in REGION_SIZE:
		for x in REGION_SIZE:
			var cell := board.get_cell(corner + Vector2i(x, y))
			if cell == null or not cell.owned or cell.terrain_id != terrain_id:
				return false
	return true


## Every region on the board, blocks that touch or overlap merged: [{"terrain", "cells"}].
static func regions(board: BoardData) -> Array[Dictionary]:
	var covered := {}  # coord -> terrain_id
	for cell in board.get_all_cells():
		if REGION_NAMES.has(cell.terrain_id) and _is_block(board, cell.coord, cell.terrain_id):
			for y in REGION_SIZE:
				for x in REGION_SIZE:
					covered[cell.coord + Vector2i(x, y)] = cell.terrain_id
	var result: Array[Dictionary] = []
	var seen := {}
	for start: Vector2i in covered:
		if seen.has(start):
			continue
		var terrain_id: StringName = covered[start]
		var cells: Array[Vector2i] = []
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		while not stack.is_empty():
			var coord: Vector2i = stack.pop_back()
			cells.append(coord)
			for offset in BoardData.NEIGHBOR_OFFSETS:
				var next := coord + offset
				if not seen.has(next) and covered.get(next, &"") == terrain_id:
					seen[next] = true
					stack.append(next)
		result.append({"terrain": terrain_id, "cells": cells})
	return result


## The finished production buildings with fields next to `coord`: origin -> BuildingData.
static func field_buildings_around(board: BoardData, buildings: Dictionary[StringName, BuildingData],
		coord: Vector2i) -> Dictionary:
	var result := {}
	for y in range(coord.y - 1, coord.y + 2):
		for x in range(coord.x - 1, coord.x + 2):
			var near := Vector2i(x, y)
			if near == coord or not board.is_in_bounds(near):
				continue
			var cell := board.get_cell(near)
			if cell.has_building() and not cell.is_idle() and buildings.has(cell.building_id) \
					and buildings[cell.building_id].field_resource != &"":
				result[cell.building_origin] = buildings[cell.building_id]
	return result


## What a land cell gives the working buildings around it (shown in the cell info panel).
static func cell_field_yield(board: BoardData, buildings: Dictionary[StringName, BuildingData],
		coord: Vector2i) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var cell := board.get_cell(coord)
	var around := field_buildings_around(board, buildings, coord)
	for building: BuildingData in around.values():
		var amount := field_amount(building, cell.owned and not cell.has_building(), cell.terrain_id, cell.is_key)
		if amount > 0:
			result[building.field_resource] = result.get(building.field_resource, 0) + amount
		var extra := extra_field_amount(building, cell.owned and not cell.has_building(), cell.terrain_id)
		if extra > 0:
			result[extra_resource(building)] = result.get(extra_resource(building), 0) + extra
	return result


## Total produced by every production building in one turn (each counted once, at its origin,
## with its fields). Buildings under construction produce nothing (GDD §8, M12d).
static func buildings_yield(board: BoardData, buildings: Dictionary[StringName, BuildingData]) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for cell in board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and buildings.has(cell.building_id) \
				and not cell.is_idle():
			add_into(total, production(board, buildings[cell.building_id], cell))
	return total


## How the per-turn yield would change if `piece` were placed at `origin`, fields included when
## `buildings` is given. Assumes the placement is valid (pieces never cover a building); covered
## cells lose their old yield.
static func placement_delta(board: BoardData, piece: LandPiece, origin: Vector2i,
		terrains: Dictionary[StringName, TerrainData],
		buildings: Dictionary[StringName, BuildingData] = {}) -> Dictionary[StringName, int]:
	var delta: Dictionary[StringName, int] = {}
	var coords := piece.get_board_coords(origin)
	for i in coords.size():
		var cell := board.get_cell(coords[i])
		# Lakes and mountains stay what they are under new land (M20b).
		var terrain_id := PlacementRules.landed_terrain(cell, piece.terrains[i])
		var is_key := piece.is_key_cell(i) and terrain_id == piece.terrains[i]
		if cell.owned:
			add_into(delta, cell_yield(terrains.get(cell.terrain_id), cell.is_key), -1)
		add_into(delta, cell_yield(terrains.get(terrain_id), is_key))
		for building: BuildingData in field_buildings_around(board, buildings, coords[i]).values():
			var change := field_amount(building, true, terrain_id, is_key) \
					- field_amount(building, cell.owned, cell.terrain_id, cell.is_key)
			delta[building.field_resource] = delta.get(building.field_resource, 0) + change
			var extra := extra_field_amount(building, true, terrain_id) - extra_field_amount(building, cell.owned, cell.terrain_id)
			if extra != 0:
				delta[extra_resource(building)] = delta.get(extra_resource(building), 0) + extra
	for resource_id in delta.keys():
		if delta[resource_id] == 0:
			delta.erase(resource_id)
	return delta


## Adds `amounts` (times `sign`) into `target` in place.
static func add_into(target: Dictionary[StringName, int], amounts: Dictionary[StringName, int], sign: int = 1) -> void:
	for resource_id in amounts:
		target[resource_id] = target.get(resource_id, 0) + amounts[resource_id] * sign

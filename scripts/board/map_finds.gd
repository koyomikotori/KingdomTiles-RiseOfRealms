class_name MapFinds
extends RefCounted
## What happens on the kingdom map (M23c, GDD §49c), owned by KingdomState. Two sources:
## - `hidden`: finds lying unseen in the wild land; claiming the cell uncovers them.
## - `marks`: things that show on our own land, a new one every SPAWN_EVERY turns: an exclamation mark
##   (an event), a treasure or a dungeon. The first two leave by themselves; bandits pour out of a
##   dungeon left too long and make (or widen) a bandit zone, in the realm phase too.
## Pure logic with its own random numbers (seed + 15).

const EVENT := &"event"
const TREASURE := &"treasure"
const DUNGEON := &"dungeon"
const VILLAGE := &"village"
const SHRINE := &"shrine"

## One hidden find for this many wild cells.
const CELLS_PER_FIND := 16
## No dungeons before this castle level: a young kingdom has enough to fight.
const DUNGEON_CASTLE := 2
const HIDDEN_WEIGHTS: Dictionary[StringName, float] = {TREASURE: 45, VILLAGE: 22, SHRINE: 18, DUNGEON: 15}
const MARK_WEIGHTS: Dictionary[StringName, float] = {EVENT: 45, TREASURE: 30, DUNGEON: 25}
const FIRST_TURN := 4
const SPAWN_EVERY := Vector2i(3, 5)
## Turns a mark stays.
const LIFE: Dictionary[StringName, int] = {EVENT: 4, TREASURE: 4, DUNGEON: 6}
## The events behind the finds (EventData.scripted: never rolled by EventSystem).
const VILLAGE_EVENT := &"map_village"
const SHRINE_EVENT := &"map_shrine"
const LAND_EVENTS: Array[StringName] = [&"map_traveler", &"map_dispute", &"map_broken_cart", &"map_old_well", &"map_hot_spring"]

const BASIC: Array[StringName] = [&"food", &"wood", &"stone"]
const RARE: Array[StringName] = [&"ore", &"hardwood", &"horses"]
const TREASURE_ITEM := 0.15
const TREASURE_RARE := 0.3
const TREASURE_BASIC_AMOUNT := Vector2i(20, 40)
const TREASURE_RARE_AMOUNT := Vector2i(8, 15)
const TREASURE_ITEM_ODDS: Array = [55, 32, 11, 2, 0]
## A treasure holds this much more per castle level above 1.
const PER_CASTLE_LEVEL := 0.3


class Mark:
	extends RefCounted
	var coord := Vector2i.ZERO
	var kind: StringName
	var event_id: StringName
	## End of turns left before it leaves (or the bandits come out).
	var turns_left := 0


var hidden: Dictionary[Vector2i, StringName] = {}
var marks: Array[Mark] = []
var next_turn := FIRST_TURN
## Dungeons cleared to the bottom so far: later ones hold more.
var cleared := 0
var last_event: StringName = &""
var rng := RandomNumberGenerator.new()


## Hides finds in the wild cells of `area` (the whole board when empty).
func scatter(board: BoardData, area: Rect2i = Rect2i()) -> void:
	var wild: Array[Vector2i] = []
	for cell in board.get_all_cells():
		if not cell.owned and not cell.has_terrain() and not hidden.has(cell.coord) \
				and (not area.has_area() or area.has_point(cell.coord)):
			wild.append(cell.coord)
	for i in roundi(wild.size() / float(CELLS_PER_FIND)):
		var coord: Vector2i = wild.pop_at(rng.randi_range(0, wild.size() - 1))
		hidden[coord] = _pick(HIDDEN_WEIGHTS)


## Land just claimed at `coords`: what lay there becomes a mark (a dungeon a treasure instead before
## DUNGEON_CASTLE). Returns the new marks.
func uncover(coords: Array[Vector2i], castle_level: int = DUNGEON_CASTLE) -> Array[Mark]:
	var found: Array[Mark] = []
	for coord in coords:
		if not hidden.has(coord):
			continue
		var kind := hidden[coord]
		hidden.erase(coord)
		if kind == DUNGEON and castle_level < DUNGEON_CASTLE:
			kind = TREASURE
		match kind:
			VILLAGE:
				found.append(_add(coord, EVENT, VILLAGE_EVENT))
			SHRINE:
				found.append(_add(coord, EVENT, SHRINE_EVENT))
			_:
				found.append(_add(coord, kind))
	return found


func mark_at(coord: Vector2i) -> Mark:
	for mark in marks:
		if mark.coord == coord:
			return mark
	return null


func remove(mark: Mark) -> void:
	marks.erase(mark)


## The end of a turn (`turn` = the one that begins). Returns the dungeons whose bandits come out.
func end_turn(board: BoardData, turn: int, castle_level: int = DUNGEON_CASTLE) -> Array[Vector2i]:
	var poured: Array[Vector2i] = []
	for mark in marks.duplicate():
		var cell := board.get_cell(mark.coord)
		if cell == null or not cell.owned or cell.occupied:
			marks.erase(mark)
			continue
		if mark.kind == DUNGEON and castle_level < DUNGEON_CASTLE:  # older saves
			marks.erase(mark)
			continue
		mark.turns_left -= 1
		if mark.turns_left <= 0:
			marks.erase(mark)
			if mark.kind == DUNGEON:
				poured.append(mark.coord)
	if turn >= next_turn:
		next_turn = turn + rng.randi_range(SPAWN_EVERY.x, SPAWN_EVERY.y)
		_spawn(board, castle_level)
	return poured


## A new mark on free land of ours; at most one dungeon at a time.
func _spawn(board: BoardData, castle_level: int = DUNGEON_CASTLE) -> Mark:
	var free: Array[Vector2i] = []
	for cell in board.get_all_cells():
		if cell.owned and not cell.has_building() and not cell.occupied and not BoardData.is_fixed(cell) \
				and mark_at(cell.coord) == null:
			free.append(cell.coord)
	if free.is_empty():
		return null
	var kind := _pick(MARK_WEIGHTS)
	if kind == DUNGEON and (castle_level < DUNGEON_CASTLE
			or marks.any(func(mark: Mark) -> bool: return mark.kind == DUNGEON)):
		kind = EVENT
	var event_id: StringName = &""
	if kind == EVENT:
		var choices := LAND_EVENTS.filter(func(id: StringName) -> bool: return id != last_event)
		event_id = choices[rng.randi_range(0, choices.size() - 1)]
		last_event = event_id
	return _add(free[rng.randi_range(0, free.size() - 1)], kind, event_id)


func _add(coord: Vector2i, kind: StringName, event_id: StringName = &"") -> Mark:
	var mark := Mark.new()
	mark.coord = coord
	mark.kind = kind
	mark.event_id = event_id
	mark.turns_left = LIFE[kind]
	marks.append(mark)
	return mark


func _pick(weights: Dictionary[StringName, float]) -> StringName:
	return weights.keys()[rng.rand_weighted(PackedFloat32Array(weights.values()))]


## What a treasure holds: {"amounts"} or {"amounts": {}, "rarity"} for an item.
func roll_treasure(castle_level: int) -> Dictionary:
	var amounts: Dictionary[StringName, int] = {}
	var roll := rng.randf()
	if roll < TREASURE_ITEM:
		return {"amounts": amounts, "rarity": rng.rand_weighted(PackedFloat32Array(TREASURE_ITEM_ODDS))}
	var rare := roll < TREASURE_ITEM + TREASURE_RARE
	var kinds := RARE if rare else BASIC
	var span := TREASURE_RARE_AMOUNT if rare else TREASURE_BASIC_AMOUNT
	amounts[kinds[rng.randi_range(0, kinds.size() - 1)]] = roundi(rng.randi_range(span.x, span.y) \
			* (1.0 + PER_CASTLE_LEVEL * (castle_level - 1)))
	return {"amounts": amounts}


## The board grew on its top or left side: everything moves by `offset`.
func shift(offset: Vector2i) -> void:
	if offset == Vector2i.ZERO:
		return
	var moved: Dictionary[Vector2i, StringName] = {}
	for coord in hidden:
		moved[coord + offset] = hidden[coord]
	hidden = moved
	for mark in marks:
		mark.coord += offset


# --- Save (GDD §10.1) ---------------------------------------------------------------------

func to_save() -> Dictionary:
	return {"hidden": hidden.keys().map(func(c: Vector2i) -> Array: return [c.x, c.y, String(hidden[c])]),
			"marks": marks.map(func(m: Mark) -> Dictionary: return {"x": m.coord.x, "y": m.coord.y, "kind": String(m.kind),
					"event": String(m.event_id), "turns": m.turns_left}),
			"next_turn": next_turn, "cleared": cleared, "last_event": String(last_event)}


## A save from before M23c ({}) gets finds in the wild land it still has.
func load_save(data: Dictionary, board: BoardData, turn: int) -> void:
	hidden.clear()
	marks.clear()
	if data.is_empty():
		next_turn = maxi(FIRST_TURN, turn + SPAWN_EVERY.x)
		scatter(board)
		return
	for entry: Array in data.hidden:
		hidden[Vector2i(int(entry[0]), int(entry[1]))] = StringName(entry[2])
	for entry: Dictionary in data.marks:
		var mark := _add(Vector2i(int(entry.x), int(entry.y)), StringName(entry.kind), StringName(entry.event))
		mark.turns_left = int(entry.turns)
	next_turn = int(data.next_turn)
	cleared = int(data.cleared)
	last_event = StringName(data.last_event)

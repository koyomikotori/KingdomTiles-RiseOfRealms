class_name PieceHand
extends RefCounted
## The land pieces the player can currently place.
## M20a (GDD §45a): one piece may be kept in `held` (it is not discarded at the end of the turn,
## for as long as the player likes), and the next turn's hand is drawn ahead into `upcoming`.
## Both are locked at first: `hold_unlocked` and `preview_count` (0 … hand_size pieces of
## `upcoming` shown) follow the castle level (KingdomState.sync_hand_unlocks; not saved).

signal changed

const DEFAULT_SIZE := 3

var pieces: Array[LandPiece] = []
var hand_size: int
## The piece kept for later, or null.
var held: LandPiece
## The next turn's hand (hand_size pieces once dealt).
var upcoming: Array[LandPiece] = []
var hold_unlocked := false
## How many of the upcoming pieces the player sees.
var preview_count := 0
var _generator: PieceGenerator


func _init(generator: PieceGenerator, p_hand_size: int = DEFAULT_SIZE) -> void:
	_generator = generator
	hand_size = p_hand_size


## Tops the hand up to hand_size pieces.
func refill() -> void:
	while pieces.size() < hand_size:
		pieces.append(_generator.generate())
	changed.emit()


## Seasons (M20b): the terrain mix of the pieces drawn from now on (PieceGenerator.set_terrain_scale).
func set_terrain_scale(scale: Dictionary) -> void:
	_generator.set_terrain_scale(scale)


## Discards any remaining pieces (not the held one nor the bought ones): the upcoming pieces become the hand and
## the turn after's are drawn.
func deal_new_hand() -> void:
	var bought := pieces.filter(func(piece: LandPiece) -> bool: return piece.kept)
	pieces.clear()
	if upcoming.size() < hand_size:
		fill_upcoming()
	pieces.append_array(upcoming)
	pieces.append_array(bought)
	upcoming.clear()
	fill_upcoming()
	changed.emit()


## Draws the next turn's pieces up to hand_size.
func fill_upcoming() -> void:
	while upcoming.size() < hand_size:
		upcoming.append(_generator.generate())


## Puts the piece at `index` in the hold; the piece held before (if any) takes its place.
func hold(index: int) -> void:
	if not hold_unlocked or index < 0 or index >= pieces.size():
		return
	var piece := pieces[index]
	if held == null:
		pieces.remove_at(index)
	else:
		pieces[index] = held
	held = piece
	changed.emit()


## The held piece goes back to the hand (last); returns its index, or -1 when nothing is held.
func take_held() -> int:
	if held == null:
		return -1
	pieces.append(held)
	held = null
	changed.emit()
	return pieces.size() - 1


## Adds `count` pieces beyond the hand size (an event's gift); they go at the next deal like the rest.
func draw_extra(count: int) -> void:
	for i in count:
		pieces.append(_generator.generate())
	changed.emit()


## A bought piece (LandPiece.kept).
func add(piece: LandPiece) -> void:
	pieces.append(piece)
	changed.emit()


## The turn's own pieces still in hand (bought ones may wait).
func count_fresh() -> int:
	return pieces.filter(func(piece: LandPiece) -> bool: return not piece.kept).size()


## Removes and returns the piece at `index`. Call only after a successful placement.
func take(index: int) -> LandPiece:
	var piece := pieces[index]
	pieces.remove_at(index)
	changed.emit()
	return piece


func is_empty() -> bool:
	return pieces.is_empty()


func to_save() -> Array:
	var result: Array = []
	for piece in pieces:
		result.append(piece.to_save())
	return result


## {"held": piece or {}, "upcoming": [...]} (M20a), saved beside the hand.
func extra_to_save() -> Dictionary:
	return {"held": held.to_save() if held != null else {},
			"upcoming": upcoming.map(func(piece: LandPiece) -> Dictionary: return piece.to_save())}


## Puts back the pieces a saved hand held (no new draw). `extra`: extra_to_save(); a save from
## before M20a has none, and the upcoming pieces are drawn now.
func load_save(data: Array, extra: Dictionary = {}) -> void:
	pieces.clear()
	for entry: Dictionary in data:
		pieces.append(LandPiece.from_save(entry))
	var held_data: Dictionary = extra.get("held", {})
	held = LandPiece.from_save(held_data) if not held_data.is_empty() else null
	upcoming.clear()
	for entry: Dictionary in extra.get("upcoming", []):
		upcoming.append(LandPiece.from_save(entry))
	fill_upcoming()
	changed.emit()

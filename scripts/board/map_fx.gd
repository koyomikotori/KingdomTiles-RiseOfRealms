class_name MapFx
extends RefCounted
## The short effects on the kingdom map (GDD §48a, M22a), in the board's own pixels: fireworks over
## buildings just finished, what each building made floating up, and land pieces dropping into place
## with a puff of dust. Pure logic: MapFxView draws it and plays `sounds`. Nothing here touches the
## game state.

## Every building's fireworks go on this long, so the player has time to zoom out and find them.
const SHOW_TIME := 6.0
## No rocket is launched in the last part of a show (its sparks still have to fall).
const LAST_ROCKET := 1.1
## Several buildings start one after the other, at most MAX_STAGGER late.
const STAGGER := 0.2
const MAX_STAGGER := 1.0
const ROCKET_EVERY := Vector2(0.45, 0.8)
const ROCKET_TIME := 0.45
const ROCKET_HEIGHT := Vector2(52.0, 84.0)
const ROCKET_SPREAD := 22.0
const SPARKS := 24
const SPARK_SPEED := 105.0
const SPARK_LIFE := 0.95
const SPARK_DRAG := 2.2
const GRAVITY := 38.0
## The castle and merged homes get larger fireworks.
const BIG := 1.5
const COLORS: Array[Color] = [Color("ff5a4e"), Color("ffd23f"), Color("6fe36b"), Color("5cc8ff"), Color("ff8ad8"), Color("ffffff")]

const GAIN_TIME := 1.7
const GAIN_STAGGER := 0.06
const GAIN_RISE := 30.0

## Land matches (M23b) come up once the land has fallen, one after the other, on rising notes.
const MATCH_DELAY := 0.25
const MATCH_STAGGER := 0.11
const MATCH_NOTES := 6

const DROP_TIME := 0.2
const DROP_STAGGER := 0.04
const DROP_HEIGHT := 16.0
const PUFFS := 5
const PUFF_LIFE := 0.45


class Show:
	extends RefCounted
	var origin := Vector2i.ZERO
	var cells := Vector2i.ONE
	var text := ""
	var big := false
	## Seconds since the fireworks began; negative while waiting for its turn.
	var age := 0.0
	var next_rocket := 0.0

	## The middle of the building's top edge.
	func top() -> Vector2:
		return BoardView.cell_to_local(origin) + Vector2(cells.x * BoardView.TILE_SIZE * 0.5, 6.0)


class Rocket:
	extends RefCounted
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var color := Color.WHITE
	var big := false
	var age := 0.0

	func pos() -> Vector2:
		var t := clampf(age / ROCKET_TIME, 0.0, 1.0)
		return from.lerp(to, 1.0 - (1.0 - t) * (1.0 - t))


class Spark:
	extends RefCounted
	var pos := Vector2.ZERO
	var velocity := Vector2.ZERO
	var color := Color.WHITE
	var life := 1.0
	var age := 0.0


class Gain:
	extends RefCounted
	var origin := Vector2i.ZERO
	var cells := Vector2i.ONE
	var resource_id: StringName
	var amount := 0
	## Rows above the building (a farm by a lake makes two things).
	var row := 0
	## Which note it plays as it appears (land matches, 1 up); 0 = none.
	var note := 0
	var age := 0.0


class Drop:
	extends RefCounted
	var coord := Vector2i.ZERO
	var terrain_id: StringName
	var age := 0.0

	## Pixels still above the ground.
	func height() -> float:
		var t := clampf(age / DROP_TIME, 0.0, 1.0)
		return DROP_HEIGHT * (1.0 - t * t)


class Puff:
	extends RefCounted
	var pos := Vector2.ZERO
	var velocity := Vector2.ZERO
	var age := 0.0


var shows: Array[Show] = []
var rockets: Array[Rocket] = []
var sparks: Array[Spark] = []
var gains: Array[Gain] = []
var drops: Array[Drop] = []
var puffs: Array[Puff] = []
## Effects to play since the last look; the view empties it.
var sounds: Array[StringName] = []
## Buildings whose fireworks just began (the board view makes them hop); the view empties it.
var popped: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value


# --- What to show ---------------------------------------------------------------------------

## The fireworks for the report's `completed` entries (KingdomState._advance_construction):
## [{"origin", "text", "big"}], one per building still standing on the board (homes that merged this
## very turn are only celebrated as the merged one).
static func celebrations(board: BoardData, completed: Array) -> Array[Dictionary]:
	var found: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in completed:
		var origin: Vector2i = entry.get("origin", castle_origin(board))
		var cell := board.get_cell(origin)
		if cell == null or not cell.has_building():
			continue
		var is_castle := cell.building_id == BoardData.CASTLE_ID
		var merged := cell.building_id in [Housing.BLOCK, Housing.QUARTER]
		var text := "Hoàn thành!"
		if is_castle:
			text = "Thành cấp %d!" % entry.level
		elif entry.upgrade:
			text = "Cấp %d!" % entry.level
		elif merged:
			text = "%s!" % entry.name
		found[cell.building_origin] = {"origin": cell.building_origin, "text": text, "big": is_castle or merged}
	var result: Array[Dictionary] = []
	result.assign(found.values())
	return result


static func castle_origin(board: BoardData) -> Vector2i:
	for cell in board.get_all_cells():
		if cell.building_id == BoardData.CASTLE_ID:
			return cell.building_origin
	return Vector2i(-1, -1)


## What every building makes this turn, as its own window tells it: [{"origin", "amounts"}].
static func building_gains(state: KingdomState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not state.buildings_supplied:
		return result
	for cell in state.board.get_all_cells():
		if not cell.has_building() or cell.coord != cell.building_origin or cell.is_idle() \
				or not state.buildings.has(cell.building_id):
			continue
		var amounts := Economy.production(state.board, state.buildings[cell.building_id], cell)
		for resource_id: StringName in amounts.keys():
			amounts[resource_id] = roundi(amounts[resource_id] * state.work_share(cell))
			if amounts[resource_id] <= 0:
				amounts.erase(resource_id)
		if not amounts.is_empty():
			result.append({"origin": cell.coord, "amounts": amounts})
	return result


# --- Starting -------------------------------------------------------------------------------

func celebrate(board: BoardData, entries: Array[Dictionary]) -> void:
	for entry in entries:
		var show := Show.new()
		show.origin = entry.origin
		show.cells = _cells_of(board, entry.origin)
		show.text = entry.text
		show.big = entry.big
		show.age = -minf(shows.size() * STAGGER, MAX_STAGGER)
		shows.append(show)


func show_gains(board: BoardData, entries: Array[Dictionary]) -> void:
	for i in entries.size():
		var row := 0
		for resource_id: StringName in entries[i].amounts:
			var gain := Gain.new()
			gain.origin = entries[i].origin
			gain.cells = _cells_of(board, gain.origin)
			gain.resource_id = resource_id
			gain.amount = entries[i].amounts[resource_id]
			gain.row = row
			gain.age = -minf(i * GAIN_STAGGER, MAX_STAGGER)
			gains.append(gain)
			row += 1
	if not entries.is_empty():
		sounds.append(&"collect")


## What a land piece paid at once: +N over each cell with matching edges, then the region's sum in
## its middle, with fireworks when the region is a new one.
func show_match(reward: LandMatch.Reward) -> void:
	var per_cell: Dictionary[Vector2i, int] = {}
	for edge in reward.edges:
		per_cell[edge.cell] = per_cell.get(edge.cell, 0) + LandMatch.EDGE_AMOUNT
	var note := 0
	for coord in per_cell:
		note += 1
		_match_gain(coord, reward.resource_at(coord), per_cell[coord], note)
	for terrain_id in reward.regions:
		var cells: Array = reward.regions[terrain_id]
		note += 1
		var middle: Vector2i = LandMatch.middle_of(cells)
		var gain := _match_gain(middle, LandMatch.RESOURCES[terrain_id], cells.size() * LandMatch.REGION_CELL_AMOUNT, note)
		if cells.size() >= Economy.REGION_SIZE * Economy.REGION_SIZE:
			var show := Show.new()
			# Over the region's top edge: the sum floats in its middle.
			show.origin = Vector2i(middle.x, cells.reduce(func(top: int, coord: Vector2i) -> int: return mini(top, coord.y), middle.y))
			show.text = "%s!" % Economy.REGION_NAMES[terrain_id]
			show.age = gain.age
			shows.append(show)


## What a treasure at `coord` held.
func show_find(coord: Vector2i, amounts: Dictionary) -> void:
	var note := 0
	for resource_id: StringName in amounts:
		note += 1
		_match_gain(coord, resource_id, amounts[resource_id], note)


func _match_gain(coord: Vector2i, resource_id: StringName, amount: int, note: int) -> Gain:
	var gain := Gain.new()
	gain.origin = coord
	gain.resource_id = resource_id
	gain.amount = amount
	gain.note = note
	gain.age = -MATCH_DELAY - (note - 1) * MATCH_STAGGER
	gains.append(gain)
	return gain


## Land just placed at `coords` falls into place (lakes and mountains were there before).
func drop(board: BoardData, coords: Array[Vector2i]) -> void:
	for coord in coords:
		var cell := board.get_cell(coord)
		if cell == null or BoardData.is_fixed(cell):
			continue
		var piece := Drop.new()
		piece.coord = coord
		piece.terrain_id = cell.terrain_id
		piece.age = -drops.size() * DROP_STAGGER
		drops.append(piece)


func clear() -> void:
	for list: Array in [shows, rockets, sparks, gains, drops, puffs, sounds, popped]:
		list.clear()


func is_active() -> bool:
	return not (shows.is_empty() and rockets.is_empty() and sparks.is_empty() and gains.is_empty()
			and drops.is_empty() and puffs.is_empty())


## Cells whose land is still in the air (BoardView leaves them bare).
func falling_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for piece in drops:
		result.append(piece.coord)
	return result


## The board grew: everything moves with its building.
func shift(by: Vector2i) -> void:
	var pixels := BoardView.cell_to_local(by)
	for show in shows:
		show.origin += by
	for gain in gains:
		gain.origin += by
	for piece in drops:
		piece.coord += by
	for rocket in rockets:
		rocket.from += pixels
		rocket.to += pixels
	for spark in sparks:
		spark.pos += pixels
	for puff in puffs:
		puff.pos += pixels


static func _cells_of(board: BoardData, origin: Vector2i) -> Vector2i:
	var end := origin
	for cell in board.get_building_cells(origin):
		end = end.max(cell.coord)
	return end - origin + Vector2i.ONE


# --- Time -----------------------------------------------------------------------------------

func update(delta: float) -> void:
	for show in shows:
		var waiting := show.age < 0.0 or is_zero_approx(show.age)
		show.age += delta
		if show.age < 0.0:
			continue
		if waiting:
			popped.append(show.origin)
		show.next_rocket -= delta
		if show.next_rocket <= 0.0 and show.age < SHOW_TIME - LAST_ROCKET:
			show.next_rocket = _rng.randf_range(ROCKET_EVERY.x, ROCKET_EVERY.y) / (BIG if show.big else 1.0)
			_launch(show)
	shows = shows.filter(func(show: Show) -> bool: return show.age < SHOW_TIME)
	for rocket in rockets:
		rocket.age += delta
		if rocket.age >= ROCKET_TIME:
			_burst(rocket)
	rockets = rockets.filter(func(rocket: Rocket) -> bool: return rocket.age < ROCKET_TIME)
	for spark in sparks:
		spark.age += delta
		spark.velocity *= maxf(0.0, 1.0 - SPARK_DRAG * delta)
		spark.velocity.y += GRAVITY * delta
		spark.pos += spark.velocity * delta
	sparks = sparks.filter(func(spark: Spark) -> bool: return spark.age < spark.life)
	for gain in gains:
		if gain.note > 0 and gain.age < 0.0 and gain.age + delta >= 0.0:
			sounds.append(StringName("match_%d" % mini(gain.note, MATCH_NOTES)))
		gain.age += delta
	gains = gains.filter(func(gain: Gain) -> bool: return gain.age < GAIN_TIME)
	for piece in drops:
		piece.age += delta
		if piece.age >= DROP_TIME:
			_dust(piece.coord)
	drops = drops.filter(func(piece: Drop) -> bool: return piece.age < DROP_TIME)
	for puff in puffs:
		puff.age += delta
		puff.velocity *= maxf(0.0, 1.0 - 3.0 * delta)
		puff.pos += puff.velocity * delta
	puffs = puffs.filter(func(puff: Puff) -> bool: return puff.age < PUFF_LIFE)


func _launch(show: Show) -> void:
	var rocket := Rocket.new()
	var size := BIG if show.big else 1.0
	rocket.from = show.top()
	rocket.to = rocket.from + Vector2(_rng.randf_range(-ROCKET_SPREAD, ROCKET_SPREAD),
			-_rng.randf_range(ROCKET_HEIGHT.x, ROCKET_HEIGHT.y)) * size
	rocket.color = COLORS[_rng.randi() % COLORS.size()]
	rocket.big = show.big
	rockets.append(rocket)
	sounds.append(&"firework_up")


func _burst(rocket: Rocket) -> void:
	var size := BIG if rocket.big else 1.0
	var count := roundi(SPARKS * size)
	var second := COLORS[_rng.randi() % COLORS.size()]
	var turn := _rng.randf() * TAU
	for i in count:
		var spark := Spark.new()
		spark.pos = rocket.to
		# Every third spark is slower and of a second color: an inner ring.
		var inner := i % 3 == 0
		spark.velocity = Vector2.from_angle(turn + TAU * i / count) * SPARK_SPEED * size \
				* (0.5 if inner else 1.0) * _rng.randf_range(0.85, 1.1)
		spark.color = second if inner else rocket.color
		spark.life = SPARK_LIFE * _rng.randf_range(0.75, 1.1)
		sparks.append(spark)
	sounds.append(&"firework")


func _dust(coord: Vector2i) -> void:
	var rect := Rect2(BoardView.cell_to_local(coord), Vector2.ONE * BoardView.TILE_SIZE)
	for i in PUFFS:
		var puff := Puff.new()
		var side := float(i) / (PUFFS - 1)
		puff.pos = Vector2(lerpf(rect.position.x + 4, rect.end.x - 4, side), rect.end.y - 4)
		puff.velocity = Vector2((side - 0.5) * 70.0, _rng.randf_range(-26.0, -10.0))
		puffs.append(puff)

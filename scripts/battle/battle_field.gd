class_name BattleField
extends RefCounted
## M21b (GDD §47b): where a battle is fought and in what weather. Terrain comes from the place
## (the board's edge, the clan's land on the world map, the realm town); weather is rolled by the
## season. Read by BattleSimulator through the BattleRecord (`terrain`, `weather`). The weather may
## turn once during the battle (M27c, plan_change); the terrain stays.

enum Terrain { PLAIN, FOREST, HILL }
enum Weather { SUNNY, RAIN, FOG, WIND, SNOW }

const TERRAIN_NAMES: Array[String] = ["Đồng bằng", "Rừng", "Đồi"]
const WEATHER_NAMES: Array[String] = ["Nắng", "Mưa", "Sương mù", "Gió lớn", "Tuyết"]
const TERRAIN_ICONS: Array[StringName] = [&"terrain_plain", &"terrain_forest", &"terrain_hill"]
const WEATHER_ICONS: Array[StringName] = [&"weather_sunny", &"weather_rain", &"weather_fog", &"weather_wind",
		&"weather_snow"]

## Forest: cavalry charges and arrows lose some of their bite among the trees.
const FOREST_CAVALRY_CHARGE := 0.6
const FOREST_ARROWS := 0.75
## Hill: the defender holds the high ground (melee defense and shooting).
const HILL_DEFENSE := 1.15
const HILL_SHOOTING := 1.15
## Rain: wet powder and bowstrings; fire burns poorly.
const RAIN_GUNS := 0.5
const RAIN_ARROWS := 0.8
const RAIN_FIRE := 0.5
## Fog: shooting is blind until it lifts, FOG_TIME battle-seconds after it came.
const FOG_SHOOTING := 0.6
const FOG_TIME := 20.0
## Wind: arrows drift, fire spreads.
const WIND_ARROWS := 0.85
const WIND_FIRE := 1.5
## Snow: horses struggle, the cold slows getting one's breath back.
const SNOW_CAVALRY_CHARGE := 0.75
const SNOW_REST := 0.5

## M27c (GDD §53c): the weather turns once in this share of the battles, unannounced, at a moment
## between CHANGE_FROM and CHANGE_TO battle-seconds; the picture fades over CHANGE_FADE.
const CHANGE_CHANCE := 0.35
const CHANGE_FROM := 20.0
const CHANGE_TO := 45.0
const CHANGE_FADE := 3.0
## Said on the battlefield when the weather turns, in Weather order.
const CHANGE_LINES: Array[String] = ["Trời quang mây tạnh!", "Trời đổ mưa!", "Sương mù kéo tới!", "Gió lớn nổi lên!",
		"Tuyết bắt đầu rơi!"]

## Weather weights by season (Seasons.Season), in Weather order.
const WEATHER_WEIGHTS: Array[Array] = [
	[50, 30, 20, 0, 0],  # spring
	[60, 25, 0, 15, 0],  # summer
	[45, 10, 15, 30, 0],  # autumn
	[40, 0, 10, 10, 40],  # winter
]
## Terrain weights where the place says nothing (events, realm towns by hash).
const TERRAIN_WEIGHTS: Array[int] = [50, 25, 25]
## Share of the cells looked at that makes a forest or hill battle.
const TERRAIN_SHARE := 0.35
## Width of the board strip an invader comes through.
const EDGE_DEPTH := 3


static func roll_weather(season: int, rng: RandomNumberGenerator) -> int:
	return _pick(WEATHER_WEIGHTS[clampi(season, 0, WEATHER_WEIGHTS.size() - 1)], rng.randf())


## Whether, when and to what the weather turns in a battle that starts in `weather`: {} for never,
## else {"time": float, "weather": int} (another weather of the same season).
static func plan_change(season: int, weather: int, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() >= CHANGE_CHANCE:
		return {}
	var weights: Array = WEATHER_WEIGHTS[clampi(season, 0, WEATHER_WEIGHTS.size() - 1)].duplicate()
	weights[weather] = 0
	return {"time": rng.randf_range(CHANGE_FROM, CHANGE_TO), "weather": _pick(weights, rng.randf())}


static func roll_terrain(rng: RandomNumberGenerator) -> int:
	return _pick(TERRAIN_WEIGHTS, rng.randf())


## The same terrain for a place every time (realm towns): picked from TERRAIN_WEIGHTS by its id.
static func terrain_of_key(key: String) -> int:
	# md5, not hash(): String.hash() of "town_1", "town_2"… come out nearly the same.
	return _pick(TERRAIN_WEIGHTS, float(key.md5_text().substr(0, 6).hex_to_int() % 1000) / 1000.0)


## Terrain from board cells (terrain ids): forest or hill when they make up TERRAIN_SHARE.
static func terrain_of_cells(terrain_ids: Array) -> int:
	if terrain_ids.is_empty():
		return Terrain.PLAIN
	var forest := 0
	var hill := 0
	for id in terrain_ids:
		if id == &"forest":
			forest += 1
		elif id == &"hill" or id == &"mountain":
			hill += 1
	var total := float(terrain_ids.size())
	if forest >= hill and forest / total >= TERRAIN_SHARE:
		return Terrain.FOREST
	if hill / total >= TERRAIN_SHARE:
		return Terrain.HILL
	return Terrain.PLAIN


## The terrain ids of the owned board strip EDGE_DEPTH deep on `direction`'s side (ClanData.Direction).
static func edge_terrains(board: BoardData, direction: int) -> Array:
	var result := []
	for y in board.height:
		for x in board.width:
			var near: bool
			match direction:
				ClanData.Direction.NORTH:
					near = y < EDGE_DEPTH
				ClanData.Direction.SOUTH:
					near = y >= board.height - EDGE_DEPTH
				ClanData.Direction.WEST:
					near = x < EDGE_DEPTH
				ClanData.Direction.EAST:
					near = x >= board.width - EDGE_DEPTH
				_:
					near = mini(mini(x, y), mini(board.width - 1 - x, board.height - 1 - y)) < EDGE_DEPTH
			if not near:
				continue
			var cell := board.get_cell(Vector2i(x, y))
			if cell != null and cell.owned:
				result.append(cell.terrain_id)
	return result


static func describe(terrain: int, weather: int) -> String:
	return "%s · %s" % [TERRAIN_NAMES[terrain], WEATHER_NAMES[weather]]


static func _pick(weights: Array, roll: float) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	var at := roll * total
	for i in weights.size():
		at -= weights[i]
		if at < 0.0:
			return i
	return weights.size() - 1

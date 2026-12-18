extends "res://tests/test_suite.gd"
## M21b (GDD §47b): battle terrain from the place, weather from the season, and what they do.

var unit_list := UnitData.load_all()


func _units() -> Dictionary:
	var by_id := {}
	for unit in unit_list:
		by_id[unit.unit_id] = unit
	return by_id


func _side(pairs: Array) -> BattleSide:
	var side := BattleSide.new("test")
	for pair in pairs:
		side.add_unit(pair[0], pair[1])
	return side


func _charge_kills(terrain: int, weather: int) -> float:
	var units := _units()
	var riders := _side([[units[&"heavy_cavalry"], 40]])
	var foot := _side([[units[&"swordsman"], 120]])
	var simulator := BattleSimulator.new(riders, foot, 4).set_field(terrain, weather)
	for i in 80:
		simulator.step()
	return riders.units[0].kills_by[&"charge"]


func _ranged_kills(terrain: int, weather: int, kind: StringName, seconds: float, shooter_defends: bool = false) -> float:
	var units := _units()
	var shooters := _side([[units[kind], 60]])
	var wall := UnitData.new()
	wall.unit_id = &"wall"
	wall.row = UnitData.Row.FRONT
	wall.melee_attack = 0
	wall.melee_defense = 1000
	wall.morale = 1000
	wall.armor = 2
	var targets := _side([[wall, 400]])
	var simulator := (BattleSimulator.new(targets, shooters, 2) if shooter_defends
			else BattleSimulator.new(shooters, targets, 2)).set_field(terrain, weather)
	while simulator.time < seconds and not simulator.finished:
		simulator.step()
	return shooters.units[0].kills_by[&"ranged"]


func test_weather_follows_the_season() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for season in 4:
		seen[season] = {}
		for i in 400:
			seen[season][BattleField.roll_weather(season, rng)] = true
	check(seen[Seasons.Season.WINTER].has(BattleField.Weather.SNOW), "Snow in winter")
	for season in [Seasons.Season.SPRING, Seasons.Season.SUMMER, Seasons.Season.AUTUMN]:
		check(not seen[season].has(BattleField.Weather.SNOW), "No snow outside winter")
	check(not seen[Seasons.Season.SPRING].has(BattleField.Weather.WIND), "No gales in spring")
	check(seen[Seasons.Season.AUTUMN].has(BattleField.Weather.WIND), "Autumn winds")


func test_terrain_from_cells() -> void:
	check_eq(BattleField.terrain_of_cells([]), BattleField.Terrain.PLAIN, "Nothing = plain")
	check_eq(BattleField.terrain_of_cells([&"forest", &"forest", &"grass", &"farmland"]), BattleField.Terrain.FOREST,
			"Half forest")
	check_eq(BattleField.terrain_of_cells([&"hill", &"mountain", &"grass", &"grass"]), BattleField.Terrain.HILL,
			"Hills and mountains")
	check_eq(BattleField.terrain_of_cells([&"forest", &"grass", &"grass", &"grass"]), BattleField.Terrain.PLAIN,
			"A little forest is still a plain")


func test_invaders_come_through_that_edge() -> void:
	var board := BoardData.create_starting_board(12)
	for y in board.height:
		for x in board.width:
			var cell := board.get_cell(Vector2i(x, y))
			cell.owned = true
			cell.terrain_id = &"forest" if y < BattleField.EDGE_DEPTH else &"grass"
	check_eq(BattleField.terrain_of_cells(BattleField.edge_terrains(board, ClanData.Direction.NORTH)),
			BattleField.Terrain.FOREST, "The north edge is forest")
	check_eq(BattleField.terrain_of_cells(BattleField.edge_terrains(board, ClanData.Direction.SOUTH)),
			BattleField.Terrain.PLAIN, "The south edge is grass")


func test_places_keep_their_ground() -> void:
	check_eq(Realm.town_terrain(7), Realm.town_terrain(7), "A town is the same every time")
	var kinds := {}
	for town in 45:
		kinds[Realm.town_terrain(town)] = true
	check_eq(kinds.size(), 3, "Towns stand on all three grounds")
	var squares := {}
	for y in ClanData.GRID_SIZE:
		for x in ClanData.GRID_SIZE:
			squares[WorldMapView.square_terrain(Vector2i(x, y))] = true
	check_eq(squares.size(), 3, "Clans live on all three grounds")


func test_forest_and_snow_blunt_cavalry() -> void:
	var plain := _charge_kills(BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY)
	check(plain > 0.0, "Riders kill with their charge")
	check(_charge_kills(BattleField.Terrain.FOREST, BattleField.Weather.SUNNY) < plain, "Less in a forest")
	check(_charge_kills(BattleField.Terrain.PLAIN, BattleField.Weather.SNOW) < plain, "Less in snow")


func test_weather_and_ground_change_shooting() -> void:
	var dry := _ranged_kills(BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY, &"elite_musketeer", 10.0)
	check(dry > 0.0, "Guns kill")
	check(is_equal_approx(_ranged_kills(BattleField.Terrain.PLAIN, BattleField.Weather.RAIN, &"elite_musketeer", 10.0),
			dry * BattleField.RAIN_GUNS), "Rain halves the gun volley")
	var bows := _ranged_kills(BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY, &"elite_archer", 12.0)
	check(_ranged_kills(BattleField.Terrain.FOREST, BattleField.Weather.SUNNY, &"elite_archer", 12.0) < bows,
			"Trees catch arrows")
	check(_ranged_kills(BattleField.Terrain.PLAIN, BattleField.Weather.FOG, &"elite_archer", 12.0) < bows,
			"Fog blinds the archers early")
	var low := _ranged_kills(BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY, &"elite_archer", 12.0, true)
	check(_ranged_kills(BattleField.Terrain.HILL, BattleField.Weather.SUNNY, &"elite_archer", 12.0, true) > low,
			"The defender shoots better from the hill")


func test_fire_burns_with_the_wind() -> void:
	var stratagems := StratagemData.load_all()
	var units := _units()
	var lost := []
	for weather in [BattleField.Weather.SUNNY, BattleField.Weather.RAIN, BattleField.Weather.WIND]:
		var mine := _side([[units[&"swordsman"], 20]])
		mine.strategy = 10
		var fire: StratagemData = stratagems[&"fire_attack"].duplicate()
		fire.trigger = StratagemData.Trigger.OPENING
		mine.stratagems.append(fire)
		var enemy := _side([[units[&"spearman"], 100]])
		var simulator := BattleSimulator.new(mine, enemy, 1).set_field(BattleField.Terrain.PLAIN, weather)
		simulator.step()
		lost.append(100.0 - enemy.units[0].soldiers)
	check(lost[1] < lost[0], "Rain dampens fire")
	check(lost[2] > lost[0], "Wind fans it")


func test_battles_get_a_field_only_when_on() -> void:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	var units := _units()
	var simulator := BattleSimulator.new(_side([[units[&"swordsman"], 10]]), _side([[units[&"swordsman"], 10]]), 1)
	state.place_battle(simulator, BattleField.Terrain.HILL)
	check_eq(simulator.record.terrain, BattleField.Terrain.PLAIN, "Off in other tests")
	KingdomState.fields_on = true
	state.turn = 10  # winter (Seasons.of)
	state.place_battle(simulator, BattleField.Terrain.HILL)
	KingdomState.fields_on = false
	check_eq(simulator.record.terrain, BattleField.Terrain.HILL, "The given ground")
	check(simulator.record.weather in [BattleField.Weather.SUNNY, BattleField.Weather.FOG, BattleField.Weather.WIND,
			BattleField.Weather.SNOW], "Winter weather")

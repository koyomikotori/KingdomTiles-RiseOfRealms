extends "res://tests/test_suite.gd"
## M27c (GDD §53c): the weather may turn once during a battle; great victories get a parade.

var units := {}


func _init() -> void:
	for unit in UnitData.load_all():
		units[unit.unit_id] = unit


func _side(id: StringName, count: int) -> BattleSide:
	var side := BattleSide.new("Test")
	side.add_unit(units[id], count)
	return side


func test_the_weather_turns_in_some_battles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var turned := 0
	for i in 2000:
		var season := i % 4
		var weather := BattleField.roll_weather(season, rng)
		var change := BattleField.plan_change(season, weather, rng)
		if change.is_empty():
			continue
		turned += 1
		if change.weather == weather or BattleField.WEATHER_WEIGHTS[season][change.weather] <= 0 \
				or change.time < BattleField.CHANGE_FROM or change.time > BattleField.CHANGE_TO:
			check(false, "Another weather of the season, in time: %s" % change)
			return
	check(absf(turned / 2000.0 - BattleField.CHANGE_CHANCE) < 0.04, "About a third: %d" % turned)


func test_the_new_weather_takes_over_in_the_battle() -> void:
	var simulator := BattleSimulator.new(_side(&"swordsman", 200), _side(&"swordsman", 200), 1) \
			.set_field(BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY) \
			.set_weather_change({"time": 25.0, "weather": BattleField.Weather.FOG})
	while simulator.time < 24.9 and not simulator.finished:
		simulator.step()
	check(not simulator.finished, "Still fighting")
	check_eq(simulator.record.weather, BattleField.Weather.SUNNY, "Not yet")
	check_eq(simulator.shooting_factor(0, units[&"archer"]), 1.0, "Clear shots")
	for i in 10:
		simulator.step()
	check_eq(simulator.record.weather, BattleField.Weather.FOG, "Fog came")
	check_eq(simulator.record.weather_before, BattleField.Weather.SUNNY, "After the sun")
	check_eq(simulator.shooting_factor(0, units[&"archer"]), BattleField.FOG_SHOOTING, "Shots go blind, though late")
	var said := simulator.record.events.filter(func(event: Dictionary) -> bool: return event.type == &"weather")
	check_eq(said.size(), 1, "Told once")
	simulator.time = 25.0 + BattleField.FOG_TIME + 1.0
	check_eq(simulator.shooting_factor(0, units[&"archer"]), 1.0, "And it lifts FOG_TIME later")


func test_winning_against_the_odds() -> void:
	var record := BattleRecord.new(_side(&"swordsman", 100), _side(&"swordsman", 160))
	record.winner = BattleRecord.ATTACKER
	check(Triumph.against_odds(record, BattleRecord.ATTACKER), "160 against 100")
	check(not Triumph.against_odds(record, BattleRecord.DEFENDER), "Not for the loser")
	record = BattleRecord.new(_side(&"swordsman", 100), _side(&"swordsman", 140))
	record.winner = BattleRecord.ATTACKER
	check(not Triumph.against_odds(record, BattleRecord.ATTACKER), "140 is not enough")
	record = BattleRecord.new(_side(&"swordsman", 20), _side(&"swordsman", 80))
	record.winner = BattleRecord.ATTACKER
	check(not Triumph.against_odds(record, BattleRecord.ATTACKER), "Nor a small band")


func test_the_parade_plays_and_ends() -> void:
	var fanfare := Fanfare.new()
	fanfare.triumph("Thôn tính Hắc Hổ", "", _side(&"swordsman", 30))
	check(fanfare.is_playing(), "On screen")
	for i in ceili(Fanfare.TRIUMPH_TIME / 0.05) + 1:
		fanfare._process(0.05)
	check(not fanfare.is_playing(), "Over by itself")
	fanfare.free()

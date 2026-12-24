extends "res://tests/test_suite.gd"
## M27g part 2 (GDD §53h): Tết and Trung Thu, the bout, and no dungeons before castle level 2.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _rich(state: KingdomState) -> void:
	state.stockpile.add({&"food": 200, &"wood": 200, &"stone": 200} as Dictionary[StringName, int])


func test_two_festivals_a_year() -> void:
	var held := {}
	for turn in range(1, 37):
		if Festivals.on(turn) != &"":
			held[turn] = Festivals.on(turn)
	check_eq(held, {8: &"moon", 13: &"tet", 20: &"moon", 25: &"tet", 32: &"moon"}, "Tết from the second year")
	check_eq(Seasons.of(13), Seasons.Season.SPRING, "Tết in spring")
	check_eq(Seasons.of(8), Seasons.Season.AUTUMN, "Trung Thu in autumn")


func test_the_turn_brings_the_festival() -> void:
	var state := _state()
	state.turn = 7
	state.end_turn()
	check_eq(state.festivals.pending, Festivals.MOON, "On turn 8")
	var saved := state.festivals.to_save()
	var loaded := Festivals.new()
	loaded.load_save(saved)
	check_eq(loaded.pending, Festivals.MOON, "Kept in the save")
	loaded.load_save({})
	check_eq(loaded.pending, &"", "An older save")
	state.end_turn()
	check_eq(state.festivals.pending, &"", "Gone the day after")


func test_ways_to_hold_it() -> void:
	var state := _state()
	_rich(state)
	state.castle_level = 2
	state.festivals.pending = Festivals.TET
	check_eq(Festivals.cost(state, Festivals.TROOPS), {&"food": 40, &"wood": 20} as Dictionary[StringName, int], "Grows with the castle")
	check(not state.festivals.hold(state, Festivals.LANTERNS), "Not at Tết")
	var food := state.stockpile.get_amount(&"food")
	var morale := state.modifier(&"morale")
	check(state.festivals.hold(state, Festivals.TROOPS), "Held")
	check_eq(state.stockpile.get_amount(&"food"), food - 40, "Paid")
	check_eq(state.modifier(&"morale"), morale + Festivals.TROOPS_MORALE, "The army cheers")
	check(not state.festivals.hold(state, Festivals.FREE), "Once")
	state.turn += Festivals.EFFECT_TURNS
	check_eq(state.modifier(&"morale"), morale, "Three turns")

	state.festivals.pending = Festivals.TET
	state.festivals.hold(state, Festivals.FEAST)
	check_eq(state.population.memory.get(Population.FEAST, 0), 8, "The people remember")
	state.festivals.pending = Festivals.TET
	state.stockpile.spend({&"food": state.stockpile.get_amount(&"food")} as Dictionary[StringName, int])
	check(state.festivals.blocked(state, Festivals.FEAST) != "", "Too poor")
	check(state.festivals.hold(state, Festivals.FREE), "Always possible")


func test_gifts_lanterns_and_envoys() -> void:
	var state := _state()
	_rich(state)
	state.festivals.pending = Festivals.TET
	var general := state.generals.generate(3)
	state.generals.add(general)
	var loyalty := general.loyalty
	state.festivals.hold(state, Festivals.GIFTS)
	check_eq(general.loyalty, loyalty + Festivals.LOYALTY, "Lì xì")
	state.population.people = Population.room(state) / 2 + 5
	state.castle_level = 6
	var before := state.population.growth(state)
	state.festivals.pending = Festivals.MOON
	_rich(state)
	check(state.festivals.hold(state, Festivals.LANTERNS), "Rước đèn")
	check(absi(state.population.growth(state) - before * 2) <= 1, "Twice as many people")
	state.unlocks.open_all()
	var guests := Festivals.guests(state)
	check(not guests.is_empty(), "Someone borders us")
	var relation := state.diplomacy.clans[guests[0]].relation
	state.castle_level = 1
	state.festivals.pending = Festivals.MOON
	_rich(state)
	check(state.festivals.hold(state, Festivals.ENVOYS), "Mời sứ giả")
	check_eq(state.diplomacy.clans[guests[0]].relation, relation + Festivals.RELATION, "Friendlier")


func test_the_bout() -> void:
	var state := _state()
	state.festivals.pending = Festivals.MOON
	_rich(state)
	check(state.festivals.blocked(state, Festivals.BOUT) != "" or not FestivalBout.fighters(state).is_empty(), "Needs a general")
	var general := state.generals.generate(3)
	state.generals.add(general)
	check(state.festivals.hold(state, Festivals.BOUT), "Entered")
	var items := state.equipment.items.size()
	var bout := FestivalBout.new(general, 5)
	check(bout.match_spar() != null, "A match for the screen")
	var reward := bout.finish_match(state, true)
	check(int(reward.xp) > 0 and state.equipment.items.size() == items + 1, "Experience and a prize")
	check_eq(bout.prize.item.rarity, Item.Rarity.RARE, "Rare at first")
	check(not state.general_free(general), "The turn is spent")
	check(bout.finish_match(state, true).is_empty(), "Once")
	var wins := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 300:
		var other := FestivalBout.new(general, 1)
		other.over = false
		if rng.randf() < FestivalBout.auto_chance(general):
			wins += 1
	check(wins > 30 and wins < 180, "Alone: lost more often than not (%d/300)" % wins)
	check(FestivalBout.auto_chance(general) <= FestivalBout.AUTO_MOST, "Never sure")


func test_the_festival_night_lasts_longer() -> void:
	for festival: StringName in [&"", Festivals.TET, Festivals.MOON]:
		var overlay := DayOverlay.new()
		var night := NightScene.new()
		var ended: Array[float] = []
		var time := [0.0]
		night.start(overlay, Rect2(0, 0, 800, 600), func() -> Dictionary:
			ended.append(time[0])
			return {"title": "Lượt 9", "line": "Mùa Thu"}, festival)
		while ended.is_empty() and time[0] < 10.0:
			time[0] += 0.05
			night.advance(0.05)
		var expected := NightScene.FALL_TIME + (NightScene.FEAST_TIME if festival != &"" else 0.0)
		check(absf(ended[0] - expected) < 0.2, "Midnight of '%s'" % festival)
		night.free()
		overlay.free()


func test_no_dungeons_before_castle_level_2() -> void:
	var state := _state()
	var finds := MapFinds.new()
	finds.rng.seed = 3
	finds.hidden[Vector2i(1, 1)] = MapFinds.DUNGEON
	check_eq(finds.uncover([Vector2i(1, 1)] as Array[Vector2i], 1)[0].kind, MapFinds.TREASURE, "A treasure instead")
	finds.marks.clear()
	for i in 60:
		var mark := finds._spawn(state.board, 1)
		if mark == null:
			break
		check(mark.kind != MapFinds.DUNGEON, "None at level 1")
		finds.marks.clear()
	var seen := false
	for i in 60:
		seen = finds._spawn(state.board, 2).kind == MapFinds.DUNGEON or seen
		finds.marks.clear()
	check(seen, "From level 2 on")

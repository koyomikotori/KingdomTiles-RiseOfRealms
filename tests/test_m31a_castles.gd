extends "res://tests/test_suite.gd"
## M31a (GDD §58a): every nation builds in its own style, a town keeps the look of whoever built it, and
## the main castle has a picture for every level and season.

var terrains := TerrainLibrary.load_all()


func _realm_state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	return state


func _map(state: KingdomState) -> RealmMapView:
	var map := RealmMapView.new()
	map.realm = state.realm
	map.castle_level = 4
	return map


func test_every_nation_has_its_castles() -> void:
	var seen := {}
	for nation in RealmMap.NATIONS:
		for capital in [false, true]:
			var castle := GameArt.nation_castle(nation.id, capital)
			var team := GameArt.nation_castle(nation.id, capital, "_team")
			check(castle != null and team != null, "%s has both layers" % nation.id)
			if castle == null or team == null:
				continue
			check_eq(castle.get_size(), team.get_size(), "%s's layers fit" % nation.id)
			seen[castle] = true
		check(GameArt.nation_castle(nation.id, true).get_width() > GameArt.nation_castle(nation.id, false).get_width(),
				"%s's capital is bigger" % nation.id)
	check_eq(seen.size(), RealmMap.NATIONS.size() * 2, "no picture is shared")


func test_towns_keep_the_look_of_their_builder() -> void:
	var state := _realm_state()
	var map := _map(state)
	for nation: Realm.Nation in state.realm.nations.values():
		if nation.region <= 0:
			continue
		for slot in RealmMap.TOWNS_PER_REGION:
			var town := state.realm.towns[RealmMap.town_id(nation.region, slot)]
			var before: Array = map._castle_look(town, Color.RED)
			check_eq(before[0], GameArt.nation_castle(nation.id, town.is_capital()), "%s in its own style" % town.name)
			town.owner = Realm.PLAYER
			check_eq(map._castle_look(town, Color.RED)[0], before[0], "%s keeps it once taken" % town.name)
	map.free()


func test_home_shows_the_players_castle() -> void:
	var state := _realm_state()
	var map := _map(state)
	var home: Array = map._castle_look(state.realm.towns[Realm.HOME_CAPITAL], KingdomState.PLAYER_COLOR)
	check_eq(home[0], GameArt.castle(4), "the castle at its level")
	for slot in RealmMap.TOWNS_PER_REGION:
		if slot != RealmMap.CAPITAL:
			var town := state.realm.towns[RealmMap.town_id(RealmMap.HOME_REGION, slot)]
			check_eq(map._castle_look(town, Color.RED)[0], GameArt.world(&"fort"), "home towns are plain forts")
	map.free()


func test_castle_pictures() -> void:
	var seen := {}
	for level in range(1, 7):
		for season in Seasons.NAMES.size():
			var picture := GameArt.castle_scene(level, season)
			check(picture != null, "level %d in %s" % [level, Seasons.NAMES[season]])
			seen[picture] = true
	check_eq(seen.size(), 24, "each its own picture")
	check(GameArt.castle_scene(3, 0, Color.PURPLE) != GameArt.castle_scene(3, 0), "roofs take the kingdom's color")

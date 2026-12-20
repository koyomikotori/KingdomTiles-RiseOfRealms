extends "res://tests/test_suite.gd"
## M22c (GDD §48c), the realm map: what the replay shows, towns in danger and burning, the roads
## trade carts use, scenery by season.

func _state() -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.setup_new_game({"tutorial": false})
	state.start()
	state.start_realm()
	return state


func test_paths_follow_the_roads() -> void:
	for pair: Vector2i in [Vector2i(2, 44), Vector2i(8, 30), Vector2i(5, 6)]:
		var path := RealmMap.path(pair.x, pair.y)
		check_eq([path.front(), path.back()], [pair.x, pair.y], "Both ends included")
		for i in path.size() - 1:
			check(RealmMap.are_neighbors(path[i], path[i + 1]), "Along a road: %s" % [path])
	check_eq(RealmMap.path(5, 6).size(), 2, "Next to each other")


func test_a_snapshot_tells_what_changed() -> void:
	var state := _state()
	var realm := state.realm
	var before := RealmSnapshot.new(realm)
	check(before.moves(realm).is_empty() and before.flips(realm).is_empty(), "Nothing yet")
	var army := realm.armies[0]
	var from := army.town
	army.town = RealmMap.neighbors(from)[0]
	var town := realm.towns[5]
	var old := town.owner
	realm.capture(state, town)
	check_eq(before.moves(realm), {army: [from, army.town]}, "The army's road")
	check_eq(before.flips(realm), {5: old}, "The town and its old owner")
	realm.remove_army(army)
	check(before.moves(realm).is_empty(), "A lost army does not march")


func test_the_map_replays_and_a_press_ends_it() -> void:
	GameSettings.use_file("user://test_settings.cfg")
	GameSettings.set_map_effects(true)
	var state := _state()
	var realm := state.realm
	var before := RealmSnapshot.new(realm)
	var view := RealmMapView.new()
	view.realm = realm
	view.size = Vector2(900, 650)
	view.play_since(before)
	check(not view.is_replaying(), "Nothing to show")
	var old := realm.towns[5].owner
	realm.capture(state, realm.towns[5])
	view.play_since(before)
	check(view.is_replaying(), "A town changed hands")
	check_eq(view._shown_color(realm.towns[5]), realm.nations[old].color, "First in the old color")
	view._replay_age = RealmMapView.CAPTURE_TIME * 0.9
	check_eq(view._shown_color(realm.towns[5]), view.player_color, "Then in ours")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	view._gui_input(press)
	check(not view.is_replaying(), "A press ends it")
	GameSettings.set_map_effects(false)
	view.play_since(before)
	check(not view.is_replaying(), "Not with map effects off")
	view.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	GameSettings.use_file(GameSettings.PATH)


func test_towns_in_danger_and_burning() -> void:
	var state := _state()
	var realm := state.realm
	for army in realm.armies:
		army.target = -1
	var town := realm.towns[5]
	check_eq(RealmMapFx.danger_of(realm, town, state.turn), RealmMapFx.Danger.NONE, "Quiet")
	realm.armies[0].target = town.id
	check_eq(RealmMapFx.danger_of(realm, town, state.turn), RealmMapFx.Danger.THREAT, "About to be attacked")
	realm.note_battle(town.id, state, true)
	check_eq(RealmMapFx.danger_of(realm, town, state.turn), RealmMapFx.Danger.THREAT, "Not seen yet")
	check_eq(RealmMapFx.danger_of(realm, town, state.turn + 1), RealmMapFx.Danger.FIGHT, "Burning the turn after")
	check_eq(RealmMapFx.danger_of(realm, town, state.turn + 2), RealmMapFx.Danger.THREAT, "And out again")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(realm.to_save(state)))
	realm.load_save(saved, state)
	check_eq(realm.battles, {town.id: state.turn + 1} as Dictionary[int, int], "Saved")


func test_carts_stay_away_from_war() -> void:
	var state := _state()
	var realm := state.realm
	for army in realm.armies:
		army.target = -1
	for road in RealmMapFx.safe_roads(realm, state.turn):
		for id: int in [road.x, road.y]:
			for next in RealmMap.neighbors(id):
				check(not realm.diplomacy.at_war(realm.towns[id].owner, realm.towns[next].owner), "No enemy next to %d" % id)
	for town in realm.towns:
		town.owner = Realm.PLAYER
		town.nation = Realm.PLAYER
	check_eq(RealmMapFx.safe_roads(realm, state.turn).size(), RealmMap.roads().size(), "One land at peace: every road")
	realm.note_battle(2, state, false)
	check(not RealmMapFx.safe_roads(realm, state.turn).any(func(road: Vector2i) -> bool: return 2 in [road.x, road.y]),
			"Not to a burning town")


func test_scenery_keeps_clear_of_towns_and_changes_with_the_season() -> void:
	var pieces := RealmScenery.pieces()
	check(pieces.size() > 30, "The land is not empty: %d" % pieces.size())
	for entry in pieces:
		for town in RealmMap.TOWN_COUNT:
			check(entry.pos.distance_to(RealmMap.position(town)) > 45.0, "Away from towns")
	var summer := RealmScenery.texture(&"trees", Seasons.Season.SUMMER).get_image()
	for season: int in [Seasons.Season.SPRING, Seasons.Season.AUTUMN, Seasons.Season.WINTER]:
		var image := RealmScenery.texture(&"trees", season).get_image()
		check_eq(image.get_size(), summer.get_size(), "Same size")
		check(image.get_data() != summer.get_data(), "Looks different in season %d" % season)

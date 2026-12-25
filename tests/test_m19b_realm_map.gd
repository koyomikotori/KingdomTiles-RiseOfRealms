extends "res://tests/test_suite.gd"
## M19b (GDD §44): the 3 × 3 realm of eight nations and 45 towns, zooming and dragging the realm
## map, and realm saves from the five-nation map refused.

func _state() -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.setup_new_game({"tutorial": false})
	state.start()
	return state


func test_roads_are_short_never_cross_and_capitals_stay_home() -> void:
	var roads := RealmMap.roads()
	var seen := {}
	for road in roads:
		check(road.x < road.y, "Lower id first: %s" % road)
		check(not seen.has(road), "Listed once: %s" % road)
		seen[road] = true
		var length := RealmMap.position(road.x).distance_to(RealmMap.position(road.y))
		check(length >= 110.0 and length <= 165.0, "One turn's march: %s (%d)" % [road, length])
		if RealmMap.is_capital(road.x) or RealmMap.is_capital(road.y):
			check_eq(RealmMap.region_of(road.x), RealmMap.region_of(road.y), "A capital only reaches its region: %s" % road)
		for other in roads:
			if other != road and not (other.x in [road.x, road.y] or other.y in [road.x, road.y]):
				check(Geometry2D.segment_intersects_segment(RealmMap.position(road.x), RealmMap.position(road.y),
						RealmMap.position(other.x), RealmMap.position(other.y)) == null, "%s crosses %s" % [road, other])
	for town in RealmMap.TOWN_COUNT:
		var position := RealmMap.position(town)
		check(Rect2(Vector2.ZERO, RealmMap.MAP_SIZE).has_point(position), "Town %d on the map" % town)
		check(not RealmMap.neighbors(town).is_empty(), "Town %d has a road" % town)
	for region in RealmMap.REGIONS:
		for other in RealmMap.REGIONS:
			var next_to := absi(RealmMap.region_cell(region).x - RealmMap.region_cell(other).x) \
					+ absi(RealmMap.region_cell(region).y - RealmMap.region_cell(other).y) == 1
			if not next_to:
				continue
			var joined := roads.any(func(road: Vector2i) -> bool:
				return RealmMap.region_of(road.x) in [region, other] and RealmMap.region_of(road.y) in [region, other] \
						and RealmMap.region_of(road.x) != RealmMap.region_of(road.y))
			if region < other:
				check(joined or (region == 3 and other == 6), "Regions %d and %d meet by a road" % [region, other])


func test_eight_nations_take_the_eight_other_regions() -> void:
	var state := _state()
	state.realm.start(state)
	check_eq(state.realm.nations.size(), 8, "Eight nations")
	var regions := {}
	for nation: Realm.Nation in state.realm.nations.values():
		regions[nation.region] = true
		var data := RealmMap.nation_data(nation.id)
		check_eq(data.towns.size(), 4, "%s: four towns named" % nation.id)
		check_eq(data.special.size(), 3, "%s: units for three strengths" % nation.id)
		for tier: Dictionary in data.special:
			for unit_id: StringName in tier:
				check(state.units.has(unit_id), "%s: unit %s exists" % [nation.id, unit_id])
	check_eq(regions.size(), 8, "One region each")
	check(not regions.has(RealmMap.HOME_REGION), "Not ours")
	check_eq(state.realm.towns.size(), 45, "45 towns")
	check(state.realm.towns.all(func(town: Realm.Town) -> bool: return not town.name.is_empty()), "Every town named")


func test_the_far_corner_is_as_strong_as_three_steps() -> void:
	check_eq(RealmMap.region_distance(8), 4, "Four steps away")
	check_eq(Realm.garrison_for(RealmMap.town_id(8, 0), 1.0), Realm.garrison_for(RealmMap.town_id(5, 0), 1.0),
			"Same garrison as 3 steps")
	var state := _state()
	state.realm.start(state)
	var far := state.realm.nation_in(8)
	var near := state.realm.nation_in(5)
	check_eq([RealmWar.general_stars(far, 1), RealmWar.troop_level(far, 1)],
			[RealmWar.general_stars(near, 1), RealmWar.troop_level(near, 1)], "Same generals and soldiers")


func test_twelve_generals_and_flags() -> void:
	check_eq(Realm.MAX_GENERALS, 12, "Twelve")
	check(Realm.FLAG_COLORS.size() >= Realm.MAX_GENERALS, "A flag color for each army")
	var state := _state()
	state.start_realm()
	check_eq(state.generals.max_generals, 12, "Applied")


func test_old_realm_saves_are_refused() -> void:
	var state := _state()
	state.start_realm()
	var game := state.to_save()
	check(not SaveSystem.realm_too_old(game), "A new realm loads")
	game.realm["v"] = 2
	check(SaveSystem.realm_too_old(game), "A five-nation realm does not")
	var before := _state().to_save()
	check(not SaveSystem.realm_too_old(before), "A game before the realm loads")
	var saves := SaveSystem.new("user://test_m19b_saves")
	saves.save(state, "slot_1")
	var file := FileAccess.open(saves.path("slot_1"), FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	data.game.realm["v"] = 2
	file = FileAccess.open(saves.path("slot_1"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	check(saves.load_slot("slot_1").has("error"), "Refused with a reason")
	saves.delete("slot_1")


func test_map_view_zooms_and_drags_within_the_map() -> void:
	var view := RealmMapView.new()
	view.size = Vector2(1200, 800)
	view.focus_town(Realm.HOME_CAPITAL)
	var home := view.town_screen_position(Realm.HOME_CAPITAL)
	check(Rect2(Vector2.ZERO, view.size).has_point(home), "The capital is in view")
	var before := view.zoom
	view.zoom_at(home, 10.0)
	check_eq(view.zoom, RealmMapView.MAX_ZOOM, "Zoom capped")
	view.zoom_at(Vector2(600, 400), 0.01)
	check_eq(view.zoom, RealmMapView.MIN_ZOOM, "Never smaller than the whole map")
	var far := RealmMap.town_id(8, RealmMap.CAPITAL)
	check(Rect2(Vector2.ZERO, view.size).has_point(view.town_screen_position(far)), "The whole map shows")
	view.zoom = before
	view.focus_town(far)
	check(Rect2(Vector2.ZERO, view.size).has_point(view.town_screen_position(far)), "Focus brings the far capital into view")
	view.pan(Vector2(-100000, -100000))
	var corner := view.town_screen_position(far)
	check(corner.x < view.size.x and corner.y < view.size.y, "Dragging stops at the map's edge")
	view.free()

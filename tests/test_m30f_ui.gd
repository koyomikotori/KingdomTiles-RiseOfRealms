extends "res://tests/test_suite.gd"
## M30f UI and art (GDD §56f): names that fit, star cells that shine when they matter, the mountains,
## and armies walking their road in the replay.


func test_a_name_too_wide_for_its_row_gets_smaller_letters() -> void:
	var font := ThemeDB.fallback_font
	var text := "Kiều Trọng Khải ★★★★★"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	check_eq(FitLabel.size_for(text, font, width + 1.0, 14, 10), 14, "Enough room: full size")
	var smaller := FitLabel.size_for(text, font, width * 0.85, 14, 10)
	check(smaller < 14 and smaller >= 10, "Less room: smaller letters")
	check(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, smaller).x <= width * 0.85, "And it fits")
	check_eq(FitLabel.size_for(text, font, 5.0, 14, 10), 10, "Never below the smallest size")


func test_leaving_the_map_points_at_nothing() -> void:
	var view := BoardView.new()
	var terrains: Dictionary[StringName, TerrainData] = {}
	view.setup(BoardData.create_starting_board(8, 2, 1, 0), terrains)
	var seen: Array[Vector2i] = []
	view.cell_hovered.connect(func(coord: Vector2i) -> void: seen.append(coord))
	view._hovered = Vector2i(2, 2)
	view.clear_hover()
	view.clear_hover()
	check_eq(view.get_hovered_cell(), BoardView.OFF_BOARD, "Nothing hovered")
	check_eq(seen, [BoardView.OFF_BOARD] as Array[Vector2i], "Told once")
	view.free()


func test_mountains_have_pictures_and_both_kinds_are_used() -> void:
	for piece: StringName in [&"mountain", &"mountain_2", &"mountain_range"]:
		check(GameArt.world(piece) != null, "%s has art" % piece)
	var kinds := {}
	for entry in RealmScenery.pieces():
		kinds[entry.piece] = true
	check(kinds.has(&"mountain") and kinds.has(&"mountain_2"), "Both on the realm map")


func test_a_marching_army_walks_from_its_old_town_to_its_new_one() -> void:
	var view := RealmMapView.new()
	var force := Realm.Force.new()
	view._moves[force] = [2, 4]
	check_eq(view._march_ground(force, 0.0), RealmMap.position(2), "Starts where it was")
	check_eq(view._march_ground(force, RealmMapView.MARCH_TIME), RealmMap.position(4), "Ends where it is")
	view.free()


func test_small_buildings_and_the_castle_are_not_cut_off_by_their_picture() -> void:
	var pictures: Dictionary[String, Texture2D] = {}
	for id: StringName in [&"watchtower", &"temple", &"military_academy", &"farm", &"infirmary", &"mine", &"forge", &"house",
			&"fishing_dock", &"war_stable"]:
		pictures[id] = GameArt.building(id)
	for level in range(1, 7):
		pictures["castle %d" % level] = GameArt.castle(level)
	for id in pictures:
		var image := pictures[id].get_image()
		image.decompress()
		var size := image.get_size()
		var cut := 0
		for x in size.x:
			for y: int in [0, size.y - 1]:
				var color := image.get_pixel(x, y)
				# Only the dark outline may lie on the edge.
				if color.a > 0.9 and color.v > 0.3:
					cut += 1
		check_eq(cut, 0, "%s keeps its outline" % id)


func test_a_mountain_range_shows_several_peaks() -> void:
	var seen := {}
	for x in 4:
		for y in 3:
			var tile := GameArt.terrain_at(&"mountain", Vector2i(x, y))
			check(tile != null and tile == GameArt.terrain_at(&"mountain", Vector2i(x, y)), "Always the same one at a cell")
			seen[tile] = true
	check(seen.size() == 3, "All three peaks")
	check(GameArt.terrain_at(&"forest", Vector2i(1, 1)) == GameArt.terrain(&"forest"), "Other land as before")

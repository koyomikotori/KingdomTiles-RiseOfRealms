extends "res://tests/test_suite.gd"
## M22d (GDD §48d): the ambience of the map and its volume, the kingdom's music by season, rolling
## numbers and the big moments (Fanfare).

const TEST_SETTINGS := "user://test_settings.cfg"


func test_the_music_follows_the_season() -> void:
	var heard := {}
	for season in Seasons.NAMES.size():
		heard[Sfx.kingdom_music(season)] = true
		check(Sfx.MUSIC.has(Sfx.kingdom_music(season)), "Known music in season %d" % season)
	check_eq(heard.size(), 4, "A piece of its own each season")


func test_background_volume_is_a_setting_of_its_own() -> void:
	GameSettings.use_file(TEST_SETTINGS)
	check_eq(GameSettings.ambience_volume(), GameSettings.DEFAULT_AMBIENCE_VOLUME, "Default")
	GameSettings.set_ambience_volume(0.0)
	GameSettings.use_file(TEST_SETTINGS)
	check_eq(GameSettings.ambience_volume(), 0.0, "Read back")
	check_eq(GameSettings.sound_volume(), GameSettings.DEFAULT_SOUND_VOLUME, "Effects keep theirs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	GameSettings.use_file(GameSettings.PATH)


func test_buildings_in_sight_are_heard() -> void:
	var board := BoardData.create_starting_board(12)
	var screen := Vector2(1280, 720)
	check(MapAmbience.sounds_in_sight(board, Transform2D.IDENTITY, screen).is_empty(), "Nothing to hear yet")
	var origin := Vector2i(4, 4)
	check(board.place_building(&"forge", origin, Vector2i.ONE), "A forge")
	var near := MapAmbience.sounds_in_sight(board, Transform2D.IDENTITY, screen)
	check_eq(near.keys(), [&"near_forge"], "The forge")
	var zoomed := MapAmbience.sounds_in_sight(board, Transform2D(0.0, Vector2.ONE * 2.0, 0.0, Vector2.ZERO), screen)
	check(zoomed[&"near_forge"] > near[&"near_forge"], "Louder from close by")
	var away := Transform2D(0.0, Vector2(-5000, 0))
	check(MapAmbience.sounds_in_sight(board, away, screen).is_empty(), "Not off the screen")
	board.set_construction(origin, 2, false)
	check_eq(MapAmbience.sounds_in_sight(board, Transform2D.IDENTITY, screen).keys(), [&"hammer"], "A building site until it is finished")
	for id: StringName in MapAmbience.NEAR:
		check(ResourceLoader.exists("res://data/buildings/%s.tres" % id), "Building %s" % id)
		check(Sfx.EFFECTS.has(MapAmbience.NEAR[id]), "Sound of %s" % id)


func test_numbers_show_their_first_value_at_once() -> void:
	var label := RollingLabel.new()
	label.roll_to(80)
	check_eq(label.text, "80", "No counting up from zero")
	label.roll_to(35)
	check_eq(label.value, 35, "The value itself never waits")
	label.free()


func test_only_great_officers_and_ranks_get_a_fanfare() -> void:
	var fanfare := Fanfare.new()
	var generals := Generals.new()
	fanfare.officer_joined(generals.generate(4))
	check(not fanfare.is_playing(), "Not at 4 stars")
	fanfare.officer_joined(generals.generate(5))
	fanfare.rank_reached("Thái thú", "Ô Quốc sách: 2")
	check(fanfare.is_playing(), "At 5 stars")
	fanfare._process(0.05)
	fanfare.skip()
	for i in 6:
		fanfare._process(0.05)
	check(fanfare.is_playing() and fanfare._queue[0].has("rank"), "Then the rank waiting behind")
	for i in ceili(Fanfare.RANK_TIME / 0.05) + 1:
		fanfare._process(0.05)
	check(not fanfare.is_playing(), "Over by itself")
	check_eq(fanfare.mouse_filter, Control.MOUSE_FILTER_IGNORE, "And out of the way")
	fanfare.free()

extends "res://tests/test_suite.gd"
## M28c (GDD §54e): which finished works get a scene, that every scene reaches its last picture in
## time, clicking through it, and the switch in the settings.

const SETTINGS := "user://test_cutscene_settings.cfg"

var terrains := TerrainLibrary.load_all()


func _state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	return state


func _realm_state() -> KingdomState:
	var state := _state()
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	return state


func _king(state: KingdomState, index: int) -> Realm.Nation:
	var nation: Realm.Nation = state.realm.nations.values()[index]
	nation.vassal = state.generals.candidates.filter(func(officer: Officer) -> bool: return officer is General)[0]
	return nation


## Puts `scene` on a screen the way the game does.
func _open(scene: Cutscene) -> Cutscene:
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	Cutscene.play(screen, scene, func() -> void: screen.set_meta(&"after", true))
	return scene


func _check_settles(scene: Cutscene, what: String) -> void:
	check(scene.length >= 2.5 and scene.length <= 8.0, "%s lasts %.1f s" % [what, scene.length])
	check(scene.title_at + 0.6 <= scene.length, "%s: its title is out in time" % what)
	for actor in scene.actors:
		check(actor.settled_at() <= scene.length, "%s: everyone stands still at the end" % what)
	for bubble in scene.bubbles:
		check(bubble.at < scene.length and scene.actors.has(bubble.actor), "%s: said in time by someone there" % what)


func test_the_castle_then_new_wonders_get_a_scene() -> void:
	var state := _state()
	var spots: Array[Vector2i] = []
	for cell in state.board.get_all_cells():
		if cell.owned and not cell.has_building() and spots.size() < 2:
			spots.append(cell.coord)
	state.board.get_cell(spots[0]).building_id = &"arsenal"
	state.board.get_cell(spots[1]).building_id = &"market"
	var wonder := {"name": "", "level": 1, "upgrade": false, "origin": spots[0]}
	var market := {"name": "", "level": 1, "upgrade": false, "origin": spots[1]}
	var castle := {"name": "Thành chính", "level": 3, "upgrade": true}
	var scenes := WorksScene.of_report(state, [market, wonder, castle])
	check_eq(scenes.size(), 2, "The market has none")
	check(scenes[0]._wonder == null and scenes[0]._level == 3, "The castle first")
	check_eq(scenes[1]._wonder.building_id, &"arsenal", "Then the wonder")
	for scene in scenes:
		scene.free()


func test_every_wonder_and_the_castle_play_to_the_end() -> void:
	var state := _state()
	for id in BuildingData.WONDER_IDS:
		check(WorksScene.LANDS.has(id) and WorksScene.RULER_LINES.has(id), "%s has a landscape and a line" % id)
		var scene := _open(WorksScene.of_wonder(state, state.buildings[id]))
		_check_settles(scene, String(id))
		check(scene.title != "" and scene.line != "", "%s tells its name and what it does" % id)
		scene.get_parent().free()
	var castle := _open(WorksScene.of_castle(state, 4))
	_check_settles(castle, "castle")
	castle.get_parent().free()


func test_a_council_however_many_kings_come() -> void:
	var state := _realm_state()
	for count in [1, 2, 7]:
		var first := _king(state, count - 1)
		for i in count - 1:
			_king(state, i)
		var petition := {"nation": first.id, "other": &"", "kind": VassalCouncil.GOODS}
		var scene := _open(HallScene.of_council(state, petition)) as HallScene
		_check_settles(scene, "%d kings" % count)
		check_eq(scene.bubbles.size(), 1, "The one with a petition speaks")
		for i in scene._kings.size():
			check(absf(scene.king_spot(i).x) < scene.half_width, "King %d is in sight" % i)
		scene.get_parent().free()


func test_every_ruler_has_a_picture_on_the_throne() -> void:
	for preset in Ruler.PRESETS.size():
		for layer in ["", "_team"]:
			var strip := GameArt.throne(preset, layer)
			check(strip != null and strip.get_width() % 2 == 0, "Two frames, ruler %d, layer '%s'" % [preset, layer])


func test_a_crowning() -> void:
	var state := _realm_state()
	var nation := _king(state, 0)
	var scene := _open(HallScene.of_crowning(state, nation))
	_check_settles(scene, "crowning")
	check(scene.title.contains(nation.name), "Names the kingdom")
	check_eq(scene.bubbles.size(), 1, "The new king swears")
	scene.get_parent().free()


func test_a_click_jumps_to_the_last_picture_and_the_next_closes() -> void:
	var scene := _open(WorksScene.of_castle(_state(), 2))
	var screen := scene.get_parent()
	scene.skip()
	check_eq(scene.time, 0.0, "A click at once was not meant for it")
	scene.time = 1.0
	scene.skip()
	check(scene.is_finished() and scene.cues.is_empty(), "The last picture, without the missed sounds")
	check(not screen.has_meta(&"after"), "Still open")
	scene.skip()
	check(screen.has_meta(&"after"), "Closed, the game goes on")
	screen.free()


func test_a_scene_waits_for_the_banner_before_it() -> void:
	var scene := WorksScene.of_castle(_state(), 2)
	var waiting := [true]
	scene.hold = func() -> bool: return waiting[0]
	_open(scene)
	scene._process(0.5)
	check(scene.time == 0.0 and not scene.visible, "Waits")
	waiting[0] = false
	scene._process(0.5)
	check(scene.time == 0.5 and scene.visible, "Then plays")
	scene.get_parent().free()


func test_switched_off_in_the_settings() -> void:
	var path := GameSettings.file_path
	GameSettings.use_file(SETTINGS)
	check(GameSettings.cutscenes(), "On at first")
	GameSettings.set_cutscenes(false)
	GameSettings.use_file(SETTINGS)
	check(not GameSettings.cutscenes(), "Remembered")
	var done := [false]
	Cutscene.play(null, WorksScene.of_castle(_state(), 2), func() -> void: done[0] = true)
	check(done[0], "The game goes straight on")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	GameSettings.use_file(path)

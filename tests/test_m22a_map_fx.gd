extends "res://tests/test_suite.gd"
## M22a (GDD §48a): fireworks over finished buildings, floating yields, dropping land, the
## villagers' mood.

const STEP := 0.05


func _board() -> BoardData:
	var board := BoardData.create_starting_board(12)
	for y in [1, 2, 3]:
		for x in range(2, 10):
			board.set_land(Vector2i(x, y), &"grass", false)
	return board


func _run(fx: MapFx, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		fx.update(STEP)


func test_fireworks_last_long_enough_to_find_them() -> void:
	var board := _board()
	for x in [2, 4, 6]:
		board.place_building(&"farm", Vector2i(x, 2), Vector2i.ONE)
	var done: Array = []
	for x in [2, 4, 6]:
		done.append({"name": "Nông trại", "level": 1, "upgrade": false, "origin": Vector2i(x, 2)})
	var fx := MapFx.new(5)
	fx.celebrate(board, MapFx.celebrations(board, done))
	check_eq(fx.shows.size(), 3, "One show per building")
	_run(fx, 0.5)
	check(fx.sounds.has(&"firework_up"), "Rockets go up")
	check(fx.popped.has(Vector2i(2, 2)), "The building hops when its fireworks begin")
	_run(fx, 4.5)
	check_eq(fx.shows.size(), 3, "All three still shown after 5 s")
	check(not fx.rockets.is_empty() or not fx.sparks.is_empty(), "…and still shooting")
	check(fx.sounds.has(&"firework"), "Bangs")
	_run(fx, 2.5)
	check(not fx.is_active(), "Everything is over by 7.5 s")


func test_what_is_celebrated() -> void:
	var board := _board()
	board.place_building(Housing.BLOCK, Vector2i(2, 2), Vector2i(2, 2))
	board.place_building(&"farm", Vector2i(6, 2), Vector2i.ONE)
	var list := MapFx.celebrations(board, [
		{"name": "Nhà dân", "level": 1, "upgrade": false, "origin": Vector2i(3, 3)},
		{"name": "Xóm nhà", "level": 1, "upgrade": false, "origin": Vector2i(2, 2)},
		{"name": "Nông trại", "level": 3, "upgrade": true, "origin": Vector2i(6, 2)},
		{"name": "Mỏ", "level": 1, "upgrade": false, "origin": Vector2i(8, 2)},
		{"name": "Thành chính", "level": 2, "upgrade": true},
	])
	check_eq(list.size(), 3, "Homes merged this turn once, a building lost in battle not at all")
	check_eq(list[0].origin, Vector2i(2, 2), "The merged homes")
	check_eq(list[0].text, "Xóm nhà!", "…by their new name")
	check(list[0].big, "…with large fireworks")
	check_eq(list[1].text, "Cấp 3!", "An upgrade tells its level")
	check(not list[1].big, "An ordinary building")
	check_eq(list[2].origin, MapFx.castle_origin(board), "The castle's entry has no origin")
	check_eq(list[2].text, "Thành cấp 2!", "The castle")


func test_gains_match_what_the_buildings_make() -> void:
	var state := _state()
	state.board.place_building(&"farm", Vector2i(2, 2), Vector2i.ONE)
	state.board.place_building(&"temple", Vector2i(4, 2), Vector2i.ONE)
	state.board.place_building(&"farm", Vector2i(6, 2), Vector2i.ONE)
	state.board.set_construction(Vector2i(6, 2), 2, false)
	var gains := MapFx.building_gains(state)
	check_eq(gains.size(), 1, "Only the finished production building")
	check_eq(gains[0].origin, Vector2i(2, 2), "The farm")
	check_eq(gains[0].amounts, Economy.production(state.board, state.buildings[&"farm"], state.board.get_cell(Vector2i(2, 2))),
			"As its window says")
	state.buildings_supplied = false
	var unpaid := MapFx.building_gains(state)
	check_eq(unpaid.size(), 1, "Unpaid, the farm still works (M29a)")
	check_eq(unpaid[0].amounts, state.working_production(state.board.get_cell(Vector2i(2, 2))), "At half")
	state.board.remove_building(Vector2i(2, 2))
	state.board.place_building(&"lumber_mill", Vector2i(2, 2), Vector2i.ONE)
	check(MapFx.building_gains(state).is_empty(), "The others make nothing")
	var fx := MapFx.new(5)
	fx.show_gains(state.board, gains)
	_run(fx, MapFx.GAIN_TIME + 0.2)
	check(not fx.is_active(), "The numbers fade away")


func test_land_drops_into_place() -> void:
	var board := _board()
	var fx := MapFx.new(5)
	fx.drop(board, [Vector2i(2, 2), Vector2i(3, 2)] as Array[Vector2i])
	check_eq(fx.falling_cells(), [Vector2i(2, 2), Vector2i(3, 2)] as Array[Vector2i], "Both in the air")
	_run(fx, 0.5)
	check(fx.falling_cells().is_empty(), "Landed within half a second")
	check(not fx.puffs.is_empty(), "…with dust")
	_run(fx, 0.5)
	check(not fx.is_active(), "The dust settles")


func test_effects_follow_a_growing_board() -> void:
	var board := _board()
	board.place_building(&"farm", Vector2i(2, 2), Vector2i.ONE)
	var fx := MapFx.new(5)
	fx.celebrate(board, [{"origin": Vector2i(2, 2), "text": "x", "big": false}] as Array[Dictionary])
	fx.shift(Vector2i(2, 0))
	check_eq(fx.shows[0].origin, Vector2i(4, 2), "Moved with the building")


func test_angry_villagers_gather_at_the_castle() -> void:
	var board := _board()
	board.place_building(&"farm", Vector2i(8, 1), Vector2i.ONE)
	var life := MapLife.new(3)
	life.sync(board, 0)
	for i in 400:
		life.update(0.1)
	life.protesting = true
	for i in 900:
		life.update(0.1)
	var gate := life.gate_corners()
	check_eq(gate.size(), 3, "The castle's front has three corners")
	for walker in life.walkers:
		if walker.kind == MapLife.Kind.VILLAGER:
			check(gate.has(Vector2i(walker.pos.round())) and walker.path.is_empty(), "Stands before the castle")
			check_eq(walker.carry, &"", "…not working")
	life.protesting = false
	var left := false
	for i in 300:
		life.update(0.1)
		for walker in life.walkers:
			if walker.kind == MapLife.Kind.VILLAGER and not gate.has(Vector2i(walker.pos.round())):
				left = true
	check(left, "Back to work once calm")


func test_mood_pictures() -> void:
	for tier in Population.TIER_NAMES.size():
		var id := MapLifeView.mood_sprite(tier)
		if tier == 2:
			check_eq(id, &"", "Bình thường shows nothing")
		else:
			check(GameArt.map_sprite(id) != null, "%s has a picture" % id)


func _state() -> KingdomState:
	var buildings := BuildingData.load_all()
	var terrains := TerrainLibrary.load_all()
	var hand := PieceHand.new(PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1))
	return KingdomState.new(_board(), hand, terrains, buildings, UnitData.load_all(), 1)

extends "res://tests/test_suite.gd"
## M21e (GDD §47e): the Học quán's techniques and the wonders.


func _state(seed_value: int = 3) -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	for x in 3:
		for y in 12:
			state.board.set_terrain(Vector2i(x, y), &"grass")
			state.board.get_cell(Vector2i(x, y)).owned = true
	state.castle_level = 6
	state.cheat_fill_resources(9999)
	return state


func _learn(state: KingdomState, ids: Array) -> void:
	for id: StringName in ids:
		state.research.done.append(id)
	state.research.changed.emit()


func _academy(state: KingdomState, level: int = 1) -> void:
	state.board.place_building(Research.ACADEMY_ID, Vector2i(2, 11), Vector2i.ONE)
	state.board.set_building_level(Vector2i(2, 11), level)


func test_the_tree_is_whole() -> void:
	check_eq(Research.LIST.size(), 15, "15 techniques")
	for branch in Research.BRANCHES.size():
		for tier in Research.TIERS:
			check(Research.at(branch, tier) != &"", "Branch %d has tier %d" % [branch, tier])
	for id in Research.LIST:
		for need in Research.required(id):
			check(Research.LIST.has(need) and Research.LIST[need].tier < Research.LIST[id].tier, "%s needs lower tiers" % id)


func test_studying() -> void:
	var state := _state()
	check_eq(state.research.check(state, &"irrigation"), Research.Result.NO_ACADEMY, "Needs a Học quán")
	_academy(state)
	check_eq(state.research.check(state, &"prospecting"), Research.Result.NEEDS_TECH, "Tier by tier")
	state.castle_level = 1
	check_eq(state.research.check(state, &"irrigation"), Research.Result.CASTLE_TOO_LOW, "Castle level 2")
	state.castle_level = 6
	var wood := state.stockpile.get_amount(&"wood")
	check_eq(state.research.start(state, &"irrigation"), Research.Result.OK, "Started")
	check_eq(state.stockpile.get_amount(&"wood"), wood - 30, "Paid")
	check_eq(state.research.start(state, &"steel"), Research.Result.BUSY, "One at a time")
	check_eq(state.stockpile.get_amount(&"wood"), wood - 30, "Nothing more paid")
	for i in 2:
		check_eq(state.end_turn()["studied"], &"", "Not yet")
	check_eq(state.research.value(&"farm"), 0.0, "No effect before the end")
	check_eq(state.end_turn()["studied"], &"irrigation", "Three turns")
	check_eq(state.research.value(&"farm"), 0.1, "Known")
	state.stockpile.spend(state.stockpile.get_all().duplicate())
	check_eq(state.research.start(state, &"steel"), Research.Result.CANNOT_AFFORD, "Not for free")


func test_the_academy_level_and_its_loss() -> void:
	var state := _state()
	_academy(state, 5)
	check_eq(Research.turns_for(state, &"industry"), 6, "Two turns less")
	check_eq(Research.turns_for(state, &"irrigation"), 2, "Never under two")
	state.research.start(state, &"irrigation")
	state.board.remove_building(Vector2i(2, 11))
	state.research.end_turn(state)
	check_eq(state.research.turns_left, 2, "It waits without a Học quán")


func test_needs_of_other_branches() -> void:
	var state := _state()
	_academy(state)
	_learn(state, [&"irrigation", &"prospecting", &"architecture"])
	check_eq(state.research.missing(&"logistics"), [&"armor"] as Array[StringName], "Kho vận needs Giáp trụ")
	_learn(state, [&"steel", &"armor"])
	check_eq(state.research.check(state, &"logistics"), Research.Result.OK, "Now it can be studied")


func test_effects_on_costs_income_and_squads() -> void:
	var state := _state()
	for building_id: StringName in [&"farm", &"lumber_mill"]:
		for cell in state.board.get_all_cells():
			if cell.owned and state.board.count_buildings(building_id) == 0 \
					and state.board.place_building(building_id, cell.coord, state.buildings[building_id].size):
				state.board.set_building_level(cell.coord, 3)
	state.give_starting_army()
	var building := state.buildings[&"farm"]
	var wood: int = building.cost[&"wood"]
	var replenish := state.replenish_fraction()
	_learn(state, Research.LIST.keys())
	state.policies.active[&"farming"] = state.turn
	check_eq(state.building_cost(building)[&"wood"], wood - roundi(wood * 0.1), "Building 10% cheaper")
	check(is_equal_approx(state.replenish_fraction(), replenish * 1.2), "Faster replenishment")
	check(is_equal_approx(state.army.xp_rate, 1.1), "Squads learn faster")
	check_eq(Policies.upkeep_each(state)[&"wood"] * 2, int(Policies.UPKEEP[Edicts.tier(state)][&"wood"]), "Half the policies' upkeep")
	var net := state.get_net_income()
	var breakdown := state.get_income_breakdown()
	for resource_id in net:
		var total := 0
		for entry: Dictionary in breakdown.get(resource_id, []):
			total += int(entry.amount)
		check_eq(total, net[resource_id], "The breakdown of %s adds up" % resource_id)
	check(state.bonus_yield(&"research").get(&"food", 0) > 0, "More food")
	check(state.bonus_army_food(&"research").get(&"food", 0) <= 0, "The army eats no more")


func test_effects_in_battle() -> void:
	var state := _state()
	_learn(state, Research.LIST.keys())
	var side := BattleSide.new("ta")
	for id: StringName in [&"swordsman", &"archer", &"musketeer"]:
		if not state.units.has(id):
			continue
		state.army.add_squad(id, 10)
		side.add_unit(state.units[id], 10, state.army.squads.back())
	side.add_unit(state.units[&"swordsman"], 10)
	var morale := side.units[0].morale
	state.bless_army(side)
	for unit in side.units.slice(0, -1):
		check(is_equal_approx(unit.attack_mult, 1.05), "Melee +5%")
		check(is_equal_approx(unit.defense_mult, 1.05), "Defense +5%")
		check(is_equal_approx(unit.charge_mult, 1.15), "Charge +15%")
		var shot := 1.2 if unit.data.attack_kind == UnitData.AttackKind.GUN else 1.08
		check(is_equal_approx(unit.range_mult, shot), "Shooting of %s" % unit.data.unit_id)
	check_eq(side.units[0].morale, morale + 5.0, "Morale +5")
	check_eq(side.units.back().attack_mult, 1.0, "Lent troops are not ours")


func test_wonder_conditions() -> void:
	var state := _state()
	check_eq(state.check_build(&"great_dike", Vector2i(0, 0)), BuildRules.Result.NEEDS_TECH, "Two techniques")
	check_eq(state.build(&"great_dike", Vector2i(0, 0)), BuildRules.Result.NEEDS_TECH, "Also when building")
	_learn(state, [&"logistics", &"embassy", &"cavalry"])
	for id in BuildingData.WONDER_IDS:
		var wonder := state.buildings[id]
		check(wonder.is_wonder() and wonder.size == Vector2i(3, 3) and wonder.build_turns == 12, "%s is a wonder" % id)
		check_eq(wonder.required_techs.size(), 2, "%s needs two techniques" % id)
		for tech in wonder.required_techs:
			check_eq(Research.LIST[tech].tier, 3, "Of tier 4")
		check(GameArt.building(id) != null and GameArt.building_anim(id) != null, "%s is drawn" % id)
	state.castle_level = 5
	check_eq(state.check_build(&"great_dike", Vector2i(0, 0)), BuildRules.Result.CASTLE_TOO_LOW, "Castle 6")
	state.castle_level = 6
	state.board.set_terrain(Vector2i(1, 1), &"forest")
	check(state.check_build(&"great_dike", Vector2i(0, 0)) != BuildRules.Result.OK, "Grass only")
	state.board.set_terrain(Vector2i(1, 1), &"grass")
	check_eq(state.build(&"great_dike", Vector2i(0, 0)), BuildRules.Result.OK, "Built")
	check_eq(state.check_build(&"arsenal", Vector2i(0, 4)), BuildRules.Result.WONDER_BUILT, "Only one")


func test_a_wonder_takes_twelve_turns() -> void:
	KingdomState.instant_construction = false
	var state := _state()
	_learn(state, [&"logistics", &"embassy"])
	var points := state.renown.points
	check_eq(state.build(&"world_pavilion", Vector2i(0, 0)), BuildRules.Result.OK, "Started")
	var relation := state.diplomacy.relation_factors(state.diplomacy.clans.keys()[0]).size()
	check_eq(state.building_effect(&"relation"), 0.0, "Nothing yet")
	for i in 11:
		state.end_turn()
	check(state.board.get_cell(Vector2i.ZERO).is_constructing(), "Still building after 11 turns")
	state.cheat_fill_resources(9999)
	state.end_turn()
	KingdomState.instant_construction = true
	check(not state.board.get_cell(Vector2i.ZERO).is_constructing(), "Done after 12")
	check_eq(state.building_effect(&"relation"), 15.0, "It works")
	check(relation >= 0 and state.renown.points >= points + 30, "Renown")
	for clan_id in state.diplomacy.clans:
		check_eq(state.diplomacy.clans[clan_id].wonder, 15, "Every clan thinks better of us")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var copy := KingdomState.new(BoardData.from_save(saved.board), state.hand, TerrainLibrary.load_all(),
			BuildingData.load_all(), UnitData.load_all(), 3)
	copy.load_save(saved)
	check_eq(copy.research.done, state.research.done, "Techniques saved")
	check_eq(copy.diplomacy.clans.values()[0].wonder, 15, "The wonder works after loading")
	state.demolish(Vector2i.ZERO)
	check_eq(state.diplomacy.clans.values()[0].wonder, 0, "Gone with the wonder")


func test_the_great_wall_only_guards() -> void:
	var state := _state()
	state.board.place_building(&"great_wall", Vector2i.ZERO, Vector2i(3, 3))
	var unit: UnitData = state.units[&"swordsman"]
	for we_attack: bool in [true, false]:
		state.army.add_squad(unit.unit_id, 10)
		var ours := BattleSide.new("ta")
		ours.add_unit(unit, 10, state.army.squads.back())
		var theirs := BattleSide.new("địch")
		theirs.add_unit(unit, 10)
		state.place_battle(BattleSimulator.new(ours, theirs, 1) if we_attack
				else BattleSimulator.new(theirs, ours, 1))
		check(is_equal_approx(ours.units[0].defense_mult, 1.0 if we_attack else 1.2), "Attacking %s" % we_attack)
		check(is_equal_approx(theirs.units[0].defense_mult, 1.0), "Not the enemy")


func test_invaders_leave_the_wonder() -> void:
	var state := _state()
	state.board.place_building(&"arsenal", Vector2i.ZERO, Vector2i(3, 3))
	state.board.lose_edge_cells(Vector2i.LEFT, 200)
	check_eq(state.board.count_buildings(&"arsenal"), 1, "It stands")
	check_eq(state.board.get_building_cells(Vector2i.ZERO).size(), 9, "Whole")
	check_eq(state.board.count_land_outside_castle(), 0, "But it does not save the kingdom")


func test_reminder() -> void:
	var state := _state()
	var keys := func() -> Array:
		return EndTurnReminder.items(state).map(func(item: Dictionary) -> StringName: return item.key)
	check(not keys.call().has(EndTurnReminder.RESEARCH), "No Học quán, no reminder")
	_academy(state)
	check(keys.call().has(EndTurnReminder.RESEARCH), "Idle")
	state.research.start(state, &"irrigation")
	check(not keys.call().has(EndTurnReminder.RESEARCH), "Busy")

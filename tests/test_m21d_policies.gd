extends "res://tests/test_suite.gd"
## M21d (GDD §47d): national policies, their slots by rank, fixed burdens and upkeep.


func _state(seed_value: int = 3) -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	state.cheat_fill_resources(9999)
	return state


## In force, whatever the slots.
func _force(state: KingdomState, id: StringName) -> void:
	state.policies.active[id] = state.turn
	state.policies.changed.emit()


func test_every_policy_has_one_gain_and_one_burden() -> void:
	check_eq(Policies.LIST.size(), 12, "12 policies")
	var burdens := {}
	for id in Policies.LIST:
		var policy := Policies.LIST[id]
		check_eq(policy.effects.size(), 2, "%s: a gain and a burden on different things" % id)
		check(not burdens.has(policy.burden), "%s has its own burden" % id)
		burdens[policy.burden] = true


func test_the_rank_gives_the_slots() -> void:
	var state := _state()
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.NO_SLOT, "A Trấn chủ has none")
	state.renown.add(60)
	var wood := state.stockpile.get_amount(&"wood")
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.OK, "A Huyện lệnh has one")
	check_eq(state.stockpile.get_amount(&"wood"), wood - 60, "Paid")
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.ALREADY_ACTIVE, "Once")
	check_eq(state.policies.enact(state, &"crafts"), Policies.Result.NO_SLOT, "Full")
	state.renown.add(900)
	check_eq(Policies.slots(state), 3, "A Vương has three")
	check_eq(Policies.SLOTS.size(), Renown.RANK_NAMES.size(), "Slots for every rank")
	state.stockpile.spend(state.stockpile.get_all().duplicate())
	check_eq(state.policies.enact(state, &"crafts"), Policies.Result.CANNOT_AFFORD, "Not for free")


func test_a_policy_stays_ten_turns() -> void:
	var state := _state()
	state.renown.add(60)
	state.policies.enact(state, &"farming")
	state.turn += 9
	check_eq(state.policies.repeal(state, &"farming"), Policies.Result.TOO_SOON, "Not yet")
	state.turn += 1
	check_eq(state.policies.repeal(state, &"farming"), Policies.Result.OK, "Now")
	check_eq(state.policies.value(&"farm"), 0.0, "No effect any more")


func test_upkeep_is_paid_or_the_policies_stop() -> void:
	var state := _state()
	_force(state, &"crafts")
	_force(state, &"drill")
	check_eq(state.policies.upkeep(state), {&"wood": 6, &"stone": 6, &"ore": 2, &"hardwood": 2} as Dictionary[StringName, int],
			"Two policies, four resources")
	var net := state.get_net_income()
	var ore := state.stockpile.get_amount(&"ore")
	state.end_turn()
	check_eq(state.stockpile.get_amount(&"ore"), ore + net.get(&"ore", 0), "Paid as shown")
	check(state.policies.supplied, "In force")
	var held: Dictionary[StringName, int] = {&"ore": state.stockpile.get_amount(&"ore")}
	state.stockpile.spend(held)
	var wood := state.stockpile.get_amount(&"wood")
	state.end_turn()
	check(not state.policies.supplied, "No ore: they stop")
	check_eq(state.stockpile.get_amount(&"wood"), wood, "Nothing is taken")
	check(is_equal_approx(state.army.xp_rate, 1.0), "The gain stops")
	check_eq(state.policies.value(&"farm"), 0.0, "And the burden")
	state.cheat_fill_resources(999)
	state.end_turn()
	check(is_equal_approx(state.army.xp_rate, 1.3), "Paid again: back in force")


func test_costs_training_and_morale() -> void:
	var state := _state()
	var building := state.buildings[&"farm"]
	var wood: int = building.cost[&"wood"]
	var unit: UnitData = state.units.values()[0]
	var recruit := state.recruit_cost(unit.unit_id)
	_force(state, &"works")
	check_eq(state.building_cost(building)[&"wood"], wood - roundi(wood * 0.2), "Building is 20% cheaper")
	var dearer := state.recruit_cost(unit.unit_id)
	for resource_id in recruit:
		check_eq(dearer[resource_id], recruit[resource_id] + roundi(recruit[resource_id] * 0.15), "Recruiting costs 15% more")
	_force(state, &"drill")
	check(is_equal_approx(state.army.xp_rate, 1.3), "Squads learn 30% faster")
	var side := BattleSide.new("")
	state.army.add_squad(unit.unit_id, unit.squad_size)
	side.add_unit(unit, unit.squad_size, state.army.squads.back())
	var before := side.units[0].morale
	_force(state, &"valor")
	state.bless_army(side)
	check_eq(side.units[0].morale, before + 8.0, "Our morale")


func test_income_adds_up() -> void:
	var state := _state()
	for building_id: StringName in [&"farm", &"lumber_mill"]:
		for cell in state.board.get_all_cells():
			if cell.owned and state.board.count_buildings(building_id) == 0 \
					and state.board.place_building(building_id, cell.coord, state.buildings[building_id].size):
				state.board.set_building_level(cell.coord, 3)
	state.generals.add(state.generals.generate(2))
	state.give_starting_army()
	var plain := state.bonus_yield(&"policy")
	check(plain.is_empty(), "Nothing without policies")
	_force(state, &"farming")
	_force(state, &"drill")
	var net := state.get_net_income()
	var sums: Dictionary[StringName, int] = {}
	var breakdown := state.get_income_breakdown()
	for resource_id in breakdown:
		for entry: Dictionary in breakdown[resource_id]:
			sums[resource_id] = sums.get(resource_id, 0) + int(entry.amount)
	for resource_id in net:
		check_eq(sums.get(resource_id, 0), net[resource_id], "The breakdown of %s adds up" % resource_id)
	check_eq(state.bonus_yield(&"policy").get(&"food", 0), roundi(Economy.buildings_yield(state.board, state.buildings)[&"food"] * 0.2), "20% more food")
	check(state.bonus_yield(&"policy").get(&"wood", 0) < 0, "Less wood")
	check(state.bonus_army_food(&"policy").get(&"food", 0) > 0, "The army eats more")


func test_enemies_gain_heart() -> void:
	var state := _state()
	_force(state, &"humility")
	var unit: UnitData = state.units.values()[0]
	for we_attack: bool in [true, false]:
		state.army.add_squad(unit.unit_id, unit.squad_size)
		var ours := BattleSide.new("ta")
		ours.add_unit(unit, 50, state.army.squads.back())
		var theirs := BattleSide.new("địch")
		theirs.add_unit(unit, 50)
		var before := [ours.units[0].morale, theirs.units[0].morale]
		state.place_battle(BattleSimulator.new(ours if we_attack else theirs, theirs if we_attack else ours, 1))
		check_eq(theirs.units[0].morale, before[1] + 4.0, "They have more heart")
		check_eq(ours.units[0].morale, before[0], "We do not")


func test_clans_nations_and_unrest() -> void:
	var state := _state()
	var clan_id: StringName = state.diplomacy.clans.keys()[0]
	var relation := state.diplomacy.clans[clan_id].unclamped_relation()
	_force(state, &"harmony")
	_force(state, &"envoys")
	_force(state, &"trade")
	check_eq(state.diplomacy.clans[clan_id].unclamped_relation(), relation + 12, "Every clan likes us more")
	check(state.diplomacy.relation_factors(clan_id).any(func(f: Dictionary) -> bool: return f.id == &"policy"), "And says why")
	check(is_equal_approx(state.diplomacy.origin_chance, 0.1), "Envoys are heard")
	check(is_equal_approx(state.realm.diplomacy.policy_chance, 0.1), "By the nations too")
	check(is_equal_approx(state.wars.regen_bonus, 0.3) and is_equal_approx(state.realm.enemy_regen, 0.3), "Enemies regrow faster")
	check(is_equal_approx(state.realm.unrest, 0.3), "Towns revolt more")


func test_saving_keeps_policies() -> void:
	var state := _state()
	state.renown.add(60)
	state.policies.enact(state, &"valor")
	state.policies.supplied = false
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.policies.to_save()))
	var other := _state(8)
	other.policies.load_save(saved)
	check_eq(other.policies.active, state.policies.active, "In force")
	check(not other.policies.supplied, "Still waiting for its upkeep")
	other.policies.load_save({})
	check(other.policies.active.is_empty() and other.policies.supplied, "An older save starts with none")


func test_the_reminder_tells_about_a_free_slot() -> void:
	var state := _state()
	var told := func() -> bool:
		return EndTurnReminder.items(state).any(func(item: Dictionary) -> bool: return item.key == EndTurnReminder.POLICIES)
	check(not told.call(), "No slot, no word")
	state.renown.add(60)
	check(told.call(), "A free slot")
	state.policies.enact(state, &"levy")
	check(not told.call(), "Filled")

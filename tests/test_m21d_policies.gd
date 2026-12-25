extends "res://tests/test_suite.gd"
## National policies (M21d, remade in M30a, GDD §56a): slots by rank, stages, privileges, burdens.


func _state(seed_value: int = 3) -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	state.cheat_fill_resources(9999)
	return state


## In force, whatever the slots.
func _force(state: KingdomState, id: StringName, stage: int = 0) -> void:
	state.policies.active[id] = state.turn - Policies.STAGE_TURNS[stage]
	state.policies.sync(state.turn, false)
	state.policies.changed.emit()


func test_every_policy_has_gains_a_burden_and_a_privilege() -> void:
	check_eq(Policies.LIST.size(), 9, "9 policies")
	var texts := {}
	for id in Policies.LIST:
		var policy := Policies.LIST[id]
		check_eq(policy.gains.size(), policy.gain_text.size(), "%s: a line per gain" % id)
		for effect: StringName in policy.gains:
			var by_stage: Array = policy.gains[effect]
			check_eq(by_stage.size(), 3, "%s: three stages" % id)
			check(absf(by_stage[0]) < absf(by_stage[1]) and absf(by_stage[1]) < absf(by_stage[2]), "%s grows" % id)
		check(policy.burden.size() == 1 and policy.perk.size() == 1, "%s: one burden, one privilege" % id)
		check(not policy.gains.has(policy.burden.keys()[0]), "%s: the burden is not its own gain" % id)
		for text: String in [policy.burden_text, policy.perk_text]:
			check(not texts.has(text), "%s has its own: %s" % [id, text])
			texts[text] = true
		check(GameArt.policy(id) != null, "%s has a picture" % id)
	check_eq(Policies.gain_lines(&"works", 1), ["Chi phí xây và nâng cấp −30%", "Phí duy trì công trình −20%"] as Array[String], "Read well")
	check_eq(Policies.gain_lines(&"valor", 2), ["Sĩ khí quân ta +12"] as Array[String], "Points, not a share")
	for id in Research.LIST:
		check(GameArt.tech(id) != null, "%s has a picture" % id)


func test_the_rank_gives_the_slots() -> void:
	var state := _state()
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.NO_SLOT, "A Trấn chủ has none")
	state.renown.add(60)
	var wood := state.stockpile.get_amount(&"wood")
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.OK, "A Huyện lệnh has one")
	check_eq(state.stockpile.get_amount(&"wood"), wood - 80, "Paid")
	check_eq(state.policies.enact(state, &"farming"), Policies.Result.ALREADY_ACTIVE, "Once")
	check_eq(state.policies.enact(state, &"crafts"), Policies.Result.NO_SLOT, "Full")
	state.renown.add(900)
	check_eq(Policies.slots(state), 3, "A Vương has three")
	check_eq(Policies.SLOTS.size(), Renown.RANK_NAMES.size(), "Slots for every rank")
	state.stockpile.spend(state.stockpile.get_all().duplicate())
	check_eq(state.policies.enact(state, &"crafts"), Policies.Result.CANNOT_AFFORD, "Not for free")


func test_a_policy_stays_five_turns() -> void:
	var state := _state()
	state.renown.add(60)
	state.policies.enact(state, &"farming")
	state.turn += 4
	check_eq(state.policies.repeal(state, &"farming"), Policies.Result.TOO_SOON, "Not yet")
	state.turn += 1
	check_eq(state.policies.repeal(state, &"farming"), Policies.Result.OK, "Now")
	check_eq(state.policies.value(&"farm"), 0.0, "No effect any more")


func test_it_costs_nothing_once_enacted() -> void:
	var state := _state()
	var before := state.get_upkeep()
	_force(state, &"valor")
	check_eq(state.get_upkeep(), before, "No upkeep")


func test_stages_come_after_one_year_and_two_more() -> void:
	var state := _state()
	state.renown.add(60)
	state.policies.enact(state, &"farming")
	var told: Array = []
	state.policies.advanced.connect(func(id: StringName, stage: int) -> void: told.append([id, stage]))
	var from := state.turn
	check_eq(state.policies.turns_to_next(&"farming", from), 12, "A year to the second")
	for i in 11:
		state.end_turn()
	check_eq(state.policies.stage(&"farming"), 0, "Still the first")
	state.end_turn()
	check_eq(state.policies.stage(&"farming"), 1, "The second after 12 turns")
	check(is_equal_approx(state.policies.value(&"farm"), 0.3), "It gives more")
	check(is_equal_approx(state.policies.value(&"craft"), -0.1), "The burden stays")
	check_eq(state.policies.turns_to_next(&"farming", state.turn), 24, "Two years to the last")
	state.policies.sync(from + 35, false)
	check_eq(state.policies.value(&"growth"), 0.0, "No privilege yet")
	state.policies.sync(from + 36, false)
	check(is_equal_approx(state.policies.value(&"farm"), 0.4) and state.policies.value(&"growth") > 0.0, "The last, with its privilege")
	check_eq(told, [[&"farming", 1], [&"farming", 2]], "Announced once each")
	state.turn = from + 36
	state.policies.repeal(state, &"farming")
	state.policies.enact(state, &"farming")
	check_eq(state.policies.stage(&"farming"), 0, "Enacted again it starts over")


func test_privileges() -> void:
	var state := _state()
	state.generals.add(state.generals.generate(2))
	var general := state.generals.generals[0]
	var size := Army.corps_size(general)
	var forge := state.equipment.forge_cost(3)
	var farm := state.buildings[&"farm"]
	var castle := state.castle_upgrade_turns()
	var visits := state.black_market.interval()
	_force(state, &"drill", 1)
	check_eq(Army.corps_size(general), size, "Not before the last stage")
	_force(state, &"drill", 2)
	check_eq(Army.corps_size(general), size + 1, "A squad more in every corps")
	check_eq(Army.corps_size(state.generals.generate(2)) <= 5, true, "Not for generals who are not ours")
	_force(state, &"crafts", 2)
	check(state.equipment.forge_cost(3).values()[0] < forge.values()[0], "A cheaper forge")
	_force(state, &"works", 2)
	check_eq(state.build_turns(farm), maxi(1, farm.build_turns - 1), "Built a turn sooner")
	check_eq(state.castle_upgrade_turns(), castle - 1, "The castle too")
	_force(state, &"trade", 2)
	check_eq(state.black_market.interval(), visits - 2, "The black market comes sooner")
	_force(state, &"envoys", 2)
	check(state.diplomacy.gift_bonus >= 0.5, "Better gifts")
	_force(state, &"harmony", 2)
	check(state.wars.peaceful, "Tense clans keep the peace")
	var clan_id: StringName = state.diplomacy.clans.keys()[0]
	state.diplomacy.change_relation(clan_id, -40 - state.diplomacy.clans[clan_id].relation, Diplomacy.MEMORY_EVENT)
	if state.diplomacy.get_tier(clan_id) == Diplomacy.Tier.TENSE:
		check_eq(state.wars._declare_chance(clan_id), 0.0, "Never by a Tense clan")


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
		check_eq(dearer[resource_id], recruit[resource_id] + roundi(recruit[resource_id] * 0.2), "Recruiting costs 20% more")
	_force(state, &"drill")
	check(is_equal_approx(state.army.xp_rate, 1.3), "Squads learn 30% faster")
	var side := BattleSide.new("")
	state.army.add_squad(unit.unit_id, unit.squad_size)
	side.add_unit(unit, unit.squad_size, state.army.squads.back())
	var before := side.units[0].morale
	_force(state, &"valor")
	state.bless_army(side)
	check_eq(side.units[0].morale, before + 6.0, "Our morale")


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


func test_clans_nations_and_unrest() -> void:
	var state := _state()
	var clan_id: StringName = state.diplomacy.clans.keys()[0]
	var relation := state.diplomacy.clans[clan_id].unclamped_relation()
	_force(state, &"harmony")
	_force(state, &"envoys")
	_force(state, &"trade")
	check_eq(state.diplomacy.clans[clan_id].unclamped_relation(), relation + 10, "Every clan likes us more")
	check(state.diplomacy.relation_factors(clan_id).any(func(f: Dictionary) -> bool: return f.id == &"policy"), "And says why")
	check(is_equal_approx(state.diplomacy.origin_chance, 0.1), "Envoys are heard")
	check(is_equal_approx(state.realm.diplomacy.policy_chance, 0.1), "By the nations too")
	check(is_equal_approx(state.wars.regen_bonus, 0.3) and is_equal_approx(state.realm.enemy_regen, 0.3), "Enemies regrow faster")
	check(is_equal_approx(state.realm.unrest, 0.3), "Towns revolt more")


func test_saving_keeps_policies() -> void:
	var state := _state()
	state.turn = 40
	_force(state, &"valor", 1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.policies.to_save()))
	var other := _state(8)
	other.policies.load_save(saved)
	other.policies.sync(40, false)
	check_eq(other.policies.active, state.policies.active, "In force")
	check_eq(other.policies.stage(&"valor"), 1, "At its stage")
	other.policies.load_save({})
	check(other.policies.active.is_empty(), "An older save starts with none")
	other.policies.load_save({"active": {"thrift": 20, "works": 25, "humility": 30}, "supplied": false})
	check_eq(other.policies.active, {&"works": 20, &"harmony": 30} as Dictionary[StringName, int], "Merged policies become their new one, once")


func test_the_reminder_tells_about_a_free_slot() -> void:
	var state := _state()
	var told := func() -> bool:
		return EndTurnReminder.items(state).any(func(item: Dictionary) -> bool: return item.key == EndTurnReminder.POLICIES)
	check(not told.call(), "No slot, no word")
	state.renown.add(60)
	check(told.call(), "A free slot")
	state.policies.enact(state, &"levy")
	check(not told.call(), "Filled")

extends "res://tests/test_suite.gd"
## M27f (GDD §53f): item sets — which items belong to one, what 2 and 3 pieces do, saving.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.stockpile.add({&"food": 900, &"wood": 900, &"stone": 900, &"ore": 300, &"hardwood": 300, &"horses": 100})
	return state


## Wears `pieces` plain Hiếm items of the set (legendaries for a legendary set).
func _wear(state: KingdomState, officer: Officer, id: StringName, pieces: int = 3) -> void:
	officer.items.clear()
	var kind: StringName = &"advisor" if officer is Advisor else &"general"
	var named: Array = ItemSet.LEGENDARIES.keys().filter(func(item_id: StringName) -> bool: return ItemSet.LEGENDARIES[item_id] == id)
	for i in pieces:
		var item: Item
		if named.is_empty():
			item = state.equipment.create(kind, Item.SLOTS[i], Item.Rarity.RARE)
			item.set_id = id
		else:
			item = state.equipment.create_legendary(named[i])
			if item == null:
				state.equipment.found_legendaries.erase(named[i])
				item = state.equipment.create_legendary(named[i])
		item.effects.clear()
		officer.items[item.slot] = item
	state.equipment.changed.emit()


func _general(state: KingdomState) -> General:
	var general := state.generals.generate(4)
	general.passive = &""
	general.tree.clear()
	state.generals.add(general)
	state.generals.commander = general
	return general


func _advisor(state: KingdomState, post: StringName) -> Advisor:
	var advisor := state.advisors.generate(4)
	advisor.passive = &""
	advisor.tree.clear()
	state.advisors.add(advisor)
	state.advisors.assign(advisor, post)
	return advisor


func _side(state: KingdomState, general: General, defending: bool = false) -> BattleSide:
	var side := BattleSide.new("Ta")
	side.add_unit(state.units[&"swordsman"], 100)
	side.add_unit(state.units[&"archer"], 100)
	state.generals.lead_officer(side, general, defending)
	return side


func test_rare_and_epic_items_belong_to_a_set() -> void:
	var state := _state()
	for kind in Item.KINDS:
		var seen := {}
		for i in 60:
			var item := state.equipment.create(kind, &"armor", Item.Rarity.RARE + i % 2)
			check(ItemSet.ordinary(kind).has(item.set_id), "A set of its kind")
			seen[item.set_id] = true
		check_eq(seen.size(), ItemSet.ordinary(kind).size(), "Every set turns up")
		check_eq(state.equipment.create(kind, &"armor", Item.Rarity.GOOD).set_id, &"", "Lesser items have none")
	check_eq(state.equipment.create_legendary(&"thanh_long_dao").set_id, ItemSet.WAR_SAINT, "A named piece")
	check_eq(state.equipment.create_legendary(&"do_long_dao").set_id, &"", "Others stand alone")


func test_sets_have_names_and_texts() -> void:
	for id: StringName in ItemSet.GENERAL_SETS + ItemSet.ADVISOR_SETS + [ItemSet.WAR_SAINT, ItemSet.SLEEPING_DRAGON]:
		check(ItemSet.title_of(id).length() > 3, "Named: %s" % id)
		check(ItemSet.describe(id, 2).length() > 5 and ItemSet.describe(id, 3).length() > 5, "Described: %s" % id)
		check(ItemSet.describe(id, 2) != ItemSet.describe(id, 3), "Two lines: %s" % id)
	var item := _state().equipment.create(&"general", &"armor", Item.Rarity.RARE)
	check_eq(item.rarity_text(), "Hiếm · %s" % ItemSet.title_of(item.set_id), "In the item's title")


func test_legendary_sets_cover_every_slot() -> void:
	for id: StringName in [ItemSet.WAR_SAINT, ItemSet.SLEEPING_DRAGON]:
		var slots := {}
		for item_id in ItemSet.LEGENDARIES:
			if ItemSet.LEGENDARIES[item_id] == id:
				slots[LegendaryItemData.load_all()[item_id].slot] = true
		check_eq(slots.size(), ItemSet.PIECES, "One per slot")


func test_saving_and_older_saves() -> void:
	var state := _state()
	var item := state.equipment.create(&"general", &"armor", Item.Rarity.EPIC)
	check_eq(Item.from_save(JSON.parse_string(JSON.stringify(item.to_save()))).set_id, item.set_id, "Kept")
	var old := item.to_save()
	old.erase("set")
	check(ItemSet.GENERAL_SETS.has(Item.from_save(old).set_id), "An older rare item gets a set")
	check_eq(Item.from_save(old).set_id, Item.from_save(old).set_id, "Always the same")
	var jade := state.equipment.create_legendary(&"ngoc_ty_truyen_quoc")
	var data := jade.to_save()
	data.erase("set")
	data.name = "Ngọc tỷ truyền quốc"
	check_eq(Item.from_save(data).display_name, "Hòa thị bích", "Renamed")
	check_eq(Item.from_save(data).set_id, ItemSet.SLEEPING_DRAGON, "And in its set")


func test_two_pieces_give_a_little() -> void:
	var state := _state()
	var general := _general(state)
	_wear(state, general, ItemSet.TIGER, 1)
	check_eq(general.item_effect(&"army_attack"), 0.0, "One piece: nothing")
	_wear(state, general, ItemSet.TIGER, 2)
	check(is_equal_approx(general.item_effect(&"army_attack"), 0.03), "Two: attack")
	check(is_equal_approx(ItemSet.skill_scale(general), 1.0), "But not the skill")
	_wear(state, general, ItemSet.GUARDIAN, 2)
	check(is_equal_approx(general.item_effect(&"army_defense"), 0.03), "Defense")
	general.items.clear()
	var plain := general.total_might()
	_wear(state, general, ItemSet.WAR_SAINT, 2)
	var from_items := 0
	for slot in general.items:
		if general.items[slot].main_stat() == &"might":
			from_items += general.items[slot].main_bonus()
	check_eq(general.total_might(), plain + from_items + 2, "Võ lực +2")
	var advisor := _advisor(state, &"military")
	_wear(state, advisor, ItemSet.GOOD_MINISTER, 2)
	check_eq(state.advisors.post_effect(&"military", &"admin_yield"), 0.0, "Only in its post")
	state.advisors.assign(advisor, &"admin")
	check(is_equal_approx(state.advisors.post_effect(&"admin", &"admin_yield"), 0.03), "Production")


func test_generals_sets_in_battle() -> void:
	var state := _state()
	var general := _general(state)
	_wear(state, general, ItemSet.IRON_RIDERS)
	var side := _side(state, general)
	check(is_equal_approx(side.flank_time_cut, 1.5), "A quicker ride")
	check(is_equal_approx(side.flank_charge_bonus, 0.25), "A harder charge")
	_wear(state, general, ItemSet.MARKSMAN)
	side = _side(state, general)
	check(is_equal_approx(side.units[1].reload_cut, 0.15), "Faster arrows")
	_wear(state, general, ItemSet.GUARDIAN)
	check_eq(_side(state, general).steady_morale, 0.0, "Not when attacking")
	check_eq(_side(state, general, true).steady_morale, 1.0, "On our walls")
	_wear(state, general, ItemSet.TIGER)
	var tiger := _side(state, general).skill_power
	var weapon: Item = general.items[&"weapon"]
	weapon.set_id = &""
	check(is_equal_approx(tiger, _side(state, general).skill_power * 1.3), "A stronger skill")


func test_steady_morale_comes_every_five_seconds() -> void:
	var state := _state()
	var ours := BattleSide.new("Ta")
	ours.add_unit(state.units[&"swordsman"], 100)
	ours.steady_morale = 1.0
	var theirs := BattleSide.new("Địch")
	theirs.add_unit(state.units[&"swordsman"], 100)
	var simulator := BattleSimulator.new(theirs, ours, 1)
	simulator.step()
	var unit := ours.units[0]
	unit.last_melee = 1000.0
	unit.morale = unit.start_morale - 3.0
	simulator._ticks = roundi(5.0 / BattleSimulator.TICK)
	simulator._steady(BattleRecord.DEFENDER, unit)
	check(is_equal_approx(unit.morale, unit.start_morale - 2.0), "One point")
	simulator._ticks += 1
	simulator._steady(BattleRecord.DEFENDER, unit)
	check(is_equal_approx(unit.morale, unit.start_morale - 2.0), "Not in between")
	unit.broken = true
	simulator._ticks = roundi(10.0 / BattleSimulator.TICK)
	simulator._steady(BattleRecord.DEFENDER, unit)
	check(is_equal_approx(unit.morale, unit.start_morale - 2.0), "Not for the broken")


func test_war_saint_never_dies() -> void:
	var state := _state()
	var general := _general(state)
	check(Generals.death_chance(general) > 0.0, "Anyone may fall")
	var before := _side(state, general)
	_wear(state, general, ItemSet.WAR_SAINT)
	check_eq(Generals.death_chance(general), 0.0, "Not they")
	check(_side(state, general).units[0].morale >= before.units[0].morale + 5.0, "The army takes heart")
	check(is_equal_approx(ItemSet.skill_scale(general), 1.5), "The skill")
	check_eq(state.generals.kill(general), &"wounded", "Only wounded")
	check(state.generals.generals.has(general) and general.wounded_turns > 0, "Still ours")
	general.items.erase(&"armor")
	check_eq(state.generals.kill(general), &"dead", "Two pieces do not save them")
	check(not state.generals.generals.has(general), "Gone")


func test_war_saint_fights_alone_better() -> void:
	var state := _state()
	var general := _general(state)
	_wear(state, general, ItemSet.WAR_SAINT)
	var spar := Spar.new(general, 5, &"ronin")
	var blow := spar.blow_damage()
	var hit := spar.damage_of(Spar.Grade.PERFECT)
	var fighter := Generals.duel_side(general, "Ta", Color.WHITE).units[0]
	for slot in general.items:
		general.items[slot].set_id = &""
	# The set's +2 Võ lực goes too, so the hit falls by at least the tenth.
	check(spar.damage_of(Spar.Grade.PERFECT) * 1.09 < hit, "Harder blows")
	check(spar.blow_damage() > blow, "Softer wounds")
	var plain := Generals.duel_side(general, "Ta", Color.WHITE).units[0]
	check(fighter.attack_mult > plain.attack_mult * 1.09 and fighter.defense_mult > plain.defense_mult * 1.09, "Duels")


func test_advisors_sets() -> void:
	var state := _state()
	var advisor := _advisor(state, &"admin")
	_wear(state, advisor, ItemSet.GOOD_MINISTER)
	check_eq(state.advisors.build_turn_cut(), 1, "Faster works")
	state.advisors.assign(advisor, &"diplomacy")
	check_eq(state.advisors.build_turn_cut(), 0, "Only as Nội chính")
	_wear(state, advisor, ItemSet.PERSUADER)
	check(is_equal_approx(state.advisors.trade_price(), 0.05), "Prices")
	state.realm.events._send(advisor, "thử")
	check_eq(state.realm.events.helpers[0].turns, RealmEvents.HELPER_TURNS - 1, "Home sooner")
	_wear(state, advisor, ItemSet.SCHEMER)
	var side := BattleSide.new("Ta")
	state.advisors.assist_officer(side, advisor, 5.0, 0.0)
	check_eq(side.stratagem_retries, 1, "A second try")
	side.periodic_chance = 0.0
	var simulator := BattleSimulator.new(side, BattleSide.new("Địch"), 1)
	check(not simulator._periodic_works(side), "Fails twice")
	check_eq(side.stratagem_retries, 0, "Once a battle")


func test_sleeping_dragon_works_in_any_post() -> void:
	var state := _state()
	var advisor := _advisor(state, &"military")
	var growth := state.population.growth(state)
	var target := state.population.target(state)
	var chance := state.advisors.diplomacy_chance()
	_wear(state, advisor, ItemSet.SLEEPING_DRAGON)
	for post in Advisors.POSTS:
		state.advisors.assign(advisor, post)
		check(state.advisors.has_dragon(), "In the post %s" % post)
	check_eq(state.population.target(state), target + 5, "Lòng dân")
	check(state.population.growth(state) >= growth, "People")
	check(is_equal_approx(state.advisors.diplomacy_chance(), chance + 0.05), "Diplomacy")
	check(is_equal_approx(state.realm.diplomacy.policy_chance, 0.05), "In the realm too")
	var side := BattleSide.new("Ta")
	state.advisors.assist_officer(side, advisor, 5.0, 0.0)
	check_eq(side.periodic_uses, 2, "Twice")
	check_eq(side.situation_uses, 2, "Situations too")
	advisor.tree[AdvisorTree.DEEP] = 1
	state.advisors.assist_officer(side, advisor, 5.0, 0.0)
	check_eq(side.periodic_uses, 2, "Never more with Thâm mưu")
	advisor.wounded_turns = 2
	check(not state.advisors.has_dragon(), "Not while wounded")


func test_a_lost_duel_only_wounds_the_war_saint() -> void:
	var state := _state()
	var general := _general(state)
	_wear(state, general, ItemSet.WAR_SAINT)
	var lines: Array[String] = []
	var result := EventBattles._finish_bandit_duel(state, general, false, lines)
	check_eq(result.fate, &"wounded", "The report says so")
	check_eq(result.turns, general.wounded_turns, "For how long")
	general.wounded_turns = 0
	check(not state.generals.kill_in_duel(general), "On an expedition too")
	check(general.wounded_turns > 0 and state.generals.generals.has(general), "Hurt, not gone")
	general.items.clear()
	check(state.generals.kill_in_duel(general), "Anyone else dies")
	check(state.generals.generals.has(general), "The expedition takes them off the roster itself")

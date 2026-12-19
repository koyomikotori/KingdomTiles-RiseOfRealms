extends "res://tests/test_suite.gd"
## M21f (GDD §47f): the officers' loyalty and their lifelong wishes.


func _state(seed_value: int = 3) -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	state.castle_level = 6
	state.cheat_fill_resources(9999)
	return state


func _general(state: KingdomState, passive: StringName, stars: int = 4) -> General:
	var general := state.generals.generate(stars)
	general.passive = passive
	state.generals.add(general)
	return general


func _advisor(state: KingdomState, passive: StringName) -> Advisor:
	var advisor := state.advisors.generate(4)
	advisor.passive = passive
	state.advisors.add(advisor)
	return advisor


func test_tiers_scale_stats_and_xp() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD)
	check_eq(general.loyalty, 60, "Newcomers start at 60")
	for entry: Array in [[0, 0.8, 0.5], [24, 0.8, 0.5], [25, 0.9, 0.75], [49, 0.9, 0.75], [50, 1.0, 1.0],
			[79, 1.0, 1.0], [80, 1.1, 1.0], [100, 1.1, 1.0]]:
		general.loyalty = entry[0]
		check_eq(Loyalty.scale(general), entry[1], "Stats at %d" % entry[0])
		check_eq(Loyalty.xp_scale(general), entry[2], "XP at %d" % entry[0])
	general.loyalty = 10
	var before := general.xp
	general.gain_xp(40)
	check_eq(general.xp - before, 20, "Half the XP when Oán hận")


func test_loyalty_reaches_posts_and_battles() -> void:
	var state := _state()
	var advisor := _advisor(state, AdvisorPassive.HONEST)
	state.advisors.assign(advisor, &"diplomacy")
	var normal := state.advisors.post_stat(&"diplomacy")
	advisor.loyalty = 90
	state.advisors.changed.emit()
	check(is_equal_approx(state.advisors.post_stat(&"diplomacy"), normal * 1.1), "The post is worth 10% more")
	check(is_equal_approx(state.diplomacy.envoy, normal * 1.1), "Diplomacy knows")
	var general := _general(state, GeneralPassive.VANGUARD)
	var attack: Array[float] = []
	for loyalty in [60, 90, 10]:
		general.loyalty = loyalty
		var side := BattleSide.new("Ta")
		side.add_unit(state.units[&"swordsman"], 100)
		state.generals.lead_officer(side, general)
		attack.append(side.units[0].attack_mult)
	check(attack[1] > attack[0] and attack[0] > attack[2], "Their army feels it")


func test_battles_and_matches() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD)
	Loyalty.after_battle(general, true, false)
	check_eq(general.loyalty, 64, "Won +4")
	Loyalty.after_battle(general, false, true)
	check_eq(general.loyalty, 49, "Lost and wounded -15")
	general.last_spar_turn = -100
	state.finish_spar(general, true)
	check_eq(general.loyalty, 53, "Spar won +4")
	state.finish_spar(general, true)
	check_eq(general.loyalty, 53, "On cooldown: nothing")
	var advisor := _advisor(state, AdvisorPassive.HONEST)
	state.finish_memory(advisor, false)
	check_eq(advisor.loyalty, 62, "Memory match lost +2")


func test_real_battle_counts() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD)
	var ours := BattleSide.new("Ta")
	ours.add_unit(state.units[&"swordsman"], 200)
	state.generals.lead_officer(ours, general)
	var theirs := BattleSide.new("Địch")
	theirs.add_unit(state.units[&"swordsman"], 10)
	var record := BattleSimulator.simulate(ours, theirs, 1)
	state.generals.after_battle_of(general, record, BattleRecord.ATTACKER)
	check_eq(general.loyalty, 64, "after_battle_of raises it")
	check_eq(LifeWish.progress(general), 1, "One win toward the wish")


func test_service_and_idleness() -> void:
	var state := _state()
	var commander := _general(state, GeneralPassive.VANGUARD)
	var idle := _general(state, GeneralPassive.VANGUARD)
	state.generals.set_commander(commander)
	for i in 10:
		Loyalty.end_turn(state)
	check_eq(commander.loyalty, 63, "+1 every 3 turns in office")
	check_eq(idle.loyalty, 60, "10 idle turns are fine")
	Loyalty.end_turn(state)
	check_eq(idle.loyalty, 59, "Then -1 a turn")
	for i in 60:
		Loyalty.end_turn(state)
	check_eq(idle.loyalty, Loyalty.IDLE_FLOOR, "Never below 30 by idling")
	idle.loyalty = 12
	Loyalty.end_turn(state)
	check_eq(idle.loyalty, 12, "And never raised to it")
	var wounded := _general(state, GeneralPassive.VANGUARD)
	wounded.wounded_turns = 5
	Loyalty.end_turn(state)
	check_eq(wounded.idle_turns, 0, "The wounded rest")


func test_good_items_please_once() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD)
	var items: Array[Item] = []
	for slot: StringName in Item.SLOTS:
		items.append(state.equipment.create(&"general", slot, Item.Rarity.RARE))
	var common := state.equipment.create(&"general", Item.SLOTS[0], Item.Rarity.GOOD)
	state.equipment.items.append_array(items)
	state.equipment.items.append(common)
	state.equipment.equip(general, common)
	check_eq(general.loyalty, 60, "Tốt is not enough")
	state.equipment.equip(general, items[0])
	check_eq(general.loyalty, 65, "Hiếm +5")
	state.equipment.unequip(general, items[0].slot)
	state.equipment.equip(general, items[0])
	check_eq(general.loyalty, 65, "Once for each item, no loss when taken")
	state.equipment.equip(general, items[1])
	state.equipment.equip(general, items[2])
	check_eq(general.loyalty, 70, "At most 10 in all")


func test_reward() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD, 4)
	var food := state.stockpile.get_amount(&"food")
	check_eq(Loyalty.reward(state, general), Loyalty.Result.OK, "Rewarded")
	check_eq(general.loyalty, 70, "+10")
	check_eq(state.stockpile.get_amount(&"food"), food - 80, "Paid by stars")
	check_eq(Loyalty.reward(state, general), Loyalty.Result.COOLDOWN, "Not twice")
	check_eq(state.stockpile.get_amount(&"food"), food - 80, "Nothing more paid")
	state.turn += Loyalty.REWARD_COOLDOWN
	state.stockpile.spend(state.stockpile.get_all().duplicate())
	check_eq(Loyalty.reward(state, general), Loyalty.Result.CANNOT_AFFORD, "Not for free")
	check_eq(general.loyalty, 70, "Unchanged")


func test_every_passive_has_a_wish() -> void:
	var state := _state()
	var general := state.generals.generate(4)
	for passive in GeneralPassive.IDS:
		check(LifeWish.BY_GENERAL_PASSIVE.has(passive), "Wish for %s" % passive)
		general.passive = passive
		check(LifeWish.text(general) != "", "Text for %s" % passive)
	var advisor := state.advisors.generate(4)
	for passive in AdvisorPassive.IDS:
		check(LifeWish.BY_ADVISOR_PASSIVE.has(passive), "Wish for %s" % passive)
		advisor.passive = passive
		check(LifeWish.text(advisor) != "", "Text for %s" % passive)
	general.passive = GeneralPassive.DUELIST
	check_eq(LifeWish.of(general), LifeWish.SPAR, "Duelists want to spar")
	general.passive = GeneralPassive.CASTLE_KEEPER
	advisor.passive = AdvisorPassive.HONEST
	check_eq([LifeWish.goal(general), LifeWish.goal(advisor)], [25, 30], "Turns in office")
	general.passive = GeneralPassive.DUELIST
	general.stars = 2
	check_eq(LifeWish.of(general), LifeWish.WINS, "Below 3 stars nobody spars")


func test_a_wish_comes_true_once_and_for_good() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.VANGUARD)
	var fulfilled: Array[Officer] = []
	state.wish_fulfilled.connect(func(officer: Officer) -> void: fulfilled.append(officer))
	general.battles_won = 9
	state.generals.changed.emit()
	check(not general.wish_done, "Nine wins are not ten")
	general.battles_won = 10
	state.generals.changed.emit()
	state.generals.changed.emit()
	check_eq(fulfilled.size(), 1, "Told once")
	check_eq(general.loyalty, 100, "Loyal")
	Loyalty.after_battle(general, false, true)
	check_eq(general.loyalty, 100, "For good")


func test_wishes_of_the_posts() -> void:
	var state := _state()
	var builder := _advisor(state, AdvisorPassive.WATER_MASTER)
	var envoy := _advisor(state, AdvisorPassive.ELOQUENT)
	state.advisors.assign(builder, &"admin")
	state.advisors.assign(envoy, &"diplomacy")
	state.note_deed(&"built")
	state.note_deed(&"upgraded")
	state.note_deed(&"alliance")
	check_eq(LifeWish.progress(builder), 2, "Two buildings")
	check_eq(LifeWish.progress(envoy), 1, "One treaty")


func test_saved() -> void:
	var state := _state()
	var general := _general(state, GeneralPassive.DUELIST)
	general.loyalty = 33
	general.idle_turns = 4
	general.service_turns = 2
	general.wish_progress = 3
	general.last_reward_turn = 7
	general.gifts = ["a"]
	var data: Dictionary = JSON.parse_string(JSON.stringify(general.to_save()))
	var loaded := General.from_save(data)
	check_eq([loaded.loyalty, loaded.idle_turns, loaded.service_turns, loaded.wish_progress, loaded.last_reward_turn,
			loaded.gifts.size()], [33, 4, 2, 3, 7, 1], "Everything comes back")
	for key in ["loyalty", "idle_turns", "service_turns", "wish_progress", "last_reward_turn", "gifts", "wish_done"]:
		data.erase(key)
	check_eq(General.from_save(data).loyalty, 60, "Older saves start at 60")

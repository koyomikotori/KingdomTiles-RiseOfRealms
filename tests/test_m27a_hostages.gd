extends "res://tests/test_suite.gd"
## M27a (GDD §53a): tribute that comes a turn later, hostages sent to us or by us.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.castle_level = 4
	return state


func _neighbor(state: KingdomState) -> StringName:
	for clan_id: StringName in state.diplomacy.clans:
		if state.wars.is_neighbor(clan_id) and not state.wars.at_war_with(clan_id):
			return clan_id
	return &""


func _give_general(state: KingdomState, clan_id: StringName) -> General:
	var general := state.generals.generate(3)
	var staff := state.clan_officers.staff(clan_id)
	staff.general = general
	staff.advisor = null
	return general


func _amounts() -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {&"food": 30, &"wood": 20}
	return amounts


func test_tribute_comes_at_the_end_of_the_turn() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	state.wars.fronts[clan_id].strength = 1
	state.army.add_squad(&"swordsman", 20)
	var accepted := false
	for i in 40:
		state.diplomacy.clans[clan_id].tribute_cooldown = 0
		var food := state.stockpile.get_amount(&"food")
		var outcome := Tribute.demand(state, clan_id, state.rng)
		check_eq(state.stockpile.get_amount(&"food"), food, "Nothing paid at once")
		if outcome.accepted:
			accepted = true
			break
	check(accepted, "Accepted once in 40 tries")
	check(state.hostages.promised.has(clan_id), "Promised")
	state.clan_officers.staff(clan_id).general = null
	var report := state.hostages.end_turn(state)
	check_eq(report.paid.size(), 1, "No general to send: the goods come")
	check(not state.hostages.promised.has(clan_id), "Settled")


func test_a_clan_may_send_its_general_instead() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	var offered := false
	for seed_value in 40:
		state.hostages.rng.seed = seed_value
		state.hostages.offer = {}
		_give_general(state, clan_id)
		state.hostages.promise(clan_id, _amounts())
		if state.hostages.end_turn(state).offered == clan_id:
			offered = true
			break
	check(offered, "An offer within 40 seeds")
	var general := state.hostages.offer_officer(state)
	check(state.hostages.take_offer(state), "Taken")
	check(state.clan_officers.staff(clan_id).general == null, "Their general slot is empty")
	var captive: Prison.Captive = state.prison.captives.back()
	check(captive.officer == general and captive.hostage, "In the prison as a hostage")
	check(state.diplomacy.keeps_peace(clan_id), "The clan keeps the peace")
	check_eq(state.wars._declare_chance(clan_id), 0.0, "No war declared on us")


func test_refusing_the_hostage_brings_the_goods() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	_give_general(state, clan_id)
	state.hostages.offer = {"clan": clan_id, "amounts": _amounts()}
	var food := state.stockpile.get_amount(&"food")
	var relation := state.diplomacy.clans[clan_id].relation
	state.hostages.refuse_offer(state)
	check_eq(state.stockpile.get_amount(&"food"), food + 30, "Goods paid")
	check_eq(state.diplomacy.clans[clan_id].relation, relation + Hostages.REFUSE_RELATION, "They like us less")
	check(state.hostages.offer.is_empty(), "Offer gone")


func test_a_full_prison_cannot_take_a_hostage() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	_give_general(state, clan_id)
	for i in Prison.CAPACITY:
		state.prison.capture(state.generals.generate(1), Prison.BANDITS, &"", 0)
	state.hostages.offer = {"clan": clan_id, "amounts": _amounts()}
	check_eq(state.hostages.check_take_offer(state), Hostages.Result.PRISON_FULL, "Full")
	check(not state.hostages.take_offer(state), "Not taken")


func test_executing_a_hostage_angers_more() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	state.prison.capture(state.generals.generate(2), Prison.CLAN, clan_id, 0)
	var captive: Prison.Captive = state.prison.captives.back()
	var before := state.diplomacy.clans[clan_id].relation
	state.prison.execute(state, captive)
	var plain := before - state.diplomacy.clans[clan_id].relation
	var other := _state()
	other.prison.capture(other.generals.generate(2), Prison.CLAN, clan_id, 0)
	var hostage: Prison.Captive = other.prison.captives.back()
	hostage.hostage = true
	before = other.diplomacy.clans[clan_id].relation
	other.prison.execute(other, hostage)
	check(before - other.diplomacy.clans[clan_id].relation > plain, "A hostage's death costs more")


func _with_officers(state: KingdomState) -> Array[General]:
	var commander := state.generals.generate(5)
	var named := state.generals.generate(4)
	var small := state.generals.generate(2)
	for general in [commander, named, small]:
		state.generals.add(general)
	state.generals.set_commander(commander)
	return [commander, named, small]


func _demand(state: KingdomState, clan_id: StringName) -> void:
	var named := Hostages.demanded(state)
	state.events.pending.append({"event_id": &"tribute_demand", "clan_id": clan_id,
			"hostage": named.name if named != null else ""})


func test_the_clan_names_our_best_officer_but_not_the_commander() -> void:
	var state := _state()
	var officers := _with_officers(state)
	check(Hostages.demanded(state) == officers[1], "Most stars after the commander")
	officers[1].away = true
	check(Hostages.demanded(state) == officers[2], "Only officers at home")


func test_sending_a_hostage() -> void:
	var state := _state()
	var officers := _with_officers(state)
	var clan_id := _neighbor(state)
	_demand(state, clan_id)
	var event := state.events.current_event()
	check_eq(event.choices.size(), 3, "Pay, send a hostage, refuse")
	check_eq(state.events.block_reason(state, event.choices[1], clan_id), "", "The hostage choice is open")
	var result := state.events.resolve(state, state.rng, 1)
	check(not result.is_empty(), "Answered")
	check(not state.generals.generals.has(officers[1]), "Gone from the roster")
	check_eq(state.hostages.held_by(clan_id).size(), 1, "Held by the clan")
	check(state.diplomacy.keeps_peace(clan_id), "They keep the peace")
	check_eq(state.population.memory.get(Population.HOSTAGE_SENT, 0), Population.MEMORY[Population.HOSTAGE_SENT],
			"Lòng dân drops")


func test_the_hostage_choice_locks_when_they_are_gone() -> void:
	var state := _state()
	var officers := _with_officers(state)
	var clan_id := _neighbor(state)
	_demand(state, clan_id)
	officers[1].away = true
	var event := state.events.current_event()
	check(state.events.block_reason(state, event.choices[1], clan_id) != "", "Locked")
	check_eq(state.events.block_reason(state, event.choices[2], clan_id), "", "Refusing stays open")


func test_ransom_brings_them_home() -> void:
	var state := _state()
	var officers := _with_officers(state)
	var clan_id := _neighbor(state)
	check(state.hostages.send(state, officers[1], clan_id), "Sent")
	var entry: Hostages.Abroad = state.hostages.abroad[0]
	state.stockpile.add(Hostages.ransom_cost(entry))
	check_eq(state.hostages.check_ransom(state, entry), Hostages.Result.TOO_SOON, "Not before 10 turns")
	state.turn += Hostages.RANSOM_WAIT
	check_eq(Hostages.ransom_cost(entry), Prison.ransom_for(officers[1].stars), "The captive's ransom price")
	officers[1].loyalty = 80
	check_eq(state.hostages.check_ransom(state, entry), Hostages.Result.OK, "Can ransom")
	check(state.hostages.ransom(state, entry), "Ransomed")
	check(state.generals.generals.has(officers[1]), "Back in the roster")
	check_eq(officers[1].loyalty, 40, "Half their loyalty")
	check(state.hostages.abroad.is_empty(), "Nobody abroad")


func test_war_kills_the_hostage_and_annexation_frees_them() -> void:
	var state := _state()
	var officers := _with_officers(state)
	var clan_id := _neighbor(state)
	state.hostages.send(state, officers[1], clan_id)
	state.wars.fronts[clan_id].truce_turns = 0
	state.wars._declare(clan_id, &"", &"")
	var report := state.hostages.end_turn(state)
	check_eq(report.killed.size(), 1, "Killed when we go to war")
	check(state.hostages.abroad.is_empty(), "Gone")
	var other := _state()
	var others := _with_officers(other)
	var far := _neighbor(other)
	other.hostages.send(other, others[2], far)
	other.diplomacy.clans[far].absorbed_by = &"someone"
	report = other.hostages.end_turn(other)
	check_eq(report.returned.size(), 1, "Home when their clan is gone")
	check(other.generals.generals.has(others[2]), "Back in the roster")


func test_save_and_load() -> void:
	var state := _state()
	var officers := _with_officers(state)
	var clan_id := _neighbor(state)
	state.hostages.send(state, officers[1], clan_id)
	state.hostages.promise(clan_id, _amounts())
	state.hostages.offer = {"clan": clan_id, "amounts": _amounts()}
	var loaded := Hostages.new()
	loaded.load_save(JSON.parse_string(JSON.stringify(state.hostages.to_save())))
	check_eq(loaded.abroad.size(), 1, "Abroad kept")
	check_eq(loaded.abroad[0].officer.name, officers[1].name, "Same officer")
	check(loaded.abroad[0].officer is General, "Still a general")
	check_eq(int(loaded.promised[clan_id][&"food"]), 30, "Promise kept")
	check_eq(loaded.offer.clan, clan_id, "Offer kept")


func test_the_prison_holds_advisors() -> void:
	var state := _state()
	var clan_id := _neighbor(state)
	var advisor := state.advisors.generate(3)
	var staff := state.clan_officers.staff(clan_id)
	staff.general = null
	staff.advisor = advisor
	state.hostages.offer = {"clan": clan_id, "amounts": _amounts(), "kind": &"advisor"}
	check(state.hostages.offer_officer(state) == advisor, "Their advisor is sent")
	check(state.hostages.take_offer(state), "Taken")
	check(staff.advisor == null, "Their advisor slot is empty")
	var captive: Prison.Captive = state.prison.captives.back()
	check(captive.officer is Advisor, "An advisor in the prison")
	var loaded := Prison.new()
	loaded.load_save(JSON.parse_string(JSON.stringify(state.prison.to_save())))
	check(loaded.captives[0].officer is Advisor and loaded.captives[0].hostage, "Saved as an advisor hostage")
	state.stockpile.add(Prison.recruit_cost(captive))
	for i in 60:
		captive.tried_turn = -1
		state.stockpile.add(Prison.recruit_cost(captive))
		if state.prison.try_recruit(state, captive):
			break
	check(state.advisors.advisors.has(advisor), "Won over as our advisor")


func test_enemy_advisors_may_be_captured() -> void:
	var taken := 0
	for seed_value in 200:
		var prison := Prison.new()
		prison.rng.seed = seed_value
		if prison.roll_advisor_capture():
			taken += 1
	check(taken > 10 and taken < 45, "About 12%% (%d / 200)" % taken)
	check(Prison.ADVISOR_CAPTURE_CHANCE < Prison.CAPTURE_CHANCE, "Less than a general")


func test_paying_tribute_takes_rare_goods_too() -> void:
	var state := _state()
	state.stockpile.add({&"food": 100, &"wood": 100, &"stone": 100, &"ore": 50, &"hardwood": 40, &"horses": 0})
	var costs: Array = state.events._fixed_costs(state, state.events.events[&"tribute_demand"])
	check_eq(costs[0].get(&"food", 0), 20 + floori(state.stockpile.get_amount(&"food") * 0.2) - 20, "20% food")
	check_eq(costs[0].get(&"ore", 0), floori(state.stockpile.get_amount(&"ore") * 0.1), "10% ore")
	check(not costs[0].has(&"horses") or costs[0][&"horses"] == floori(state.stockpile.get_amount(&"horses") * 0.1),
			"10% horses, nothing forced")

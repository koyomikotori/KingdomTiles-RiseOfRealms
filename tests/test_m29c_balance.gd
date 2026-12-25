extends "res://tests/test_suite.gd"
## M29c (GDD §55c): clans grow slower and rest after absorbing another; late-game costs move from
## rare resources to food, wood and stone.

var terrains := TerrainLibrary.load_all()


func _state(difficulty: int) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.setup_new_game({"difficulty": difficulty, "tutorial": false})
	state.start()
	return state


func _squares(count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for i in count:
		result.append(Vector2i(i, 0))
	return result


## Two clans that border each other.
func _neighbors(state: KingdomState) -> Array[StringName]:
	for a: StringName in state.diplomacy.clans:
		for b: StringName in state.diplomacy.clans:
			if a != b and state.diplomacy.clan_distance(a, b) == 1 and not state.diplomacy.clans[a].data.friends.has(b) \
					and not state.diplomacy.clans[b].data.friends.has(a):
				return [a, b]
	return []


func test_strength_by_squares_and_turns() -> void:
	for level in 4:
		var state := _state(level)
		var id: StringName = state.diplomacy.clans.keys()[0]
		var clan := state.diplomacy.clans[id]
		var base := clan.data.military_strength * state.wars.enemy_scale
		check_eq(state.wars.max_strength_at(id, 41), roundi(base * 1.2), "0.5% a turn")
		check_eq(state.wars.max_strength_at(id, 1000), roundi(base * 1.6), "At most 60%")
		clan.extra_squares = _squares(3)
		check_eq(state.wars.max_strength_at(id, 1), roundi(base * 1.18), "6% a square")
		check_eq(state.wars.max_strength_at(id, 41), roundi(base * 1.38), "Both add up")
		clan.extra_squares = _squares(30)
		check_eq(state.wars.max_strength_at(id, 1), roundi(base * [1.24, 1.48, 1.6, 1.9][level]), "Capped by difficulty")


func test_a_winner_rests() -> void:
	for level in 4:
		var state := _state(level)
		var pair := _neighbors(state)
		var before := state.wars.fronts[pair[0]].strength
		state.clan_wars.absorb(state, pair[0], pair[1], 20)
		var front := state.wars.fronts[pair[0]]
		check_eq(front.strength, before, "No soldiers at once")
		check(front.max_strength > before, "But room to grow")
		check_eq(front.rest_turns, [12, 10, 8, 6][level], "Rests by difficulty")
		var target := &""
		for id: StringName in state.diplomacy.clans:
			if id != pair[0] and not state.wars.is_gone(id) and state.diplomacy.clan_distance(pair[0], id) == 1 \
					and not state.diplomacy.clans[pair[0]].data.friends.has(id) and not state.diplomacy.clans[id].data.friends.has(pair[0]):
				target = id
		state.wars.fronts[target].strength = 1
		check(not state.clan_wars.can_attack(state, pair[0], target), "No new war yet")
		check_eq(state.wars._declare_chance(pair[0]), 0.0, "Not on the kingdom either")
		var copy := _state(level)
		copy.load_save(state.to_save())
		check_eq(copy.wars.fronts[pair[0]].rest_turns, front.rest_turns, "Saved")
		check_eq(copy.wars.difficulty, level, "The difficulty too")
		for i in front.rest_turns:
			state.wars.end_turn(RandomNumberGenerator.new(), 20)
		state.wars.fronts[target].strength = 1
		check(state.clan_wars.can_attack(state, pair[0], target), "Rested")


func test_late_upgrades_cost_more_basics() -> void:
	var mine: BuildingData = BuildingData.load_all()[&"mine"]
	for level in range(2, 7):
		var cost := mine.upgrade_cost(level)
		check_eq(cost[&"wood"], mine.cost[&"wood"] * level * maxi(1, level - 2), "Wood to level %d" % level)
		check_eq(cost.get(&"ore", 0), maxi(0, level - 2), "Ore to level %d" % level)
	var forge: BuildingData = BuildingData.load_all()[&"forge"]
	check_eq(forge.upgrade_cost(4)[&"ore"], forge.cost[&"ore"] * 4 + 2, "Rare ones are not multiplied")


func test_no_ore_to_keep_barracks_and_officers() -> void:
	var state := _state(1)
	check(not state.buildings[&"barracks"].upkeep_at(6).has(&"ore"), "Barracks")
	for stars in range(1, 7):
		check_eq(state.generals.ranks[stars].upkeep.keys(), [&"food"], "%d★ officers only eat" % stars)


var _sides := {}


## That many equal squads (made once).
func _side(squads: int) -> BattleSide:
	if not _sides.has(squads):
		var side := BattleSide.new("test")
		for i in squads:
			side.units.append(BattleSide.Unit.new(load("res://data/units/swordsman.tres"), 20, null))
		_sides[squads] = side
	return _sides[squads]


func test_a_slightly_stronger_clan_hesitates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var came := {}
	for squads in [21, 23, 25]:
		came[squads] = 0
		for i in 400:
			if Wars.dares_invade(_side(squads), _side(20), false, rng):
				came[squads] += 1
	check_eq(came[21], 0, "1.05 times: stays home")
	check(came[23] > 160 and came[23] < 240, "1.15 times: half the time (%d of 400)" % came[23])
	check_eq(came[25], 400, "1.25 times: comes")
	check(not Wars.dares_invade(_side(25), _side(20), true, rng), "Early in the game 1.5 is still needed")


func test_clans_hesitate_against_each_other_too() -> void:
	var state := _state(1)
	var pair := _neighbors(state)
	var base: float = ClanWars.DECLARE_CHANCE[state.diplomacy.clans[pair[0]].data.personality]
	state.wars.fronts[pair[1]].strength = 100
	for entry in [[109, 0.0], [115, 0.5], [120, 1.0], [240, 2.0]]:
		state.wars.fronts[pair[0]].strength = entry[0]
		check(is_equal_approx(state.clan_wars.declare_chance(state, pair[0], pair[1]), base * entry[1]), "Ratio %d%%" % entry[0])

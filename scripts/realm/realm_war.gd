class_name RealmWar
extends RefCounted
## The AI nations' side of the realm war (GDD §35, M18f-b1), run by Realm.end_turn: every nation
## gathers a treasury from its towns, raises armies (NationArmy) at its capital, and each army
## either carries out the attack it announced last turn, announces a new one against a neighboring
## town it can take, rests, or marches toward the border. Attacks on the kingdom's towns wait in
## Realm.pending_attacks for the start of the next turn; fights between nations are simulated at
## once and only reported. Static: works on the realm and state passed in.

## Treasury points a turn per town (the capital more), times INCOME_BY_DIFFICULTY.
const TOWN_INCOME := 1.0
const CAPITAL_INCOME := 3.0
const INCOME_BY_DIFFICULTY: Array[float] = [0.5, 0.75, 1.0, 1.2]
## What a new army costs; the treasury never holds more than MAX_TREASURY. M30b (GDD §56c): the nations'
## armies follow the rule of our corps (Army.corps_size with honors), so a nation is strong by the
## number of its armies (ARMIES_BY_DIFFICULTY, which it also starts with, + one per TOWNS_PER_ARMY towns,
## at most MAX_ARMIES), its generals' stars and its soldiers' experience, not by the size of one army.
const ARMIES_BY_DIFFICULTY: Array[int] = [1, 2, 2, 3]
const TOWNS_PER_ARMY := 3
const MAX_ARMIES := 6
const ARMY_COST := 6.0
const MAX_TREASURY := 20.0
## Soldiers in each squad of a nation's army.
const SQUAD_SOLDIERS := 20
## Its general's stars and its soldiers' experience level by the nation's distance from the kingdom;
## the difficulty changes the level.
const STARS_BY_DISTANCE: Array[int] = [0, 3, 4, 5]
const LEVEL_BY_DISTANCE: Array[int] = [0, 0, 1, 2]
const LEVEL_BY_DIFFICULTY: Array[int] = [-1, 0, 1, 2]
const MAX_STARS := 6
## How much stronger each experience level and each honor level makes an army in the nations' eyes.
const LEVEL_WORTH := 0.15
const HONOR_WORTH := 0.05
## At most this many armies of a nation attack one town together.
const MAX_JOINT := 3
## An army joins an attack a mate has announced rather than start its own.
const JOIN_FOCUS := 3.0
## Share of its full strength an army regains a turn in a town of its nation.
const ARMY_REGEN := 0.1
## An army attacks a town of ours only with at least ATTACK_RATIO × its defense, another
## nation's only with NATION_RATIO × (the nations are wary of each other).
const ATTACK_RATIO := 1.5
const NATION_RATIO := 1.7
## How much more an army wants a town of the kingdom, by difficulty.
const PLAYER_WEIGHT: Array[float] = [0.5, 1.0, 2.0, 2.0]
## A capital is worth more.
const CAPITAL_WEIGHT := 1.2
## Below this share of its strength an army with nothing to attack stays to recover.
const REST_SHARE := 0.6
## Our allies' armies favor our enemies' towns this much, and intercept an army about to strike a
## town of ours next to them when this many times as strong (GDD §37).
const ALLY_FOCUS := 1.5
const ALLY_INTERCEPT_RATIO := 1.2


## Every nation still fighting on its own (not destroyed, not the rebels or the horde, not our vassal).
static func live_nations(realm: Realm) -> Array[Realm.Nation]:
	var result: Array[Realm.Nation] = []
	for nation: Realm.Nation in realm.nations.values():
		if not nation.destroyed and not Realm.is_outsider(nation.id) and not nation.submitted:
			result.append(nation)
	return result


static func income(realm: Realm, nation_id: StringName, difficulty: int) -> float:
	var total := 0.0
	for town in realm.towns:
		if town.owner == nation_id:
			total += (CAPITAL_INCOME if town.is_capital() else TOWN_INCOME) * realm.events.yield_share(town.id)
	return total * INCOME_BY_DIFFICULTY[clampi(difficulty, 0, INCOME_BY_DIFFICULTY.size() - 1)]


static func start_armies(difficulty: int) -> int:
	return ARMIES_BY_DIFFICULTY[clampi(difficulty, 0, ARMIES_BY_DIFFICULTY.size() - 1)]


static func max_armies(towns_owned: int, difficulty: int = Difficulty.Level.NORMAL) -> int:
	return mini(MAX_ARMIES, start_armies(difficulty) + towns_owned / TOWNS_PER_ARMY)


## Soldiers of a full army under `general`: as many squads as a corps of ours, honors included.
static func army_size(general: General) -> int:
	general.corps_honors = true
	return Army.corps_size(general) * SQUAD_SOLDIERS


## Experience level (0..2) of the soldiers in the armies of `nation`.
static func troop_level(nation: Realm.Nation, difficulty: int) -> int:
	if Realm.is_outsider(nation.id):
		return 0
	return clampi(LEVEL_BY_DISTANCE[clampi(nation.distance(), 1, LEVEL_BY_DISTANCE.size() - 1)]
			+ LEVEL_BY_DIFFICULTY[clampi(difficulty, 0, LEVEL_BY_DIFFICULTY.size() - 1)], 0, Experience.ELITE_LEVEL)


## Gives the units of `side` the experience and honors of the armies of `group` among its `total` soldiers
## (a garrison with them has none).
static func drill(realm: Realm, state: KingdomState, side: BattleSide, group: Array, total: int) -> void:
	var leader := leader_of(group)
	if leader == null or total <= 0:
		return
	var soldiers := 0
	for army: NationArmy in group:
		soldiers += army.soldiers
	var share := float(soldiers) / total
	var level := roundi(troop_level(realm.nations[leader.nation], state.difficulty) * share)
	var honor := roundi(Honors.level(leader.general) * share)
	for unit in side.units:
		unit.drill(level, honor)


## What `army` is worth in a comparison of strength.
static func strength(realm: Realm, state: KingdomState, army: NationArmy) -> float:
	return army.soldiers * (1.0 + LEVEL_WORTH * troop_level(realm.nations[army.nation], state.difficulty)
			+ HONOR_WORTH * Honors.level(army.general))


## The armies of `nation_id` able to strike `town` together: next to it, free or already going there.
static func mates_against(realm: Realm, nation_id: StringName, town: int) -> Array[NationArmy]:
	var near := realm.events.open_neighbors(town)
	return realm.armies_of(nation_id).filter(func(army: NationArmy) -> bool:
		return near.has(army.town) and (not army.has_target() or army.target == town))


## The armies of `group` won a battle: their generals earn honors (GDD §53b) and lead more squads.
static func note_win(realm: Realm, group: Array) -> void:
	for army: NationArmy in group:
		if army.general == null or not realm.armies.has(army) or army.nation == Realm.HORDE:
			continue
		var before := Honors.level(army.general)
		army.general.honor_wins += 1
		if Honors.level(army.general) > before:
			if army.general.honor_name == "":
				army.general.honor_name = Honors.name_for([favored_type(realm.nations[army.nation])])
			army.max_soldiers = maxi(army.max_soldiers, army_size(army.general))


## We beat the armies of `group`: the generals still in the field lose their honors.
static func note_beaten(realm: Realm, group: Array) -> void:
	for army: NationArmy in group:
		if army.general != null and realm.armies.has(army) and army.general.honor_wins > 0 and army.nation != Realm.HORDE:
			Honors.clear(army.general)
			army.max_soldiers = army_size(army.general)
			army.soldiers = mini(army.soldiers, army.max_soldiers)


## The type of troops the nation is known for (its own favored units).
static func favored_type(nation: Realm.Nation) -> int:
	var data := RealmMap.nation_data(nation.id)
	var table: Dictionary = data.special[clampi(nation.distance() - 1, 0, data.special.size() - 1)]
	var best: StringName = &""
	for unit_id in table:
		if best == &"" or table[unit_id] > table[String(best)]:
			best = StringName(unit_id)
	for unit in UnitData.load_all():
		if unit.unit_id == best:
			return unit.unit_type
	return UnitData.Type.SWORD


static func general_stars(nation: Realm.Nation, difficulty: int) -> int:
	var stars := STARS_BY_DISTANCE[clampi(nation.distance(), 1, STARS_BY_DISTANCE.size() - 1)]
	if difficulty == Difficulty.Level.LEGENDARY:
		stars += 1
	return mini(stars, MAX_STARS)


## A new army of `nation` at full strength in its capital.
static func raise_army(realm: Realm, state: KingdomState, nation: Realm.Nation) -> NationArmy:
	var army := NationArmy.new()
	army.id = realm.next_army_id
	realm.next_army_id += 1
	army.nation = nation.id
	army.general = state.generals.generate(general_stars(nation, state.difficulty))
	army.max_soldiers = army_size(army.general)
	army.soldiers = army.max_soldiers
	army.town = nation.capital()
	realm.armies.append(army)
	return army


## How hard `town` is to take: its garrison and the armies of its owner in it behind the walls,
## plus, for a town of the kingdom, our armies there and the militia (and at our capital, every
## squad at home, GDD §40).
static func defense_of(realm: Realm, town: Realm.Town, state: KingdomState = null) -> float:
	var soldiers := 0.0
	if town.owner == Realm.PLAYER:
		soldiers += realm.militia_soldiers(town) + realm.vassal_guard(town)
		if town.id == Realm.HOME_CAPITAL and state != null:
			for squad in Realm.home_squads(state):
				soldiers += squad.soldiers
		for force in realm.forces_at(town.id):
			soldiers += force.soldiers()
		for army in realm.armies_at(town.id):
			soldiers += army.soldiers
	else:
		soldiers += town.garrison
		for army in realm.armies_at(town.id):
			soldiers += army.soldiers
	return soldiers * (1.0 + Realm.wall_defense(town))


## The nations' turn. Returns {"news": [String] (fights between nations), "threats": [{army, town}]
## (attacks on the kingdom's towns announced this turn)}.
static func run_turn(realm: Realm, state: KingdomState) -> Dictionary:
	var news: Array[String] = []
	var threats: Array[Dictionary] = []
	var turn := state.turn
	for nation in live_nations(realm):
		var treasury: float = realm.treasury.get(nation.id, 0.0) + income(realm, nation.id, state.difficulty)
		var owned := realm.count_owned(nation.id)
		if treasury >= ARMY_COST and not realm.events.in_crisis(nation.id) and realm.armies_of(nation.id).size() < max_armies(owned, state.difficulty) \
				and realm.towns[nation.capital()].owner == nation.id:
			treasury -= ARMY_COST
			raise_army(realm, state, nation)
		realm.treasury[nation.id] = minf(treasury, MAX_TREASURY)
	for army in realm.armies:
		# The horde acts on its own (Hordes.run_turn) and gets no fresh men.
		if army.nation != Realm.HORDE and realm.towns[army.town].owner == army.nation and army.soldiers < army.max_soldiers \
				and not realm.is_ally(army) and realm.events.recovers(army.town):
			army.soldiers = mini(army.max_soldiers, army.soldiers + ceili(army.max_soldiers * ARMY_REGEN * (1.0 + realm.enemy_regen)))
	news.append_array(ally_intercepts(realm, state))
	# Attacks announced on an earlier turn, grouped by nation and town.
	var groups := {}
	for army in realm.armies:
		if not army.has_target() or army.order_turn >= turn or realm.is_ally(army) or army.nation == Realm.HORDE:
			continue
		var target := realm.towns[army.target]
		if not RealmMap.are_neighbors(army.town, target.id) or realm.events.road_cut(army.town, target.id) or target.owner == army.nation \
				or not realm.events.may_attack(realm, army.nation, target.owner):
			army.target = -1
			continue
		var key := "%s:%d" % [army.nation, target.id]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(army)
	for key in groups:
		var group: Array = groups[key]
		var target: Realm.Town = realm.towns[group[0].target]
		if target.owner == Realm.PLAYER:
			realm.pending_attacks.append({"town": target.id,
					"armies": group.map(func(army: NationArmy) -> int: return army.id)})
		else:
			news.append(fight(realm, state, group, target))
	# New orders for the armies left free.
	var fronts := {}
	var busy := {}
	for entry in realm.pending_attacks:
		for id in entry.armies:
			busy[int(id)] = true
	for army in realm.armies.duplicate():
		if busy.has(army.id) or army.has_target() or not realm.armies.has(army) or realm.is_ally(army) \
				or army.nation == Realm.HORDE or realm.events.in_crisis(army.nation):
			continue
		var target := pick_target(realm, state, army)
		if target >= 0:
			army.target = target
			army.order_turn = turn
			if realm.towns[target].owner == Realm.PLAYER:
				threats.append({"army": army.id, "town": target})
		elif army.soldiers >= army.max_soldiers * REST_SHARE:
			if not fronts.has(army.nation):
				fronts[army.nation] = pick_front(realm, state, army.nation)
			var front: int = fronts[army.nation]
			var step := step_to_border(realm, army) if front < 0 else step_toward(realm, army, front)
			if step >= 0:
				army.town = step
	return {"news": news, "threats": threats}


## Our allies' armies meet the enemy armies about to strike a town of ours (announced on an earlier
## turn) when they stand next to them, are at war with them and ALLY_INTERCEPT_RATIO as strong.
## Returns the news lines.
static func ally_intercepts(realm: Realm, state: KingdomState) -> Array[String]:
	var news: Array[String] = []
	var allies := realm.diplomacy.allies_of_player(realm)
	for id in realm.events.hordes.rallied:
		if not allies.has(id):
			allies.append(id)
	if allies.is_empty():
		return news
	for enemy in realm.armies.duplicate():
		if not realm.armies.has(enemy) or realm.is_ally(enemy) or not enemy.has_target() \
				or enemy.order_turn >= state.turn or realm.towns[enemy.target].owner != Realm.PLAYER:
			continue
		for ally_id in allies:
			if not realm.diplomacy.at_war(ally_id, enemy.nation) or realm.events.in_crisis(ally_id):
				continue
			var group: Array = []
			var power := 0
			for army in realm.armies_of(ally_id):
				if not army.has_target() and RealmMap.are_neighbors(army.town, enemy.town) \
						and not realm.events.road_cut(army.town, enemy.town):
					group.append(army)
					power += army.soldiers
			if group.is_empty() or power < enemy.soldiers * ALLY_INTERCEPT_RATIO:
				continue
			realm.note_battle(enemy.town, state, true)
			var ally: Realm.Nation = realm.nations[ally_id]
			var enemy_nation: Realm.Nation = realm.nations[enemy.nation]
			var record := RealmVassals._simulate(realm, army_side(realm, state, group, "Quân %s" % ally.name),
					army_side(realm, state, [enemy], "Quân %s" % enemy_nation.name))
			spread_losses(realm, group, BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER))
			var town_name := realm.towns[enemy.target].name
			note_win(realm, group if record.winner == BattleRecord.ATTACKER else [enemy])
			if record.winner == BattleRecord.ATTACKER:
				realm.remove_army(enemy)
				realm.diplomacy.add_memory(Realm.PLAYER, ally_id, RealmDiplomacy.FIGHT_TOGETHER)
				news.append("Đồng minh %s chặn đánh tan đạo quân %s định đánh trấn %s." % [ally.name, enemy_nation.name,
						town_name])
			else:
				spread_losses(realm, [enemy], BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER))
				news.append("Đồng minh %s chặn đánh quân %s nhưng thất bại." % [ally.name, enemy_nation.name])
			break
	return news


## The neighboring town `army` most wants and can take (ATTACK_RATIO), or -1.
static func pick_target(realm: Realm, state: KingdomState, army: NationArmy) -> int:
	var best := -1
	var best_score := 0.0
	for id in realm.events.open_neighbors(army.town):
		var town := realm.towns[id]
		# Our capital too (GDD §40): taking it wins the war.
		if town.owner == army.nation or not realm.events.may_attack(realm, army.nation, town.owner):
			continue
		# Those already going there, then the strongest free ones, itself among them.
		var going := 0
		var power := strength(realm, state, army)
		var free: Array[float] = []
		for mate in mates_against(realm, army.nation, id):
			if mate.target == id:
				going += 1
				power += strength(realm, state, mate)
			elif mate != army:
				free.append(strength(realm, state, mate))
		if going >= MAX_JOINT:
			continue
		power += _strongest(free, MAX_JOINT - going - 1)
		var ratio := power / maxf(1.0, defense_of(realm, town, state))
		# A nation that answered our call goes for the horde first (Hordes.rallied).
		var hunts := town.owner == Realm.HORDE and realm.events.hordes.rallied.has(army.nation)
		if ratio < (ATTACK_RATIO if town.owner == Realm.PLAYER or hunts else NATION_RATIO):
			continue
		var score := ratio
		if town.owner == Realm.PLAYER:
			score *= PLAYER_WEIGHT[clampi(state.difficulty, 0, PLAYER_WEIGHT.size() - 1)]
		if town.is_capital():
			score *= CAPITAL_WEIGHT
		if hunts:
			score *= Hordes.RALLY_FOCUS
		if id == realm.events.seal.town:
			score *= RealmSeal.FOCUS
		# Our allies go first for our enemies (GDD §37).
		if realm.diplomacy.allied(Realm.PLAYER, army.nation) and not Realm.is_outsider(town.owner) \
				and realm.diplomacy.at_war(Realm.PLAYER, town.owner):
			score *= ALLY_FOCUS
		if going > 0:
			score *= JOIN_FOCUS
		if score > best_score:
			best = id
			best_score = score
	return best


## The `count` greatest of `values` together.
static func _strongest(values: Array[float], count: int) -> float:
	values.sort()
	var total := 0.0
	for value in values.slice(maxi(0, values.size() - count)):
		total += value
	return total


## The town `nation_id` gathers its armies against when no army can take one alone: the one its free
## armies together overpower most (-1: none). M30b: they march together.
static func pick_front(realm: Realm, state: KingdomState, nation_id: StringName) -> int:
	var free: Array[float] = []
	for army in realm.armies_of(nation_id):
		if not army.has_target():
			free.append(strength(realm, state, army))
	var power := _strongest(free, MAX_JOINT)
	var best := -1
	var best_score := 0.0
	for own in realm.towns:
		if own.owner != nation_id:
			continue
		for id in realm.events.open_neighbors(own.id):
			var town := realm.towns[id]
			if town.owner == nation_id or not realm.events.may_attack(realm, nation_id, town.owner):
				continue
			var ratio := power / maxf(1.0, defense_of(realm, town, state))
			if ratio < (ATTACK_RATIO if town.owner == Realm.PLAYER else NATION_RATIO):
				continue
			if town.owner == Realm.PLAYER:
				ratio *= PLAYER_WEIGHT[clampi(state.difficulty, 0, PLAYER_WEIGHT.size() - 1)]
			if ratio > best_score:
				best = id
				best_score = ratio
	return best


## One road through the nation's own towns toward a town next to `front`; -1 when it stands there
## already or cannot get there.
static func step_toward(realm: Realm, army: NationArmy, front: int) -> int:
	var near := realm.events.open_neighbors(front)
	var came_from := {army.town: -1}
	var queue: Array[int] = [army.town]
	while not queue.is_empty():
		var town: int = queue.pop_front()
		if near.has(town):
			if town == army.town:
				return -1
			while came_from[town] != army.town:
				town = came_from[town]
			return town
		for next in realm.events.open_neighbors(town):
			if not came_from.has(next) and realm.towns[next].owner == army.nation:
				came_from[next] = town
				queue.append(next)
	return -1


## One road toward the nearest town of another owner, through the nation's own towns; -1 when the
## army already stands on the border (or has nowhere to go).
static func step_to_border(realm: Realm, army: NationArmy) -> int:
	var came_from := {army.town: -1}
	var queue: Array[int] = [army.town]
	while not queue.is_empty():
		var town: int = queue.pop_front()
		if realm.towns[town].owner != army.nation:
			if came_from[town] == army.town or town == army.town:
				return -1
			var step := town
			while came_from[step] != army.town:
				step = came_from[step]
			return step if realm.towns[step].owner == army.nation else -1
		for next in realm.events.open_neighbors(town):
			if not came_from.has(next):
				came_from[next] = town
				queue.append(next)
	return -1


## A battle side for the armies of one nation together, led by the best general among them.
static func army_side(realm: Realm, state: KingdomState, group: Array, title: String) -> BattleSide:
	var nation: Realm.Nation = realm.nations[group[0].nation]
	var side := BattleSide.new(title)
	side.color = nation.color
	var soldiers := 0
	for army: NationArmy in group:
		soldiers += army.soldiers
	realm.add_nation_units(side, nation, soldiers, state)
	drill(realm, state, side, group, soldiers)
	if nation.id == Realm.HORDE and realm.events.seal.mastered_by(Realm.HORDE):
		for unit in side.units:
			unit.attack_mult += RealmSeal.HORDE_ATTACK
			unit.range_mult += RealmSeal.HORDE_ATTACK
	var leader := leader_of(group)
	if leader != null and leader.general != null:
		state.generals.lead_officer(side, leader.general)
	return side


static func leader_of(group: Array) -> NationArmy:
	var best: NationArmy = null
	for army: NationArmy in group:
		if army.general != null and (best == null or army.general.stars > best.general.stars):
			best = army
	return best


## Takes `lost` soldiers from the armies of `group` in proportion; armies with none left are gone.
static func spread_losses(realm: Realm, group: Array, lost: int) -> void:
	var total := 0
	for army: NationArmy in group:
		total += army.soldiers
	if total <= 0:
		return
	for army: NationArmy in group:
		army.soldiers = maxi(0, army.soldiers - roundi(float(lost) * army.soldiers / total))
		if army.soldiers <= 0:
			realm.remove_army(army)


## A fight between two nations at `town`, simulated at once: the armies of `group` against its
## garrison and its owner's armies there. Returns the news line.
static func fight(realm: Realm, state: KingdomState, group: Array, town: Realm.Town) -> String:
	realm.note_battle(town.id, state, true)
	var attacker: Realm.Nation = realm.nations[group[0].nation]
	var owner: Realm.Nation = realm.nations[town.owner]
	var attackers := army_side(realm, state, group, "Quân %s" % attacker.name)
	var defenders_armies: Array = realm.armies_at(town.id)
	var defenders := BattleSide.new("%s (%s)" % [town.name, owner.name])
	defenders.color = owner.color
	var soldiers := town.garrison
	for army: NationArmy in defenders_armies:
		soldiers += army.soldiers
	realm.add_nation_units(defenders, owner, soldiers, state)
	drill(realm, state, defenders, defenders_armies, soldiers)
	var guard := leader_of(defenders_armies)
	if guard != null:
		state.generals.lead_officer(defenders, guard.general, true)
	realm.man_walls(defenders, town)
	var simulator := BattleSimulator.new(attackers, defenders, realm.rng.randi())
	while not simulator.finished:
		simulator.step()
	var record := simulator.record
	for army: NationArmy in group:
		army.target = -1
	spread_losses(realm, group, BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER))
	var defender_lost := BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER)
	if record.winner != BattleRecord.ATTACKER:
		realm.spread_town_losses(town, defender_lost)
		note_win(realm, defenders_armies)
		return "%s đánh trấn %s của %s nhưng thất bại." % [attacker.name, town.name, owner.name]
	for army: NationArmy in defenders_armies:
		realm.remove_army(army)
	realm.diplomacy.note_capture(attacker.id, town.owner, state.turn)
	town.owner = attacker.id
	town.max_garrison = Realm.garrison_for(town.id, state.wars.enemy_scale)
	town.garrison = 0
	for army: NationArmy in group:
		if realm.armies.has(army):
			army.town = town.id
	note_win(realm, group)
	if town.is_capital() and not Realm.is_outsider(owner.id) and owner.capital() == town.id:
		if attacker.id == Realm.HORDE:
			# The horde wants loot, not a realm: the nation lives on in its other towns (Hordes.sweep).
			return "%s chiếm kinh đô %s của %s!" % [attacker.name, town.name, owner.name]
		fall(realm, owner, attacker.id)
		return "%s chiếm kinh đô %s: %s bị diệt!" % [attacker.name, town.name, owner.name]
	return "%s chiếm trấn %s của %s." % [attacker.name, town.name, owner.name]


## `nation` is destroyed by another nation: its towns go to `winner`, its armies break up.
static func fall(realm: Realm, nation: Realm.Nation, winner: StringName) -> void:
	nation.destroyed = true
	realm.diplomacy.remove(nation.id)
	realm.treasury.erase(nation.id)
	for town in realm.towns:
		if town.owner == nation.id:
			town.owner = winner
	for army in realm.armies_of(nation.id):
		realm.remove_army(army)

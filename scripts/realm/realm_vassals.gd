class_name RealmVassals
extends RefCounted
## The vassals' side of the realm war (GDD §36, M18f-b2a), run by Realm.end_turn before the
## nations act. A vassal king rules a destroyed nation's land for us (the towns stay ours): it
## gathers a fixed treasury from the towns of its land we hold (as RealmWar on Normal, whatever
## the difficulty), raises armies (NationArmy of its nation, generals one star below the king),
## lets them rest in its towns, intercepts enemy armies about to strike its land, and attacks the
## enemy towns next to it when twice as strong (announced a turn ahead, fought at once like the
## nations' own fights); a town it takes becomes ours. Static.

## Their armies' generals have fewer stars than the king.
const STARS_BELOW_KING := 1
## Vassal armies intercept an enemy army about to strike their land when this many times as strong.
const INTERCEPT_RATIO := 1.2
## Treasury income is RealmWar's at this difficulty multiplier (Normal).
const INCOME_FACTOR := 1.0


static func raise_army(realm: Realm, state: KingdomState, nation: Realm.Nation) -> NationArmy:
	var land := realm.land_of(nation)
	if land.is_empty():
		return null
	var home := land[0]
	for town in land:
		if town.is_capital():
			home = town
	var army := NationArmy.new()
	army.id = realm.next_army_id
	realm.next_army_id += 1
	army.nation = nation.id
	army.general = state.generals.generate(clampi(nation.vassal.stars - STARS_BELOW_KING, 1, RealmWar.MAX_STARS))
	army.max_soldiers = army_size(army.general, nation.rank())
	army.soldiers = army.max_soldiers
	army.town = home.id
	realm.armies.append(army)
	return army


## A full army: what the general may lead, more with the vassal's rank.
static func army_size(general: General, rank: int) -> int:
	return roundi(RealmWar.army_size(general) * Realm.RANK_ARMY[rank])


static func income(realm: Realm, nation: Realm.Nation) -> float:
	var total := 0.0
	for town in realm.land_of(nation):
		total += (RealmWar.CAPITAL_INCOME if town.is_capital() else RealmWar.TOWN_INCOME) * realm.events.yield_share(town.id)
	return total * INCOME_FACTOR


## The vassals' turn. Returns the news lines.
static func run_turn(realm: Realm, state: KingdomState) -> Array[String]:
	var news: Array[String] = []
	for nation in realm.vassals():
		for army in realm.armies_of(nation.id):
			army.max_soldiers = army_size(army.general, nation.rank())
		var land := realm.land_of(nation)
		if land.is_empty():
			continue
		var treasury: float = realm.treasury.get(nation.id, 0.0) + income(realm, nation)
		if treasury >= RealmWar.ARMY_COST and not realm.events.in_crisis(nation.id) and realm.armies_of(nation.id).size() < RealmWar.max_armies(land.size()):
			treasury -= RealmWar.ARMY_COST
			raise_army(realm, state, nation)
		realm.treasury[nation.id] = minf(treasury, RealmWar.MAX_TREASURY)
		for army in realm.armies_of(nation.id):
			if _friendly(realm, realm.towns[army.town].owner) and army.soldiers < army.max_soldiers \
					and realm.events.recovers(army.town):
				army.soldiers = mini(army.max_soldiers, army.soldiers + ceili(army.max_soldiers * RealmWar.ARMY_REGEN))
		# With the throne contested nobody marches (M27e).
		if realm.events.in_crisis(nation.id):
			continue
		news.append_array(_intercept(realm, state, nation))
		news.append_array(_attack(realm, state, nation))
		_new_orders(realm, nation, state.turn)
	return news


## Enemy armies about to strike a town of the vassal's land (announced on an earlier turn) meet
## the vassal's armies standing next to them when those are INTERCEPT_RATIO as strong.
static func _intercept(realm: Realm, state: KingdomState, nation: Realm.Nation) -> Array[String]:
	var news: Array[String] = []
	for enemy in realm.armies.duplicate():
		if not realm.armies.has(enemy) or realm.is_ally(enemy) or not enemy.has_target() \
				or enemy.order_turn >= state.turn:
			continue
		var target := realm.towns[enemy.target]
		if not _in_land(nation, target):
			continue
		var group: Array = []
		var power := 0
		for army in realm.armies_of(nation.id):
			if not army.has_target() and RealmMap.are_neighbors(army.town, enemy.town) \
					and not realm.events.road_cut(army.town, enemy.town):
				group.append(army)
				power += army.soldiers
		if group.is_empty() or power < enemy.soldiers * INTERCEPT_RATIO:
			continue
		realm.note_battle(enemy.town, state, true)
		var enemy_nation: Realm.Nation = realm.nations[enemy.nation]
		var record := _simulate(realm, RealmWar.army_side(realm, state, group, "Chư hầu %s" % nation.name),
				RealmWar.army_side(realm, state, [enemy], "Quân %s" % enemy_nation.name))
		RealmWar.spread_losses(realm, group, BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER))
		RealmWar.note_win(realm, group if record.winner == BattleRecord.ATTACKER else [enemy])
		if record.winner == BattleRecord.ATTACKER:
			realm.remove_army(enemy)
			news.append("Chư hầu %s chặn đánh tan đạo quân %s định đánh trấn %s." % [nation.name, enemy_nation.name,
					target.name])
		else:
			RealmWar.spread_losses(realm, [enemy], BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER))
			news.append("Chư hầu %s chặn đánh quân %s nhưng thất bại." % [nation.name, enemy_nation.name])
	return news


## The attacks the vassal's armies announced on an earlier turn: fought at once against the town's
## garrison and armies; a town taken becomes ours (a capital destroys its nation).
static func _attack(realm: Realm, state: KingdomState, nation: Realm.Nation) -> Array[String]:
	var news: Array[String] = []
	var groups := {}
	for army in realm.armies_of(nation.id):
		if not army.has_target() or army.order_turn >= state.turn:
			continue
		var target := realm.towns[army.target]
		if not RealmMap.are_neighbors(army.town, target.id) or realm.events.road_cut(army.town, target.id) or not realm.events.may_attack(realm, nation.id, target.owner):
			army.target = -1
			continue
		if not groups.has(target.id):
			groups[target.id] = []
		groups[target.id].append(army)
	for town_id in groups:
		var group: Array = groups[town_id]
		var town := realm.towns[town_id]
		var owner: Realm.Nation = realm.nations[town.owner]
		var defenders := BattleSide.new("%s (%s)" % [town.name, owner.name])
		defenders.color = owner.color
		var holders: Array = realm.armies_at(town_id)
		var soldiers := town.garrison
		for army: NationArmy in holders:
			soldiers += army.soldiers
		realm.add_nation_units(defenders, owner, soldiers, state)
		RealmWar.drill(realm, state, defenders, holders, soldiers)
		var guard := RealmWar.leader_of(holders)
		if guard != null:
			state.generals.lead_officer(defenders, guard.general, true)
		Realm.man_walls(defenders, town)
		realm.note_battle(town_id, state, true)
		var record := _simulate(realm, RealmWar.army_side(realm, state, group, "Chư hầu %s" % nation.name), defenders)
		for army: NationArmy in group:
			army.target = -1
		RealmWar.spread_losses(realm, group, BattleOutcome.soldiers_lost(record, BattleRecord.ATTACKER))
		RealmWar.note_win(realm, group if record.winner == BattleRecord.ATTACKER else holders)
		if record.winner != BattleRecord.ATTACKER:
			realm.spread_town_losses(town, BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER))
			news.append("Chư hầu %s đánh trấn %s của %s nhưng thất bại." % [nation.name, town.name, owner.name])
			continue
		for army: NationArmy in holders:
			realm.remove_army(army)
		var old_owner := town.owner
		if nation.submitted:
			# A submitted nation keeps what it takes (GDD §38).
			realm.diplomacy.note_capture(nation.id, old_owner, state.turn)
			town.owner = nation.id
			town.max_garrison = Realm.garrison_for(town.id, state.wars.enemy_scale)
			town.garrison = 0
			for army: NationArmy in group:
				if realm.armies.has(army):
					army.town = town_id
			if town.is_capital() and not Realm.is_outsider(old_owner) and realm.nations[old_owner].capital() == town_id:
				RealmWar.fall(realm, owner, nation.id)
				news.append("Chư hầu %s chiếm kinh đô %s: %s bị diệt!" % [nation.name, town.name, owner.name])
			else:
				news.append("Chư hầu %s chiếm trấn %s của %s." % [nation.name, town.name, owner.name])
			continue
		realm.diplomacy.note_capture(Realm.PLAYER, old_owner, state.turn)
		town.owner = Realm.PLAYER
		town.garrison = 0
		town.max_garrison = 0
		town.captured_turn = state.turn
		for army: NationArmy in group:
			if realm.armies.has(army):
				army.town = town_id
		if town.is_capital() and not Realm.is_outsider(old_owner) and realm.nations[old_owner].capital() == town_id:
			var holdouts: Array[int] = []
			realm.destroy_nation(state, old_owner, holdouts)
			news.append("Chư hầu %s chiếm kinh đô %s: %s bị diệt, các trấn của họ về tay ta%s!" % [nation.name,
					town.name, owner.name, "" if holdouts.is_empty() else " (%d trấn còn tàn quân nổi loạn)" % holdouts.size()])
		else:
			news.append("Chư hầu %s chiếm trấn %s của %s cho ta." % [nation.name, town.name, owner.name])
	return news


## Free armies announce an attack on a neighboring enemy town they are RealmWar.NATION_RATIO as
## strong as, else, rested, move one road toward a town of the land on the border.
static func _new_orders(realm: Realm, nation: Realm.Nation, turn: int) -> void:
	for army in realm.armies_of(nation.id):
		if army.has_target():
			continue
		var best := -1
		var best_ratio := 0.0
		for id in realm.events.open_neighbors(army.town):
			var town := realm.towns[id]
			if id == Realm.HOME_CAPITAL or not realm.events.may_attack(realm, nation.id, town.owner):
				continue
			var power := 0.0
			for mate in RealmWar.mates_against(realm, nation.id, id):
				power += mate.soldiers
			var ratio := power / maxf(1.0, RealmWar.defense_of(realm, town))
			if ratio < realm.council.attack_ratio(town.owner):
				continue
			if realm.armies_of(nation.id).any(func(mate: NationArmy) -> bool: return mate.target == id):
				ratio *= RealmWar.JOIN_FOCUS
			if ratio > best_ratio:
				best = id
				best_ratio = ratio
		if best >= 0:
			army.target = best
			army.order_turn = turn
		elif army.soldiers >= army.max_soldiers * RealmWar.REST_SHARE:
			var step := step_to_border(realm, nation, army.town)
			if step >= 0:
				army.town = step


## A town owned by our side (the kingdom or a vassal).
static func _friendly(realm: Realm, owner: StringName) -> bool:
	return realm.diplomacy.side(owner) == Realm.PLAYER


## A town of the vassal's land: its own (submitted) or ours in its region (crowned).
static func _in_land(nation: Realm.Nation, town: Realm.Town) -> bool:
	if nation.submitted:
		return town.owner == nation.id
	return town.owner == Realm.PLAYER and town.nation == nation.id


static func _on_border(realm: Realm, town: int) -> bool:
	for id in RealmMap.neighbors(town):
		if not _friendly(realm, realm.towns[id].owner):
			return true
	return false


## One road through the vassal's land toward its nearest town on the border; -1 when `from` is
## already on it or none is.
static func step_to_border(realm: Realm, nation: Realm.Nation, from: int) -> int:
	if _on_border(realm, from):
		return -1
	var came_from := {from: -1}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var town: int = queue.pop_front()
		if town != from and _on_border(realm, town):
			var step := town
			while came_from[step] != from:
				step = came_from[step]
			return step
		for next in realm.events.open_neighbors(town):
			var candidate := realm.towns[next]
			if not came_from.has(next) and _in_land(nation, candidate):
				came_from[next] = town
				queue.append(next)
	return -1


static func _simulate(realm: Realm, attackers: BattleSide, defenders: BattleSide) -> BattleRecord:
	var simulator := BattleSimulator.new(attackers, defenders, realm.rng.randi())
	while not simulator.finished:
		simulator.step()
	return simulator.record

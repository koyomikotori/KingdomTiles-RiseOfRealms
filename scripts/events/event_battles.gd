class_name EventBattles
extends RefCounted
## Battles that an event answer leads to (GDD §21, M16e). EventSystem.resolve leaves
## {"kind", "clan_id", "event_id"} in EventSystem.pending_battle; the kingdom scene calls start()
## (a BattleSimulator to play, or null when it cannot be fought any more), plays it, then finish().
## - DUEL: the commander alone against the clan's general (the kingdom defends at its gate). The
##   loser dies; the winner's side keeps +morale, the loser's −DUEL_MORALE in their next battle
##   against each other.
## - BREAKOUT: the ambushed commander with DETACHMENT_MIN..MAX random squads against
##   BREAKOUT_ENEMY_SHARE × their soldiers of the clan. A lost breakout loses those squads and the
##   commander falls (Generals.after_battle: dead or wounded).
## - SURPRISE: a normal attack (KingdomState.finish_attack) on SURPRISE_SHARE of the clan's
##   soldiers, caught out with SURPRISE_MORALE.
## - RESCUE: the commander (if any) and a detachment attack bandits holding an official; winning
##   pays RESCUE_REWARD and pleases every clan, losing the official angers them.
## - BANDIT_DUEL: a general the player picked (battle.general) against the bandits' leader. Win:
##   the leader dies, raids are scarcer (BANDIT_WIN_RAID_FACTOR) and weaker (−DUEL_MORALE) for
##   BANDIT_WIN_TURNS turns. Loss: the general dies, −DUEL_MORALE in the next bandit battle.
## - AID (M18c): a detachment helps a friendly clan against bandits. Win: relation
##   +AID_WIN_RELATION and maybe their thanks later (EventSystem.add_thanks); loss: they still
##   remember the help (+AID_LOSS_RELATION).
## - CLAN_AID (M19a): a detachment helps a friendly clan attacked by another clan, against
##   ClanWars.AID_ENEMY_SHARE of the attacker's strength. Win: the attacker loses
##   ClanWars.AID_WIN_DAMAGE more, relation +ClanWars.AID_WON_RELATION and maybe thanks later;
##   loss: +ClanWars.AID_LOST_RELATION.
## Stateless: everything goes through the KingdomState passed in.

const DUEL := &"duel"
const BANDIT_DUEL := &"bandit_duel"
const BREAKOUT := &"breakout"
const SURPRISE := &"surprise"
const RESCUE := &"rescue"
const AID := &"aid"
const CLAN_AID := &"clan_aid"
const KINDS: Array[StringName] = [DUEL, BREAKOUT, SURPRISE, RESCUE, BANDIT_DUEL, AID, CLAN_AID]

const DETACHMENT_MIN := 3
const DETACHMENT_MAX := 5
const DUEL_MORALE := 2
## A duelist's attack is scaled by a roll in 1 ± DUEL_LUCK.
const DUEL_LUCK := 0.2
const BREAKOUT_ENEMY_SHARE := 1.2
const SURPRISE_SHARE := 0.5
const SURPRISE_MORALE := -2
const RESCUE_ENEMY_SHARE := 1.0
const RESCUE_MAX_UNITS := 6
const RESCUE_REWARD: Dictionary[StringName, int] = {&"food": 60, &"wood": 60, &"stone": 60, &"ore": 10}
const RESCUE_WIN_RELATION := 3
const RESCUE_LOSS_RELATION := -5
const BANDIT_WIN_TURNS := 10
const BANDIT_WIN_RAID_FACTOR := 0.5
const AID_ENEMY_SHARE := 0.9
const AID_WIN_RELATION := 12
const AID_LOSS_RELATION := 4
const AID_THANKS_CHANCE := 0.4


## Which side the kingdom fights on.
static func player_side(kind: StringName) -> int:
	return BattleRecord.ATTACKER if kind in [SURPRISE, RESCUE, AID, CLAN_AID] else BattleRecord.DEFENDER


static func title(state: KingdomState, battle: Dictionary) -> String:
	var clan := _clan_name(state, battle.clan_id)
	match battle.kind:
		DUEL:
			return "Tay đôi trước cổng thành với tướng %s!" % clan
		BREAKOUT:
			return "Phá vòng vây quân %s!" % clan
		SURPRISE:
			return "Đánh úp doanh trại %s!" % clan
		RESCUE:
			return "Cứu viện quan chức bị bắt!"
		BANDIT_DUEL:
			return "Tay đôi với thủ lĩnh đạo tặc!"
		AID:
			return "Giúp %s đánh đạo tặc!" % clan
		CLAN_AID:
			var enemy := state.diplomacy.enemy_in_clan_war(battle.clan_id)
			return "Viện binh cho %s chống %s!" % [clan, _clan_name(state, enemy) if enemy != &"" else "kẻ địch"]
	return ""


## DETACHMENT_MIN..MAX random squads at home (fewer when there are fewer).
static func detachment(state: KingdomState, rng: RandomNumberGenerator) -> Array[Army.Squad]:
	var home: Array[Army.Squad] = []
	for squad in state.army.squads:
		if not squad.away:
			home.append(squad)
	var picked: Array[Army.Squad] = []
	for i in mini(rng.randi_range(DETACHMENT_MIN, DETACHMENT_MAX), home.size()):
		picked.append(home.pop_at(rng.randi_range(0, home.size() - 1)))
	return picked


## The battle's simulator, or null (nothing changes) when it cannot be fought any more: no
## commander, no squads at home, no enemy general. Stores the detachment in `battle.squads`.
static func start(state: KingdomState, battle: Dictionary, rng: RandomNumberGenerator) -> BattleSimulator:
	var simulator := _create(state, battle, rng)
	# M21b: on rolled ground (a surprise attack is fought on the clan's land: create_attack).
	return simulator if battle.kind == SURPRISE else state.place_battle(simulator)


static func is_duel(battle: Dictionary) -> bool:
	return battle.kind in [DUEL, BANDIT_DUEL]


## The duel of a DUEL or BANDIT_DUEL battle (M30e), or null when it cannot be fought any more; `finish`
## takes its record.
static func start_duel(state: KingdomState, battle: Dictionary, rng: RandomNumberGenerator) -> Duel:
	var ours: General
	var foe: General
	var foe_name := "Đạo tặc"
	var foe_color := RaidSystem.BANDIT_COLOR
	if battle.kind == DUEL:
		var clan_id: StringName = battle.clan_id
		ours = state.generals.active_commander()
		state.clan_officers.ensure(clan_id, state.wars, state.difficulty)
		foe = state.clan_officers.fielded_general(clan_id, state.wars, state.difficulty)
		foe_name = state.diplomacy.clans[clan_id].data.display_name
		foe_color = state.diplomacy.clans[clan_id].data.color
	else:
		ours = battle.get("general")
		if ours != null and (not ours in state.generals.generals or not ours.is_ready()):
			return null
		foe = state.clan_officers.bandit_leader(state.turn)
	if ours == null or foe == null:
		return null
	var duel := Duel.new(Generals.duel_side(ours, state.kingdom_name, state.player_color, _luck(rng)),
			Generals.duel_side(foe, foe_name, foe_color, _luck(rng)), rng.randi(), player_side(battle.kind))
	if KingdomState.fields_on:
		duel.weather = BattleField.roll_weather(state.season(), state.field_rng)
	return duel


static func _create(state: KingdomState, battle: Dictionary, rng: RandomNumberGenerator) -> BattleSimulator:
	var clan_id: StringName = battle.clan_id
	match battle.kind:
		BREAKOUT:
			if state.generals.active_commander() == null:
				return null
			var kingdom := _detachment_side(state, battle, rng, true)
			if kingdom == null:
				return null
			var soldiers := roundi(kingdom.start_total() * BREAKOUT_ENEMY_SHARE)
			var ambushers := state.wars.create_clan_side(clan_id, clampi(soldiers, 1, maxi(1, state.wars.fronts[clan_id].strength)),
					state.units)
			state.morale_effects.apply(kingdom, ambushers, clan_id)
			return BattleSimulator.new(ambushers, kingdom, rng.randi())
		SURPRISE:
			if state.army.squads.all(func(squad: Army.Squad) -> bool: return squad.away):
				return null
			var soldiers := maxi(1, roundi(state.wars.fronts[clan_id].strength * SURPRISE_SHARE))
			return state.create_attack(clan_id, soldiers, SURPRISE_MORALE)
		RESCUE, AID:
			var kingdom := _detachment_side(state, battle, rng, false)
			if kingdom == null:
				return null
			var share := RESCUE_ENEMY_SHARE if battle.kind == RESCUE else AID_ENEMY_SHARE
			var bandits := _bandit_side(state, rng, roundi(kingdom.start_total() * share))
			state.morale_effects.apply(kingdom, bandits, ClanOfficers.BANDITS)
			return BattleSimulator.new(kingdom, bandits, rng.randi())
		CLAN_AID:
			var war := state.clan_wars.war_of(clan_id)
			if war == null or war.defender != clan_id:
				return null
			var attacker := war.attacker
			var soldiers := roundi(state.wars.fronts[attacker].strength * ClanWars.AID_ENEMY_SHARE)
			if soldiers <= 0:
				return null
			var kingdom := _detachment_side(state, battle, rng, false)
			if kingdom == null:
				return null
			battle["enemy"] = attacker
			var enemy := state.wars.create_clan_side(attacker, soldiers, state.units)
			state.clan_officers.lead(enemy, attacker, state.wars, state.difficulty)
			state.morale_effects.apply(kingdom, enemy, attacker)
			return BattleSimulator.new(kingdom, enemy, rng.randi())
	return null


## Applies the fought battle. Returns a result shaped like KingdomState.finish_attack's (report
## lines in "lines"); for SURPRISE it is finish_attack's own.
static func finish(state: KingdomState, battle: Dictionary, record: BattleRecord) -> Dictionary:
	var clan_id: StringName = battle.clan_id
	if battle.kind == SURPRISE:
		var result := state.finish_attack(clan_id, record)
		result["lines"] = [] as Array[String]
		return result
	var side := player_side(battle.kind)
	var won := record.winner == side
	var lines: Array[String] = []
	var result := {"record": record, "won": won, "clan_id": clan_id, "allies": {}, "helpers": {},
			"casualties": {}, "scattered": {}, "retreat_losses": {}}
	match battle.kind:
		DUEL:
			result["general"] = _finish_duel(state, clan_id, won, lines)
		BANDIT_DUEL:
			result["general"] = _finish_bandit_duel(state, battle.general, won, lines)
		BREAKOUT:
			state.record_battle(record, side)
			if not won:
				# A lost breakout always brings the commander down (dead or wounded).
				record.sides[side].general_fallen = true
			state.generals.survival = state.building_effect(&"commander_survival")
			result["general"] = state.general_after_battle(record, side)
			result.merge(BattleOutcome.apply_to_army(state.army, record, side, not won,
					state.building_effect(&"retreat_keep")), true)
			var enemy_lost := BattleOutcome.soldiers_lost(record, 1 - side)
			state.wars.lose_soldiers(clan_id, enemy_lost)
			state.morale_effects.after_battle(clan_id)
			lines.append("Quân %s mất %d lính." % [_clan_name(state, clan_id), enemy_lost])
			lines.append("Tổng tướng đã thoát khỏi vòng vây." if won else "Các đơn vị theo tổng tướng đều đã mất.")
		RESCUE:
			state.record_battle(record, side)
			state.generals.survival = state.building_effect(&"commander_survival")
			result["general"] = state.general_after_battle(record, side)
			result.merge(BattleOutcome.apply_to_army(state.army, record, side, false,
					state.building_effect(&"retreat_keep")), true)
			state.morale_effects.after_battle(ClanOfficers.BANDITS)
			var types := ResourceTypeData.load_all()
			if won:
				state.stockpile.add(RESCUE_REWARD)
				_relation_all(state, RESCUE_WIN_RELATION)
				lines.append("Quan chức được cứu về, dân chúng mang quà tạ ơn: %s." % UiFormat.amounts(RESCUE_REWARD, types))
				lines.append("Quan hệ với mọi gia tộc %+d." % RESCUE_WIN_RELATION)
			else:
				_relation_all(state, RESCUE_LOSS_RELATION)
				lines.append("Quan chức bị đạo tặc giết, các gia tộc chê trách.")
				lines.append("Quan hệ với mọi gia tộc %+d." % RESCUE_LOSS_RELATION)
		AID:
			state.record_battle(record, side)
			state.generals.survival = state.building_effect(&"commander_survival")
			result["general"] = state.general_after_battle(record, side)
			result.merge(BattleOutcome.apply_to_army(state.army, record, side, false,
					state.building_effect(&"retreat_keep")), true)
			state.morale_effects.after_battle(ClanOfficers.BANDITS)
			var clan := _clan_name(state, clan_id)
			var gain := AID_WIN_RELATION if won else AID_LOSS_RELATION
			state.diplomacy.change_relation(clan_id, gain, Diplomacy.MEMORY_EVENT)
			lines.append(("Đạo tặc tan chạy, %s vô cùng cảm kích." if won else "Không thắng nổi, nhưng %s vẫn nhớ ơn ta đã đến.") % clan)
			lines.append("Quan hệ với %s %+d." % [clan, gain])
			if won and state.rng.randf() < AID_THANKS_CHANCE:
				state.events.add_thanks(state, clan_id, state.rng)
		CLAN_AID:
			_finish_clan_aid(state, battle, record, side, won, result, lines)
	result["lines"] = lines
	return result


## M19a: the detachment fought the attacker of a clan war beside the defender `battle.clan_id`.
static func _finish_clan_aid(state: KingdomState, battle: Dictionary, record: BattleRecord, side: int, won: bool,
		result: Dictionary, lines: Array[String]) -> void:
	var clan_id: StringName = battle.clan_id
	var attacker: StringName = battle.get("enemy", &"")
	state.record_battle(record, side)
	state.generals.survival = state.building_effect(&"commander_survival")
	result["general"] = state.general_after_battle(record, side)
	result.merge(BattleOutcome.apply_to_army(state.army, record, side, false,
			state.building_effect(&"retreat_keep")), true)
	var clan := _clan_name(state, clan_id)
	if attacker != &"":
		var enemy_lost := BattleOutcome.soldiers_lost(record, 1 - side)
		state.wars.lose_soldiers(attacker, enemy_lost)
		state.morale_effects.after_battle(attacker)
		result["enemy_officers"] = state.clan_officers.after_battle(record, 1 - side, attacker, state.prison, state.turn)
		lines.append("Quân %s mất %d lính." % [_clan_name(state, attacker), enemy_lost])
		if won:
			state.clan_wars.aid_won(state, attacker)
			lines.append("%s rối loạn, mất thêm %d%% sức mạnh." % [_clan_name(state, attacker),
					roundi(ClanWars.AID_WIN_DAMAGE * 100)])
	var gain := ClanWars.AID_WON_RELATION if won else ClanWars.AID_LOST_RELATION
	state.diplomacy.change_relation(clan_id, gain, Diplomacy.MEMORY_EVENT)
	lines.append(("%s vô cùng cảm kích viện binh của ta." if won else "Không thắng nổi, nhưng %s vẫn nhớ ơn ta đã đến.") % clan)
	lines.append("Quan hệ với %s %+d." % [clan, gain])
	if won and state.rng.randf() < AID_THANKS_CHANCE:
		state.events.add_thanks(state, clan_id, state.rng)


## The duel's loser dies; the other side's army takes heart for their next battle. Returns the
## commander's fate as Generals.after_battle does.
static func _finish_duel(state: KingdomState, clan_id: StringName, won: bool, lines: Array[String]) -> Dictionary:
	var commander := state.generals.commander
	var clan := _clan_name(state, clan_id)
	if won:
		state.count_stat("duels_won")
		var rival := state.clan_officers.assassinate(clan_id, &"general", true)
		state.morale_effects.add(MoraleEffects.ENEMY, -DUEL_MORALE, clan_id)
		var xp := Experience.general_battle_xp(1.0, true)
		var levels := commander.gain_xp(xp)
		Loyalty.after_battle(commander, true, false)
		state.generals.changed.emit()
		lines.append("Tướng %s của %s tử trận dưới tay tổng tướng %s!" % [rival, clan, commander.name])
		lines.append("Trận kế tiếp với %s: quân địch %+d nhuệ khí tối đa." % [clan, -DUEL_MORALE])
		return {"name": commander.name, "fate": &"none", "xp": xp, "levels": levels}
	var fate := state.generals.kill(commander)
	if fate == &"dead":
		state.count_stat("commanders_lost")
	state.morale_effects.add(MoraleEffects.KINGDOM, -DUEL_MORALE, clan_id)
	lines.append("Trận kế tiếp với %s: quân ta %+d nhuệ khí tối đa." % [clan, -DUEL_MORALE])
	return {"name": commander.name, "fate": fate, "xp": 0, "levels": 0, "turns": commander.wounded_turns}


## The picked general against the bandits' leader: the loser dies.
static func _finish_bandit_duel(state: KingdomState, general: General, won: bool, lines: Array[String]) -> Dictionary:
	if won:
		state.count_stat("duels_won")
		var leader := state.clan_officers.assassinate(ClanOfficers.BANDITS, &"general", true)
		state.morale_effects.add(MoraleEffects.ENEMY, -DUEL_MORALE, ClanOfficers.BANDITS, BANDIT_WIN_TURNS)
		state.raid_pressure.add(BANDIT_WIN_RAID_FACTOR, BANDIT_WIN_TURNS)
		var xp := Experience.general_battle_xp(1.0, true)
		var levels := general.gain_xp(xp)
		Loyalty.after_battle(general, true, false)
		state.generals.changed.emit()
		lines.append("Thủ lĩnh đạo tặc %s tử trận dưới tay tướng %s!" % [leader, general.name])
		lines.append(state.events.morale_line(state, -DUEL_MORALE, true, ClanOfficers.BANDITS, BANDIT_WIN_TURNS) + ".")
		lines.append(RaidPressure.describe(BANDIT_WIN_RAID_FACTOR, BANDIT_WIN_TURNS) + ".")
		return {"name": general.name, "fate": &"none", "xp": xp, "levels": levels, "title": "Tướng"}
	var fate := state.generals.kill(general)
	state.morale_effects.add(MoraleEffects.KINGDOM, -DUEL_MORALE, ClanOfficers.BANDITS)
	lines.append(state.events.morale_line(state, -DUEL_MORALE, false, ClanOfficers.BANDITS, 0) + ".")
	return {"name": general.name, "fate": fate, "xp": 0, "levels": 0, "turns": general.wounded_turns, "title": "Tướng"}


## The detachment (stored in battle.squads) as a side, led by the commander when able; null when
## no squad is at home.
static func _detachment_side(state: KingdomState, battle: Dictionary, rng: RandomNumberGenerator,
		defending: bool) -> BattleSide:
	var squads := detachment(state, rng)
	if squads.is_empty():
		return null
	battle["squads"] = squads
	var side := BattleSide.new(state.kingdom_name)
	side.color = state.player_color
	for squad in squads:
		side.add_unit(state.units[squad.unit_id], squad.soldiers, squad)
	state.bless_army(side)
	state.generals.lead(side, state.board, defending)
	return side


## Bandit units (the raid's kinds, sized by the difficulty) until about `soldiers` of them.
static func _bandit_side(state: KingdomState, rng: RandomNumberGenerator, soldiers: int) -> BattleSide:
	var side := BattleSide.new("Quân cướp")
	side.color = RaidSystem.BANDIT_COLOR
	var bandits := state.raid if state.raid != null else RaidData.load_bandits()
	var ids: Array[StringName] = []
	var weights := PackedFloat32Array()
	for unit_id in bandits.unit_weights:
		ids.append(unit_id)
		weights.append(bandits.unit_weights[unit_id])
	while side.start_total() < soldiers and side.units.size() < RESCUE_MAX_UNITS:
		var data: UnitData = state.enemy_units[ids[rng.rand_weighted(weights)]]
		side.add_unit(data, state.wars.squad_size(data))
	return side


static func _luck(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(1.0 - DUEL_LUCK, 1.0 + DUEL_LUCK)


static func _relation_all(state: KingdomState, amount: int) -> void:
	for clan_id in state.diplomacy.clans:
		if not state.diplomacy.clans[clan_id].is_gone():
			state.diplomacy.change_relation(clan_id, amount, Diplomacy.MEMORY_EVENT)


static func _clan_name(state: KingdomState, clan_id: StringName) -> String:
	return state.diplomacy.clans[clan_id].data.display_name if clan_id != &"" else ""

class_name EventSystem
extends RefCounted
## Random events (GDD §9c): rolls 0–3 events at the start of a turn among those whose conditions
## hold, keeps them pending until the player answers, then applies the chosen answer. Owned by
## KingdomState; takes the state as an argument instead of holding it (no reference cycle).

## Chance of 0, 1, 2 and 3 events at the start of a turn.
const COUNT_CHANCES: Array[float] = [0.5, 0.3, 0.15, 0.05]
## M16b. A choice's success chance never goes past this.
const MAX_CHANCE := 0.95
## An officer tempted by an enemy leaves with this chance, less per star.
const DEFECT_CHANCE := 0.5
const DEFECT_PER_STAR := 0.05
## Stars of a captured officer (lowest, highest) by the clan's Wars.Tier: weak, medium, strong.
const PRISONER_STARS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4)]
## needs_bandit_activity: a raid beaten within this many turns counts.
const BANDIT_RECENT_TURNS := 3
## Peasant squads that bandits who give up can become.
## XP multiplier when an officer's own request (EventData.officer_request) is accepted (M16k-b).
const REQUEST_BONUS := 1.5
const PEASANT_UNITS: Array[StringName] = [&"swordsman", &"spearman", &"archer"]
## M18c. A cost_share never asks less than this of a basic resource (M27a: a rare one asks only its
## share, nothing when there is none).
const COST_SHARE_MIN := 10
## M18c. The scripted event a grateful clan sends, this many turns (lowest, highest) later.
const CLAN_THANKS_EVENT := &"clan_thanks"
const THANKS_DELAY := Vector2i(3, 6)

var events: Dictionary[StringName, EventData] = EventData.load_all()
## Events waiting for an answer, oldest first: {"event_id", "clan_id", "officer"?, "costs"?}
## ("costs": one Dictionary[StringName, int] per choice, from cost_share, fixed when rolled).
var pending: Array[Dictionary] = []
## M18c. "event_id|clan_id" -> turn it last happened with that clan (EventData.clan_cooldown).
var clan_last_turn: Dictionary[String, int] = {}
## M18c. Thanks on their way: {"clan_id", "turn"} (the clan_thanks event comes that turn).
var thanks: Array[Dictionary] = []
## event_id -> turn it last happened (for cooldowns).
var last_turn: Dictionary[StringName, int] = {}
## Turn the kingdom last beat a bandit raid (KingdomState.finish_raid).
var raid_won_turn := -100
## Turn the kingdom last annexed a clan (KingdomState.finish_attack).
var annexed_turn := -100
## An event's outcome (force_raid): bandits come at the start of the next turn (M16b).
var raid_forced := false
## M16e: this clan invades at the start of the next turn (EventOutcomeData.force_invasion), or &"".
var invasion_forced: StringName = &""
## M16e: the battle an answer led to, waiting to be fought ({"kind", "clan_id", "event_id"};
## EventBattles), or {}. Not saved: the autosave comes after the battle.
var pending_battle: Dictionary = {}
## The officer request accepted this turn (M16k-b): {"kind": &"spar" / &"memory", "officer", "bonus"};
## the kingdom scene opens the mini game after the event window and clears it.
var pending_request: Dictionary = {}
var _resource_types: Array[ResourceTypeData] = ResourceTypeData.load_all()


## Start of a turn: adds 0–3 events to `pending` and returns the new entries.
func roll(state: KingdomState, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var added := _due_thanks(state)
	var count := rng.rand_weighted(PackedFloat32Array(COUNT_CHANCES))
	var candidates: Array[EventData] = []
	for event_id in events:
		if can_happen(state, events[event_id]):
			candidates.append(events[event_id])
	for i in count:
		if candidates.is_empty():
			break
		var weights := PackedFloat32Array()
		for event in candidates:
			weights.append(event.weight)
		var event: EventData = candidates.pop_at(rng.rand_weighted(weights))
		var clan_id := pick_clan(state, event, rng)
		if event.needs_clan and clan_id == &"":
			continue
		if uses_battle(event):
			# One commander / battle event a turn: an earlier one could kill or wound the commander.
			candidates = candidates.filter(func(other: EventData) -> bool: return not uses_battle(other))
		last_turn[event.event_id] = state.turn
		var entry := {"event_id": event.event_id, "clan_id": clan_id}
		if clan_id != &"":
			clan_last_turn[_clan_key(event.event_id, clan_id)] = state.turn
		if event.choices.any(func(choice: EventChoiceData) -> bool: return not choice.cost_share.is_empty()):
			entry["costs"] = _fixed_costs(state, event)
		if event.officer_request != &"":
			var asking := request_candidates(state, event.officer_request)
			entry["officer"] = asking[rng.randi_range(0, asking.size() - 1)].name
		if event.demands_hostage:
			var named := Hostages.demanded(state)
			entry["hostage"] = named.name if named != null else ""
		pending.append(entry)
		added.append(entry)
	return added


## M18c: thanks whose turn has come become pending clan_thanks events (only from clans still
## at peace and not annexed); returns them.
func _due_thanks(state: KingdomState) -> Array[Dictionary]:
	var added: Array[Dictionary] = []
	for entry in thanks.duplicate():
		if entry.turn > state.turn:
			continue
		thanks.erase(entry)
		var clan_id: StringName = entry.clan_id
		if not events.has(CLAN_THANKS_EVENT) or not state.diplomacy.clans.has(clan_id) \
				or state.diplomacy.clans[clan_id].is_gone() or state.wars.at_war_with(clan_id):
			continue
		var thanked := {"event_id": CLAN_THANKS_EVENT, "clan_id": clan_id}
		pending.append(thanked)
		added.append(thanked)
	return added


## M18c: queues the clan's thanks a few turns from now.
func add_thanks(state: KingdomState, clan_id: StringName, rng: RandomNumberGenerator) -> void:
	thanks.append({"clan_id": clan_id, "turn": state.turn + rng.randi_range(THANKS_DELAY.x, THANKS_DELAY.y)})


static func _clan_key(event_id: StringName, clan_id: StringName) -> String:
	return "%s|%s" % [event_id, clan_id]


## One cost per choice: its fixed cost plus its cost_share of the stockpile right now.
func _fixed_costs(state: KingdomState, event: EventData) -> Array:
	var costs := []
	for choice in event.choices:
		var cost: Dictionary[StringName, int] = choice.cost.duplicate()
		for resource_id in choice.cost_share:
			var share := floori(state.stockpile.get_amount(resource_id) * choice.cost_share[resource_id])
			if _is_basic(resource_id):
				share = maxi(COST_SHARE_MIN, share)
			if share > 0:
				cost[resource_id] = cost.get(resource_id, 0) + share
		costs.append(cost)
	return costs


func _is_basic(resource_id: StringName) -> bool:
	for type in _resource_types:
		if type.resource_id == resource_id:
			return type.basic
	return false


## What the choice of the oldest pending event costs (its cost_share fixed when rolled).
func cost_of(choice: EventChoiceData) -> Dictionary[StringName, int]:
	var event := current_event()
	if event != null and pending[0].has("costs"):
		var index := event.choices.find(choice)
		if index >= 0 and index < pending[0].costs.size():
			return pending[0].costs[index]
	return choice.cost


## M30b (GDD §56c): not in the realm phase, which is about armies and generals. Resources found or
## lost, then the bandits' doings (they raid no more either, RaidSystem.get_raid_chance).
const NOT_IN_REALM: Array[StringName] = [&"bumper_harvest", &"crop_blight", &"flood", &"hardwood_grove", &"stone_vein",
		&"warehouse_fire", &"wild_beasts", &"wild_horses", &"traveling_merchant", &"settlers", &"tax_relief",
		&"bandit_challenge", &"official_kidnapped", &"suspicious_group", &"bandit_surrender", &"bandit_mercy"]


## Whether the event's conditions hold right now (its clan is checked by pick_clan).
func can_happen(state: KingdomState, event: EventData) -> bool:
	if state.realm.active and NOT_IN_REALM.has(event.event_id):
		return false
	if event.scripted or not state.unlocks.allows_event(event):
		return false
	if state.turn < event.min_turn or state.turn - last_turn.get(event.event_id, -1000) < event.cooldown:
		return false
	return _conditions_hold(state, event)


## M16e: the event needs the commander or may lead to a battle or cost the commander.
static func uses_battle(event: EventData) -> bool:
	if event.needs_commander:
		return true
	for choice in event.choices:
		for outcome in choice.outcomes:
			if outcome.battle != &"" or outcome.commander_dies or outcome.commander_wounded:
				return true
	return false


## Before an event is shown: drops pending commander / battle events whose conditions no longer
## hold (the turn's battle or an earlier answer took the commander, the rival general died, the
## clan was annexed...). They are forgotten, as if never rolled, so they may come again next turn.
func drop_stale(state: KingdomState) -> void:
	while not pending.is_empty():
		var event: EventData = events.get(pending[0].event_id)
		if event == null or (not uses_battle(event) and event.officer_request == &"") \
				or _still_holds(state, event, pending[0]):
			return
		last_turn.erase(event.event_id)
		pending.pop_front()


func _still_holds(state: KingdomState, event: EventData, entry: Dictionary) -> bool:
	if event.officer_request != &"" and _officer_named(state, event.officer_request, entry.get("officer", "")) == null:
		return false
	return _conditions_hold(state, event) and (not event.needs_clan or entry.clan_id in _matching_clans(state, event))


## M16k-b: the generals who may spar (&"spar") or advisors who may play the memory match
## (&"memory") right now: at home, not wounded, below their top level, past their cooldown.
static func request_candidates(state: KingdomState, kind: StringName) -> Array[Officer]:
	var result: Array[Officer] = []
	if kind == &"spar":
		for general in state.generals.generals:
			if state.check_spar(general) == Spar.Result.OK:
				result.append(general)
	elif kind == &"memory":
		for advisor in state.advisors.advisors:
			if state.check_memory(advisor) == MemoryMatch.Result.OK:
				result.append(advisor)
	return result


## The request candidate called `officer_name`, or null when they may no longer play.
static func _officer_named(state: KingdomState, kind: StringName, officer_name: String) -> Officer:
	for officer in request_candidates(state, kind):
		if officer.name == officer_name:
			return officer
	return null


## The officer the oldest pending event is about (M16k-b), or null.
func current_officer(state: KingdomState) -> Officer:
	var event := current_event()
	if event == null or event.officer_request == &"":
		return null
	return _officer_named(state, event.officer_request, pending[0].get("officer", ""))


## M27a: the officer the oldest pending event's clan named as a hostage, while they may still be
## sent (null otherwise).
func current_hostage(state: KingdomState) -> Officer:
	var hostage_name: String = pending[0].get("hostage", "") if not pending.is_empty() else ""
	if hostage_name == "":
		return null
	for officer: Officer in state.generals.generals + state.advisors.advisors:
		if officer.name == hostage_name and Hostages.can_send(state, officer):
			return officer
	return null


## The name the oldest pending event's "{officer}" stands for ("" for none).
func current_officer_name() -> String:
	return pending[0].get("officer", "") if not pending.is_empty() else ""


func _conditions_hold(state: KingdomState, event: EventData) -> bool:
	for resource_id in event.min_stock:
		if state.stockpile.get_amount(resource_id) < event.min_stock[resource_id]:
			return false
	for terrain_id in event.min_terrain:
		if state.board.count_owned_terrain(terrain_id) < event.min_terrain[terrain_id]:
			return false
	if event.required_building != &"" and state.board.count_buildings(event.required_building) == 0:
		return false
	if state.army.count_squads() < event.min_squads:
		return false
	if event.needs_free_squad_slot and state.army.count_squads() >= state.get_squad_capacity():
		return false
	if event.needs_wounded_squad and not _has_wounded_squad(state):
		return false
	if event.needs_raid_won_last_turn and raid_won_turn != state.turn - 1:
		return false
	if event.needs_annexed_last_turn and annexed_turn != state.turn - 1:
		return false
	if event.needs_general_slot and state.generals.generals.size() >= state.generals.max_generals:
		return false
	if event.needs_war and not state.wars.fronts.values().any(func(front: Wars.Front) -> bool: return front.at_war):
		return false
	if home_generals(state).size() < event.min_generals_home or home_officers(state).size() < event.min_officers_home:
		return false
	if event.needs_production and production_origins(state).is_empty():
		return false
	if event.needs_raids and state.raid == null:
		return false
	if event.needs_bandit_activity and not state.uprising.is_active() \
			and state.turn - raid_won_turn > BANDIT_RECENT_TURNS:
		return false
	if event.needs_commander and state.generals.active_commander() == null:
		return false
	if event.needs_bandit_leader and state.clan_officers.bandit_leader(state.turn) == null:
		return false
	if event.officer_request != &"" and request_candidates(state, event.officer_request).is_empty():
		return false
	return not event.needs_clan or not _matching_clans(state, event).is_empty()


## A clan matching the event's filters, or &"" (also for events about no clan).
func pick_clan(state: KingdomState, event: EventData, rng: RandomNumberGenerator) -> StringName:
	if not event.needs_clan:
		return &""
	var clans := _matching_clans(state, event)
	return clans[rng.randi_range(0, clans.size() - 1)] if not clans.is_empty() else &""


func _matching_clans(state: KingdomState, event: EventData) -> Array[StringName]:
	var result: Array[StringName] = []
	var clan_ids: Array[StringName] = []
	clan_ids.assign(state.diplomacy.clans.keys())
	clan_ids.sort()
	for clan_id in clan_ids:
		var clan := state.diplomacy.clans[clan_id]
		var tier := state.diplomacy.get_tier(clan_id)
		if clan.is_gone() or tier < event.clan_min_tier or tier > event.clan_max_tier:
			continue
		if event.clan_must_be_allied and not clan.is_allied():
			continue
		var at_war := state.wars.at_war_with(clan_id)
		if (at_war and not event.clan_may_be_at_war and not event.clan_must_be_at_war) \
				or (event.clan_must_be_at_war and not (at_war and state.wars.is_neighbor(clan_id))):
			continue
		if event.clan_must_border and not state.wars.is_neighbor(clan_id):
			continue
		if event.clan_must_have_general and not _fields_general(state, clan_id):
			continue
		if event.clan_must_be_stronger and state.wars.fronts[clan_id].strength <= state.army.count_soldiers():
			continue
		if event.clan_min_strength_ratio > 0.0 \
				and state.wars.fronts[clan_id].strength < event.clan_min_strength_ratio * state.army.count_soldiers():
			continue
		if event.clan_no_pact and (clan.has_pact() or state.diplomacy.keeps_peace(clan_id)):
			continue
		if event.clan_must_defend_clan_war and not _defends_clan_war(state, clan_id):
			continue
		if event.clan_cooldown > 0 and state.turn - clan_last_turn.get(_clan_key(event.event_id, clan_id), -1000) \
				< event.clan_cooldown:
			continue
		result.append(clan_id)
	return result


static func _defends_clan_war(state: KingdomState, clan_id: StringName) -> bool:
	var war := state.clan_wars.war_of(clan_id)
	return war != null and war.defender == clan_id


func _fields_general(state: KingdomState, clan_id: StringName) -> bool:
	state.clan_officers.ensure(clan_id, state.wars, state.difficulty)
	return state.clan_officers.fielded_general(clan_id, state.wars, state.difficulty) != null


static func home_generals(state: KingdomState) -> Array[Officer]:
	var result: Array[Officer] = []
	for general in state.generals.generals:
		if not general.away:
			result.append(general)
	return result


## Generals and advisors at home (not on an expedition).
static func home_officers(state: KingdomState) -> Array[Officer]:
	var result := home_generals(state)
	for advisor in state.advisors.advisors:
		if not advisor.away:
			result.append(advisor)
	return result


## Origins of the finished production buildings at work (farm, lumber mill, mine).
static func production_origins(state: KingdomState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in state.board.get_all_cells():
		if cell.owned and cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle():
			var building: BuildingData = state.buildings.get(cell.building_id)
			if building != null and building.field_resource != &"":
				result.append(cell.coord)
	return result


static func defect_chance(officer: Officer) -> float:
	return maxf(0.0, DEFECT_CHANCE - DEFECT_PER_STAR * officer.stars)


func _has_wounded_squad(state: KingdomState) -> bool:
	for squad in state.army.squads:
		if squad.soldiers < state.units[squad.unit_id].squad_size:
			return true
	return false


## The oldest unanswered event, or null.
func current_event() -> EventData:
	return events.get(pending[0].event_id) if not pending.is_empty() else null


func current_clan() -> StringName:
	return pending[0].clan_id if not pending.is_empty() else &""


## The event's text with its clan's name and (M16k-b) its officer's name filled in.
func fill(state: KingdomState, text: String, clan_id: StringName) -> String:
	text = text.replace("{officer}", current_officer_name())
	var hostage_name: String = pending[0].get("hostage", "") if not pending.is_empty() else ""
	text = text.replace("{hostage}", hostage_name if hostage_name != "" else "một người của ta")
	if clan_id == &"":
		return text
	var enemy := state.diplomacy.enemy_in_clan_war(clan_id)
	if enemy != &"":
		text = text.replace("{enemy}", state.diplomacy.clans[enemy].data.display_name)
	return text.replace("{clan}", state.diplomacy.clans[clan_id].data.display_name)


func can_choose(state: KingdomState, choice: EventChoiceData, clan_id: StringName = &"") -> bool:
	return block_reason(state, choice, clan_id).is_empty()


## Why the choice cannot be taken now ("" when it can).
func block_reason(state: KingdomState, choice: EventChoiceData, clan_id: StringName = &"") -> String:
	if not state.stockpile.can_afford(cost_of(choice)):
		return "Không đủ tài nguyên."
	if choice.needs_officer_slot and state.generals.generals.size() >= state.generals.max_generals \
			and state.advisors.is_full():
		return "Đã đủ tướng và mưu sĩ, không còn chỗ."
	if choice.target_officer != &"" and clan_id != &"":
		var staff := state.clan_officers.staff(clan_id)
		if (staff.general if choice.target_officer == &"general" else staff.advisor) == null:
			return "Họ không có %s." % ("tướng" if choice.target_officer == &"general" else "mưu sĩ")
	if choice.needs_commander and state.generals.active_commander() == null:
		return "Không có tổng tướng ở nhà sẵn sàng ra trận."
	if choice.min_squads_home > 0 and _squads_home(state) < choice.min_squads_home:
		return "Cần ít nhất %d đơn vị ở nhà." % choice.min_squads_home
	if choice.pick_general and ready_generals(state).is_empty():
		return "Không có tướng nào ở nhà sẵn sàng ra trận."
	if choice.needs_hostage and current_hostage(state) == null:
		return "Người họ đòi không còn ở nhà." if pending[0].get("hostage", "") != "" \
				else "Không có ai để gửi làm con tin."
	return ""


## Generals at home and able to fight (for EventChoiceData.pick_general).
static func ready_generals(state: KingdomState) -> Array[General]:
	var result: Array[General] = []
	for general in state.generals.generals:
		if general.is_ready():
			result.append(general)
	return result


static func _squads_home(state: KingdomState) -> int:
	return state.army.squads.filter(func(squad: Army.Squad) -> bool: return not squad.away).size()


## The choice's chance of its first outcome (M16b), or -1 when its outcomes go by weight.
func choice_chance(state: KingdomState, choice: EventChoiceData, clan_id: StringName = &"") -> float:
	if choice.success_chance < 0.0:
		return -1.0
	var chance := choice.success_chance
	var envoy := state.advisors.active(&"diplomacy")
	if envoy != null:
		chance += choice.chance_per_envoy_star * envoy.stars
	return clampf(chance, 0.0, MAX_CHANCE)


## Answers the oldest pending event with choice `index`: pays its cost, rolls one outcome and
## applies it. Returns {"text": what happened, "changes": Array[String]} or {} when the choice
## cannot be afforded (nothing changes then). `general`: the one picked for a `pick_general`
## choice (the first one ready when null).
func resolve(state: KingdomState, rng: RandomNumberGenerator, index: int, general: General = null) -> Dictionary:
	var event := current_event()
	var clan_id := current_clan()
	var choice := event.choices[index]
	if not can_choose(state, choice, clan_id):
		return {}
	var officer := current_officer(state)
	var officer_name := current_officer_name()
	var hostage := current_hostage(state)
	var cost := cost_of(choice)
	pending.pop_front()
	state.count_stat("events_answered")
	var changes: Array[String] = []
	if not cost.is_empty():
		state.stockpile.spend(cost)
		changes.append("Đã trả: %s" % _amounts(cost))
	if choice.outcomes.is_empty():
		return {"text": "", "changes": changes}
	var outcome: EventOutcomeData
	var chance := choice_chance(state, choice, clan_id)
	if chance >= 0.0 and choice.outcomes.size() >= 2:
		outcome = choice.outcomes[0 if rng.randf() < chance else 1]
	else:
		var weights := PackedFloat32Array()
		for entry in choice.outcomes:
			weights.append(entry.weight)
		outcome = choice.outcomes[rng.rand_weighted(weights)]
	_apply(state, outcome, clan_id, changes, rng)
	_apply_war(state, rng, outcome, choice, clan_id, changes)
	_apply_battle_effects(state, rng, outcome, clan_id, changes)
	_apply_diplomacy(state, rng, outcome, clan_id, changes)
	_apply_hostage(state, outcome, clan_id, hostage, changes)
	var result := {"text": fill(state, outcome.text.replace("{officer}", officer_name), clan_id), "changes": changes,
			"tone": &"" if outcome.battle != &"" or outcome.starts_request else tone(outcome, changes)}
	if outcome.starts_request and officer != null:
		pending_request = {"kind": event.officer_request, "officer": officer, "bonus": REQUEST_BONUS}
		result["request"] = event.officer_request
	if outcome.battle != &"":
		pending_battle = {"kind": outcome.battle, "clan_id": clan_id, "event_id": event.event_id}
		if choice.pick_general:
			var ready := ready_generals(state)
			pending_battle["general"] = general if general in ready else ready[0]
		result["battle"] = outcome.battle
	return result


## The counsel topic for what an outcome really did (M16i-b): &"event_good", &"event_bad",
## &"event_mixed" or &"event_neutral". Gains and losses are read from `changes` (a roll can come
## up empty; the paid cost is a choice, not a loss); the other effects from the outcome itself.
static func tone(outcome: EventOutcomeData, changes: Array[String]) -> StringName:
	var good := false
	var bad := false
	for line in changes:
		if line.begins_with("Nhận") or line.begins_with("Thêm") or line.begins_with("Bổ sung") \
				or line.contains("gia nhập"):
			good = true
		if line.begins_with("Mất") or line.contains("bỏ đi") or line.contains("phe địch") or line.contains("bỏ hoang"):
			bad = true
	# Morale: our army up or the enemy down is good, the other way round bad.
	var morale_good := outcome.morale_amount != 0 and (outcome.morale_amount > 0) != outcome.morale_enemy
	var morale_bad := outcome.morale_amount != 0 and not morale_good
	if outcome.relation > 0 or outcome.relation_all > 0 or outcome.clan_strength < 0 or outcome.assassinate \
			or outcome.raid_chance_factor < 1.0 or morale_good or outcome.tribute_peace > 0:
		good = true
	if outcome.relation < 0 or outcome.relation_all < 0 or outcome.clan_strength > 0 or outcome.declare_war \
			or outcome.force_raid or outcome.force_uprising or outcome.force_invasion or outcome.commander_dies \
			or outcome.commander_wounded or outcome.raid_chance_factor > 1.0 or morale_bad:
		bad = true
	if good and bad:
		return &"event_mixed"
	if good:
		return &"event_good"
	return &"event_bad" if bad else &"event_neutral"


## One amount from {amount: weight} (EventOutcomeData.random_resources).
static func roll_amount(table: Dictionary, rng: RandomNumberGenerator) -> int:
	var weights := PackedFloat32Array()
	for amount in table:
		weights.append(float(table[amount]))
	return int(table.keys()[rng.rand_weighted(weights)])


func _apply(state: KingdomState, outcome: EventOutcomeData, clan_id: StringName, changes: Array[String],
		rng: RandomNumberGenerator) -> void:
	var gained: Dictionary[StringName, int] = {}
	var lost: Dictionary[StringName, int] = {}
	var amounts := outcome.resources.duplicate()
	for resource_id in outcome.random_resources:
		amounts[resource_id] = amounts.get(resource_id, 0) + roll_amount(outcome.random_resources[resource_id], rng)
	for resource_id in amounts:
		var amount: int = amounts[resource_id]
		if amount > 0:
			gained[resource_id] = amount
		elif amount < 0:
			lost[resource_id] = mini(-amount, state.stockpile.get_amount(resource_id))
	for resource_id in outcome.resource_loss:
		var amount := floori(state.stockpile.get_amount(resource_id) * outcome.resource_loss[resource_id])
		lost[resource_id] = lost.get(resource_id, 0) + amount
	# A resource never stocked has no entry to take from: drop the zero losses.
	for resource_id in lost.keys():
		if lost[resource_id] <= 0:
			lost.erase(resource_id)
	state.stockpile.add(gained)
	state.stockpile.spend(lost)
	if not gained.is_empty():
		changes.append("Nhận: %s" % _amounts(gained))
	elif not outcome.random_resources.is_empty():
		changes.append("Không thu được gì.")
	if not lost.is_empty():
		changes.append("Mất: %s" % _amounts(lost))
	if clan_id != &"" and outcome.relation != 0:
		state.diplomacy.change_relation(clan_id, outcome.relation, Diplomacy.MEMORY_EVENT)
		changes.append("Quan hệ với %s %+d" % [_clan_name(state, clan_id), outcome.relation])
	if outcome.relation_all != 0:
		for other in state.diplomacy.clans:
			if not state.diplomacy.clans[other].is_gone():
				state.diplomacy.change_relation(other, outcome.relation_all, Diplomacy.MEMORY_EVENT)
		changes.append("Quan hệ với mọi gia tộc %+d" % outcome.relation_all)
	if outcome.add_unit != &"" and outcome.add_soldiers > 0 and state.units.has(outcome.add_unit):
		var unit_name := state.units[outcome.add_unit].display_name
		if state.army.count_squads() < state.get_squad_capacity():
			state.army.add_squad(outcome.add_unit, outcome.add_soldiers)
			changes.append("Thêm 1 đơn vị %s (%d lính)" % [unit_name, outcome.add_soldiers])
		else:
			changes.append("Không còn chỗ cho thêm đơn vị %s" % unit_name)
	if outcome.army_loss > 0.0 and state.army.count_squads() > 0:
		var before := state.army.count_soldiers()
		for squad in state.army.squads.duplicate():
			state.army.set_soldiers(squad, floori(squad.soldiers * (1.0 - outcome.army_loss)))
		changes.append("Mất %d lính" % (before - state.army.count_soldiers()))
	if outcome.replenish > 0.0:
		var added := 0
		for squad in state.army.squads:
			var full := state.units[squad.unit_id].squad_size
			var gain := mini(ceili(full * outcome.replenish), full - squad.soldiers)
			if gain > 0:
				state.army.add_soldiers(squad, gain)
				added += gain
		if added > 0:
			changes.append("Bổ sung %d lính" % added)
	if outcome.extra_pieces > 0:
		state.hand.draw_extra(outcome.extra_pieces)
		changes.append("Thêm %d mảnh đất vào tay" % outcome.extra_pieces)
	if clan_id != &"" and outcome.clan_strength != 0:
		var front := state.wars.fronts[clan_id]
		front.strength = clampi(front.strength + outcome.clan_strength, 0, front.max_strength)
		changes.append("Quân %s %+d lính" % [_clan_name(state, clan_id), outcome.clan_strength])
	if clan_id != &"" and outcome.declare_war and state.wars.clan_declares_war(clan_id):
		changes.append("%s tuyên chiến với vương quốc!" % _clan_name(state, clan_id))
	if outcome.general_min_stars > 0:
		var stars := state.generals.rng.randi_range(outcome.general_min_stars, maxi(outcome.general_min_stars, outcome.general_max_stars))
		var general := state.generals.generate(stars)
		if state.generals.add(general):
			changes.append("Tướng %s %s gia nhập (Võ lực %d, Thống suất %d)" % [general.name, general.star_text(),
					general.might, general.command])
		else:
			changes.append("Không còn chỗ cho thêm tướng")
	if outcome.item_rarity >= 0:
		var item := state.equipment.create_random(outcome.item_rarity)
		var got := state.equipment.receive(item, state.stockpile)
		var refund: Dictionary[StringName, int] = got.refund
		changes.append("Nhận được %s (%s)%s" % [item.display_name, item.rarity_text(),
				", kho đầy nên đã phân rã lấy %s" % _amounts(refund) if not refund.is_empty() else ""])


## The M16b effects: officers leaving or joining, idle buildings, raids, peasants, assassinations.
func _apply_war(state: KingdomState, rng: RandomNumberGenerator, outcome: EventOutcomeData, choice: EventChoiceData,
		clan_id: StringName, changes: Array[String]) -> void:
	if outcome.general_leaves:
		var generals := home_generals(state)
		if not generals.is_empty():
			var general: Officer = generals[rng.randi_range(0, generals.size() - 1)]
			state.dismiss_officer(general)
			changes.append("Tướng %s đã bỏ đi" % general.name)
	if outcome.defection:
		var officers := home_officers(state)
		if not officers.is_empty():
			var officer: Officer = officers[rng.randi_range(0, officers.size() - 1)]
			if rng.randf() < defect_chance(officer):
				state.dismiss_officer(officer)
				changes.append("%s %s đã theo về phe địch" % ["Tướng" if officer is General else "Mưu sĩ", officer.name])
			else:
				changes.append("%s %s từ chối lời mời của địch" % ["Tướng" if officer is General else "Mưu sĩ", officer.name])
	if outcome.disable_max > 0:
		var origins := production_origins(state)
		var count := mini(rng.randi_range(outcome.disable_min, outcome.disable_max), origins.size())
		for i in count:
			var origin: Vector2i = origins.pop_at(rng.randi_range(0, origins.size() - 1))
			state.board.disable_building(origin, outcome.disable_turns)
		if count > 0:
			changes.append("%d công trình sản xuất bị bỏ hoang %d lượt" % [count, outcome.disable_turns])
	if outcome.force_raid and state.raid != null and state.lull == 0:
		raid_forced = true
		changes.append("Đạo tặc sẽ kéo đến ở lượt sau")
	if outcome.force_uprising and state.uprising != null:
		if state.uprising.is_active():
			changes.append("Dân bất bình, nhưng quân nổi loạn đã chiếm đất từ trước")
		else:
			state.uprising.forced = true
			changes.append("Dân nổi loạn sẽ chiếm đất ở lượt sau")
	if outcome.squads_lost_max > 0:
		var home: Array[Army.Squad] = []
		home.assign(state.army.squads.filter(func(squad: Army.Squad) -> bool: return not squad.away))
		var count := mini(rng.randi_range(outcome.squads_lost_min, outcome.squads_lost_max), home.size())
		for i in count:
			var squad: Army.Squad = home.pop_at(rng.randi_range(0, home.size() - 1))
			state.army.remove_squad(squad)
			changes.append("Mất 1 đơn vị %s" % state.units[squad.unit_id].display_name)
	if outcome.hurt_squads > 0 and outcome.hurt_share > 0.0:
		var home: Array[Army.Squad] = []
		home.assign(state.army.squads.filter(func(squad: Army.Squad) -> bool: return not squad.away))
		var hurt := 0
		for i in mini(outcome.hurt_squads, home.size()):
			var squad: Army.Squad = home.pop_at(rng.randi_range(0, home.size() - 1))
			var loss := mini(squad.soldiers, ceili(squad.soldiers * outcome.hurt_share))
			state.army.set_soldiers(squad, squad.soldiers - loss)
			hurt += loss
		if hurt > 0:
			changes.append("Mất %d lính" % hurt)
	if outcome.peasant_max > 0:
		for i in rng.randi_range(outcome.peasant_min, outcome.peasant_max):
			if state.army.count_squads() >= state.get_squad_capacity():
				changes.append("Không còn chỗ cho thêm đơn vị")
				break
			var unit_id: StringName = PEASANT_UNITS[rng.randi_range(0, PEASANT_UNITS.size() - 1)]
			state.army.add_squad(unit_id, state.units[unit_id].squad_size)
			changes.append("Thêm 1 đơn vị %s" % state.units[unit_id].display_name)
	if outcome.prisoner_joins and clan_id != &"":
		var stars_range := PRISONER_STARS[clampi(state.wars.tier(clan_id), 0, PRISONER_STARS.size() - 1)]
		var stars := rng.randi_range(stars_range.x, stars_range.y)
		var room_general := state.generals.generals.size() < state.generals.max_generals
		var as_general := room_general and (state.advisors.is_full() or rng.randf() < 0.5)
		if as_general:
			var general := state.generals.generate(stars)
			state.generals.add(general)
			changes.append("Tướng %s %s gia nhập" % [general.name, general.star_text()])
		elif not state.advisors.is_full():
			var advisor := state.advisors.generate(stars)
			state.advisors.add(advisor)
			changes.append("Mưu sĩ %s %s gia nhập" % [advisor.name, advisor.star_text()])
	if outcome.assassinate and clan_id != &"" and choice.target_officer != &"":
		var killed := rng.randf() < 0.5
		var target := state.clan_officers.assassinate(clan_id, choice.target_officer, killed)
		if target != "":
			changes.append("%s %s của %s %s" % ["Tướng" if choice.target_officer == &"general" else "Mưu sĩ", target,
					_clan_name(state, clan_id), "đã chết" if killed else "bị thương nặng"])


## The M16e effects: morale changes, the commander's fate, a detachment's losses, a warned invasion.
func _apply_battle_effects(state: KingdomState, rng: RandomNumberGenerator, outcome: EventOutcomeData,
		clan_id: StringName, changes: Array[String]) -> void:
	if outcome.morale_amount != 0:
		var target := clan_id if not outcome.morale_any_battle else &""
		state.morale_effects.add(MoraleEffects.ENEMY if outcome.morale_enemy else MoraleEffects.KINGDOM,
				outcome.morale_amount, target, outcome.morale_turns)
		changes.append(morale_line(state, outcome.morale_amount, outcome.morale_enemy, target, outcome.morale_turns))
	var commander := state.generals.active_commander()
	if outcome.commander_dies and commander != null:
		if state.generals.kill(commander) == &"dead":
			changes.append("Tổng tướng %s đã tử trận, mất luôn trang bị đang đeo" % commander.name)
		else:
			changes.append("Tổng tướng %s mang bộ Võ Thánh, thoát chết trong gang tấc, nghỉ %d lượt" % [commander.name, commander.wounded_turns])
	elif outcome.commander_wounded and commander != null:
		commander.wounded_turns = Generals.wound_turns(commander)
		Loyalty.change(commander, Loyalty.WOUNDED)
		state.generals.changed.emit()
		changes.append("Tổng tướng %s bị thương, nghỉ %d lượt" % [commander.name, commander.wounded_turns])
	if outcome.detachment_loss > 0.0:
		var lost := 0
		var squads := EventBattles.detachment(state, rng)
		for squad in squads:
			var before := squad.soldiers
			state.army.set_soldiers(squad, floori(squad.soldiers * (1.0 - outcome.detachment_loss)))
			lost += before - squad.soldiers
		if not squads.is_empty():
			changes.append("%d đơn vị trúng phục kích, mất %d lính" % [squads.size(), lost])
	if outcome.raid_chance_turns > 0 and outcome.raid_chance_factor != 1.0:
		state.raid_pressure.add(outcome.raid_chance_factor, outcome.raid_chance_turns)
		changes.append(RaidPressure.describe(outcome.raid_chance_factor, outcome.raid_chance_turns))
	if outcome.force_invasion and clan_id != &"" and state.lull == 0:
		invasion_forced = clan_id
		changes.append("%s sẽ kéo quân tấn công ở đầu lượt sau" % _clan_name(state, clan_id))


## The M18c effects: a tribute's peace, a grateful clan.
func _apply_diplomacy(state: KingdomState, rng: RandomNumberGenerator, outcome: EventOutcomeData,
		clan_id: StringName, changes: Array[String]) -> void:
	if clan_id == &"" or clan_id == ClanOfficers.BANDITS:
		return
	if outcome.tribute_peace > 0:
		state.diplomacy.clans[clan_id].tribute_peace = outcome.tribute_peace
		changes.append("%s sẽ không động binh trong %d lượt" % [_clan_name(state, clan_id), outcome.tribute_peace])
	if outcome.gratitude_chance > 0.0 and rng.randf() < outcome.gratitude_chance:
		add_thanks(state, clan_id, rng)


## The M27a effects: a hostage sent, lòng dân, the clan's wariness.
func _apply_hostage(state: KingdomState, outcome: EventOutcomeData, clan_id: StringName, hostage: Officer,
		changes: Array[String]) -> void:
	if outcome.send_hostage and hostage != null and clan_id != &"" \
			and state.hostages.send(state, hostage, clan_id):
		changes.append("%s sang %s làm con tin" % [hostage.name, _clan_name(state, clan_id)])
	if outcome.order_memory != &"" and Population.MEMORY.has(outcome.order_memory):
		state.population.remember(outcome.order_memory)
		changes.append("Lòng dân %+d (%s)" % [Population.MEMORY[outcome.order_memory],
				Population.MEMORY_NAMES[outcome.order_memory]])
	if outcome.wariness_cut > 0 and clan_id != &"" and state.diplomacy.clans.has(clan_id):
		var clan := state.diplomacy.clans[clan_id]
		clan.wariness = maxi(0, clan.wariness - outcome.wariness_cut)
		changes.append("%s bớt e dè ta (−%d)" % [_clan_name(state, clan_id), outcome.wariness_cut])


## "Trận kế tiếp với X: quân ta −2 nhuệ khí tối đa" and the like.
func morale_line(state: KingdomState, amount: int, enemy: bool, clan_id: StringName, turns: int) -> String:
	var who := "quân địch" if enemy else "quân ta"
	var when := ""
	if turns > 0:
		when = "Trong %d lượt%s" % [turns, (" (đánh với %s)" % _clan_name(state, clan_id)) if clan_id != &"" else ""]
	else:
		when = "Trận kế tiếp%s" % ((" với %s" % _clan_name(state, clan_id)) if clan_id != &"" else "")
	return "%s: %s %+d nhuệ khí tối đa" % [when, who, amount]


func _amounts(amounts: Dictionary[StringName, int]) -> String:
	return UiFormat.amounts(amounts, _resource_types)


func _clan_name(state: KingdomState, clan_id: StringName) -> String:
	if clan_id == ClanOfficers.BANDITS:
		return "đạo tặc"
	return state.diplomacy.clans[clan_id].data.display_name


# --- Save (GDD §10.1) ---------------------------------------------------------------------

func to_save() -> Dictionary:
	var turns := {}
	for event_id in last_turn:
		turns[String(event_id)] = last_turn[event_id]
	var waiting: Array = []
	for entry in pending:
		var saved := {"event_id": String(entry.event_id), "clan_id": String(entry.clan_id)}
		if entry.has("officer"):
			saved["officer"] = entry.officer
		if entry.has("hostage"):
			saved["hostage"] = entry.hostage
		if entry.has("costs"):
			var costs := []
			for cost: Dictionary in entry.costs:
				var plain := {}
				for resource_id in cost:
					plain[String(resource_id)] = cost[resource_id]
				costs.append(plain)
			saved["costs"] = costs
		waiting.append(saved)
	var saved_thanks := []
	for entry in thanks:
		saved_thanks.append({"clan_id": String(entry.clan_id), "turn": entry.turn})
	return {"last_turn": turns, "pending": waiting, "raid_won_turn": raid_won_turn, "annexed_turn": annexed_turn,
			"raid_forced": raid_forced, "invasion_forced": String(invasion_forced),
			"clan_last_turn": clan_last_turn.duplicate(), "thanks": saved_thanks}


## The warned clan, if it can still invade (at war, a neighbor, with soldiers); clears the warning.
func take_forced_invasion(wars: Wars) -> StringName:
	var clan_id := invasion_forced
	invasion_forced = &""
	if clan_id == &"" or not wars.fronts.has(clan_id):
		return &""
	var front := wars.fronts[clan_id]
	if not front.at_war or wars.is_gone(clan_id) or front.strength <= 0 or not wars.is_neighbor(clan_id):
		return &""
	front.turns_since_invasion = 0
	return clan_id


## Pending events that no longer exist in the data are dropped.
func load_save(data: Dictionary) -> void:
	last_turn.clear()
	for event_name: String in data.last_turn:
		last_turn[StringName(event_name)] = int(data.last_turn[event_name])
	pending.clear()
	for entry: Dictionary in data.pending:
		if events.has(StringName(entry.event_id)):
			var loaded := {"event_id": StringName(entry.event_id), "clan_id": StringName(entry.clan_id)}
			if entry.has("officer"):
				loaded["officer"] = String(entry.officer)
			if entry.has("hostage"):
				loaded["hostage"] = String(entry.hostage)
			if entry.has("costs"):
				var costs := []
				for saved_cost: Dictionary in entry.costs:
					var cost: Dictionary[StringName, int] = {}
					for resource_name: String in saved_cost:
						cost[StringName(resource_name)] = int(saved_cost[resource_name])
					costs.append(cost)
				loaded["costs"] = costs
			pending.append(loaded)
	raid_won_turn = int(data.raid_won_turn)
	annexed_turn = int(data.get("annexed_turn", -100))
	raid_forced = bool(data.get("raid_forced", false))
	invasion_forced = StringName(data.get("invasion_forced", ""))
	clan_last_turn.clear()
	var saved_turns: Dictionary = data.get("clan_last_turn", {})
	for key: String in saved_turns:
		clan_last_turn[key] = int(saved_turns[key])
	thanks.clear()
	for entry: Dictionary in data.get("thanks", []):
		thanks.append({"clan_id": StringName(entry.clan_id), "turn": int(entry.turn)})

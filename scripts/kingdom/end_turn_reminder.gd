class_name EndTurnReminder
extends RefCounted
## Unfinished business before the turn ends (GDD §34, M18g): what `items` finds is listed by
## EndTurnReminderWindow, each row jumping to where it is handled. Pure: reads the state only.

const PIECES := &"pieces"
const BUILDERS := &"builders"
const POINTS := &"points"
const RECRUIT := &"recruit"
const ARMIES := &"armies"
const POLICIES := &"policies"
const RESEARCH := &"research"
const JOBS := &"jobs"
const HOSTAGES := &"hostages"
const TRAITS := &"traits"


## [{key, text, officer (POINTS only)}], in the order shown.
static func items(state: KingdomState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var pieces := state.hand.count_fresh()
	if pieces > 0:
		result.append({"key": PIECES, "text": "Còn %d mảnh đất chưa đặt." % pieces})
	var free := state.builder_limit() - state.builders_busy()
	if free > 0:
		result.append({"key": BUILDERS, "text": "Còn %d đội thợ đang rảnh." % free})
	var officer := officer_with_points(state)
	if officer != null and state.unlocks.is_open(Unlocks.OFFICERS):
		result.append({"key": POINTS, "officer": officer,
				"text": "%s còn %d điểm chưa cộng." % [officer.name, officer.points]})
	if can_recruit(state):
		result.append({"key": RECRUIT, "text": "Còn chỗ cho %d đơn vị và đủ tiền tuyển lính." % (
				state.get_squad_capacity() - state.army.count_squads())})
	if Research.LIST.keys().any(func(id: StringName) -> bool:
			return state.research.check(state, id) == Research.Result.OK):
		result.append({"key": RESEARCH, "text": "Học quán chưa nghiên cứu gì."})
	# The castle's policy tab is closed while the castle is being upgraded.
	if state.unlocks.is_open(Unlocks.POLICIES) and state.castle_turns == 0 and Policies.LIST.keys().any(func(id: StringName) -> bool:
			return state.policies.check_enact(state, id) == Policies.Result.OK):
		result.append({"key": POLICIES, "text": "Còn %d ô Quốc sách trống." % state.policies.free_slots(state)})
	var resting := idle_generals(state)
	if not resting.is_empty():
		result.append({"key": JOBS, "text": "%d tướng ở nhà đang nghỉ, chưa có việc." % resting.size()})
	# M27a: our officers still held by a clan.
	var pending := pending_trait(state)
	if pending != null:
		result.append({"key": TRAITS, "squad": pending, "text": "Có đơn vị Tinh nhuệ chưa chọn đặc tính."})
	for entry in state.hostages.abroad:
		var where: String = state.diplomacy.clans[entry.clan].data.display_name if state.diplomacy.clans.has(entry.clan) else "nơi khác"
		result.append({"key": HOSTAGES, "text": "%s vẫn đang làm con tin ở %s." % [entry.officer.name, where]})
	if state.realm.active:
		var waiting := state.realm.forces.filter(func(force: Realm.Force) -> bool: return not force.has_order()).size()
		if waiting > 0:
			result.append({"key": ARMIES, "text": "%d đạo quân đang chờ lệnh." % waiting})
	return result


## M27b: the first squad at Tinh nhuệ with no trait path yet, or null.
static func pending_trait(state: KingdomState) -> Army.Squad:
	for squad in state.army.squads:
		if UnitTraits.is_pending(squad, state.units.get(squad.unit_id)):
			return squad
	return null


## Ready generals at home whose job is rest and who have not fought this turn (GDD §50c).
static func idle_generals(state: KingdomState) -> Array[General]:
	var result: Array[General] = []
	for general in state.generals.generals:
		if general.job == GeneralJobs.REST and state.general_free(general):
			result.append(general)
	return result


## The first general or advisor with a level point they can still spend.
static func officer_with_points(state: KingdomState) -> Officer:
	for general in state.generals.generals:
		if GeneralTree.can_spend(general):
			return general
	for advisor in state.advisors.advisors:
		if AdvisorTree.can_spend(advisor):
			return advisor
	return null


## A free squad slot and at least one unit type that may be recruited now.
static func can_recruit(state: KingdomState) -> bool:
	var capacity := state.get_squad_capacity()
	if state.army.count_squads() >= capacity:
		return false
	for id: StringName in state.units:
		var unit: UnitData = state.units[id]
		if state.check_recruit(id) == RecruitmentRules.Result.OK:
			return true
	return false

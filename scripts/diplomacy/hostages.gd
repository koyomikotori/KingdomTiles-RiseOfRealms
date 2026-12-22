class_name Hostages
extends RefCounted
## Hostages (GDD §53a, M27a), owned by KingdomState (rng seed+18, saved as "hostages").
##
## Tribute the kingdom demanded (Tribute.demand) comes a turn later: as the goods, or (offer_chance)
## as the clan's general sent as a hostage. The player takes the hostage into the prison (a captive
## like any other, but the clan keeps the peace while we hold them, and executing them angers
## everyone more) or refuses and insists on the goods (paid, with less relation).
##
## A strong clan's demand (event tribute_demand) may take one of our officers, named by them
## (`demanded`): they stay with the clan until ransomed (Prison.ransom_for their stars), the clan
## keeps the peace meanwhile, and they die if we go to war with that clan. A clan that is annexed or
## absorbed lets them go: home at once if there is room, otherwise free to fetch.

const OFFER_CHANCE := 0.4
## By ClanData.Personality: peaceful, aggressive, merchant, isolated.
const PERSONALITY_OFFER: Array[float] = [0.1, -0.1, -0.1, 0.1]
## Refusing a hostage for the goods.
const REFUSE_RELATION := -10
## Our hostage can be ransomed only after this many turns away, and comes back with this share of
## the loyalty they left with.
const RANSOM_WAIT := 10
const RANSOM_LOYALTY_SHARE := 0.5

enum Result { OK, GONE, NO_ROOM, CANNOT_AFFORD, PRISON_FULL, TOO_SOON }


## One of our officers held by a clan.
class Abroad:
	extends RefCounted
	var officer: Officer
	var clan: StringName
	var turn := 0
	## Their clan is gone: they may come home for nothing.
	var free := false

	func turns_left(now: int) -> int:
		return 0 if free else maxi(0, turn + RANSOM_WAIT - now)

	func to_save() -> Dictionary:
		var saved: Dictionary = officer.to_save()
		saved["kind"] = "advisor" if officer is Advisor else "general"
		return {"officer": saved, "clan": String(clan), "turn": turn, "free": free}

	static func from_save(data: Dictionary) -> Abroad:
		var entry := Abroad.new()
		var saved: Dictionary = data.get("officer", {})
		entry.officer = Advisor.from_save(saved) if saved.get("kind", "general") == "advisor" else General.from_save(saved)
		entry.clan = StringName(data.get("clan", ""))
		entry.turn = int(data.get("turn", 0))
		entry.free = bool(data.get("free", false))
		return entry


## Tribute promised to us, delivered at the end of the turn: clan -> amounts.
var promised: Dictionary[StringName, Dictionary] = {}
## A hostage sent instead, waiting for the player's answer: {"clan", "amounts", "kind"} or {}
## (kind &"general" / &"advisor": which of the clan's officers comes).
var offer: Dictionary = {}
## Our officers held by clans.
var abroad: Array[Abroad] = []
var rng := RandomNumberGenerator.new()

signal changed


# --- Tribute we demanded ------------------------------------------------------------------

func promise(clan_id: StringName, amounts: Dictionary[StringName, int]) -> void:
	promised[clan_id] = amounts.duplicate()
	changed.emit()


static func offer_chance(state: KingdomState, clan_id: StringName) -> float:
	return clampf(OFFER_CHANCE + PERSONALITY_OFFER[state.diplomacy.clans[clan_id].data.personality], 0.0, 1.0)


## The officer the clan of the waiting offer sends, or null.
func offer_officer(state: KingdomState) -> Officer:
	if offer.is_empty():
		return null
	var staff := state.clan_officers.staff(offer.clan)
	return staff.advisor if offer.get("kind", &"general") == &"advisor" else staff.general


func check_take_offer(state: KingdomState) -> Result:
	if offer_officer(state) == null or _clan_gone(state, offer.clan):
		return Result.GONE
	if state.prison.is_full():
		return Result.PRISON_FULL
	return Result.OK


## Takes the offered hostage into the prison (their clan's general slot stands empty meanwhile).
func take_offer(state: KingdomState) -> bool:
	if check_take_offer(state) != Result.OK:
		return false
	var clan_id: StringName = offer.clan
	var officer := offer_officer(state)
	var staff := state.clan_officers.staff(clan_id)
	if officer is Advisor:
		staff.advisor = null
		staff.advisor_vacancy = ClanOfficers.VACANCY_TURNS
	else:
		staff.general = null
		staff.vacancy = ClanOfficers.VACANCY_TURNS
	state.prison.capture(officer, Prison.CLAN, clan_id, state.turn)
	state.prison.captives.back().hostage = true
	offer = {}
	changed.emit()
	return true


## Refuses the hostage: the clan pays the goods after all, and likes us less for it.
func refuse_offer(state: KingdomState) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	if offer.is_empty():
		return amounts
	var clan_id: StringName = offer.clan
	amounts.assign(offer.amounts)
	offer = {}
	if not _clan_gone(state, clan_id):
		state.stockpile.add(amounts)
		state.diplomacy.change_relation(clan_id, REFUSE_RELATION, Diplomacy.MEMORY_TRIBUTE)
	changed.emit()
	return amounts


# --- Our officers held by clans -----------------------------------------------------------

## Whom a clan demanding tribute names as the hostage: the officer at home with the most stars,
## never the commander. Null when there is nobody.
static func demanded(state: KingdomState) -> Officer:
	var best: Officer = null
	for officer: Officer in state.generals.generals + state.advisors.advisors:
		if can_send(state, officer) and (best == null or officer.stars > best.stars):
			best = officer
	return best


static func can_send(state: KingdomState, officer: Officer) -> bool:
	if officer == null or officer.away or officer == state.generals.commander:
		return false
	return officer in state.generals.generals or officer in state.advisors.advisors


## Sends the officer to the clan as a hostage (they keep their items).
func send(state: KingdomState, officer: Officer, clan_id: StringName) -> bool:
	if not can_send(state, officer):
		return false
	if officer is General:
		state.army.release(officer)
		state.generals.dismiss(officer, false)
	else:
		state.advisors.dismiss(officer)
	var entry := Abroad.new()
	entry.officer = officer
	entry.clan = clan_id
	entry.turn = state.turn
	abroad.append(entry)
	changed.emit()
	return true


func held_by(clan_id: StringName) -> Array[Abroad]:
	var result: Array[Abroad] = []
	for entry in abroad:
		if entry.clan == clan_id:
			result.append(entry)
	return result


## A clan holding one of ours, or whose hostage sits in our prison, keeps the peace.
func keeps_peace(state: KingdomState, clan_id: StringName) -> bool:
	if not held_by(clan_id).is_empty():
		return true
	return state.prison.captives.any(func(captive: Prison.Captive) -> bool:
		return captive.hostage and captive.kind == Prison.CLAN and captive.from == clan_id)


static func ransom_cost(entry: Abroad) -> Dictionary[StringName, int]:
	var none: Dictionary[StringName, int] = {}
	return none if entry.free else Prison.ransom_for(entry.officer.stars)


func check_ransom(state: KingdomState, entry: Abroad) -> Result:
	if not abroad.has(entry):
		return Result.GONE
	if entry.turns_left(state.turn) > 0:
		return Result.TOO_SOON
	if not state.generals.has_room_for(entry.officer):
		return Result.NO_ROOM
	if not state.stockpile.can_afford(ransom_cost(entry)):
		return Result.CANNOT_AFFORD
	return Result.OK


## Pays the ransom (nothing when free) and brings the officer home; a ransomed one comes back with
## half their loyalty.
func ransom(state: KingdomState, entry: Abroad) -> bool:
	if check_ransom(state, entry) != Result.OK:
		return false
	state.stockpile.spend(ransom_cost(entry))
	if not entry.free:
		entry.officer.loyalty = roundi(entry.officer.loyalty * RANSOM_LOYALTY_SHARE)
	_bring_home(state, entry)
	changed.emit()
	return true


func _bring_home(state: KingdomState, entry: Abroad) -> void:
	abroad.erase(entry)
	entry.officer.away = false
	entry.officer.wounded_turns = 0
	if entry.officer is General:
		state.generals.add(entry.officer, false)
	else:
		state.advisors.add(entry.officer, false)


static func describe(result: Result) -> String:
	match result:
		Result.GONE:
			return "Không còn nữa."
		Result.NO_ROOM:
			return "Đã đủ người, không còn chỗ."
		Result.CANNOT_AFFORD:
			return "Không đủ tài nguyên để chuộc."
		Result.PRISON_FULL:
			return "Ngục đã đầy (%d người)." % Prison.CAPACITY
		Result.TOO_SOON:
			return "Chỉ chuộc được sau %d lượt làm con tin." % RANSOM_WAIT
	return ""


# --- Turn ---------------------------------------------------------------------------------

## After diplomacy and wars at the end of the turn. Returns {"paid": [{clan, amounts}],
## "offered": clan or &"", "killed": [{name, clan}], "returned": [{name, clan}], "freed": [{name, clan}]}.
func end_turn(state: KingdomState) -> Dictionary:
	var report := {"paid": [], "offered": &"", "killed": [], "returned": [], "freed": []}
	# An offer left unanswered (a loaded game) is settled as goods.
	if not offer.is_empty():
		refuse_offer(state)
	for clan_id: StringName in promised.keys():
		var amounts: Dictionary[StringName, int] = {}
		amounts.assign(promised[clan_id])
		promised.erase(clan_id)
		if _clan_gone(state, clan_id) or state.wars.at_war_with(clan_id):
			continue
		var staff := state.clan_officers.staff(clan_id)
		var kinds: Array[StringName] = []
		if staff.general != null:
			kinds.append(&"general")
		if staff.advisor != null:
			kinds.append(&"advisor")
		if offer.is_empty() and not kinds.is_empty() and rng.randf() < offer_chance(state, clan_id):
			offer = {"clan": clan_id, "amounts": amounts, "kind": kinds[rng.randi_range(0, kinds.size() - 1)]}
			report.offered = clan_id
			continue
		state.stockpile.add(amounts)
		report.paid.append({"clan": clan_id, "amounts": amounts})
	for entry in abroad.duplicate():
		var line := {"name": entry.officer.name, "clan": entry.clan}
		if _clan_gone(state, entry.clan):
			if entry.free:
				continue
			if state.generals.has_room_for(entry.officer):
				_bring_home(state, entry)
				report.returned.append(line)
			else:
				entry.free = true
				report.freed.append(line)
		elif state.wars.at_war_with(entry.clan):
			abroad.erase(entry)
			report.killed.append(line)
	changed.emit()
	return report


func _clan_gone(state: KingdomState, clan_id: StringName) -> bool:
	return not state.diplomacy.clans.has(clan_id) or state.diplomacy.clans[clan_id].is_gone()


# --- Save ---------------------------------------------------------------------------------

func to_save() -> Dictionary:
	var saved_promised := {}
	for clan_id in promised:
		saved_promised[String(clan_id)] = _plain(promised[clan_id])
	var saved_offer := {}
	if not offer.is_empty():
		saved_offer = {"clan": String(offer.clan), "amounts": _plain(offer.amounts), "kind": String(offer.get("kind", &"general"))}
	return {"promised": saved_promised, "offer": saved_offer,
			"abroad": abroad.map(func(entry: Abroad) -> Dictionary: return entry.to_save())}


func load_save(data: Dictionary) -> void:
	promised.clear()
	var saved_promised: Dictionary = data.get("promised", {})
	for clan_name: String in saved_promised:
		promised[StringName(clan_name)] = _typed(saved_promised[clan_name])
	offer = {}
	var saved_offer: Dictionary = data.get("offer", {})
	if not saved_offer.is_empty():
		offer = {"clan": StringName(saved_offer.get("clan", "")), "amounts": _typed(saved_offer.get("amounts", {})),
				"kind": StringName(saved_offer.get("kind", "general"))}
	abroad.clear()
	for entry in data.get("abroad", []):
		if entry is Dictionary:
			abroad.append(Abroad.from_save(entry))


static func _plain(amounts: Dictionary) -> Dictionary:
	var result := {}
	for id in amounts:
		result[String(id)] = int(amounts[id])
	return result


static func _typed(amounts: Dictionary) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for id in amounts:
		result[StringName(id)] = int(amounts[id])
	return result

class_name Prison
extends RefCounted
## Captured enemy generals (GDD §52a, M26a), owned by KingdomState (rng seed+16, saved as
## "prison"). A general who fell in a battle we won is captured (CAPTURE_CHANCE), killed
## (DEATH_CHANCE) or gets away wounded. Up to CAPACITY captives; one more gets away. Each turn the
## player may try to win each one over once (recruit_chance); clan and nation captives can also be
## set free or ransomed, any captive executed.

const CAPACITY := 3
const CAPTURE_CHANCE := 0.25
const DEATH_CHANCE := 0.25

const CLAN := &"clan"
const NATION := &"nation"
const BANDITS := &"bandits"
const REBELS := &"rebels"

const RECRUIT_BASE := 0.30
const RECRUIT_PER_STAR := 0.05
const RECRUIT_PER_TURN := 0.02
const RECRUIT_PER_RANK := 0.03
const RECRUIT_MIN := 0.05
const RECRUIT_MAX := 0.8
## A won-over general starts unhappy (Loyalty tier "Bất mãn").
const JOIN_LOYALTY := 30

const RELEASE_RELATION := 10
const EXECUTE_RELATION := -20
const EXECUTE_OTHERS := -3
## A clan whose general we executed fights with this much less morale until it has a new one.
const EXECUTE_MORALE := 2

const RANSOM_PER_STAR := 20
const RANSOM_RARE_FROM := 4
const RANSOM_RARE_PER_STAR := 10
const BASIC: Array[StringName] = [&"food", &"wood", &"stone"]
const RARE: Array[StringName] = [&"ore", &"hardwood", &"horses"]

## A try at winning a captive over costs this share of their ransom.
const RECRUIT_COST_SHARE := 0.5

enum Result { OK, TRIED, NO_ROOM, CANNOT, GONE, CANNOT_AFFORD }

class Captive:
	extends RefCounted
	var general: General
	## CLAN / NATION / BANDITS / REBELS, and the clan or nation id (&"" otherwise).
	var kind: StringName
	var from: StringName
	var turn := 0
	## The turn the player last tried to win them over.
	var tried_turn := -1

	func turns_held(now: int) -> int:
		return maxi(0, now - turn)

	func to_save() -> Dictionary:
		return {"general": general.to_save(), "kind": String(kind), "from": String(from), "turn": turn,
				"tried": tried_turn}

	static func from_save(data: Dictionary) -> Captive:
		var captive := Captive.new()
		captive.general = General.from_save(data.get("general", {}))
		captive.kind = StringName(data.get("kind", "clan"))
		captive.from = StringName(data.get("from", ""))
		captive.turn = int(data.get("turn", 0))
		captive.tried_turn = int(data.get("tried", -1))
		return captive


var captives: Array[Captive] = []
var rng := RandomNumberGenerator.new()

signal changed


## What happens to an enemy general who fell in a battle we won: &"captured" (only when there is
## room; `captive` is then filled by capture), &"dead" or &"escaped" (wounded).
func roll_fate() -> StringName:
	var roll := rng.randf()
	if roll < CAPTURE_CHANCE:
		return &"captured" if not is_full() else &"escaped"
	return &"dead" if roll < CAPTURE_CHANCE + DEATH_CHANCE else &"escaped"


func is_full() -> bool:
	return captives.size() >= CAPACITY


func capture(general: General, kind: StringName, from: StringName, turn: int) -> bool:
	if general == null or is_full():
		return false
	var captive := Captive.new()
	captive.general = general
	captive.kind = kind
	captive.from = from
	captive.turn = turn
	general.wounded_turns = 0
	captives.append(captive)
	changed.emit()
	return true


## Clans and nations bargain for their own; bandits and rebels do not.
static func can_bargain(captive: Captive) -> bool:
	return captive.kind == CLAN or captive.kind == NATION


static func recruit_chance(captive: Captive, now: int, rank: int) -> float:
	var chance := RECRUIT_BASE - RECRUIT_PER_STAR * captive.general.stars \
			+ RECRUIT_PER_TURN * captive.turns_held(now) + RECRUIT_PER_RANK * rank
	return clampf(chance, RECRUIT_MIN, RECRUIT_MAX)


static func ransom(captive: Captive) -> Dictionary[StringName, int]:
	var stars := captive.general.stars
	var amounts: Dictionary[StringName, int] = {}
	for id in BASIC:
		amounts[id] = RANSOM_PER_STAR * stars
	if stars >= RANSOM_RARE_FROM:
		for id in RARE:
			amounts[id] = RANSOM_RARE_PER_STAR * (stars - RANSOM_RARE_FROM + 1)
	return amounts


## One try at winning a captive over costs half their ransom, rounded up (paid win or lose).
static func recruit_cost(captive: Captive) -> Dictionary[StringName, int]:
	var cost: Dictionary[StringName, int] = {}
	var full := ransom(captive)
	for id in full:
		cost[id] = ceili(full[id] * RECRUIT_COST_SHARE)
	return cost


func check_recruit(state: KingdomState, captive: Captive) -> Result:
	if not captives.has(captive):
		return Result.GONE
	if captive.tried_turn == state.turn:
		return Result.TRIED
	if not state.generals.has_room_for(captive.general):
		return Result.NO_ROOM
	if not state.stockpile.can_afford(recruit_cost(captive)):
		return Result.CANNOT_AFFORD
	return Result.OK


## Tries to win a captive over: true when they join (loyalty JOIN_LOYALTY).
func try_recruit(state: KingdomState, captive: Captive) -> bool:
	if check_recruit(state, captive) != Result.OK:
		return false
	state.stockpile.spend(recruit_cost(captive))
	captive.tried_turn = state.turn
	if rng.randf() >= recruit_chance(captive, state.turn, state.renown.rank()):
		changed.emit()
		return false
	captives.erase(captive)
	var general := captive.general
	general.loyalty = JOIN_LOYALTY
	general.away = false
	state.generals.add(general)
	state.note_deed(&"officer_joined")
	changed.emit()
	return true


func check_bargain(state: KingdomState, captive: Captive) -> Result:
	if not captives.has(captive):
		return Result.GONE
	if not can_bargain(captive) or _gone(state, captive):
		return Result.CANNOT
	return Result.OK


## Sets a captive free: their clan or nation likes us better.
func release(state: KingdomState, captive: Captive) -> bool:
	if check_bargain(state, captive) != Result.OK:
		return false
	captives.erase(captive)
	_send_home(state, captive)
	_relation(state, captive, RELEASE_RELATION)
	changed.emit()
	return true


## Their clan or nation pays `ransom` and gets them back.
func take_ransom(state: KingdomState, captive: Captive) -> bool:
	if check_bargain(state, captive) != Result.OK:
		return false
	captives.erase(captive)
	state.stockpile.add(ransom(captive))
	_send_home(state, captive)
	changed.emit()
	return true


## Executes a captive: their clan or nation hates us, every other clan a little; a clan's army
## fights shaken until its new general; the bandits weaken as when their leader loses a duel.
func execute(state: KingdomState, captive: Captive) -> bool:
	if not captives.has(captive):
		return false
	captives.erase(captive)
	match captive.kind:
		CLAN:
			if not state.diplomacy.clans.has(captive.from) or state.diplomacy.clans[captive.from].is_gone():
				pass
			else:
				_relation(state, captive, EXECUTE_RELATION)
				var staff := state.clan_officers.staff(captive.from)
				if staff.general == null:
					state.morale_effects.add(MoraleEffects.ENEMY, -EXECUTE_MORALE, captive.from, maxi(1, staff.vacancy))
			for clan_id: StringName in state.diplomacy.clans:
				if clan_id != captive.from and not state.diplomacy.clans[clan_id].is_gone():
					state.diplomacy.change_relation(clan_id, EXECUTE_OTHERS, Diplomacy.MEMORY_OTHER)
		NATION:
			_relation(state, captive, EXECUTE_RELATION)
		BANDITS:
			state.morale_effects.add(MoraleEffects.ENEMY, -EventBattles.DUEL_MORALE, ClanOfficers.BANDITS,
					EventBattles.BANDIT_WIN_TURNS)
			state.raid_pressure.add(EventBattles.BANDIT_WIN_RAID_FACTOR, EventBattles.BANDIT_WIN_TURNS)
	changed.emit()
	return true


func _gone(state: KingdomState, captive: Captive) -> bool:
	if captive.kind == CLAN:
		return not state.diplomacy.clans.has(captive.from) or state.diplomacy.clans[captive.from].is_gone()
	if captive.kind == NATION:
		var nation: Realm.Nation = state.realm.nations.get(captive.from)
		return nation == null or nation.destroyed
	return true


func _relation(state: KingdomState, captive: Captive, amount: int) -> void:
	if _gone(state, captive):
		return
	if captive.kind == CLAN:
		state.diplomacy.change_relation(captive.from, amount, Diplomacy.MEMORY_OTHER)
	elif captive.kind == NATION and state.realm.diplomacy != null:
		state.realm.diplomacy.add_memory(Realm.PLAYER, captive.from, amount)


## A clan takes its general back if it has none yet; a nation already has a new one.
func _send_home(state: KingdomState, captive: Captive) -> void:
	if captive.kind != CLAN:
		return
	var staff := state.clan_officers.staff(captive.from)
	if staff.general == null:
		captive.general.wounded_turns = 0
		staff.general = captive.general
		staff.vacancy = 0


## Where a captive came from, for the prison tab.
static func origin_text(state: KingdomState, captive: Captive) -> String:
	match captive.kind:
		CLAN:
			return state.diplomacy.clans[captive.from].data.display_name if state.diplomacy.clans.has(captive.from) else "Gia tộc"
		NATION:
			var nation: Realm.Nation = state.realm.nations.get(captive.from)
			return nation.name if nation != null else "Nước khác"
		BANDITS:
			return "Thủ lĩnh đạo tặc"
	return "Tướng phản loạn"


func to_save() -> Array:
	return captives.map(func(c: Captive) -> Dictionary: return c.to_save())


func load_save(data: Array) -> void:
	captives.clear()
	for entry in data:
		if entry is Dictionary:
			captives.append(Captive.from_save(entry))

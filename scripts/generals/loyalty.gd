class_name Loyalty
extends RefCounted
## Trung thành (GDD §47f, M21f): 0–100 on every officer (Officer.loyalty). It only changes how
## strong they are and how fast they learn: nobody ever leaves. Rules and numbers; the state hooks
## (KingdomState, Generals, Advisors, Expedition, EventBattles) call in here.

const START := 60
const MOST := 100
## The lowest points of the tiers Oán hận / Bất mãn / Bình thường / Tận trung, and what they do:
## Võ lực, Thống suất and the advisors' stats × SCALES, XP × XP_SCALES.
const TIER_FROM: Array[int] = [0, 25, 50, 80]
const TIER_NAMES: Array[String] = ["Oán hận", "Bất mãn", "Bình thường", "Tận trung"]
const SCALES: Array[float] = [0.8, 0.9, 1.0, 1.1]
const XP_SCALES: Array[float] = [0.5, 0.75, 1.0, 1.0]

const BATTLE_WON := 4
const BATTLE_LOST := -5
const WOUNDED := -10
## Tỉ thí / Đấu trí (the Chúa công's win counts as the win, as for the XP).
const MATCH_WON := 4
const MATCH_LOST := 2
## +1 every this many turns in office (serving).
const SERVICE_TURNS := 3
## After this many turns without work, −1 a turn down to IDLE_FLOOR.
const IDLE_TURNS := 10
const IDLE_FLOOR := 30
## Items of Item.Rarity RARE and up: once for each item, at most GIFT_MOST in all.
const GIFT := 5
const GIFT_MOST := 10
## Ban thưởng.
const REWARD := 10
const REWARD_COOLDOWN := 8

enum Result { OK, FULL, COOLDOWN, CANNOT_AFFORD }


static func tier(officer: Officer) -> int:
	for i in range(TIER_FROM.size() - 1, 0, -1):
		if officer.loyalty >= TIER_FROM[i]:
			return i
	return 0


static func tier_name(officer: Officer) -> String:
	return TIER_NAMES[tier(officer)]


static func scale(officer: Officer) -> float:
	return SCALES[tier(officer)]


static func xp_scale(officer: Officer) -> float:
	return XP_SCALES[tier(officer)]


## "chỉ số −10%, kinh nghiệm −25%", or "" when nothing changes.
static func effect_text(officer: Officer) -> String:
	var parts: Array[String] = []
	var stats := roundi((scale(officer) - 1.0) * 100)
	var learning := roundi((xp_scale(officer) - 1.0) * 100)
	if stats != 0:
		parts.append("chỉ số %s%d%%" % ["+" if stats > 0 else "−", absi(stats)])
	if learning != 0:
		parts.append("kinh nghiệm −%d%%" % absi(learning))
	return ", ".join(parts)


## Someone whose wish came true stays at MOST for good.
static func change(officer: Officer, amount: int) -> void:
	officer.loyalty = MOST if officer.wish_done else clampi(officer.loyalty + amount, 0, MOST)


## `officer` led or followed an army in a battle (an expedition's stage counts as one).
static func after_battle(officer: Officer, won: bool, wounded: bool) -> void:
	officer.idle_turns = 0
	change(officer, (BATTLE_WON if won else BATTLE_LOST) + (WOUNDED if wounded else 0))
	if won and officer is Advisor:
		LifeWish.note(officer, LifeWish.STRATEGIST)


## A finished Tỉ thí or Đấu trí.
static func after_match(officer: Officer, won: bool) -> void:
	officer.idle_turns = 0
	change(officer, MATCH_WON if won else MATCH_LOST)
	if won:
		LifeWish.note(officer, LifeWish.SPAR)


## In office: the commander, a post holder, or away on duty (an army, an expedition, an envoy).
static func serving(state: KingdomState, officer: Officer) -> bool:
	if officer.away or officer == state.generals.commander:
		return true
	return officer is Advisor and (officer as Advisor).post != Advisor.NO_POST


static func officers(state: KingdomState) -> Array[Officer]:
	var result: Array[Officer] = []
	result.append_array(state.generals.generals)
	result.append_array(state.advisors.advisors)
	return result


## A turn of service or of waiting. The wounded without an office rest: they do not count as idle.
static func end_turn(state: KingdomState) -> void:
	for officer in officers(state):
		if serving(state, officer):
			officer.idle_turns = 0
			officer.service_turns += 1
			if officer.service_turns >= SERVICE_TURNS:
				officer.service_turns = 0
				change(officer, 1)
			LifeWish.note(officer, LifeWish.SERVICE)
		elif officer.wounded_turns <= 0:
			officer.service_turns = 0
			officer.idle_turns += 1
			if officer.idle_turns > IDLE_TURNS and officer.loyalty > IDLE_FLOOR:
				change(officer, -1)


## Good items they wear for the first time please them (KingdomState, on Equipment.changed).
static func note_gifts(officer: Officer) -> void:
	for slot in officer.items:
		var item := officer.items[slot]
		if item.rarity < Item.Rarity.RARE or officer.gifts.size() * GIFT >= GIFT_MOST:
			continue
		var mark := JSON.stringify(item.to_save()).md5_text()
		if not officer.gifts.has(mark):
			officer.gifts.append(mark)
			change(officer, GIFT)


# --- Ban thưởng ---------------------------------------------------------------------------

static func reward_cost(officer: Officer) -> Dictionary[StringName, int]:
	var cost: Dictionary[StringName, int] = {&"food": 20 * officer.stars, &"wood": 10 * officer.stars}
	if officer.stars >= 3:
		cost[&"ore"] = 5 * (officer.stars - 2)
	return cost


static func reward_wait(state: KingdomState, officer: Officer) -> int:
	return maxi(0, officer.last_reward_turn + REWARD_COOLDOWN - state.turn)


static func check_reward(state: KingdomState, officer: Officer) -> Result:
	if officer.loyalty >= MOST:
		return Result.FULL
	if reward_wait(state, officer) > 0:
		return Result.COOLDOWN
	if not state.stockpile.can_afford(reward_cost(officer)):
		return Result.CANNOT_AFFORD
	return Result.OK


## Pays and raises the loyalty; nothing changes unless OK.
static func reward(state: KingdomState, officer: Officer) -> Result:
	var result := check_reward(state, officer)
	if result == Result.OK:
		state.stockpile.spend(reward_cost(officer))
		officer.last_reward_turn = state.turn
		change(officer, REWARD)
		if officer is General:
			state.generals.changed.emit()
		else:
			state.advisors.changed.emit()
	return result

class_name FestivalBout
extends SparMatch
## Hội võ at Trung Thu (GDD §53h): one of our generals against a wandering fighter, played by hand or left to
## the general (`fight_alone`, lost more often). The winner gets a piece of equipment. No regular
## sparring cooldown; the general's turn is spent.

const AUTO_BASE := 0.2
const AUTO_PER_MIGHT := 0.02
const AUTO_MOST := 0.55
## From this castle level the prize is Epic instead of Rare.
const EPIC_CASTLE := 5

var general: General
var over := false
var won := false
## Equipment.receive's answer with "item" once won.
var prize := {}
var gained := {}
var _seed := 0


func _init(fighter: General, seed_value: int) -> void:
	general = fighter
	_seed = maxi(1, seed_value)


## The generals fit to go, the strongest first.
static func fighters(state: KingdomState) -> Array[General]:
	var result: Array[General] = state.generals.generals.filter(state.general_free)
	result.sort_custom(func(a: General, b: General) -> bool: return a.total_might() > b.total_might())
	return result


static func prize_rarity(state: KingdomState) -> int:
	return Item.Rarity.EPIC if state.castle_level >= EPIC_CASTLE else Item.Rarity.RARE


func match_title() -> String:
	return "Hội võ Trung Thu"


func match_spar() -> Spar:
	return Spar.new(general, _seed)


static func auto_chance(fighter: General) -> float:
	return minf(AUTO_MOST, AUTO_BASE + AUTO_PER_MIGHT * fighter.total_might())


func fight_alone(state: KingdomState, rng: RandomNumberGenerator) -> void:
	finish_match(state, rng.randf() < auto_chance(general))


func finish_match(state: KingdomState, victory: bool) -> Dictionary:
	if over:
		return {}
	over = true
	won = victory
	general.busy_turn = state.turn
	var xp := Spar.xp_reward(general, won)
	var levels := general.gain_xp(xp)
	Loyalty.after_match(general, won)
	if won:
		state.count_stat("spars_won")
		var item := state.equipment.create_random(prize_rarity(state))
		prize = state.equipment.receive(item, state.stockpile)
		prize["item"] = item
	state.generals.changed.emit()
	gained = {"xp": xp, "levels": levels}
	return gained

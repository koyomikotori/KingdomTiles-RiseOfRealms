class_name RealmSeal
extends RefCounted
## The seal of the realm, "ngọc tỉ truyền quốc" (M27e, GDD §53e), owned by RealmEvents.seal: once a game
## it comes to light in a town anywhere on the map. Whoever holds that town for HOLD turns in a row (a
## town changing sides starts the count anew; our vassals count as us) is its master, until the town
## is lost. Pure state and rules.

const HOLD := 10
const OUR_LOYALTY := 20
const OUR_UNREST := 0.8
const OUR_SUBMISSION := 0.1
## A nation has it: our vassals waver, half of it comes back over FADE turns, like the unrest.
const THEIR_LOYALTY := -20
const LOYALTY_BACK := 10
const THEIR_UNREST := 0.2
const FADE := 10
const HORDE_ATTACK := 0.1
## How much more a nation's army wants the town it lies in.
const FOCUS := 1.6

## The town it lies in (−1: not found yet).
var town := -1
## The side holding the town and the turns in a row it did; `won`: it is the seal's master.
var holder: StringName = &""
var held := 0
var won := false
## Turns since a nation became its master.
var age := 0


func clear() -> void:
	town = -1
	holder = &""
	held = 0
	won = false
	age = 0


func is_found() -> bool:
	return town >= 0


## It comes to light in `p_town`.
func appear(realm: Realm, p_town: int) -> void:
	clear()
	town = p_town
	holder = _side(realm)


func _side(realm: Realm) -> StringName:
	return realm.diplomacy.side(realm.towns[town].owner)


## The master is `side`.
func mastered_by(side: StringName) -> bool:
	return won and holder == side


func _by_a_nation() -> bool:
	return won and holder != Realm.PLAYER and holder != Realm.HORDE


## The town changed hands: the old master loses it at once. Returns the news.
func sync(realm: Realm) -> Array[String]:
	var news: Array[String] = []
	if not is_found() or _side(realm) == holder:
		return news
	if won:
		news.append("%s để mất trấn %s, ngọc tỉ không còn trong tay họ." % [side_name(realm, holder), realm.towns[town].name]
				if holder != Realm.PLAYER else "Ta để mất trấn %s, ngọc tỉ rơi vào tay kẻ khác!" % realm.towns[town].name)
	holder = _side(realm)
	held = 0
	won = false
	age = 0
	return news


## End of a turn. Returns the news; `won` with `age` 0 = someone became its master just now.
func end_turn(realm: Realm) -> Array[String]:
	if not is_found():
		return []
	var before := holder
	var news := sync(realm)
	# The rebels have no throne to put it on; the turn a town was taken does not count.
	if holder != before or holder == Realm.REBELS:
		return news
	if won:
		age += 1
		if _by_a_nation() and age <= LOYALTY_BACK:
			realm.change_loyalty(1)
		return news
	held += 1
	if held >= HOLD:
		won = true
		age = 0
		if holder == Realm.PLAYER:
			realm.change_loyalty(OUR_LOYALTY)
		elif _by_a_nation():
			realm.change_loyalty(THEIR_LOYALTY)
		news.append("%s giữ trấn %s đủ %d lượt, nắm được ngọc tỉ truyền quốc!" % [side_name(realm, holder), realm.towns[town].name, HOLD])
	return news


static func side_name(realm: Realm, side: StringName) -> String:
	return "Ta" if side == Realm.PLAYER else realm.nations[side].name


## Our towns revolt this much more or less often.
func unrest() -> float:
	if mastered_by(Realm.PLAYER):
		return OUR_UNREST
	return 1.0 + THEIR_UNREST * maxf(0.0, 1.0 - float(age) / FADE) if _by_a_nation() else 1.0


func submission_bonus() -> float:
	return OUR_SUBMISSION if mastered_by(Realm.PLAYER) else 0.0


func to_save() -> Dictionary:
	return {"town": town, "holder": String(holder), "held": held, "won": won, "age": age}


func load_save(data: Dictionary) -> void:
	clear()
	town = int(data.get("town", -1))
	holder = StringName(data.get("holder", ""))
	held = int(data.get("held", 0))
	won = bool(data.get("won", false))
	age = int(data.get("age", 0))

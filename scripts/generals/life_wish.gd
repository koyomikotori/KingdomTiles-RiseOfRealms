class_name LifeWish
extends RefCounted
## Tâm nguyện cả đời (GDD §47f, M21f): one lifelong goal per officer, given by their passive and
## shown from the hiring list on. Once reached their loyalty is 100 for good (Officer.wish_done).
## Counted goals live in Officer.wish_progress; the others are read off the officer.

const WINS: StringName = &"wins"              # battles led and won
const KILLS: StringName = &"kills"            # enemies the armies they led brought down
const SERVICE: StringName = &"service"        # turns in office (Loyalty.serving)
const SPAR: StringName = &"spar"              # Tỉ thí won
const EPIC: StringName = &"epic"              # wears an Epic item or better
const MAX_LEVEL: StringName = &"max_level"
const STRATEGIST: StringName = &"strategist"  # battles won following an army
const ALLIANCE: StringName = &"alliance"      # treaties made from the Ngoại giao post
const BUILDER: StringName = &"builder"        # constructions finished from the Nội chính post

const GOALS: Dictionary[StringName, int] = {WINS: 10, KILLS: 500, SERVICE: 25, SPAR: 5, EPIC: 1, MAX_LEVEL: 1,
		STRATEGIST: 8, ALLIANCE: 3, BUILDER: 12}

## Advisors hold an office longer than generals (GOALS) for the same wish.
const ADVISOR_SERVICE := 30

const BY_GENERAL_PASSIVE: Dictionary[StringName, StringName] = {
	GeneralPassive.DUELIST: SPAR, GeneralPassive.UNYIELDING: SPAR, GeneralPassive.SWIFT_FEET: SPAR,
	GeneralPassive.UNSTOPPABLE: KILLS, GeneralPassive.IRON_CAVALRY: KILLS, GeneralPassive.FOREST_HUNTER: KILLS,
	GeneralPassive.VANGUARD: WINS, GeneralPassive.BREAKER: WINS, GeneralPassive.INSPIRING: WINS, GeneralPassive.AWE: WINS,
	GeneralPassive.CASTLE_KEEPER: SERVICE, GeneralPassive.MOUNTAIN_BORN: SERVICE, GeneralPassive.FARMER_GENERAL: SERVICE,
	GeneralPassive.PIERCER: EPIC, GeneralPassive.LUCKY: EPIC, GeneralPassive.PROTECTOR: EPIC,
	GeneralPassive.SECOND_WIND: MAX_LEVEL, GeneralPassive.RENOWNED: MAX_LEVEL,
}
const BY_ADVISOR_PASSIVE: Dictionary[StringName, StringName] = {
	AdvisorPassive.CALCULATOR: STRATEGIST, AdvisorPassive.FIRE_MASTER: STRATEGIST, AdvisorPassive.DIVINE_PLAN: STRATEGIST,
	AdvisorPassive.HONEST: SERVICE, AdvisorPassive.BENEVOLENT: SERVICE,
	AdvisorPassive.ELOQUENT: ALLIANCE, AdvisorPassive.MERCHANT: ALLIANCE,
	AdvisorPassive.SCHOLAR: MAX_LEVEL, AdvisorPassive.ASTRONOMER: EPIC,
	AdvisorPassive.WATER_MASTER: BUILDER,
}


static func of(officer: Officer) -> StringName:
	if officer is Advisor:
		return BY_ADVISOR_PASSIVE.get((officer as Advisor).passive, SERVICE)
	var wish: StringName = BY_GENERAL_PASSIVE.get((officer as General).passive, WINS)
	# Generals below Spar.MIN_STARS never spar.
	return WINS if wish == SPAR and officer.stars < Spar.MIN_STARS else wish


static func goal(officer: Officer) -> int:
	var wish := of(officer)
	return ADVISOR_SERVICE if wish == SERVICE and officer is Advisor else GOALS[wish]


static func text(officer: Officer) -> String:
	var wish := of(officer)
	match wish:
		WINS:
			return "dẫn quân thắng %d trận" % goal(officer)
		KILLS:
			return "đạo quân mình dẫn hạ %d địch" % goal(officer)
		SERVICE:
			return "giữ chức hoặc làm quân sư %d lượt" % goal(officer) if officer is Advisor \
					else "làm Tổng tướng hoặc dẫn quân xa %d lượt" % goal(officer)
		SPAR:
			return "thắng %d lần tỉ thí" % goal(officer)
		EPIC:
			return "mang một món Sử thi trở lên"
		MAX_LEVEL:
			return "đạt cấp tối đa"
		STRATEGIST:
			return "theo quân thắng %d trận" % goal(officer)
		ALLIANCE:
			return "giữ chức Ngoại giao khi ta kết %d liên minh hoặc hiệp ước" % goal(officer)
		BUILDER:
			return "giữ chức Nội chính khi ta xây hoặc nâng %d công trình" % goal(officer)
	return ""


## How far they are, at most the goal.
static func progress(officer: Officer) -> int:
	var wish := of(officer)
	if officer.wish_done:
		return goal(officer)
	var value := officer.wish_progress
	match wish:
		WINS:
			value = (officer as General).battles_won
		KILLS:
			value = (officer as General).kills
		EPIC:
			value = 1 if officer.items.values().any(func(item: Item) -> bool: return item.rarity >= Item.Rarity.EPIC) else 0
		MAX_LEVEL:
			value = 1 if officer.level >= officer.max_level() else 0
	return mini(value, goal(officer))


## Counts a deed toward the wish when it is the one they have.
static func note(officer: Officer, wish: StringName) -> void:
	if officer != null and not officer.wish_done and of(officer) == wish:
		officer.wish_progress += 1


## Marks the wish as fulfilled when the goal is reached. True only the moment it happens.
static func check(officer: Officer) -> bool:
	if officer.wish_done or progress(officer) < goal(officer):
		return false
	officer.wish_done = true
	officer.loyalty = Loyalty.MOST
	return true


## "Tâm nguyện: thắng 5 lần tỉ thí (2/5)".
static func line(officer: Officer) -> String:
	var most := goal(officer)
	var counted := " (%d/%d)" % [progress(officer), most] if most > 1 and not officer.wish_done else ""
	return "Tâm nguyện: %s%s%s" % [text(officer), counted, " — đã toại nguyện" if officer.wish_done else ""]

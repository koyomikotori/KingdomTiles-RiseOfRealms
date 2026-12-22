class_name GeneralJobs
extends RefCounted
## One job per general per turn (GDD §50c, M24c). A general at home keeps their job until it is
## changed; a turn they fight (attack, dungeon, expedition) or spar they skip it. Pure numbers and
## texts; KingdomState applies them at the end of a turn.

const REST := &"rest"
const TRAIN := &"train"
const LEVY := &"levy"
const PATROL := &"patrol"
const ALL: Array[StringName] = [REST, TRAIN, LEVY, PATROL]
const NAMES: Dictionary[StringName, String] = {REST: "Nghỉ", TRAIN: "Luyện quân", LEVY: "Mộ binh", PATROL: "Tuần thành"}
const SHORT: Dictionary[StringName, String] = {REST: "Nghỉ", TRAIN: "Luyện", LEVY: "Mộ", PATROL: "Tuần"}

## Luyện quân: the corps gains this XP a turn, plus per point of Thống suất, up to Tinh nhuệ.
const TRAIN_XP := 15.0
const TRAIN_XP_PER_COMMAND := 2.0
## Mộ binh: reserve soldiers from the people a turn (may pass the reserve cap).
const LEVY_BASE := 5
const LEVY_PER_COMMAND := 1
## Tuần thành: order a patrolling general, and the home army's defense, both capped.
const PATROL_ORDER := 2
const PATROL_ORDER_MOST := 6
const PATROL_DEFENSE := 0.1
const PATROL_DEFENSE_MOST := 0.3
## Nghỉ: a wounded general heals this many more turns a turn.
const REST_HEALING := 1


static func train_xp(general: General) -> float:
	return TRAIN_XP + TRAIN_XP_PER_COMMAND * general.total_command()


static func levy(general: General) -> int:
	return LEVY_BASE + LEVY_PER_COMMAND * general.total_command()


## What the job does, for the corps window's tooltip line.
static func describe(job: StringName, general: General) -> String:
	match job:
		TRAIN:
			return "Bộ +%d kinh nghiệm mỗi lượt (tới %s)" % [roundi(train_xp(general)), Experience.SQUAD_LEVEL_NAMES.back()]
		LEVY:
			return "+%d lính dự bị mỗi lượt" % levy(general)
		PATROL:
			return "Lòng dân +%d, quân giữ nhà phòng thủ +%d%%" % [PATROL_ORDER, roundi(PATROL_DEFENSE * 100)]
	return "Vết thương lành nhanh hơn"

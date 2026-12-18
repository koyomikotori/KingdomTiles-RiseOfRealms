class_name GeneralTree
extends RefCounted
## A general's skill tree (GDD §46.3, M20e). Every level point is spent here (raise): on one of
## the two roots, Võ lực (might) or Thống suất (command), which raise the stat itself up to its cap
## (Officer.stat_cap), or on a node below them. General.tree holds the points put in each node; the
## weapon skill and the passive start at rank 1 for free.
##
## A node opens when its parents hold enough points (REQUIRES: every group needs one of its nodes
## with at least that many points) and its root stat is high enough (STAT_NEEDS, items included):
## one branch for most nodes, both sides for the passive's ranks 2–3 and the ultimates. Only one
## ultimate. Tẩy tủy (reset, 1 Bí kíp through KingdomState) gives back the points in the nodes
## (the stats stay). Generals.lead_officer and the simulator apply the ranks.

enum Result { OK, NO_POINTS, MAXED, LOCKED, LOW_STAT, ULTIMATE_TAKEN, UNKNOWN }

const MIGHT: StringName = &"might"                # root: Võ lực
const COMMAND: StringName = &"command"            # root: Thống suất
const SKILL: StringName = &"skill"
const PASSIVE: StringName = &"passive"
const GUARD_ELITE: StringName = &"guard_elite"    # Cận vệ tinh nhuệ
const DISCIPLINE: StringName = &"discipline"      # Kỷ luật
const MANEUVER: StringName = &"maneuver"          # Điều binh
const VALOR: StringName = &"valor"                # Dũng tướng
const STEADY: StringName = &"steady"              # Trấn quân
const SWIFT: StringName = &"swift"                # Thần tốc
const UNRIVALED: StringName = &"unrivaled"        # Vô song
const VETERAN: StringName = &"veteran"            # Bách chiến
const LEGION: StringName = &"legion"              # Thống lĩnh thiên quân

const ROOTS: Array[StringName] = [MIGHT, COMMAND]
## Every node but the roots.
const NODES: Array[StringName] = [SKILL, GUARD_ELITE, DISCIPLINE, MANEUVER, VALOR, PASSIVE, STEADY, SWIFT,
		UNRIVALED, VETERAN, LEGION]
const ULTIMATES: Array[StringName] = [UNRIVALED, VETERAN, LEGION]
## Nodes that start at rank 1 for free.
const FREE: Array[StringName] = [SKILL, PASSIVE]
const MAX_RANK: Dictionary[StringName, int] = {SKILL: 3, PASSIVE: 3, GUARD_ELITE: 2, DISCIPLINE: 2, MANEUVER: 2,
		VALOR: 1, STEADY: 1, SWIFT: 1, UNRIVALED: 1, VETERAN: 1, LEGION: 1}
## node -> groups of [parent nodes, points needed in one of them].
const REQUIRES: Dictionary[StringName, Array] = {
	VALOR: [[[SKILL], 1]],
	STEADY: [[[DISCIPLINE], 1]],
	SWIFT: [[[MANEUVER], 1]],
	PASSIVE: [[[SKILL, GUARD_ELITE], 1], [[DISCIPLINE, MANEUVER], 1]],
	UNRIVALED: [[[SKILL], 2], [[VALOR], 1]],
	LEGION: [[[DISCIPLINE], 2], [[STEADY], 1]],
	VETERAN: [[[PASSIVE], 2], [[VALOR, STEADY, SWIFT], 1]],
}
## node -> [root (MIGHT / COMMAND / EITHER), lowest stat with items].
const EITHER: StringName = &"either"
const STAT_NEEDS: Dictionary[StringName, Array] = {
	SKILL: [MIGHT, 5], GUARD_ELITE: [MIGHT, 5], VALOR: [MIGHT, 7], UNRIVALED: [MIGHT, 9],
	DISCIPLINE: [COMMAND, 5], MANEUVER: [COMMAND, 5], STEADY: [COMMAND, 7], SWIFT: [COMMAND, 7], LEGION: [COMMAND, 9],
	VETERAN: [EITHER, 9],
}
const NAMES: Dictionary[StringName, String] = {MIGHT: "Võ lực", COMMAND: "Thống suất", SKILL: "Kỹ năng vũ khí",
		PASSIVE: "Nội tại", GUARD_ELITE: "Cận vệ tinh nhuệ", DISCIPLINE: "Kỷ luật", MANEUVER: "Điều binh",
		VALOR: "Dũng tướng", STEADY: "Trấn quân", SWIFT: "Thần tốc", UNRIVALED: "Vô song", VETERAN: "Bách chiến",
		LEGION: "Thống lĩnh thiên quân"}

## Cận vệ tinh nhuệ: guards per rank.
const GUARD_ELITE_SOLDIERS := 2
## Kỷ luật: morale for the whole army per rank.
const DISCIPLINE_MORALE := 0.5
## Điều binh: seconds off the row-swap cooldown per rank.
const MANEUVER_CUT := 3.0
## Dũng tướng: the bodyguard's (and the duel fighter's) attack and charge.
const VALOR_ATTACK := 0.15
## Trấn quân: share of BattleSimulator's general-fallen morale loss the army still takes.
const STEADY_LOSS := 0.5
## Thần tốc: seconds sooner the flank riders arrive.
const SWIFT_CUT := 2.0
## Vô song: the weapon skill is used this many times a battle.
const UNRIVALED_USES := 2
## Bách chiến: the passive's amounts ×.
const VETERAN_SCALE := 2.0
## Thống lĩnh thiên quân: every unit's melee attack and defense.
const LEGION_BONUS := 0.1
## Enemy generals (not the kingdom's) get stars + ENEMY_EXTRA_POINTS points the first time they
## lead (auto_build).
const ENEMY_EXTRA_POINTS := 1
## The order enemy generals spend their points in (a locked node's root stat is raised first).
const AUTO_PLAN: Array[StringName] = [SKILL, GUARD_ELITE, DISCIPLINE, PASSIVE, VALOR, MANEUVER, STEADY, SKILL,
		PASSIVE, GUARD_ELITE, DISCIPLINE, SWIFT, MANEUVER]


static func node_name(node: StringName) -> String:
	return NAMES.get(node, "")


static func is_root(node: StringName) -> bool:
	return node in ROOTS


static func max_rank(general: General, node: StringName) -> int:
	if is_root(node):
		return general.stat_cap(Generals.STAT_MAX)
	return MAX_RANK.get(node, 0)


## Points put into `node` (not counting the free rank); 0 for the roots.
static func points_in(general: General, node: StringName) -> int:
	return int(general.tree.get(node, 0))


## The node's rank: the stat for a root; the skill and passive start at 1.
static func rank(general: General, node: StringName) -> int:
	match node:
		MIGHT:
			return general.might
		COMMAND:
			return general.command
	return (1 if node in FREE else 0) + points_in(general, node)


## Every point in the nodes (the roots are not counted).
static func spent(general: General) -> int:
	var total := 0
	for node in general.tree:
		total += int(general.tree[node])
	return total


## The ultimate taken, or &"".
static func ultimate(general: General) -> StringName:
	for node in ULTIMATES:
		if points_in(general, node) > 0:
			return node
	return &""


static func has(general: General, node: StringName) -> bool:
	return rank(general, node) > 0


## The stat a node's STAT_NEEDS reads, with items.
static func stat_of(general: General, root: StringName) -> int:
	match root:
		MIGHT:
			return general.total_might()
		COMMAND:
			return general.total_command()
	return maxi(general.total_might(), general.total_command())


static func parents_met(general: General, node: StringName) -> bool:
	for group: Array in REQUIRES.get(node, []):
		if not _group_met(general, group):
			return false
	return true


static func stat_met(general: General, node: StringName) -> bool:
	var need: Array = STAT_NEEDS.get(node, [])
	return need.is_empty() or stat_of(general, need[0]) >= int(need[1])


## The parents and stat are there (raise may still lack points or be maxed).
static func is_open(general: General, node: StringName) -> bool:
	return is_root(node) or (parents_met(general, node) and stat_met(general, node))


static func _group_met(general: General, group: Array) -> bool:
	for parent: StringName in group[0]:
		if points_in(general, parent) >= int(group[1]):
			return true
	return false


static func check_raise(general: General, node: StringName) -> Result:
	if not is_root(node) and not MAX_RANK.has(node):
		return Result.UNKNOWN
	if rank(general, node) >= max_rank(general, node):
		return Result.MAXED
	if node in ULTIMATES and ultimate(general) != &"":
		return Result.ULTIMATE_TAKEN
	if not is_root(node) and not parents_met(general, node):
		return Result.LOCKED
	if not is_root(node) and not stat_met(general, node):
		return Result.LOW_STAT
	if general.points <= 0:
		return Result.NO_POINTS
	return Result.OK


## A point the general can spend somewhere (a root or a node).
static func can_spend(general: General) -> bool:
	if general.points <= 0:
		return false
	for node in ROOTS + NODES:
		if check_raise(general, node) == Result.OK:
			return true
	return false


## Spends one of the general's level points on `node` (a root raises its stat). Nothing changes
## unless check_raise is OK.
static func raise(general: General, node: StringName) -> Result:
	var result := check_raise(general, node)
	if result == Result.OK:
		general.points -= 1
		match node:
			MIGHT:
				general.might += 1
			COMMAND:
				general.command += 1
			_:
				general.tree[node] = points_in(general, node) + 1
	return result


static func describe_result(result: Result) -> String:
	match result:
		Result.NO_POINTS:
			return "Chưa có điểm (mỗi cấp được 1 điểm)."
		Result.MAXED:
			return "Đã đạt bậc cao nhất."
		Result.LOCKED:
			return "Chưa đủ nút phía trên."
		Result.LOW_STAT:
			return "Chỉ số gốc chưa đủ."
		Result.ULTIMATE_TAKEN:
			return "Đã chọn một tuyệt kỹ tối thượng (Tẩy tủy để đổi)."
		Result.UNKNOWN:
			return "Không có nút này."
	return ""


## What `node` needs, one [text, met] per condition, for the officer window.
static func requirement_lines(general: General, node: StringName) -> Array:
	var lines := []
	for group: Array in REQUIRES.get(node, []):
		var names: Array[String] = []
		for parent: StringName in group[0]:
			var needed := int(group[1]) + (1 if parent in FREE else 0)
			names.append("%s bậc %d" % [node_name(parent), needed])
		lines.append([" hoặc ".join(names), _group_met(general, group)])
	var need: Array = STAT_NEEDS.get(node, [])
	if not need.is_empty():
		var stat_name := "Võ lực hoặc Thống suất" if need[0] == EITHER else node_name(need[0])
		lines.append(["%s ≥ %d (đang có %d)" % [stat_name, need[1], stat_of(general, need[0])], stat_met(general, node)])
	if node in ULTIMATES:
		lines.append(["Chỉ chọn 1 tuyệt kỹ tối thượng", ultimate(general) == &"" or ultimate(general) == node])
	return lines


## Tẩy tủy: every point in the nodes goes back to the general's points (stats stay). Returns how many.
static func reset(general: General) -> int:
	var refunded := spent(general)
	general.points += refunded
	general.tree.clear()
	return refunded


## Spends `points` for a general nobody plays (enemy, rebel, nation) by AUTO_PLAN, raising a
## locked node's root stat first; the ultimate is picked from the name. Only once
## (General.auto_built), and never over a tree someone built.
static func auto_build(general: General, points: int) -> void:
	if general.auto_built or not general.tree.is_empty():
		return
	general.auto_built = true
	var saved_points := general.points
	general.points = points
	var plan := AUTO_PLAN.duplicate()
	plan.insert(7, ULTIMATES[absi(hash(general.name)) % ULTIMATES.size()])
	for node in plan:
		while general.points > 0:
			var result := check_raise(general, node)
			if result == Result.LOW_STAT:
				var root: StringName = STAT_NEEDS[node][0]
				if root == EITHER:
					root = MIGHT if general.might >= general.command else COMMAND
				if raise(general, root) != Result.OK:
					break
				continue
			if result == Result.OK:
				raise(general, node)
			break
	# Points left over (everything planned was locked or full) go to the stats.
	while general.points > 0:
		var root := MIGHT if general.might <= general.command else COMMAND
		if raise(general, root) != Result.OK and raise(general, COMMAND if root == MIGHT else MIGHT) != Result.OK:
			break
	general.points = saved_points


## Enemy generals' points: by stars (see ENEMY_EXTRA_POINTS).
static func enemy_points(stars: int) -> int:
	return stars + ENEMY_EXTRA_POINTS


## What `node` does at `at_rank` (for a root: what each point gives).
static func describe(general: General, node: StringName, at_rank: int, skill: StringName = &"") -> String:
	match node:
		MIGHT:
			return "Mỗi điểm: cả quân +%s%% tấn công và xung kích, cận vệ +%d%%." % [
					GeneralPassive._number(Generals.MIGHT_ATTACK * 100), roundi(Generals.GUARD_MIGHT_ATTACK * 100)]
		COMMAND:
			return "Mỗi điểm: cả quân +%s%% phòng thủ, +%s nhuệ khí; cận vệ +%d%% phòng thủ." % [
					GeneralPassive._number(Generals.COMMAND_DEFENSE * 100), GeneralPassive._number(Generals.COMMAND_MORALE),
					roundi(Generals.GUARD_COMMAND_DEFENSE * 100)]
		SKILL:
			var used := skill if skill != &"" else GeneralSkill.of(general, true)
			return "%s: %s" % [GeneralSkill.skill_name(used), GeneralSkill.describe(used, GeneralSkill.power(used, at_rank))]
		PASSIVE:
			return "%s: %s" % [GeneralPassive.passive_name(general.passive),
					GeneralPassive.describe(general.passive, at_rank, passive_scale(general))]
		GUARD_ELITE:
			return "Cận vệ +%d người." % (GUARD_ELITE_SOLDIERS * at_rank)
		DISCIPLINE:
			return "Cả quân +%s nhuệ khí." % GeneralPassive._number(DISCIPLINE_MORALE * at_rank)
		MANEUVER:
			return "Hồi đổi hàng ít đi %d giây." % roundi(MANEUVER_CUT * at_rank)
		VALOR:
			return "Cận vệ và đấu tay đôi +%d%% sát thương." % roundi(VALOR_ATTACK * 100)
		STEADY:
			return "Tướng ngã chỉ làm quân mất nửa nhuệ khí."
		SWIFT:
			return "Kỵ binh đánh vòng tới sớm %d giây." % roundi(SWIFT_CUT)
		UNRIVALED:
			return "Kỹ năng vũ khí dùng được %d lần mỗi trận." % UNRIVALED_USES
		VETERAN:
			return "Nội tại mạnh gấp đôi."
		LEGION:
			return "Mọi đơn vị +%d%% tấn công cận chiến và phòng thủ." % roundi(LEGION_BONUS * 100)
	return ""


## Bách chiến doubles the passive.
static func passive_scale(general: General) -> float:
	return VETERAN_SCALE if has(general, VETERAN) else 1.0


## The nodes the general has raised, "Cận vệ tinh nhuệ 2, Dũng tướng" (for the stats tab).
static func summary(general: General) -> String:
	var parts: Array[String] = []
	for node in NODES:
		var points := points_in(general, node)
		if points <= 0:
			continue
		var most := int(MAX_RANK[node])
		parts.append(node_name(node) if most == 1 else "%s bậc %d" % [node_name(node), rank(general, node)])
	return ", ".join(parts)

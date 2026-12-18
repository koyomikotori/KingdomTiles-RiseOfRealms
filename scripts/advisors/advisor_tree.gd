class_name AdvisorTree
extends RefCounted
## An advisor's skill tree (GDD §46.4, M20f), built like GeneralTree: every level point is spent
## here (raise), on one of the three roots — Nội chính, Ngoại giao, Mưu lược, which raise the stat
## itself up to its cap — or on a node of that root's branch. Advisor.tree holds the points put in
## each node; the passive starts at rank 1 for free.
##
## A branch node needs its root stat (STAT_NEEDS, items included: 5 / 7 / 9 by tier) and the node
## above it (REQUIRES); the passive's ranks 2–3 need a tier-2 node in two of the three branches
## (GROUPS_NEEDED). Only one ultimate. Học mưu kế teaches a random stratagem the advisor does not
## know yet at each rank; Tẩy tủy (1 Bí kíp through KingdomState) gives back the points in the
## nodes and forgets those stratagems (the innate one and the stats stay).

enum Result { OK, NO_POINTS, MAXED, LOCKED, LOW_STAT, ULTIMATE_TAKEN, NOTHING_TO_LEARN, UNKNOWN }

const ADMIN: StringName = &"admin"                # root: Nội chính
const DIPLOMACY: StringName = &"diplomacy"        # root: Ngoại giao
const STRATEGY: StringName = &"strategy"          # root: Mưu lược
const RECLAIM: StringName = &"reclaim"            # Khai khẩn
const THRIFT: StringName = &"thrift"              # Tiết kiệm
const FOREMAN: StringName = &"foreman"            # Đốc công
const ORATOR: StringName = &"orator"              # Biện sĩ
const NEGOTIATOR: StringName = &"negotiator"      # Thương thuyết
const PRESTIGE: StringName = &"prestige"          # Uy danh
const LEARN: StringName = &"learn"                # Học mưu kế
const MASTERY: StringName = &"mastery"            # Tinh thông
const DEEP: StringName = &"deep"                  # Thâm mưu
const PASSIVE: StringName = &"passive"
const CHANCELLOR: StringName = &"chancellor"      # Tể tướng
const PERSUADER: StringName = &"persuader"        # Thuyết khách
const LINKED: StringName = &"linked"              # Liên hoàn kế

const ROOTS: Array[StringName] = [ADMIN, DIPLOMACY, STRATEGY]
## Every node but the roots.
const NODES: Array[StringName] = [RECLAIM, THRIFT, ORATOR, NEGOTIATOR, LEARN, MASTERY, FOREMAN, PASSIVE, PRESTIGE,
		DEEP, CHANCELLOR, PERSUADER, LINKED]
const ULTIMATES: Array[StringName] = [CHANCELLOR, PERSUADER, LINKED]
const FREE: Array[StringName] = [PASSIVE]
const MAX_RANK: Dictionary[StringName, int] = {RECLAIM: 2, THRIFT: 2, ORATOR: 2, NEGOTIATOR: 2, LEARN: 3, MASTERY: 2,
		FOREMAN: 1, PASSIVE: 3, PRESTIGE: 1, DEEP: 1, CHANCELLOR: 1, PERSUADER: 1, LINKED: 1}
## node -> groups of [parent nodes, points needed in one of them].
const REQUIRES: Dictionary[StringName, Array] = {
	FOREMAN: [[[RECLAIM, THRIFT], 1]],
	PRESTIGE: [[[ORATOR, NEGOTIATOR], 1]],
	DEEP: [[[LEARN, MASTERY], 1]],
	CHANCELLOR: [[[FOREMAN], 1]],
	PERSUADER: [[[PRESTIGE], 1]],
	LINKED: [[[DEEP], 1]],
	PASSIVE: [[[RECLAIM, THRIFT], 1], [[ORATOR, NEGOTIATOR], 1], [[LEARN, MASTERY], 1]],
}
## node -> how many of its REQUIRES groups must be met (all when missing).
const GROUPS_NEEDED: Dictionary[StringName, int] = {PASSIVE: 2}
## node -> [root, lowest stat with items].
const STAT_NEEDS: Dictionary[StringName, Array] = {
	RECLAIM: [ADMIN, 5], THRIFT: [ADMIN, 5], FOREMAN: [ADMIN, 7], CHANCELLOR: [ADMIN, 9],
	ORATOR: [DIPLOMACY, 5], NEGOTIATOR: [DIPLOMACY, 5], PRESTIGE: [DIPLOMACY, 7], PERSUADER: [DIPLOMACY, 9],
	LEARN: [STRATEGY, 5], MASTERY: [STRATEGY, 5], DEEP: [STRATEGY, 7], LINKED: [STRATEGY, 9],
}
const NAMES: Dictionary[StringName, String] = {ADMIN: "Nội chính", DIPLOMACY: "Ngoại giao", STRATEGY: "Mưu lược",
		RECLAIM: "Khai khẩn", THRIFT: "Tiết kiệm", FOREMAN: "Đốc công", ORATOR: "Biện sĩ",
		NEGOTIATOR: "Thương thuyết", PRESTIGE: "Uy danh", LEARN: "Học mưu kế", MASTERY: "Tinh thông",
		DEEP: "Thâm mưu", PASSIVE: "Nội tại", CHANCELLOR: "Tể tướng", PERSUADER: "Thuyết khách",
		LINKED: "Liên hoàn kế"}
## Where SkillTreeView draws each node: (column, row) on 6 columns.
const LAYOUT: Dictionary[StringName, Vector2] = {
	ADMIN: Vector2(0.5, 0), DIPLOMACY: Vector2(2.5, 0), STRATEGY: Vector2(4.5, 0),
	RECLAIM: Vector2(0, 1), THRIFT: Vector2(1, 1), ORATOR: Vector2(2, 1), NEGOTIATOR: Vector2(3, 1),
	LEARN: Vector2(4, 1), MASTERY: Vector2(5, 1),
	FOREMAN: Vector2(0.5, 2), PASSIVE: Vector2(2, 2), PRESTIGE: Vector2(3, 2), DEEP: Vector2(4.5, 2),
	CHANCELLOR: Vector2(0.5, 3), PERSUADER: Vector2(3, 3), LINKED: Vector2(4.5, 3),
}
const EDGES: Array = [
	[ADMIN, RECLAIM], [ADMIN, THRIFT], [DIPLOMACY, ORATOR], [DIPLOMACY, NEGOTIATOR], [STRATEGY, LEARN],
	[STRATEGY, MASTERY], [RECLAIM, FOREMAN], [THRIFT, FOREMAN], [NEGOTIATOR, PRESTIGE], [LEARN, DEEP],
	[MASTERY, DEEP], [THRIFT, PASSIVE], [ORATOR, PASSIVE], [LEARN, PASSIVE], [FOREMAN, CHANCELLOR],
	[PRESTIGE, PERSUADER], [DEEP, LINKED],
]
const COLUMNS := 6

## Khai khẩn: share of production per rank (Nội chính post).
const RECLAIM_YIELD := 0.04
## Tiết kiệm: share off the squads' and generals' upkeep per rank (Nội chính post).
const THRIFT_UPKEEP := 0.03
## Đốc công: turns off every construction and upgrade (at least 1 left; Nội chính post).
const FOREMAN_TURNS := 1
## Biện sĩ: every proposal's chance per rank (Ngoại giao post).
const ORATOR_CHANCE := 0.03
## Thương thuyết: better trade prices per rank (Ngoại giao post).
const NEGOTIATOR_PRICE := 0.03
## Uy danh: share of every clan's wariness taken away (Ngoại giao post).
const PRESTIGE_WARINESS := 0.25
## Tinh thông: chance of each periodic stratagem per rank.
const MASTERY_CHANCE := 0.1
## Thâm mưu: periodic stratagems may be used this many more times.
const DEEP_USES := 1
## Tể tướng: the post's stat counts × this.
const CHANCELLOR_SCALE := 1.5
## Thuyết khách: lasting relation with every clan (Ngoại giao post).
const PERSUADER_RELATION := 8
## Liên hoàn kế: after a stratagem, the chance another one follows at once.
const LINKED_CHANCE := 0.3
## Enemy advisors (not the kingdom's) get stars + this many points the first time they serve.
const ENEMY_EXTRA_POINTS := 1
## The order enemy advisors spend their points in (a locked node's root stat is raised first).
const AUTO_PLAN: Array[StringName] = [LEARN, MASTERY, PASSIVE, LEARN, DEEP, PASSIVE, MASTERY, LEARN, LINKED]

static var _stratagem_ids: Array[StringName] = []


static func node_name(node: StringName) -> String:
	return NAMES.get(node, "")


static func is_root(node: StringName) -> bool:
	return node in ROOTS


static func layout() -> Dictionary[StringName, Vector2]:
	return LAYOUT


static func edges() -> Array:
	return EDGES


static func max_rank(advisor: Advisor, node: StringName) -> int:
	if is_root(node):
		return advisor.stat_cap(Advisors.STAT_MAX)
	return MAX_RANK.get(node, 0)


static func points_in(advisor: Advisor, node: StringName) -> int:
	return int(advisor.tree.get(node, 0))


## The node's rank: the stat for a root; the passive starts at 1.
static func rank(advisor: Advisor, node: StringName) -> int:
	if is_root(node):
		return advisor.get_stat(node)
	return (1 if node in FREE else 0) + points_in(advisor, node)


static func spent(advisor: Advisor) -> int:
	var total := 0
	for node in advisor.tree:
		total += int(advisor.tree[node])
	return total


static func ultimate(advisor: Advisor) -> StringName:
	for node in ULTIMATES:
		if points_in(advisor, node) > 0:
			return node
	return &""


static func has(advisor: Advisor, node: StringName) -> bool:
	return rank(advisor, node) > 0


## A root stat with items.
static func stat_of(advisor: Advisor, root: StringName) -> int:
	return advisor.get_stat(root) + advisor.item_bonus(root)


static func parents_met(advisor: Advisor, node: StringName) -> bool:
	var groups: Array = REQUIRES.get(node, [])
	var met := 0
	for group: Array in groups:
		if _group_met(advisor, group):
			met += 1
	return met >= int(GROUPS_NEEDED.get(node, groups.size()))


static func stat_met(advisor: Advisor, node: StringName) -> bool:
	var need: Array = STAT_NEEDS.get(node, [])
	return need.is_empty() or stat_of(advisor, need[0]) >= int(need[1])


static func is_open(advisor: Advisor, node: StringName) -> bool:
	return is_root(node) or (parents_met(advisor, node) and stat_met(advisor, node))


static func _group_met(advisor: Advisor, group: Array) -> bool:
	for parent: StringName in group[0]:
		if points_in(advisor, parent) >= int(group[1]):
			return true
	return false


## Every stratagem id there is (StratagemData), sorted.
static func stratagem_ids() -> Array[StringName]:
	if _stratagem_ids.is_empty():
		_stratagem_ids.assign(StratagemData.load_all().keys())
		_stratagem_ids.sort()
	return _stratagem_ids


## Stratagems the advisor could still learn.
static func unknown_stratagems(advisor: Advisor) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in stratagem_ids():
		if not id in advisor.stratagems:
			result.append(id)
	return result


static func check_raise(advisor: Advisor, node: StringName) -> Result:
	if not is_root(node) and not MAX_RANK.has(node):
		return Result.UNKNOWN
	if rank(advisor, node) >= max_rank(advisor, node):
		return Result.MAXED
	if node in ULTIMATES and ultimate(advisor) != &"":
		return Result.ULTIMATE_TAKEN
	if not is_root(node) and not parents_met(advisor, node):
		return Result.LOCKED
	if not is_root(node) and not stat_met(advisor, node):
		return Result.LOW_STAT
	if node == LEARN and unknown_stratagems(advisor).is_empty():
		return Result.NOTHING_TO_LEARN
	if advisor.points <= 0:
		return Result.NO_POINTS
	return Result.OK


## Spends one of the advisor's level points on `node` (a root raises its stat; Học mưu kế also
## learns a random unknown stratagem with `rng`). Nothing changes unless check_raise is OK.
static func raise(advisor: Advisor, node: StringName, rng: RandomNumberGenerator) -> Result:
	var result := check_raise(advisor, node)
	if result != Result.OK:
		return result
	advisor.points -= 1
	match node:
		ADMIN:
			advisor.admin += 1
		DIPLOMACY:
			advisor.diplomacy += 1
		STRATEGY:
			advisor.strategy += 1
		_:
			advisor.tree[node] = points_in(advisor, node) + 1
			if node == LEARN:
				var pool := unknown_stratagems(advisor)
				advisor.stratagems.append(pool[rng.randi_range(0, pool.size() - 1)])
	return result


static func can_spend(advisor: Advisor) -> bool:
	if advisor.points <= 0:
		return false
	for node in ROOTS + NODES:
		if check_raise(advisor, node) == Result.OK:
			return true
	return false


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
		Result.NOTHING_TO_LEARN:
			return "Đã biết mọi mưu kế."
		Result.UNKNOWN:
			return "Không có nút này."
	return ""


## What `node` needs, one [text, met] per condition.
static func requirement_lines(advisor: Advisor, node: StringName) -> Array:
	var lines := []
	var groups: Array = REQUIRES.get(node, [])
	var needed := int(GROUPS_NEEDED.get(node, groups.size()))
	if needed < groups.size():
		var names: Array[String] = []
		var met := 0
		for group: Array in groups:
			names.append(" hoặc ".join(group[0].map(func(parent: StringName) -> String: return node_name(parent))))
			if _group_met(advisor, group):
				met += 1
		lines.append(["Một nút tầng 2 ở %d trong %d nhánh (%s)" % [needed, groups.size(), "; ".join(names)], met >= needed])
	else:
		for group: Array in groups:
			var names: Array[String] = []
			for parent: StringName in group[0]:
				names.append("%s bậc %d" % [node_name(parent), int(group[1]) + (1 if parent in FREE else 0)])
			lines.append([" hoặc ".join(names), _group_met(advisor, group)])
	var need: Array = STAT_NEEDS.get(node, [])
	if not need.is_empty():
		lines.append(["%s ≥ %d (đang có %d)" % [node_name(need[0]), need[1], stat_of(advisor, need[0])],
				stat_met(advisor, node)])
	if node in ULTIMATES:
		lines.append(["Chỉ chọn 1 tuyệt kỹ tối thượng", ultimate(advisor) == &"" or ultimate(advisor) == node])
	return lines


## Tẩy tủy: the points in the nodes go back to the advisor and the learned stratagems are
## forgotten (the innate one stays). Returns how many points.
static func reset(advisor: Advisor) -> int:
	var refunded := spent(advisor)
	advisor.points += refunded
	advisor.tree.clear()
	advisor.stratagems.assign([advisor.innate] if advisor.innate != &"" else [])
	return refunded


## Spends `points` for an advisor nobody plays (clans, rebels) by AUTO_PLAN, once
## (Advisor.auto_built); a locked node's root stat is raised first, leftovers go to Mưu lược.
static func auto_build(advisor: Advisor, points: int, rng: RandomNumberGenerator) -> void:
	if advisor.auto_built or not advisor.tree.is_empty():
		return
	advisor.auto_built = true
	var saved_points := advisor.points
	advisor.points = points
	for node in AUTO_PLAN:
		while advisor.points > 0:
			var result := check_raise(advisor, node)
			if result == Result.LOW_STAT:
				if raise(advisor, STAT_NEEDS[node][0], rng) != Result.OK:
					break
				continue
			if result == Result.OK:
				raise(advisor, node, rng)
			break
	for root in [STRATEGY, ADMIN, DIPLOMACY]:
		while advisor.points > 0 and raise(advisor, root, rng) == Result.OK:
			pass
	advisor.points = saved_points


static func enemy_points(stars: int) -> int:
	return stars + ENEMY_EXTRA_POINTS


## What `node` does at `at_rank` (for a root: what each point gives in its post).
static func describe(advisor: Advisor, node: StringName, at_rank: int) -> String:
	match node:
		ADMIN:
			return "Mỗi điểm khi giữ chức Nội chính: +%s%% sản lượng công trình, −%s%% giá xây dựng, −%s%% phí nuôi quân." % [
					GeneralPassive._number(Advisors.ADMIN_YIELD * 100), GeneralPassive._number(Advisors.ADMIN_COST * 100),
					GeneralPassive._number(Advisors.ADMIN_UPKEEP * 100)]
		DIPLOMACY:
			return "Mỗi điểm khi giữ chức Ngoại giao: giá lợi hơn %s%%, +%s%% cơ hội đề nghị, −%s%% cảnh giác." % [
					GeneralPassive._number(Diplomacy.ENVOY_PRICE * 100), GeneralPassive._number(Diplomacy.ENVOY_CHANCE * 100),
					GeneralPassive._number(Diplomacy.ENVOY_WARINESS * 100)]
		STRATEGY:
			return "Mỗi điểm khi theo quân: +%s nhuệ khí, +%s%% tấn công tầm xa, mưu kế mạnh hơn và +%s%% cơ hội mưu kế định kỳ." % [
					GeneralPassive._number(Advisors.MILITARY_MORALE), GeneralPassive._number(Advisors.MILITARY_RANGE * 100),
					GeneralPassive._number(Advisors.PERIODIC_CHANCE_PER_POINT * 100)]
		RECLAIM:
			return "Giữ chức Nội chính: +%d%% sản lượng công trình." % roundi(RECLAIM_YIELD * at_rank * 100)
		THRIFT:
			return "Giữ chức Nội chính: phí nuôi quân và tướng −%d%%." % roundi(THRIFT_UPKEEP * at_rank * 100)
		FOREMAN:
			return "Giữ chức Nội chính: xây và nâng cấp nhanh hơn %d lượt (ít nhất 1 lượt)." % FOREMAN_TURNS
		ORATOR:
			return "Giữ chức Ngoại giao: mọi đề nghị +%d%% cơ hội." % roundi(ORATOR_CHANCE * at_rank * 100)
		NEGOTIATOR:
			return "Giữ chức Ngoại giao: giá mua bán lợi hơn %d%%." % roundi(NEGOTIATOR_PRICE * at_rank * 100)
		PRESTIGE:
			return "Giữ chức Ngoại giao: cảnh giác của các gia tộc −%d%%." % roundi(PRESTIGE_WARINESS * 100)
		LEARN:
			return "Học thêm %d mưu kế ngẫu nhiên (đang biết %d)." % [at_rank, advisor.stratagems.size()]
		MASTERY:
			return "Mưu kế định kỳ +%d%% cơ hội mỗi lần thử." % roundi(MASTERY_CHANCE * at_rank * 100)
		DEEP:
			return "Mưu kế định kỳ dùng thêm %d lần mỗi trận." % DEEP_USES
		PASSIVE:
			return "%s: %s" % [AdvisorPassive.passive_name(advisor.passive), AdvisorPassive.describe(advisor.passive, at_rank)]
		CHANCELLOR:
			return "Chỉ số của chức đang giữ tính ×%s." % GeneralPassive._number(CHANCELLOR_SCALE)
		PERSUADER:
			return "Giữ chức Ngoại giao: +%d quan hệ lâu dài với mọi gia tộc." % PERSUADER_RELATION
		LINKED:
			return "Sau mỗi mưu kế, %d%% dùng ngay thêm một mưu kế khác." % roundi(LINKED_CHANCE * 100)
	return ""


## The nodes raised, for the stats tab.
static func summary(advisor: Advisor) -> String:
	var parts: Array[String] = []
	for node in NODES:
		if points_in(advisor, node) <= 0:
			continue
		parts.append(node_name(node) if int(MAX_RANK[node]) == 1 else "%s bậc %d" % [node_name(node), rank(advisor, node)])
	return ", ".join(parts)

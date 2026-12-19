class_name Advisor
extends Officer
## One advisor (mưu sĩ, GDD §8 M11f, §46.4 M20f): Nội chính (admin), Ngoại giao (diplomacy) and
## Mưu lược (strategy), a passive (AdvisorPassive), a skill tree (AdvisorTree), the stratagems
## they know (one innate, more learned on the tree) and the post they hold, on top of what every
## officer has (name, stars, wounds, level).

const NO_POST: StringName = &""

var admin: int
var diplomacy: int
var strategy: int
## Every stratagem they know: the innate one first, then the learned ones (AdvisorTree.LEARN).
var stratagems: Array[StringName] = []
## The stratagem they came with (kept by Tẩy tủy).
var innate: StringName = &""
var passive: StringName = &""
## AdvisorTree node -> points put in it.
var tree: Dictionary[StringName, int] = {}
## The tree was built for them (AdvisorTree.auto_build: advisors nobody plays).
var auto_built := false
## Advisors.POSTS entry, or NO_POST.
var post: StringName = NO_POST
## Turn of the last memory match with the Chúa công (MemoryMatch, M16k); far back = never.
var last_memory_turn := -100


## The stat a post uses, worn items included: &"admin" → admin, &"diplomacy" → diplomacy,
## &"military" → strategy.
## Tể tướng (M20f) counts it × AdvisorTree.CHANCELLOR_SCALE.
func stat_for(post_id: StringName) -> int:
	var value := 0
	match post_id:
		&"admin":
			value = admin + item_bonus(&"admin")
		&"diplomacy":
			value = diplomacy + item_bonus(&"diplomacy")
		&"military":
			value = strategy + item_bonus(&"strategy")
	if AdvisorTree.points_in(self, AdvisorTree.CHANCELLOR) > 0:
		value = roundi(value * AdvisorTree.CHANCELLOR_SCALE)
	return value


## What stat_for is worth in the rules: more or less with their loyalty (M21f).
func power_for(post_id: StringName) -> float:
	return stat_for(post_id) * Loyalty.scale(self)


## The passive's rank (AdvisorTree.PASSIVE).
func passive_rank() -> int:
	return AdvisorTree.rank(self, AdvisorTree.PASSIVE)


## The advisor's own points in a stat (Advisors.STAT_IDS: &"admin", &"diplomacy", &"strategy"),
## without items.
func get_stat(stat: StringName) -> int:
	match stat:
		&"admin":
			return admin
		&"diplomacy":
			return diplomacy
		&"strategy":
			return strategy
	return 0


func to_save() -> Dictionary:
	var data := _officer_save()
	var ids: Array[String] = []
	for id in stratagems:
		ids.append(String(id))
	var saved_tree := {}
	for node in tree:
		saved_tree[String(node)] = tree[node]
	data.merge({"kind": "advisor", "admin": admin, "diplomacy": diplomacy, "strategy": strategy,
			"stratagems": ids, "post": String(post), "last_memory_turn": last_memory_turn,
			"passive": String(passive), "innate": String(innate), "tree": saved_tree, "auto_built": auto_built})
	return data


static func from_save(data: Dictionary) -> Advisor:
	var advisor := Advisor.new()
	advisor._officer_load(data)
	advisor.admin = int(data.admin)
	advisor.diplomacy = int(data.diplomacy)
	advisor.strategy = int(data.strategy)
	for id: String in data.stratagems:
		advisor.stratagems.append(StringName(id))
	if data.has("passive"):
		advisor.passive = StringName(data.passive)
		advisor.innate = StringName(data.get("innate", ""))
		for node: String in data.get("tree", {}):
			advisor.tree[StringName(node)] = int(data.tree[node])
		advisor.auto_built = bool(data.get("auto_built", false))
	else:
		# Saved before M20f (GDD §46.8): a passive from the name; every stratagem is kept, the first
		# one counts as innate (Tẩy tủy would forget the others).
		advisor.passive = AdvisorPassive.from_name(advisor.name)
		advisor.innate = advisor.stratagems[0] if not advisor.stratagems.is_empty() else &""
	advisor.post = StringName(data.post)
	advisor.last_memory_turn = int(data.get("last_memory_turn", -100))
	return advisor

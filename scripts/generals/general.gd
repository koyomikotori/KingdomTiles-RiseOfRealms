class_name General
extends Officer
## One general (GDD §8, M11d): Võ lực (might), Thống suất (command), their own passive and skill
## tree (GDD §46, M20e), on top of what every officer has (name, stars, wounds, level).

var might: int
var command: int
## Their passive (GeneralPassive id), rolled when they appear; its rank is on the tree.
var passive: StringName = &""
## Points put in each GeneralTree node.
var tree: Dictionary[StringName, int] = {}
## The tree was built for them (GeneralTree.auto_build: generals nobody plays), so it is not again.
var auto_built := false
## Turn of the last sparring match (Spar, M16j); far back = never.
var last_spar_turn := -100
## GDD §50c (M24c): the standing job at home (GeneralJobs) and the last turn the general fought or
## sparred (no home job and no second battle that turn).
var job: StringName = GeneralJobs.REST
var busy_turn := -100
## Battle record for the end-of-game statistics (GDD §41, M18h): battles led and won, and the
## enemy soldiers the side this general led brought down.
var battles_led := 0
var battles_won := 0
var kills := 0
## Squads their corps holds beyond its size (the policy Luyện binh, M30a); set by KingdomState, not saved.
var corps_bonus := 0
## The realm phase (M30b): each honor level adds a squad to the corps (KingdomState, not saved).
var corps_honors := false
## Corps honors (Honors, GDD §53b, M27b): wins with their corps and the title's prefix ("" until
## the first level is named).
var honor_wins := 0
var honor_name := ""


## Võ lực and Thống suất with the worn items (might / command are the general's own points).
func total_might() -> int:
	return might + item_bonus(&"might")


func total_command() -> int:
	return command + item_bonus(&"command")


## Danh tướng (GeneralPassive.RENOWNED) brings more XP.
func gain_xp(amount: int) -> int:
	if passive == GeneralPassive.RENOWNED:
		amount = roundi(amount * (1.0 + GeneralPassive.value(passive, GeneralTree.rank(self, GeneralTree.PASSIVE),
				GeneralTree.passive_scale(self))))
	return super.gain_xp(amount)


## The worn weapon's type (Item.WEAPON_TYPES), or &"" without one.
func weapon_type() -> StringName:
	var weapon: Item = items.get(&"weapon")
	return weapon.weapon_type if weapon != null else &""


func to_save() -> Dictionary:
	var data := _officer_save()
	data.merge({"might": might, "command": command, "passive": String(passive), "tree": tree, "auto_built": auto_built, "last_spar_turn": last_spar_turn, "job": String(job), "busy_turn": busy_turn,
			"battles_led": battles_led, "battles_won": battles_won, "kills": kills,
			"honor_wins": honor_wins, "honor_name": honor_name})
	return data


static func from_save(data: Dictionary) -> General:
	var general := General.new()
	general._officer_load(data)
	general.might = int(data.might)
	general.command = int(data.command)
	# Saves from before M20e have a trait (or none) instead of a passive: the trait becomes the
	# passive of the same name, otherwise one is picked from the name.
	var trait_id := StringName(data.get("trait_id", ""))
	if data.has("passive"):
		general.passive = StringName(data.passive)
	elif GeneralPassive.FROM_TRAIT.has(trait_id):
		general.passive = GeneralPassive.FROM_TRAIT[trait_id]
	else:
		general.passive = GeneralPassive.from_name(general.name)
	general.auto_built = bool(data.get("auto_built", false))
	var saved_tree: Dictionary = data.get("tree", {})
	for node: String in saved_tree:
		general.tree[StringName(node)] = int(saved_tree[node])
	general.last_spar_turn = int(data.get("last_spar_turn", -100))
	general.job = StringName(data.get("job", "rest"))
	if not GeneralJobs.ALL.has(general.job):
		general.job = GeneralJobs.REST
	general.busy_turn = int(data.get("busy_turn", -100))
	# Saves from before M18h have no battle record.
	general.battles_led = int(data.get("battles_led", 0))
	general.battles_won = int(data.get("battles_won", 0))
	general.kills = int(data.get("kills", 0))
	general.honor_wins = int(data.get("honor_wins", 0))
	general.honor_name = String(data.get("honor_name", ""))
	return general

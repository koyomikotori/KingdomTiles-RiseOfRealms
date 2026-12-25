class_name BuildingData
extends Resource
## Static definition of a building the player can construct. One .tres per building in data/buildings/.

## The build window's tabs (GDD §8, M12d).
enum Category { PRODUCTION, MILITARY, ADMIN, WONDER }
const CATEGORY_NAMES: Array[String] = ["Sản xuất", "Quân sự", "Hành chính", "Kỳ quan"]
## The wonders (GDD §47e, M21e): the kingdom may have MAX_WONDERS of them, the second costs
## SECOND_WONDER_COST times as much (M28a). Invaders never take their land.
const WONDER_IDS: Array[StringName] = [&"great_dike", &"great_wall", &"arsenal", &"grand_temple", &"world_pavilion"]
const MAX_WONDERS := 2
const SECOND_WONDER_COST := 2

@export var building_id: StringName
@export var display_name: String
@export_multiline var description: String
## Footprint in cells.
@export var size: Vector2i = Vector2i.ONE
@export var cost: Dictionary[StringName, int] = {}
## Every covered cell must have one of these terrains. Empty = any terrain.
@export var allowed_terrains: Array[StringName] = []
## At least this many covered cells must have this terrain (the great dike: 5 lake cells, M28a).
@export var needed_terrain: StringName = &""
@export var needed_cells: int = 0
## Maximum number the kingdom may have at castle level 1; each castle level above adds
## limit_step (GDD §8, economy v2). 0 = unlimited.
@export var max_count: int = 0
## The limit never goes past this, whatever the castle level (the watchtower: 5). 0 = no cap.
@export var max_limit: int = 0
## How many more each castle level above allows (houses: 4, M21g).
@export var limit_step: int = 1
## Made by joining houses (Housing), never built directly.
@export var merged: bool = false
## People it has room for, one entry per level (M21g).
@export var people: Array[int] = []
## Placeholder color until pixel-art sprites exist.
@export var color: Color = Color.WHITE
## Paid every turn per building. When it cannot be paid, the building's effects pause that turn.
@export var upkeep: Dictionary[StringName, int] = {}
## Paid too from level MATERIAL_FROM on, whatever the level (military buildings, M28a).
@export var rare_upkeep: Dictionary[StringName, int] = {}
## Extra army squads the kingdom may have per building of this type.
@export var squad_capacity: int = 0
## Squads below full strength regain soldiers each turn while the kingdom has this building.
@export var enables_replenishment: bool = false
## Added to the replenishment share per level of each finished building (barracks: 0.01, so a
## level-5 barracks gives +5 percentage points, GDD §8 M14d).
@export var replenish_per_level: float = 0.0
## Administrative effects (GDD §8 M14e), effect id -> amount, added up over every finished
## building whose upkeep is paid (KingdomState.building_effect): `effects` once per building,
## `level_effects` times its level. Ids: trade_capacity, trade_price, plunder_protection,
## food_upkeep_cut, production_bonus, officer_xp, wound_healing, commander_survival, retreat_keep,
## army_morale (M16f), raid_chance (percentage points off the bandits' chance to come).
@export var effects: Dictionary[StringName, float] = {}
@export var level_effects: Dictionary[StringName, float] = {}
## Effects that do not grow evenly (the temple, M16f): effect id -> one amount per level
## (index 0 = level 1), added on top of `effects` and `level_effects`.
@export var level_table_effects: Dictionary[StringName, Array] = {}
## Two ways a building there can be several of may go from PATH_LEVEL on (GDD §54d, M28b), chosen
## once for each: the name it then goes by, and the effects it adds.
@export var path_names: Array[String] = []
@export var path_effects: Array[Dictionary] = []
## Fields (GDD §8 M14d): the basic resource a production building also takes from every owned,
## empty neighbor cell of its allowed terrain (Economy.FIELD_YIELD each, doubled on a key cell);
## its own cell makes Economy.OWN_CELL_PENALTY less of it. Empty = no fields.
@export var field_resource: StringName = &""
## How much field_resource each field cell gives (Economy.FIELD_YIELD unless set; M20b).
@export var field_per_cell: int = 0
## M20b: other owned neighbor terrains that feed it too: terrain_id -> amount per cell, of
## extra_field_resource (field_resource when empty), e.g. a farm by a lake, a mine by a mountain.
@export var extra_fields: Dictionary[StringName, int] = {}
@export var extra_field_resource: StringName = &""
## Produced every turn while the building's upkeep is paid, one entry per level (index 0 = level 1);
## doubled on a key cell (GDD §8, economy v2). The number of entries is the building's max level.
## Each entry maps resource_id -> amount.
@export var level_yields: Array[Dictionary] = []
## From `grown_level` on it goes by another name and picture (the farm becomes a ranch at level 3,
## GDD §49a). 0 = never. The id stays the same.
@export var grown_level: int = 0
@export var grown_name: String = ""
@export var grown_sprite: StringName = &""
## Castle level needed to build it.
@export var required_castle_level: int = 1
## Techniques (Research) that must be known first.
@export var required_techs: Array[StringName] = []
@export var category: Category = Category.PRODUCTION
## Turns a new one takes to build (GDD §8, M12d). Upgrades take upgrade_turns().
@export var build_turns: int = 2
## The limit stays max_count whatever the castle level (the forge, M12e).
@export var fixed_count: bool = false
## Levels for a building without level_yields (the forge); 0 = from level_yields.
@export var upgrade_levels: int = 0
## Its level stays this far below the castle's (the forge: castle level − 2).
@export var castle_level_gap: int = 0


const PATH_LEVEL := 3

## How each administrative effect reads in the building window (`%d` = the amount, percentages ×100).
const EFFECT_TEXTS: Dictionary[StringName, String] = {
	&"trade_capacity": "đổi thêm %d giá trị hàng với mỗi gia tộc mỗi lượt",
	&"trade_price": "giá mua bán lợi hơn %d%%",
	&"plunder_protection": "giữ lại %d%% tài nguyên khi bị cướp",
	&"food_upkeep_cut": "giảm %d%% lương thực nuôi quân và tướng",
	&"production_bonus": "+%d%% sản lượng công trình khai thác",
	&"officer_xp": "mọi tướng và mưu sĩ +%d kinh nghiệm mỗi lượt",
	&"wound_healing": "vết thương hồi nhanh gấp đôi",
	&"commander_survival": "tổng tướng gục ngã ít chết hơn %d%%",
	&"retreat_keep": "thua trận quân còn sống giữ thêm %d%%",
	&"army_morale": "+%s nhuệ khí cho quân ta",
	&"farm": "lương thực +%d%%",
	&"guard": "khi bị tấn công, phòng thủ quân ta +%d%%",
	&"attack": "tấn công của mọi quân +%d%%",
	&"morale": "sĩ khí quân ta +%d",
	&"replenish": "hồi quân +%d%%",
	&"relation": "quan hệ với mọi thế lực +%d",
	&"trade": "giao thương, chợ đen lợi %d%%",
	&"raid_chance": "giảm %d%% khả năng bị cướp",
	&"raid_size": "quân cướp ít hơn %d%%",
	&"order": "+%d lòng dân",
	&"growth": "dân sinh nhanh hơn %d%%",
	&"reserve_training": "luyện thêm %d lính dự bị mỗi lượt",
	&"reserve_cap": "kho dự bị +%d",
	&"drill": "huấn luyện lính nhanh hơn %d%%",
	&"market_visits": "chợ đen ghé sớm hơn %d lượt",
	&"market_discount": "chợ đen bán rẻ hơn %d%%",
}
const PERCENT_EFFECTS: Array[StringName] = [&"trade_price", &"plunder_protection", &"food_upkeep_cut",
		&"production_bonus", &"commander_survival", &"retreat_keep", &"farm", &"guard",
		&"attack", &"replenish", &"trade", &"raid_chance", &"raid_size", &"growth", &"drill", &"market_discount"]


## Upgrade cost: to level N, N × the build cost; from level 3 also (N − 2) × each UPGRADE_EXTRA.
## From level 4 the BASIC resources cost (N − 2) times that: they pile up late in the game (M29c).
const BASIC: Array[StringName] = [&"food", &"wood", &"stone"]
const UPGRADE_EXTRA: Dictionary[StringName, int] = {&"ore": 1, &"hardwood": 2}
## Upkeep grows by this much for each level above 1.
const UPKEEP_PER_LEVEL: Dictionary[StringName, int] = {&"food": 1}
## Materials (M28a, GDD §54a): each level from MATERIAL_FROM on also takes this much. Everything but
## food is a material: short of it, buildings of these levels only do WORN_SHARE of their work
## (KingdomState.buildings_worn) instead of stopping.
const MATERIAL_FROM := 3
const MATERIAL_PER_LEVEL: Dictionary[StringName, int] = {&"wood": 3, &"stone": 3}
const WORN_SHARE := 0.5


static func load_all() -> Dictionary[StringName, BuildingData]:
	var result: Dictionary[StringName, BuildingData] = {}
	result.assign(DataLibrary.load_folder("res://data/buildings/", &"building_id"))
	return result


## What this building does at `level`, as one line ("" without effects).
func describe_effects(level: int) -> String:
	return ", ".join(effect_lines(level))


## One line per effect at `level` (RequirementView gains, M16c).
func effect_lines(level: int) -> Array[String]:
	var parts: Array[String] = []
	for effect_id in EFFECT_TEXTS:
		var amount := effect_at(effect_id, level)
		if amount != 0.0:
			parts.append(_effect_text(effect_id, amount))
	if people_at(level) > 0:
		parts.append("Chỗ ở cho %d dân" % people_at(level))
	if building_id in Population.CARE_BUILDINGS:
		parts.append("+%d lòng dân" % Population.CARE_ORDER)
	elif building_id == Population.WATCHTOWER:
		parts.append("+%d lòng dân" % Population.WATCH_ORDER)
	return parts


static func _effect_text(effect_id: StringName, amount: float) -> String:
	var text := EFFECT_TEXTS[effect_id]
	if text.contains("%d"):
		return text % roundi(amount * (100.0 if PERCENT_EFFECTS.has(effect_id) else 1.0))
	if text.contains("%s"):  # halves allowed (the temple's morale)
		return text % (str(roundi(amount)) if is_equal_approx(amount, roundf(amount)) else "%.1f" % amount)
	return text


func has_paths() -> bool:
	return not path_names.is_empty()


## What way `path` (1 or 2) adds to an effect.
func path_effect(effect_id: StringName, path: int) -> float:
	return float(path_effects[path - 1].get(effect_id, 0.0)) if path > 0 and path <= path_effects.size() else 0.0


func path_lines(path: int) -> Array[String]:
	var lines: Array[String] = []
	for effect_id in EFFECT_TEXTS:
		if path_effect(effect_id, path) != 0.0:
			lines.append(_effect_text(effect_id, path_effect(effect_id, path)))
	return lines


## One building's amount of an effect at `level` (GDD §8 M14e, tables M16f).
func effect_at(effect_id: StringName, level: int) -> float:
	var amount: float = effects.get(effect_id, 0.0) + level_effects.get(effect_id, 0.0) * level
	var table: Array = level_table_effects.get(effect_id, [])
	if not table.is_empty():
		amount += float(table[clampi(level, 1, table.size()) - 1])
	return amount


func is_grown(level: int) -> bool:
	return grown_level > 0 and level >= grown_level


func name_at(level: int, path: int = 0) -> String:
	if path > 0 and path <= path_names.size():
		return path_names[path - 1]
	return grown_name if is_grown(level) else display_name


## The picture's file name (GameArt.building) at `level`.
func sprite_at(level: int) -> StringName:
	return grown_sprite if is_grown(level) else building_id


func people_at(level: int) -> int:
	return 0 if people.is_empty() else people[clampi(level, 1, people.size()) - 1]


## Levels this building has (1 when it cannot be upgraded).
func max_level() -> int:
	return maxi(1, maxi(level_yields.size(), upgrade_levels))


func is_wonder() -> bool:
	return category == Category.WONDER


func is_upgradable() -> bool:
	return max_level() > 1


## Turns an upgrade to `level` takes: as many as the new level.
static func upgrade_turns(level: int) -> int:
	return level


## What one building of this level produces per turn (before the key cell bonus).
func yields_at(level: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if level_yields.is_empty():
		return result
	var entry: Dictionary = level_yields[clampi(level, 1, level_yields.size()) - 1]
	for resource_id in entry:
		result[StringName(resource_id)] = int(entry[resource_id])
	return result


func upkeep_at(level: int) -> Dictionary[StringName, int]:
	var result := upkeep.duplicate()
	if not people.is_empty():  # homes pay nothing at any level
		return result
	for resource_id in UPKEEP_PER_LEVEL:
		if level > 1:
			result[resource_id] = result.get(resource_id, 0) + UPKEEP_PER_LEVEL[resource_id] * (level - 1)
	if level >= MATERIAL_FROM:
		for resource_id in MATERIAL_PER_LEVEL:
			result[resource_id] = result.get(resource_id, 0) + MATERIAL_PER_LEVEL[resource_id] * (level - MATERIAL_FROM + 1)
		for resource_id in rare_upkeep:
			result[resource_id] = result.get(resource_id, 0) + rare_upkeep[resource_id]
	return result


## What raising one building to `level` costs (before the Nội chính discount).
func upgrade_cost(level: int) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	for resource_id in cost:
		result[resource_id] = cost[resource_id] * level * (maxi(1, level - 2) if BASIC.has(resource_id) else 1)
	if level >= 3:
		for resource_id in UPGRADE_EXTRA:
			result[resource_id] = result.get(resource_id, 0) + UPGRADE_EXTRA[resource_id] * (level - 2)
	return result

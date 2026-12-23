class_name Generals
extends RefCounted
## The kingdom's generals (GDD §8, M11d): up to MAX_GENERALS, one of them the commander; the
## recruitment candidates (generals and, with `advisors` set, advisors too, M11f); wounds; battle
## bonuses. Owned by KingdomState; takes what it needs as arguments (no reference back to the state).

signal changed
## A general joined the roster (recruited, an event, the start); for the statistics (M18h).
signal joined(general: General)
## A general left the roster (fell in battle, dismissed, crowned king); for the statistics.
signal departed(general: General)

enum RecruitResult { OK, NO_ROOM, CANNOT_AFFORD, GONE }

## Generals the kingdom may keep: GENERALS_BASE + the castle level, at most MAX_GENERALS (7 at castle
## level 6, M26a); Realm.MAX_GENERALS in the realm phase (set by KingdomState.sync_officer_caps).
const GENERALS_BASE := 1
const MAX_GENERALS := 7
var max_generals := GENERALS_BASE + 1


static func cap_for(castle_level: int) -> int:
	return mini(MAX_GENERALS, GENERALS_BASE + castle_level)
const CANDIDATES := 3
## Turns between two new candidate lists.
const CANDIDATE_TURNS := 5
const REFRESH_COST: Dictionary[StringName, int] = {&"food": 20}
const STAT_MIN := 1
const STAT_MAX := 10
## Per point of Võ lực: melee attack and charge (M20e: halved, the tree carries the rest).
const MIGHT_ATTACK := 0.015
## Per point of Thống suất: morale, and melee defense / armor.
const COMMAND_MORALE := 0.25
const COMMAND_DEFENSE := 0.01
## The bodyguard fights beside the general: extra attack per Võ lực point and extra defense per
## Thống suất point, on top of the army-wide bonus.
const GUARD_MIGHT_ATTACK := 0.03
const GUARD_COMMAND_DEFENSE := 0.03
## Every unit of the side loses this much morale when the general falls.
const FALL_MORALE_LOSS := 3.0
const DEATH_CHANCE := 0.3
## Death chance never drops below this, whatever the armor (M12e).
const MIN_DEATH_CHANCE := 0.05
## Phúc tướng never cuts the death chance by more than this share.
const MAX_LUCK := 0.9
## Per point of the worn armor (Item main bonus): bodyguard defense / armor, less death chance.
const ARMOR_DEFENSE := 0.05
const ARMOR_SURVIVAL := 0.03
## The bodyguard's extra per point of the worn weapon's main bonus, by weapon type (M12e).
const WEAPON_ATTACK: Dictionary[StringName, float] = {&"dao": 0.04, &"kich": 0.02}
const WEAPON_CHARGE: Dictionary[StringName, float] = {&"thuong": 0.06, &"kich": 0.03}
const WEAPON_DEFENSE: Dictionary[StringName, float] = {&"kiem": 0.04}
const WEAPON_PIERCE: Dictionary[StringName, float] = {&"chuy": 0.03}
const WOUND_TURNS := 3
const GUARD_UNIT_PATH := "res://data/general_units/general_guard.tres"
## The fighter of a duel (M16e): the bodyguard's stats. The general and their guard make one pool
## of DUEL_SOLDIERS, the same for both, so the health bar runs down bit by bit while more stars
## still win through Võ lực and Thống suất. Battle views draw only the general.
const DUELIST_PATH := "res://data/general_units/general_duelist.tres"
const DUELIST_ID := &"general_duelist"
const DUEL_SOLDIERS := 10
## Male given names for generals (family, middle and female names are in Officer).
const GIVEN_NAMES: Array[String] = ["Dũng", "Hùng", "Khải", "Bình", "Sơn", "Hải", "Long", "Thắng", "Kiên", "Phong",
		"Vĩnh", "Trung", "Nghĩa", "Đạt", "Lâm", "Uy", "Hào", "Cường", "Hiển", "Tráng", "Bảo", "Chiến"]

var generals: Array[General] = []
var commander: General
## Generals and advisors the player may recruit right now.
var candidates: Array[Officer] = []
## Where recruited advisors go; null leaves advisors out of the candidate list.
var advisors: Advisors
## Chance that each candidate is an advisor (when `advisors` is set).
var advisor_share := 0.5
## Turn the candidate list was last made.
var candidates_turn := -100
var ranks: Dictionary[int, GeneralRankData] = GeneralRankData.load_all()
var guard_unit: UnitData = load(GUARD_UNIT_PATH)
## Own random numbers, so generals never shift the kingdom's raid, invasion and event rolls.
var rng := RandomNumberGenerator.new()


## A new random general: the total of Võ lực + Thống suất comes from the rank, split at random;
## every general gets a random passive (GDD §46, M20e).
func generate(stars: int) -> General:
	var rank := ranks[clampi(stars, 1, ranks.size())]
	var general := General.new()
	general.stars = rank.stars
	general.look = OfficerLook.random(rng)
	general.name = Officer.random_name(rng, general.look.is_female(), GIVEN_NAMES)
	GameArt.assign_portrait(general)
	var total := rng.randi_range(rank.total_min, rank.total_max)
	var low := maxi(STAT_MIN, total - STAT_MAX)
	var high := mini(STAT_MAX, total - STAT_MIN)
	general.might = rng.randi_range(low, high)
	general.command = total - general.might
	general.passive = GeneralPassive.random(rng)
	return general


## Taken off a fallen commander's death chance (set by KingdomState before battle results: the
## Y quán, GDD §8 M14e).
var survival := 0.0

## New candidates, each of up to `max_stars` stars (lower stars more likely), each an advisor
## with `advisor_share` chance.
func refresh_candidates(max_stars: int, turn: int) -> void:
	candidates.clear()
	var weights := PackedFloat32Array()
	for stars in range(1, maxi(1, max_stars) + 1):
		weights.append(max_stars - stars + 1)
	for i in CANDIDATES:
		var stars := rng.rand_weighted(weights) + 1
		if advisors != null and rng.randf() < advisor_share:
			candidates.append(advisors.generate(stars))
		else:
			candidates.append(generate(stars))
	candidates_turn = turn
	changed.emit()


## Pays to replace the candidates now. Returns false (nothing paid) when it cannot be afforded.
func buy_refresh(stockpile: Stockpile, max_stars: int, turn: int) -> bool:
	if not stockpile.spend(REFRESH_COST):
		return false
	refresh_candidates(max_stars, turn)
	return true


func cost_of(officer: Officer) -> Dictionary[StringName, int]:
	return ranks[officer.stars].recruit_cost


func check_recruit(stockpile: Stockpile, index: int) -> RecruitResult:
	if index < 0 or index >= candidates.size():
		return RecruitResult.GONE
	if not has_room_for(candidates[index]):
		return RecruitResult.NO_ROOM
	if not stockpile.can_afford(cost_of(candidates[index])):
		return RecruitResult.CANNOT_AFFORD
	return RecruitResult.OK


func has_room_for(officer: Officer) -> bool:
	if officer is Advisor:
		return advisors != null and not advisors.is_full()
	return generals.size() < max_generals


## Hires candidate `index`. The first general becomes the commander; an advisor joins `advisors`.
func recruit(stockpile: Stockpile, index: int) -> RecruitResult:
	var result := check_recruit(stockpile, index)
	if result == RecruitResult.OK:
		stockpile.spend(cost_of(candidates[index]))
		var officer: Officer = candidates.pop_at(index)
		if officer is Advisor:
			advisors.add(officer)
			changed.emit()
		else:
			add(officer as General)
	return result


## Adds a general (recruited, or from an event). False when there is no room.
## `announce` false (a hostage coming home, M27a): no `joined`, so no fanfare or join count.
func add(general: General, announce := true) -> bool:
	if generals.size() >= max_generals:
		return false
	generals.append(general)
	if commander == null:
		commander = general
	changed.emit()
	if announce:
		joined.emit(general)
	return true


## `announce` false (sent away as a hostage, M27a): no `departed`.
func dismiss(general: General, announce := true) -> void:
	generals.erase(general)
	Honors.clear(general)
	if commander == general:
		commander = null
	changed.emit()
	if announce:
		departed.emit(general)


## Adds one of the general's level points to &"might" (Võ lực) or &"command" (Thống suất).
## False (nothing changes) without points or when that stat is already at its cap (STAT_MAX, raised
## by limit breaks: Officer.stat_cap).
func spend_point(general: General, stat: StringName) -> bool:
	if not can_spend_point(general, stat):
		return false
	general.points -= 1
	if stat == &"might":
		general.might += 1
	else:
		general.command += 1
	changed.emit()
	return true


func can_spend_point(general: General, stat: StringName) -> bool:
	if general == null or general.points <= 0:
		return false
	match stat:
		&"might":
			return general.might < general.stat_cap(STAT_MAX)
		&"command":
			return general.command < general.stat_cap(STAT_MAX)
	return false


func set_commander(general: General) -> void:
	if generals.has(general):
		commander = general
		changed.emit()


## The commander when able to fight, or null.
func active_commander() -> General:
	return commander if commander != null and commander.is_ready() else null


## Who leads the kingdom's battles at home: the commander when able to fight, otherwise the ready
## general with the most stars stands in (the commander is away with an army or wounded), or null.
func home_leader() -> General:
	if active_commander() != null:
		return commander
	var best: General = null
	for general in generals:
		if general.is_ready() and (best == null or general.stars > best.stars):
			best = general
	return best


## The general standing in for an absent commander at home, or null.
func stand_in() -> General:
	var leader := home_leader()
	return leader if leader != commander else null


func get_upkeep() -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for general in generals:
		Economy.add_into(total, ranks[general.stars].upkeep)
	return total


## End of a turn: wounds heal; a new candidate list every CANDIDATE_TURNS turns. Returns the
## generals that recovered this turn.
## `extra_healing` more turns of a wound heal each turn (the Y quán, GDD §8 M14e).
func end_turn(max_stars: int, turn: int, extra_healing: int = 0, resting: Array = []) -> Array[General]:
	var healed: Array[General] = []
	for general in generals:
		if general.wounded_turns > 0:
			var rest := GeneralJobs.REST_HEALING if resting.has(general) else 0
			general.wounded_turns = maxi(0, general.wounded_turns - 1 - extra_healing - rest)
			if general.wounded_turns == 0:
				healed.append(general)
	if turn - candidates_turn >= CANDIDATE_TURNS:
		refresh_candidates(max_stars, turn)
	changed.emit()
	return healed


# --- Battle -------------------------------------------------------------------------------

## Puts the home leader (the commander or a stand-in) at the head of `side`: their bonuses on every unit of the kingdom's
## own army (not on units lent by allies) and their bodyguard as a unit of its own.
func lead(side: BattleSide, board: BoardData, defending: bool) -> void:
	var general := home_leader()
	if general == null:
		return
	lead_officer(side, general, defending)


## Puts `general` at the head of `side` (the kingdom's commander, or a clan's general, M14h):
## the bodyguard (more with Cận vệ tinh nhuệ / Hộ chủ), the stat bonuses, the tree and the
## passive (GDD §46.3, M20e). Generals not in this roster build their tree first (auto_build).
## `defending`: the side holds its own walls (Giữ thành).
func lead_officer(side: BattleSide, general: General, defending: bool = false) -> void:
	var ours := generals.has(general)
	if not ours:
		GeneralTree.auto_build(general, GeneralTree.enemy_points(general.stars))
	side.add_unit(guard_unit, guards_of(general))
	_arm_guard(side, general, ours)
	# Loyalty (M21f) makes their stats count for more or less.
	var might := general.total_might() * Loyalty.scale(general)
	var command := general.total_command() * Loyalty.scale(general)
	var passive := general.passive
	var amount := GeneralPassive.value(passive, GeneralTree.rank(general, GeneralTree.PASSIVE),
			GeneralTree.passive_scale(general))
	var discipline := GeneralTree.DISCIPLINE_MORALE * GeneralTree.rank(general, GeneralTree.DISCIPLINE)
	var legion := GeneralTree.LEGION_BONUS if GeneralTree.has(general, GeneralTree.LEGION) else 0.0
	for unit in side.units:
		if unit.ally != null:
			continue
		unit.attack_mult += might * MIGHT_ATTACK + general.item_effect(&"army_attack") + legion
		unit.charge_mult += might * MIGHT_ATTACK
		unit.defense_mult += command * COMMAND_DEFENSE + general.item_effect(&"army_defense") + legion
		unit.morale += command * COMMAND_MORALE + general.item_effect(&"morale") + discipline
		_apply_passive(unit, passive, amount, general, defending)
	var r := GeneralTree.rank(general, GeneralTree.PASSIVE) - 1
	match passive:
		GeneralPassive.AWE:
			side.enemy_morale_drop = amount
		GeneralPassive.BREAKER:
			side.flank_charge_bonus = amount
		GeneralPassive.SECOND_WIND:
			side.rest_mult = 1.0 + amount
		GeneralPassive.SWIFT_FEET:
			side.swap_cooldown_cut += amount
			side.swap_time = GeneralPassive.SWIFT_SWAP_TIME[clampi(r, 0, 2)]
		GeneralPassive.INSPIRING:
			side.skill_morale = amount
	side.swap_cooldown_cut += GeneralTree.MANEUVER_CUT * GeneralTree.rank(general, GeneralTree.MANEUVER)
	if GeneralTree.has(general, GeneralTree.STEADY):
		side.fall_loss_mult = GeneralTree.STEADY_LOSS
	if GeneralTree.has(general, GeneralTree.SWIFT):
		side.flank_time_cut = GeneralTree.SWIFT_CUT
	ItemSet.lead(side, general, defending)


## Bodyguard soldiers: the rank's, plus Cận vệ tinh nhuệ and Hộ chủ.
func guards_of(general: General) -> int:
	var extra := GeneralTree.GUARD_ELITE_SOLDIERS * GeneralTree.rank(general, GeneralTree.GUARD_ELITE)
	if general.passive == GeneralPassive.PROTECTOR:
		extra += roundi(GeneralPassive.value(general.passive, GeneralTree.rank(general, GeneralTree.PASSIVE),
				GeneralTree.passive_scale(general)))
	return ranks[clampi(general.stars, 1, ranks.size())].guards + extra


## The passive's effect on one unit of the general's own army (side-wide ones are in lead_officer).
static func _apply_passive(unit: BattleSide.Unit, passive: StringName, amount: float, general: General,
		defending: bool) -> void:
	match passive:
		GeneralPassive.IRON_CAVALRY:
			if unit.data.is_cavalry:
				unit.charge_mult += amount
		GeneralPassive.VANGUARD:
			if unit.row == UnitData.Row.FRONT and not unit.is_general_guard:
				unit.attack_mult += amount
		GeneralPassive.CASTLE_KEEPER:
			if defending:
				var r := clampi(GeneralTree.rank(general, GeneralTree.PASSIVE), 1, 3) - 1
				unit.morale += amount
				unit.defense_mult += GeneralPassive.CASTLE_KEEPER_DEFENSE[r] * GeneralTree.passive_scale(general)
		GeneralPassive.MOUNTAIN_BORN:
			unit.defense_mult += amount
		GeneralPassive.FOREST_HUNTER:
			if unit.data.is_ranged():
				unit.range_mult += amount
		GeneralPassive.FARMER_GENERAL:
			unit.morale += amount
		GeneralPassive.PIERCER:
			if unit.data.is_ranged() and (unit.data.armor_pierce > 0.0 or unit.data.attack_kind == UnitData.AttackKind.GUN):
				unit.pierce_bonus += amount


## A side of `general` alone, for a duel (M16e): one fighter with their bodyguard's bonuses
## (Võ lực, Thống suất, items), no army. `luck` scales the fighter's attack.
static func duel_side(general: General, side_name: String, color: Color, luck: float = 1.0,
		soldiers: int = DUEL_SOLDIERS) -> BattleSide:
	var side := BattleSide.new(side_name)
	side.color = color
	side.add_unit(load(DUELIST_PATH), soldiers)
	var fighter := _arm_guard(side, general, true)
	# A duel is the two fighters alone: no skills. Chiến thần tay đôi hits harder (M20e).
	side.skill = &""
	if general.passive == GeneralPassive.DUELIST:
		fighter.attack_mult += GeneralPassive.value(general.passive, GeneralTree.rank(general, GeneralTree.PASSIVE),
				GeneralTree.passive_scale(general))
	if ItemSet.has(general, ItemSet.WAR_SAINT):
		fighter.attack_mult *= 1.0 + ItemSet.SAINT_DUEL
		fighter.defense_mult *= 1.0 + ItemSet.SAINT_DUEL
	fighter.attack_mult *= luck
	fighter.charge_mult *= luck
	return side


## Turns the side's last unit into `general`'s bodyguard: Võ lực, Thống suất and items raise it,
## and the side shows the general. `ours`: one of the kingdom's generals (GeneralSkill.of).
static func _arm_guard(side: BattleSide, general: General, ours: bool) -> BattleSide.Unit:
	var guard: BattleSide.Unit = side.units.back()
	guard.is_general_guard = true
	_strengthen_guard(guard, general)
	side.general_name = general.name
	side.general_look = general.look
	side.general_officer = general
	side.general_stars = general.stars
	side.general_weapon = general.weapon_type()
	side.skill = GeneralSkill.of(general, ours)
	side.skill_power = GeneralSkill.power(side.skill, GeneralTree.rank(general, GeneralTree.SKILL)) * ItemSet.skill_scale(general)
	side.skill_uses = GeneralTree.UNRIVALED_USES if GeneralTree.has(general, GeneralTree.UNRIVALED) else 1
	return guard


## Võ lực, Thống suất, items, the tree and the passive on a general's bodyguard.
static func _strengthen_guard(guard: BattleSide.Unit, general: General) -> void:
	# Loyalty (M21f) makes their stats count for more or less.
	var might := general.total_might() * Loyalty.scale(general)
	var command := general.total_command() * Loyalty.scale(general)
	guard.attack_mult += might * GUARD_MIGHT_ATTACK + general.item_effect(&"guard_attack")
	guard.charge_mult += might * GUARD_MIGHT_ATTACK + general.item_effect(&"guard_attack")
	if ItemSet.has(general, ItemSet.IRON_RIDERS, ItemSet.SMALL):
		guard.charge_mult += ItemSet.RIDERS_CHARGE
	guard.defense_mult += command * GUARD_COMMAND_DEFENSE + general.item_bonus(&"guard_armor") * ARMOR_DEFENSE
	var weapon: Item = general.items.get(&"weapon")
	if weapon != null:
		var points := weapon.main_bonus()
		guard.attack_mult += WEAPON_ATTACK.get(weapon.weapon_type, 0.0) * points
		guard.charge_mult += WEAPON_CHARGE.get(weapon.weapon_type, 0.0) * points
		guard.defense_mult += WEAPON_DEFENSE.get(weapon.weapon_type, 0.0) * points
		guard.defense_pierce = WEAPON_PIERCE.get(weapon.weapon_type, 0.0) * points
	# The tree and passive on the bodyguard itself (M20e).
	if GeneralTree.has(general, GeneralTree.VALOR):
		guard.attack_mult += GeneralTree.VALOR_ATTACK
		guard.charge_mult += GeneralTree.VALOR_ATTACK
	var amount := GeneralPassive.value(general.passive, GeneralTree.rank(general, GeneralTree.PASSIVE),
			GeneralTree.passive_scale(general))
	match general.passive:
		GeneralPassive.UNSTOPPABLE:
			guard.charge_mult += amount
		GeneralPassive.UNYIELDING:
			guard.unbreakable = true
			guard.defense_mult += amount


## A deputy general in a battle another general leads (GDD §50a, M24a): their bodyguard joins, and
## their passive works on their own corps' units (the side-wide passives and the skill are the
## commander's).
func add_deputy(side: BattleSide, general: General, defending: bool = false) -> void:
	var amount := GeneralPassive.value(general.passive, GeneralTree.rank(general, GeneralTree.PASSIVE),
			GeneralTree.passive_scale(general))
	for unit in side.units:
		if unit.squad != null and unit.squad.general == general:
			_apply_passive(unit, general.passive, amount, general, defending)
	side.add_unit(guard_unit, guards_of(general))
	var guard: BattleSide.Unit = side.units.back()
	guard.deputy = general
	_strengthen_guard(guard, general)


## After a battle a deputy fought on `side`: their bodyguard broken or wiped out means they fell
## (death_chance, else wounded). Shaped like after_battle_of's result.
func after_deputy(general: General, record: BattleRecord, side: int) -> Dictionary:
	var guard: BattleSide.Unit = null
	for unit in record.sides[side].units:
		if unit.deputy == general:
			guard = unit
	if guard == null:
		return {"name": "", "fate": &"none", "xp": 0, "levels": 0}
	var fate := &"none"
	if guard.broken or guard.alive() == 0:
		if rng.randf() < death_chance(general, survival):
			dismiss(general)
			return {"name": general.name, "fate": &"dead", "xp": 0, "levels": 0}
		general.wounded_turns = wound_turns(general)
		fate = &"wounded"
	var xp := roundi(Experience.general_battle_xp(guard.kills, record.winner == side) * (1.0 + general.item_effect(&"general_xp")))
	var levels := general.gain_xp(xp)
	Loyalty.after_battle(general, record.winner == side, fate == &"wounded")
	changed.emit()
	return {"name": general.name, "fate": fate, "xp": xp, "levels": levels, "turns": general.wounded_turns}


## After a battle the commander led on `side`: if they fell, death_chance() they died (with the
## items they wore), otherwise they are wounded for WOUND_TURNS turns. A commander who lives gains
## battle XP (Experience.general_battle_xp, wounded or not; items may add more).
## Returns {"name", "fate": &"none" | &"dead" | &"wounded", "xp": int, "levels": int, "turns": wound turns}.
func after_battle(record: BattleRecord, side: int) -> Dictionary:
	return after_battle_of(home_leader(), record, side)


## after_battle for any general who led `side` (an army of the realm phase, M18f).
func after_battle_of(general: General, record: BattleRecord, side: int) -> Dictionary:
	var battle_side := record.sides[side]
	if battle_side.general_name.is_empty() or general == null:
		return {"name": "", "fate": &"none", "xp": 0, "levels": 0}
	record_battle(general, record, side)
	var fate := &"none"
	if battle_side.general_fallen:
		if rng.randf() < death_chance(general, survival):
			dismiss(general)
			return {"name": general.name, "fate": &"dead", "xp": 0, "levels": 0}
		general.wounded_turns = wound_turns(general)
		fate = &"wounded"
	var guard_kills := 0.0
	for unit in battle_side.units:
		if unit.is_general_guard:
			guard_kills += unit.kills
	var xp := roundi(Experience.general_battle_xp(guard_kills, record.winner == side) * (1.0 + general.item_effect(&"general_xp")))
	var levels := general.gain_xp(xp)
	Loyalty.after_battle(general, record.winner == side, fate == &"wounded")
	changed.emit()
	return {"name": general.name, "fate": fate, "xp": xp, "levels": levels, "turns": general.wounded_turns}


## Adds the battle to `general`'s record (GDD §41): led, won, and the soldiers the other side lost.
static func record_battle(general: General, record: BattleRecord, side: int) -> void:
	general.battles_led += 1
	if record.winner == side:
		general.battles_won += 1
	general.kills += GameStats.soldiers_down(record, 1 - side)


## The chance a fallen commander dies: less with armor and survival items, and `extra` less
## (the kingdom's Y quán, KingdomState.building_effect(&"commander_survival")); Phúc tướng cuts
## what is left by its share (M20e).
static func death_chance(general: General, extra: float = 0.0) -> float:
	if ItemSet.cannot_die(general):
		return 0.0
	var chance := DEATH_CHANCE - general.item_bonus(&"guard_armor") * ARMOR_SURVIVAL - general.item_effect(&"survival") - extra
	if general.passive == GeneralPassive.LUCKY:
		chance *= 1.0 - minf(MAX_LUCK, GeneralPassive.value(general.passive,
				GeneralTree.rank(general, GeneralTree.PASSIVE), GeneralTree.passive_scale(general)))
	return maxf(MIN_DEATH_CHANCE, chance)


## Turns a fallen commander who lives stays wounded (Phúc tướng: fewer).
static func wound_turns(general: General) -> int:
	if general.passive != GeneralPassive.LUCKY:
		return WOUND_TURNS
	var r := clampi(GeneralTree.rank(general, GeneralTree.PASSIVE), 1, 3) - 1
	var cut := GeneralPassive.LUCKY_WOUND_CUT[r] * roundi(GeneralTree.passive_scale(general))
	return maxi(1, WOUND_TURNS - cut)


## A lost duel on an expedition: true when they die (Expedition takes them off the roster later).
func kill_in_duel(general: General) -> bool:
	return not ItemSet.cannot_die(general) or kill(general) == &"dead"


## A general an event or a lost duel would have killed: Võ Thánh (ItemSet) saves them, wounded.
## Returns the fate; the dead leave the roster.
func kill(general: General) -> StringName:
	if not ItemSet.cannot_die(general):
		dismiss(general)
		return &"dead"
	general.wounded_turns = wound_turns(general)
	Loyalty.change(general, Loyalty.WOUNDED)
	changed.emit()
	return &"wounded"


# --- Save (GDD §10.1) ---------------------------------------------------------------------

func to_save() -> Dictionary:
	var saved: Array = []
	for general in generals:
		saved.append(general.to_save())
	var waiting: Array = []
	for officer in candidates:
		waiting.append(officer.to_save())
	return {"generals": saved, "commander": generals.find(commander), "candidates": waiting,
			"candidates_turn": candidates_turn}


func load_save(data: Dictionary) -> void:
	generals.clear()
	for entry: Dictionary in data.generals:
		generals.append(General.from_save(entry))
	var index := int(data.commander)
	commander = generals[index] if index >= 0 and index < generals.size() else null
	candidates.clear()
	for entry: Dictionary in data.candidates:
		if entry.get("kind", "") == "advisor":
			candidates.append(Advisor.from_save(entry))
		else:
			candidates.append(General.from_save(entry))
	candidates_turn = int(data.candidates_turn)
	changed.emit()

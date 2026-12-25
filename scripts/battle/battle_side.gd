class_name BattleSide
extends RefCounted
## One army in a battle: a list of battle units, one per squad.


## Unit.move_to when the unit is not moving between rows.
const NO_ROW := -1


class Unit:
	extends RefCounted
	var data: UnitData
	## Formation row right now: data.row, until musketeers march to the front after their volley
	## (UnitData.melee_after_volley, M13).
	var row: UnitData.Row
	## The kingdom squad this unit came from, or null (bandits, test armies).
	var squad: Army.Squad
	## The clan that lent this unit to the side (an ally of the kingdom, or a friend helping the
	## defending clan), or null for the side's own army. Its losses come out of that clan's strength.
	var ally: ClanData
	## The commander's bodyguard (Generals.lead): when it breaks or dies, the general falls.
	var is_general_guard := false
	## A deputy general's bodyguard (GDD §50a, M24a): that general (a General), else null. Its fall
	## wounds the deputy but not the side's commander.
	var deputy: Officer
	## Battle multipliers (1.0 = unit data as is), raised by the commander (Generals.lead).
	var attack_mult := 1.0
	var charge_mult := 1.0
	var defense_mult := 1.0
	var range_mult := 1.0
	## Share of the target's melee defense this unit's blows ignore (a mace, M12e).
	var defense_pierce := 0.0
	## The squad's experience level (Experience.squad_level) and its flat stat bonuses: melee
	## attack (range attack for ranged units), melee defense; morale is added directly.
	var level := 0
	var attack_bonus := 0
	var defense_bonus := 0
	var range_bonus := 0
	var start_soldiers: int
	## Fractional while casualties accumulate; alive() rounds up.
	var soldiers: float
	var morale: float
	var broken := false
	var has_charged := false
	var has_fired := false
	var next_volley_at := 0.0
	## Arrow volleys shot so far (UnitData.charge_after_volleys, M16f).
	var volleys := 0
	## Enemy soldiers this unit has taken down, and the same split by how (M21a): &"melee",
	## &"ranged", &"charge" (BattleSimulator.KILL_KINDS).
	var kills := 0.0
	var kills_by: Dictionary[StringName, float] = {&"melee": 0.0, &"ranged": 0.0, &"charge": 0.0}
	## How many 25% casualty steps have already cost morale.
	var morale_steps := 0
	## M20c (GDD §45c): morale at the start of the battle (what resting brings it back to), the
	## battle time it last fought in melee, the row it is moving to (NO_ROW = not moving) and when
	## it gets there, and its flank ride: when it reaches the enemy's rear (-1 = not flanking).
	var start_morale := 0.0
	var last_melee := -INF
	var move_to := NO_ROW
	var move_done := 0.0
	var flank_at := -1.0
	var has_flanked := false
	var flank_charged := false
	## General skills (M20d): Kiên thủ keeps morale until hold_until; Hoành tảo strikes every
	## front-row enemy in full until sweep_until; Đột kích adds skill_charge to the next charge.
	var hold_until := -1.0
	var sweep_until := -1.0
	var skill_charge := 0.0
	## M20e passives: Bất khuất keeps the bodyguard from breaking (it falls only when nobody is left);
	## Bách bộ xuyên dương adds this share of armor pierce to its shots.
	var unbreakable := false
	var pierce_bonus := 0.0
	## Veteran traits (UnitTraits, M27b).
	var charge_flat := 0.0
	var charge_resist_bonus := 0.0
	var cavalry_bonus := 0.0
	var rout_morale := 0.0
	var rout_front_morale := 0.0
	var steady := false
	var ranged_cut := 0.0
	var fire_immune := false
	var flank_cut := 0.0
	var flank_shock := 0.0
	var charge_morale := 0.0
	var shot_mult := 1.0
	var reload_cut := 0.0
	var opening_volley := false
	var weatherproof := false
	var shot_morale := 0.0
	## Gun volleys left and when the next may fire (a second one with Tinh binh).
	var gun_shots := 1
	var next_gun_at := 0.0
	var extra_volleys := 0
	var unblockable := false
	var stay_back := false
	## Cannot break before this battle time (Kim cương).
	var unbreakable_until := 0.0

	func _init(p_data: UnitData, count: int, p_squad: Army.Squad) -> void:
		data = p_data
		row = p_data.row
		squad = p_squad
		# M20c: the squad's own place in the line, as the player last set it.
		if squad != null and squad.row >= 0:
			row = squad.row as UnitData.Row
		start_soldiers = count
		soldiers = count
		morale = p_data.morale
		if squad != null:
			# M27b: the general's corps honors, then the squad's veteran traits.
			drill(squad.level(), Honors.level(squad.leader()))
			UnitTraits.apply(self, squad)

	## Experience level (0..2) and its general's honor level (0..3): a squad of ours, or the soldiers of a
	## nation's army (RealmWar.drill, M30b).
	func drill(p_level: int, honor: int) -> void:
		level = p_level
		var bonus := level * Experience.SQUAD_LEVEL_BONUS
		if data.is_ranged():
			range_bonus += bonus
		if not data.is_ranged() or data.fights_in_melee_later():
			attack_bonus += bonus
		defense_bonus += bonus
		morale += bonus + Honors.MORALE[honor]
		if honor >= Honors.WINS.size():
			attack_bonus += Honors.TOP_BONUS
			defense_bonus += Honors.TOP_BONUS
			if data.is_ranged():
				range_bonus += Honors.TOP_BONUS

	func melee_attack() -> float:
		return (data.melee_attack + attack_bonus) * attack_mult

	func melee_defense() -> float:
		return (data.melee_defense + defense_bonus) * defense_mult

	func range_attack() -> float:
		return (data.range_attack + range_bonus) * range_mult

	func alive() -> int:
		return ceili(soldiers - 0.0001) if soldiers > 0.0 else 0

	func lost() -> int:
		return start_soldiers - alive()

	## Still fighting: has soldiers and has not broken.
	func is_active() -> bool:
		return not broken and alive() > 0

	## Riding round to the enemy's rear or fighting there (M20c): out of its own line.
	func is_flanking() -> bool:
		return flank_at >= 0.0

	func is_moving() -> bool:
		return move_to != NO_ROW

	## The row it stands in or is heading for (for drawing).
	func shown_row() -> int:
		return move_to if is_moving() else row

	## A ranged unit that has left its row for melee: musketeers after their volley, horse
	## archers after their last volley.
	func has_closed_in() -> bool:
		if data.melee_after_volley:
			return has_fired and gun_shots <= 0
		return not stay_back and data.charge_after_volleys > 0 \
				and volleys >= data.charge_after_volleys + extra_volleys

	## Keeps its morale when its general falls and against the enemy's stratagems (Tĩnh tâm, Kiên
	## giáp).
	func is_steadfast() -> bool:
		return data.steadfast or steady


var display_name: String
## Clothing color of the side's own soldiers in battle (the player's color, a clan's banner color,
## bandit brown). Lent units wear their clan's color instead (Unit.ally).
var color := Color(0.6, 0.6, 0.6)
var units: Array[Unit] = []
## The commander leading this side, or "" (Generals.lead), and how they look (their sprite; their
## stars pick its tier and the 5–6★ aura, M16g).
var general_name := ""
var general_look: OfficerLook
## The general in person, for the portrait (M22c).
var general_officer: General
var general_stars := 1
## Set by the simulator when the commander's bodyguard broke or died.
var general_fallen := false
## The commander's weapon type (Item.WEAPON_TYPES; &"" = a plain sword), for their sprite.
var general_weapon: StringName = &""
## The commander's battle skill (GeneralSkill, &"" = none), its strength, and whether it is used
## up (M20d): skill_uses times a battle (Vô song: 2), skill_count so far.
var skill: StringName = &""
var skill_power := 0.0
var skill_used := false
var skill_uses := 1
var skill_count := 0
## The commander's tree and passive (GDD §46.3, M20e), applied by the simulator: morale for the
## whole army each time the skill is used (Khích tướng); morale the enemy loses on the first tick
## (Uy chấn); extra flank charge (Phá trận); resting faster (Hồi khí); seconds off the row-swap
## cooldown and the time a swap takes (Điều binh, Thần hành); share of the general-fallen morale
## loss taken (Trấn quân); seconds off the flank ride (Thần tốc).
var skill_morale := 0.0
var enemy_morale_drop := 0.0
var flank_charge_bonus := 0.0
var rest_mult := 1.0
var swap_cooldown_cut := 0.0
var swap_time := 2.0
var fall_loss_mult := 1.0
var flank_time_cut := 0.0
## M27f, ItemSet: morale every unit regains each STEADY_INTERVAL (Trấn Thủ); periodic stratagems
## that fail and may be tried once more (Quỷ Mưu).
var steady_morale := 0.0
var stratagem_retries := 0
## The military advisor behind this side, or "" (Advisors.assist): their Mưu lược and the
## stratagems the simulator rolls at the start of the battle.
var advisor_name := ""
var advisor_look: OfficerLook
var advisor_officer: Advisor
var advisor_stars := 1
var strategy := 0.0
## Extra stratagem chance from the advisor's items (M12e).
var stratagem_bonus := 0.0
var stratagems: Array[StratagemData] = []
## Set by Advisors.assist_officer (M20f): the chance of each periodic stratagem per try, how many
## times a periodic / situational stratagem may be used, situational and Hỏa công power (share
## added), and Liên hoàn kế's chance.
var periodic_chance := 0.0
var periodic_uses := 1
var situation_uses := 1
var situation_power := 0.0
var fire_power := 0.0
var linked_chance := 0.0
## Stratagem id -> times used this battle (BattleSimulator).
var stratagem_used: Dictionary[StringName, int] = {}
## Enemy soldiers this side's stratagems took down (M21a, the battle report).
var stratagem_kills := 0.0


func _init(p_display_name: String) -> void:
	display_name = p_display_name


## Adds a unit; counts of 0 or less are ignored.
func add_unit(data: UnitData, soldiers: int, squad: Army.Squad = null, ally: ClanData = null) -> void:
	if soldiers > 0:
		var unit := Unit.new(data, soldiers, squad)
		unit.ally = ally
		units.append(unit)


func active_units() -> Array[Unit]:
	return units.filter(func(u: Unit) -> bool: return u.is_active())


func alive_total() -> int:
	var total := 0
	for unit in units:
		total += unit.alive()
	return total


func start_total() -> int:
	var total := 0
	for unit in units:
		total += unit.start_soldiers
	return total


func fraction_alive() -> float:
	var start := start_total()
	return float(alive_total()) / start if start > 0 else 0.0


## The front-most row that still has active units, or -1 when none.
func front_row() -> int:
	# Called many times a tick: no filtered array (M19b, eight nations fight more battles).
	var best := -1
	for unit in units:
		if unit.is_active() and unit.flank_at < 0.0 and (best == -1 or unit.row < best):
			best = unit.row
	return best


## The rearmost row still holding active units (flankers aside): where a flank ride strikes (M20c).
func rear_row() -> int:
	var worst := -1
	for unit in units:
		if unit.is_active() and unit.flank_at < 0.0 and unit.row > worst:
			worst = unit.row
	return worst


## A rough strength for AI decisions (M20a): every active unit's soldiers × its attack, defense
## and range (with the commander's bonuses) × its hit points.
func power() -> float:
	var total := 0.0
	for unit in units:
		if unit.is_active():
			total += unit.alive() * (unit.melee_attack() + unit.melee_defense() + unit.range_attack()) * unit.data.hit_points
	return total


func has_active() -> bool:
	for unit in units:
		if unit.is_active():
			return true
	return false

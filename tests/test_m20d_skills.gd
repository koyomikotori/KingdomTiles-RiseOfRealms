extends "res://tests/test_suite.gd"
## M20d (GDD §45d): one battle skill per general, by weapon; might / command raise it.


func _unit(id: StringName, row: UnitData.Row, attack := 5, defense := 5, morale := 50) -> UnitData:
	var unit := UnitData.new()
	unit.unit_id = id
	unit.display_name = String(id)
	unit.row = row
	unit.attack_kind = UnitData.AttackKind.MELEE
	unit.melee_attack = attack
	unit.melee_defense = defense
	unit.morale = morale
	unit.reload_time = 5.0
	return unit


## A side with a front unit and a bodyguard (also in front) carrying `skill`.
func _side(skill: StringName, amount: float, guard_attack := 5) -> BattleSide:
	var side := BattleSide.new("test")
	side.add_unit(_unit(&"front", UnitData.Row.FRONT), 100)
	side.add_unit(_unit(&"guard", UnitData.Row.FRONT, guard_attack), 20)
	side.units[1].is_general_guard = true
	side.general_name = "Tướng"
	side.skill = skill
	side.skill_power = amount
	return side


func _foes(count := 1, morale := 50) -> BattleSide:
	var side := BattleSide.new("foe")
	for i in count:
		side.add_unit(_unit(&"foe", UnitData.Row.FRONT, 5, 5, morale), 100)
	return side


func _run_until(simulator: BattleSimulator, seconds: float) -> void:
	while not simulator.finished and simulator.time < seconds - 0.0001:
		simulator.step()


func _weapon(type: StringName) -> Item:
	var item := Item.new()
	item.kind = &"general"
	item.slot = &"weapon"
	item.weapon_type = type
	return item


func test_the_weapon_picks_the_skill() -> void:
	var general := General.new()
	general.name = "Trần Văn A"
	check_eq(GeneralSkill.of(general, true), GeneralSkill.RALLY, "our general without a weapon rallies")
	general.items[&"weapon"] = _weapon(&"kiem")
	check_eq(GeneralSkill.of(general, true), GeneralSkill.HOLD, "a sword holds")
	general.items[&"weapon"] = _weapon(&"kich")
	check_eq(GeneralSkill.of(general, false), GeneralSkill.SWEEP, "an enemy's own weapon counts too")
	var enemy := General.new()
	enemy.name = "Lý Thường Kiệt"
	var first := GeneralSkill.of(enemy, false)
	check(first in GeneralSkill.BY_WEAPON.values(), "an enemy without items gets a skill")
	check_eq(GeneralSkill.of(enemy, false), first, "always the same one")
	var seen := {}
	for i in 40:
		var other := General.new()
		other.name = "Tướng %d" % i
		seen[GeneralSkill.of(other, false)] = true
	check(seen.size() >= 4, "enemies differ")


func test_might_and_command_raise_the_skill() -> void:
	check(GeneralSkill.power(GeneralSkill.BLOOD, 8, 1) > GeneralSkill.power(GeneralSkill.BLOOD, 2, 9), "Huyết chiến by might")
	check(GeneralSkill.power(GeneralSkill.HOLD, 1, 8) > GeneralSkill.power(GeneralSkill.HOLD, 9, 2), "Kiên thủ by command")
	check_eq(GeneralSkill.power(GeneralSkill.TERROR, 3, 5), 3.0, "Chấn nhiếp 2 + 0.2 × 5")
	for skill in GeneralSkill.NAMES:
		check(not GeneralSkill.describe(skill, GeneralSkill.power(skill, 5, 5)).is_empty(), "%s is described" % skill)


func test_a_skill_is_used_once_while_the_general_stands() -> void:
	var ours := _side(GeneralSkill.RALLY, 2.0)
	var simulator := BattleSimulator.new(ours, _foes(), 1)
	simulator.player_side = BattleRecord.ATTACKER
	check(not simulator.can_use_skill(BattleRecord.ATTACKER), "not before the battle starts")
	simulator.step()
	var morale := ours.units[0].morale
	check(simulator.use_skill(BattleRecord.ATTACKER), "used")
	check_eq(ours.units[0].morale, morale + 2.0, "Cổ vũ adds morale")
	check(not simulator.use_skill(BattleRecord.ATTACKER), "only once")
	check(simulator.record.events.any(func(e: Dictionary) -> bool: return e.type == &"skill"), "event recorded")
	var fallen := _side(GeneralSkill.RALLY, 2.0)
	var other := BattleSimulator.new(fallen, _foes(), 1)
	other.step()
	fallen.units[1].soldiers = 0
	check(not other.can_use_skill(BattleRecord.ATTACKER), "not once the bodyguard is gone")
	check(not BattleSimulator.new(_side(&"", 0.0), _foes(), 1).can_use_skill(BattleRecord.ATTACKER), "no skill, nothing to use")


func test_blood_raises_the_front_for_a_while() -> void:
	var ours := _side(GeneralSkill.BLOOD, 0.3)
	var simulator := BattleSimulator.new(ours, _foes(), 1)
	simulator.player_side = BattleRecord.ATTACKER
	simulator.step()
	var before := ours.units[0].attack_mult
	simulator.use_skill(BattleRecord.ATTACKER)
	check_eq(ours.units[0].attack_mult, before + 0.3, "front attack up")
	_run_until(simulator, GeneralSkill.BLOOD_TIME + 1.0)
	check(is_equal_approx(ours.units[0].attack_mult, before), "back to normal after %ds" % GeneralSkill.BLOOD_TIME)


func test_terror_shakes_the_enemy_front_but_not_the_steadfast() -> void:
	var foes := _foes(2)
	foes.units[1].data.steadfast = true
	var simulator := BattleSimulator.new(_side(GeneralSkill.TERROR, 3.0), foes, 1)
	simulator.step()
	var shaken := foes.units[0].morale
	var calm := foes.units[1].morale
	simulator.use_skill(BattleRecord.ATTACKER)
	check_eq(foes.units[0].morale, shaken - 3.0, "front morale down")
	check_eq(foes.units[1].morale, calm, "Tĩnh tâm keeps theirs")


func test_hold_keeps_morale_through_losses() -> void:
	var ours := _side(GeneralSkill.HOLD, 0.3)
	var simulator := BattleSimulator.new(ours, _foes(), 1)
	simulator.player_side = BattleRecord.ATTACKER
	simulator.step()
	simulator.use_skill(BattleRecord.ATTACKER)
	var morale := ours.units[0].morale
	ours.units[0].soldiers = 40.0
	simulator.step()
	check_eq(ours.units[0].morale, morale, "no morale lost while holding")
	check(ours.units[0].defense_mult > 1.2, "defense up")


func test_sweep_strikes_every_front_enemy_in_full() -> void:
	var kills := []
	for skill in [&"", GeneralSkill.SWEEP]:
		var ours := _side(skill, 20.0, 12)
		var simulator := BattleSimulator.new(ours, _foes(3, 1000), 1)
		simulator.player_side = BattleRecord.ATTACKER
		simulator.step()
		simulator.use_skill(BattleRecord.ATTACKER)
		_run_until(simulator, 15.0)
		kills.append(ours.units[1].kills)
	check(kills[1] > kills[0] * 2.0, "the bodyguard kills far more sweeping (%.1f vs %.1f)" % [kills[1], kills[0]])


func test_charge_lets_the_riders_charge_again() -> void:
	var ours := _side(GeneralSkill.CHARGE, 0.5)
	var simulator := BattleSimulator.new(ours, _foes(), 1)
	simulator.player_side = BattleRecord.ATTACKER
	_run_until(simulator, BattleSimulator.CONTACT_TIME + 1.0)
	check(ours.units[1].has_charged, "the bodyguard charged at contact")
	simulator.use_skill(BattleRecord.ATTACKER)
	check(not ours.units[1].has_charged, "ready to charge again")
	check_eq(ours.units[1].skill_charge, 0.5, "with a stronger charge")
	simulator.step()
	check(ours.units[1].has_charged and ours.units[1].skill_charge == 0.0, "charged, bonus spent")


func test_the_ai_uses_skills_but_not_for_a_skipped_side() -> void:
	var simulator := BattleSimulator.new(_side(GeneralSkill.BLOOD, 0.3), _side(GeneralSkill.TERROR, 3.0), 1)
	simulator.skills_off = BattleRecord.DEFENDER
	_run_until(simulator, BattleSimulator.CONTACT_TIME + BattleSimulator.AI_SKILL_DELAY + 1.5)
	check(simulator.record.sides[BattleRecord.ATTACKER].skill_used, "the AI used its skill once engaged")
	check(not simulator.record.sides[BattleRecord.DEFENDER].skill_used, "the skipped side's general waits")


func test_generals_bring_their_skill_into_battle() -> void:
	var generals := Generals.new()
	var general := generals.generate(3)
	general.items[&"weapon"] = _weapon(&"dao")
	generals.add(general)
	var side := BattleSide.new("ours")
	generals.lead_officer(side, general)
	check_eq(side.skill, GeneralSkill.BLOOD, "our general's sword skill")
	check_eq(side.skill_power, GeneralSkill.power(GeneralSkill.BLOOD, general.total_might(), general.total_command()), "its power")
	var duel := Generals.duel_side(general, "duel", Color.WHITE)
	check_eq(duel.skill, &"", "no skills in a duel")
	check(OfficerWindow.skill_text(general).contains("Huyết chiến"), "the officer window names it")

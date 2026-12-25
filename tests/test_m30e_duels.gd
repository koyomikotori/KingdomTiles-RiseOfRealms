extends "res://tests/test_suite.gd"
## M30e (GDD §57): duels of two generals: the first pass, rage and arts, falling off the horse, the end,
## the record, and the duel screen from the stance to the last frame.


func _general(stars: int, seed_value: int = 1) -> General:
	var generals := Generals.new()
	generals.rng.seed = seed_value
	return generals.generate(stars)


func _duel(seed_value: int, ours: int = 3, foe: int = 3, our_side: int = BattleRecord.ATTACKER) -> Duel:
	return Duel.new(Generals.duel_side(_general(ours, 5), "Ta", Color.BLUE), Generals.duel_side(_general(foe, 9), "Địch", Color.RED),
			seed_value, our_side)


func test_each_move_beats_one_and_loses_to_one() -> void:
	for move in Duel.MOVES:
		check(Duel.BEATS[move] != move and Duel.BEATS[Duel.BEATS[move]] != move, "%s: no two beat each other" % move)
	check_eq([Duel.BEATS[Duel.ATTACK], Duel.BEATS[Duel.FEINT], Duel.BEATS[Duel.GUARD]], [Duel.FEINT, Duel.GUARD, Duel.ATTACK],
			"Công > Nhử > Thủ > Công")


func test_the_first_pass() -> void:
	for seed_value in 12:
		for move in Duel.MOVES:
			var duel := _duel(seed_value)
			var foe := duel.moves[Duel.FOE]
			var result := duel.choose(move)
			if move == foe:
				check_eq(result.winner, Duel.NOBODY, "The same move: nobody")
				check(duel.hp[0] < 1.0 and duel.hp[1] < 1.0 and duel.rage[0] == duel.rage[1], "Both hurt a little")
				continue
			var winner := Duel.OURS if Duel.BEATS[move] == foe else Duel.FOE
			check_eq(result.winner, winner, "%s against %s" % [move, foe])
			check(duel.hp[winner] == 1.0 and duel.hp[1 - winner] < 1.0, "Only the loser is hurt")
			check(duel.rage[winner] > duel.rage[1 - winner] and duel.rage[1 - winner] > 0.0, "Both angry, the winner more")
			check(duel.choose(move).is_empty(), "Chosen once")


func test_only_a_hit_costs_life() -> void:
	var seen := {}
	for seed_value in 30:
		var duel := _duel(seed_value)
		duel.choose(Duel.ATTACK)
		while not duel.is_over():
			var before := duel.hp.duplicate()
			var blow := duel.strike()
			seen[blow.result] = true
			check_eq(duel.hp[blow.by], before[blow.by], "The one who strikes is never hurt")
			check((duel.hp[1 - blow.by] < before[1 - blow.by]) == (blow.result == Duel.HIT), "Life goes with a hit, and only then")
	check_eq(seen.size(), 3, "Hits, blocks and dodges")


func test_a_rider_falls_off_before_dying() -> void:
	for seed_value in 60:
		var duel := _duel(seed_value)
		duel.choose()
		var falls := 0
		while not duel.is_over():
			var riding := duel.phase == Duel.Phase.MOUNTED
			var side := duel.eager()
			var blow := duel.skill(side) if side != Duel.NOBODY else duel.strike()
			if blow.unhorsed:
				falls += 1
				check(riding and duel.phase == Duel.Phase.FOOT, "From the horse to the ground")
				check(duel.hp[1 - blow.by] > 0.0 and duel.hp[1 - blow.by] < Duel.UNHORSE_AT, "Badly hurt, alive")
			check(not (riding and blow.over), "Nobody dies in the saddle")
		check_eq(falls, 1, "Once in every duel")
		check(duel.hp[1 - duel.winner] == 0.0 and duel.hp[duel.winner] > 0.0, "One is left standing")


func test_the_art_needs_full_rage_and_hits_hard() -> void:
	var duel := _duel(4)
	check(duel.skill(Duel.OURS).is_empty(), "Not in the stance")
	duel.choose(Duel.GUARD)
	duel.rage[Duel.OURS] = 99.0
	check(duel.skill(Duel.OURS).is_empty(), "Not before it is full")
	duel.rage[Duel.OURS] = 100.0
	var life := duel.hp[Duel.FOE]
	var blow := duel.skill(Duel.OURS)
	check(blow.result == Duel.HIT and life - duel.hp[Duel.FOE] > 0.1, "A great blow")
	check_eq(duel.rage[Duel.OURS], 0.0, "The rage is spent")


func test_the_pass_is_an_edge_and_strength_counts() -> void:
	var wins := {Duel.NOBODY: [0, 0], Duel.OURS: [0, 0], Duel.FOE: [0, 0]}
	var strong := 0
	for i in 900:
		var duel := Duel.new(Generals.duel_side(_general(3, 5), "a", Color.BLUE), Generals.duel_side(_general(3, 5), "b", Color.RED), i)
		duel.finish()
		wins[duel.pass_winner][0] += 1
		wins[duel.pass_winner][1] += int(duel.winner == Duel.OURS)
		if i < 300:
			var giant := _general(3, 5)
			giant.might += 30
			giant.command += 30
			var uneven := Duel.new(Generals.duel_side(giant, "a", Color.BLUE), Generals.duel_side(_general(3, 5), "b", Color.RED), i)
			uneven.finish()
			strong += int(uneven.winner == Duel.OURS)
	var ahead: float = wins[Duel.OURS][1] / float(wins[Duel.OURS][0])
	var behind: float = wins[Duel.FOE][1] / float(wins[Duel.FOE][0])
	check(ahead > 0.52 and ahead < 0.74, "Ahead after the pass: an edge (%.2f)" % ahead)
	check(behind > 0.26 and behind < 0.48, "Behind: still a chance (%.2f)" % behind)
	check(strong > 210, "The far stronger general mostly wins (%d of 300)" % strong)


func test_the_record_of_a_duel() -> void:
	for our_side in 2:
		var duel := _duel(7, 4, 2, our_side)
		duel.finish()
		var record := duel.to_record()
		check_eq(record.winner == our_side, duel.winner == Duel.OURS, "The winner on the right side")
		check_eq(record.sides[our_side].display_name, "Ta", "Ours where the report looks for us")
		check(record.sides[1 - record.winner].general_fallen and not record.sides[record.winner].general_fallen, "The loser fell")
		check_eq(record.sides[1 - record.winner].units[0].alive(), 0, "Nobody left")
		check(record.sides[record.winner].units[0].alive() > 0, "The winner stands")
	var first := _duel(11)
	var second := _duel(11)
	first.finish()
	second.finish()
	check_eq([first.winner, first.hp, first.blows], [second.winner, second.hp, second.blows], "Same seed, same duel")


func test_every_weapon_has_an_art_and_the_poses() -> void:
	for weapon: StringName in Item.WEAPON_TYPES + ([&""] as Array[StringName]):
		check(DuelScreen.ART_NAMES.has(weapon) and DuelScreen.ART_COLORS.has(weapon), "An art for '%s'" % weapon)
	for piece: StringName in [&"nom_chien", &"nom_thang", &"nom_bai", &"nom_tran"]:
		check(GameArt.duel(piece) != null, "%s" % piece)
	var sprite := GameArt.foot_sprite(null, &"dao", 3)
	check_eq(GameArt.rows_of(sprite), GameArt.GENERAL_STATES.size(), "The generals' own poses")
	check_eq(GameArt.rows_of(&"npc_fist"), GameArt.OFFICER_ROWS, "Not the sparring rivals'")


## The whole screen, played by hand frame by frame.
func test_the_screen_runs_to_the_end() -> void:
	var before := GameSettings.screen_shake()
	for weapon: StringName in Item.WEAPON_TYPES + ([&""] as Array[StringName]):
		var ours := Generals.duel_side(_general(3, 5), "Ta", Color.BLUE)
		var foe := Generals.duel_side(_general(3, 9), "Địch", Color.RED)
		ours.general_weapon = weapon
		foe.general_weapon = weapon
		var duel := Duel.new(ours, foe, 21)
		var screen := DuelScreen.new()
		screen.size = Vector2(1280, 720)
		var got: Array[BattleRecord] = []
		screen.finished.connect(func(record: BattleRecord) -> void: got.append(record))
		screen.start(duel)
		var chose := false
		var pressed := 0
		var seconds := 0.0
		var shown_low := false
		while got.is_empty() and seconds < 120.0:
			screen._process(0.03)
			seconds += 0.03
			if screen._choosing and not chose:
				chose = true
				screen._choice.chosen.emit(Duel.FEINT)
			if screen._art_button.visible:
				screen._art_button.pressed.emit()
				pressed += 1
				check(not screen._art_button.visible, "Pressed once")
			shown_low = shown_low or screen._bars.hp[0] < 1.0 or screen._bars.hp[1] < 1.0
		check(chose and duel.moves[Duel.OURS] == Duel.FEINT, "The player's move")
		check(got.size() == 1 and duel.is_over(), "'%s' ends (%.0f s, %d arts by hand)" % [weapon, seconds, pressed])
		check(seconds < 75.0, "In good time")
		check(shown_low and screen.stage.ink and screen.stage.stamps[1] > 0.0, "Life lost, then the end in ink")
		check(not screen.stage.fighters[0].mounted, "On foot at the end")
		screen.free()
	check_eq(GameSettings.screen_shake(), before, "Settings untouched")


func test_skipping_and_not_choosing() -> void:
	var duel := _duel(3)
	var screen := DuelScreen.new()
	screen.size = Vector2(1280, 720)
	var got: Array[BattleRecord] = []
	screen.finished.connect(func(record: BattleRecord) -> void: got.append(record))
	screen.start(duel)
	for i in 160:
		screen._process(0.03)
	check(duel.phase != Duel.Phase.STANCE and duel.moves[Duel.OURS] in Duel.MOVES, "The general chose alone after 3 seconds")
	screen.skip()
	screen.skip()
	check(got.size() == 1 and duel.is_over(), "Skipped: the result once")
	screen.free()

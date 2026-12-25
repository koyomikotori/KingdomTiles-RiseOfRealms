class_name DuelScreen
extends Control
## A duel of two generals (GDD §57, M30e) as the player sees it. The rules are Duel's; this leads the
## two fighters over the DuelStage: they take their stance (one choice in CHOICE_TIME seconds), ride at
## each other and past, turn, and then fight blow by blow. A full rage gives the player a button for
## the weapon's art (the general uses it alone after ART_WAIT). Under a third of the life a heavy blow
## unhorses; on foot they fight to the end, shown in black and white.

signal finished(record: BattleRecord)
signal _ticked

const CHOICE_TIME := 3.0
const ART_WAIT := 3.0
const START := 300.0
## Between the two when weapons meet: riding and on foot.
const RIDE_GAP := 165.0
const FOOT_GAP := 112.0
const BUTTON := Vector2(330, 60)
const END_WAIT := 6.0
const ART_NAMES: Dictionary[StringName, String] = {&"": "Phá Không Trảm", &"dao": "Thanh Long Trảm", &"kiem": "Phi Yến Liên Hoàn",
		&"thuong": "Bạch Xà Xuất Động", &"kich": "Cuồng Phong Tảo Diệp", &"chuy": "Khai Sơn Liệt Địa"}
const ART_COLORS: Dictionary[StringName, Color] = {&"": Color(0.75, 0.9, 1.0), &"dao": Color(0.35, 0.9, 0.62),
		&"kiem": Color(0.7, 0.85, 1.0), &"thuong": Color(1.0, 0.95, 0.8), &"kich": Color(0.75, 0.95, 0.85), &"chuy": Color(1.0, 0.7, 0.3)}
const BLOOD := Color(1.0, 0.42, 0.25)

var duel: Duel
var stage: DuelStage
var _bars: DuelBars
var _choice: DuelChoice
var _cut_in: SkillCutIn
var _art_button: Button
var _skip: Button
var _move: StringName
var _choosing := false
## The player asked for the art; it comes at the next break between blows.
var _wanted := false
var _art_age := 0.0
var _clock := 0.0
## Real seconds everything still stands still (a blow landing), and how fast it runs otherwise.
var _hold := 0.0
var _pace := 1.0
var _ending := false
## An art is under way: no button for the next one yet.
var _striking_art := false
var _done := false
var _steps := RandomNumberGenerator.new()


## `foe_crowd`: the unit whose men stand behind the foe.
func start(new_duel: Duel, foe_crowd: StringName = &"swordsman", dungeon: bool = false) -> void:
	duel = new_duel
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	stage = DuelStage.new()
	stage.terrain = duel.terrain
	stage.weather = duel.weather
	stage.dungeon = dungeon
	stage.setup(duel.sides, foe_crowd)
	_bars = DuelBars.new()
	_bars.setup(duel.sides)
	_cut_in = SkillCutIn.new()
	for layer: Control in [stage, _bars, _cut_in]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_choice = DuelChoice.new()
	_choice.visible = false
	add_child(_choice)
	_choice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE, 4)
	_choice.chosen.connect(_choose)
	_art_button = Button.new()
	_art_button.focus_mode = Control.FOCUS_NONE
	_art_button.custom_minimum_size = BUTTON
	_art_button.add_theme_font_size_override("font_size", 22)
	_art_button.text = Touch.keys("%s! (Space)" % _art_name(Duel.OURS))
	_art_button.visible = false
	_art_button.pressed.connect(_want_art)
	_art_button.draw.connect(_draw_art_time)
	add_child(_art_button)
	_art_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 34)
	_skip = Button.new()
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.text = "Bỏ qua"
	_skip.pressed.connect(skip)
	add_child(_skip)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	Sfx.music(&"battle")
	_play()


func _process(delta: float) -> void:
	if duel == null or _done:
		return
	stage.settle(delta)
	if _cut_in.is_playing():
		_art_button.visible = false
		_cut_in.advance(delta, 1.0)
		return
	if _choosing:
		_choice.left = maxf(0.0, _choice.left - delta / CHOICE_TIME)
	var ready := not _wanted and not _ending and not _striking_art and duel.can_use_skill(Duel.OURS)
	_art_age = _art_age + delta if ready else 0.0
	if ready and _art_age >= ART_WAIT:
		_want_art()
	_art_button.visible = ready and not _wanted
	if _art_button.visible:
		_art_button.modulate = Color.WHITE.lerp(Color(1.35, 1.2, 0.85), 0.5 + 0.5 * sin(_art_age * 9.0))
		_art_button.queue_redraw()
	_bars.advance(delta)
	if _hold > 0.0:
		_hold -= delta
		return
	stage.advance(delta * _pace)
	_clock += delta * _pace
	_ticked.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.is_echo():
		return
	if _choosing and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_KP_1, KEY_KP_2, KEY_KP_3]:
		_choose(Duel.MOVES[(event.keycode - (KEY_1 if event.keycode <= KEY_3 else KEY_KP_1))])
	elif event.keycode == KEY_SPACE and _art_button.visible:
		_want_art()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE] and _can_leave():
		_leave()
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _can_leave():
		_leave()


func _can_leave() -> bool:
	return _ending and stage.stamps[1] > 0.7


## The result at once, for who has seen enough.
func skip() -> void:
	if _done:
		return
	duel.finish()
	_leave()


func _leave() -> void:
	if _done:
		return
	_done = true
	finished.emit(duel.to_record())
	queue_free()


# --- The player's two calls ---------------------------------------------------------------

func _choose(move: StringName) -> void:
	if _choosing:
		_move = move
		_choosing = false
		Sfx.play(&"click")


func _want_art() -> void:
	if duel.can_use_skill(Duel.OURS):
		_wanted = true
		_art_button.visible = false


## The time left to press runs along the button's lower edge.
func _draw_art_time() -> void:
	var room := _art_button.size
	_art_button.draw_rect(Rect2(8, room.y - 9, (room.x - 16) * (1.0 - _art_age / ART_WAIT), 4), DuelChoice.GOLD)


func _art_name(side: int) -> String:
	return ART_NAMES.get(duel.sides[side].general_weapon, ART_NAMES[&""])


# --- The duel from start to end -----------------------------------------------------------

## Waits on the duel's own clock (it stops with the held frames and dies with the screen).
func _wait(seconds: float) -> void:
	var until := _clock + seconds
	while _clock < until:
		await _ticked


func _play() -> void:
	await _take_stance()
	await _first_charge()
	while not duel.is_over():
		var side := Duel.NOBODY
		if _wanted:
			side = Duel.OURS
		elif duel.can_use_skill(Duel.FOE):
			side = Duel.FOE
		var blow: Dictionary
		if side != Duel.NOBODY:
			blow = await _use_art(side)
		else:
			blow = await _exchange()
		if blow.unhorsed:
			await _unhorse(blow.by)
	await _end()


func _fighter(side: int) -> DuelStage.Fighter:
	return stage.fighters[side]


func _gap() -> float:
	return RIDE_GAP if _fighter(0).mounted else FOOT_GAP


## Shows the life and rage the rules have now.
func _show_state() -> void:
	for side in 2:
		_bars.hp[side] = duel.hp[side]
		_bars.rage[side] = duel.rage[side]


func _take_stance() -> void:
	stage.camera = Vector2(0.0, 1.6)
	Sfx.play(&"horn")
	for side in 2:
		stage.pose(_fighter(side), &"walk")
		stage.glide(_fighter(side), &"x", -_fighter(side).facing * START, 1.1, 0.6)
	stage.glide(stage, &"camera", Vector2(0.0, 1.22), 1.1, 0.6)
	await _wait(1.1)
	stage.pose(_fighter(Duel.OURS), &"stand")
	_bear(_fighter(Duel.FOE), duel.tell)
	_choice.left = 1.0
	_choice.visible = true
	_choosing = true
	while _choosing and _choice.left > 0.0:
		var foe := _fighter(Duel.FOE)
		match duel.tell:  # the bearing the player can read
			Duel.ATTACK:
				foe.sway = -absf(sin(_clock * 9.0)) * 16.0
			Duel.FEINT:
				foe.sway = sin(_clock * 4.0) * 26.0
			Duel.GUARD:
				foe.sway = 0.0
		await _ticked
	_choosing = false
	_choice.visible = false
	_fighter(Duel.FOE).sway = 0.0


func _bear(fighter: DuelStage.Fighter, move: StringName) -> void:
	match move:
		Duel.ATTACK:
			stage.pose(fighter, &"attack", 1)
		Duel.FEINT:
			stage.pose(fighter, &"attack", 0)
		Duel.GUARD:
			stage.pose(fighter, &"guard")


## They ride at each other, one blow falls as they pass, and both turn round.
func _first_charge() -> void:
	var before := duel.hp.duplicate()
	var result := duel.choose(_move)
	Sfx.play(&"charge")
	for side in 2:
		var fighter := _fighter(side)
		stage.pose(fighter, &"walk")
		stage.glide(fighter, &"x", -fighter.facing * _gap() * 0.5, 0.62, 2.2)
	stage.glide(stage, &"camera", Vector2(0.0, 1.6), 0.62, 2.0)
	stage.glide(stage, &"ground", 0.78, 0.8)
	for i in 6:
		await _wait(0.075)
		for side in 2:
			stage.burst(&"dust", Vector2(_fighter(side).x - _fighter(side).facing * 60.0, -6.0), 3, -_fighter(side).facing, 90.0)
	for side in 2:
		_bear(_fighter(side), duel.moves[side])
		if duel.moves[side] != Duel.GUARD:
			stage.pose(_fighter(side), &"attack", 1)
		stage.say(Duel.MOVE_NAMES[duel.moves[side]], _fighter(side), DuelChoice.COLORS[duel.moves[side]].lightened(0.45))
	await _wait(0.62 - 0.45)
	for side in 2:
		if duel.moves[side] != Duel.GUARD:
			stage.pose(_fighter(side), &"attack", 2)
	var middle := Vector2(0.0, -150.0)
	stage.add(DuelFx.make(&"star", middle, 0.3, 1.0, 1.7, DuelFx.WHITE))
	stage.burst(&"spark", middle, 26, 0.0, 620.0, Color(1.0, 0.85, 0.4))
	stage.white = 0.5
	stage.shake(11.0)
	for side in 2:
		if duel.hp[side] < before[side]:
			_fighter(side).flash = 1.0
	Sfx.play(&"clash_1")
	Sfx.play(&"hammer", -3.0)
	_hold = 0.2
	_show_state()
	await _wait(0.01)
	stage.cheering = result.winner
	for side in 2:
		var fighter := _fighter(side)
		stage.glide(fighter, &"x", fighter.facing * 340.0, 0.6, 0.6)
		if result.winner == 1 - side:
			stage.glide(fighter, &"tilt", -fighter.facing * 0.24, 0.12)
	stage.glide(stage, &"camera", Vector2(0.0, 1.25), 0.6, 0.5)
	await _wait(0.22)
	for side in 2:
		stage.pose(_fighter(side), &"walk")
		stage.glide(_fighter(side), &"tilt", 0.0, 0.3)
	await _wait(0.45)
	for side in 2:
		var fighter := _fighter(side)
		fighter.facing = -fighter.facing
		stage.pose(fighter, &"stand")
		stage.burst(&"dust", Vector2(fighter.x, -4.0), 6, 0.0, 120.0)
	await _wait(0.35)


## The attacker of the next blow comes within reach: riding round, past each other or straight in.
func _approach(by: int) -> void:
	var a := _fighter(by)
	var d := _fighter(1 - by)
	var apart := absf(a.x - d.x)
	var foot := not a.mounted
	if apart < _gap() * 1.5:
		if not foot and _steps.randi() % 2 == 0:  # through and round again, changing sides
			for fighter in [a, d]:
				stage.pose(fighter, &"walk")
				stage.glide(fighter, &"x", clampf(fighter.x + fighter.facing * (_gap() + 235.0), -520.0, 520.0), 0.5, 0.8)
			await _wait(0.5)
			for fighter in [a, d]:
				fighter.facing = -fighter.facing
		else:
			var back := 78.0 if foot else 165.0
			for fighter in [a, d]:
				if foot:
					stage.pose(fighter, &"guard")
					stage.glide(fighter, &"lift", 16.0, 0.09, 0.5)
				else:
					fighter.facing = -fighter.facing
					stage.pose(fighter, &"walk")
			for fighter in [a, d]:
				stage.glide(fighter, &"x", clampf(fighter.x + (fighter.facing if not foot else -fighter.facing) * back, -540.0, 540.0),
						0.2 if foot else 0.42, 0.6)
			await _wait(0.1)
			for fighter in [a, d]:
				stage.glide(fighter, &"lift", 0.0, 0.1, 2.0)
			await _wait(0.12 if foot else 0.36)
			if not foot:
				for fighter in [a, d]:
					fighter.facing = -fighter.facing
		await _wait(0.1 if foot else 0.12)
	# In again, meeting nearer the middle of the field.
	var middle := (a.x + d.x) * 0.5 * 0.35
	var ride := 0.17 if foot else clampf(absf(a.x - d.x) / 1100.0, 0.22, 0.5)
	for fighter in [a, d]:
		stage.pose(fighter, &"walk")
		stage.glide(fighter, &"x", middle - fighter.facing * _gap() * 0.5, ride, 1.5)
	stage.glide(stage, &"camera", Vector2(middle, 2.0 if foot else 1.6), ride)
	if not foot:
		stage.burst(&"dust", Vector2(a.x, -4.0), 5, -a.facing, 100.0)
	await _wait(ride)


## One blow of the fight: raised, swung, and what became of it the moment it arrives.
func _exchange() -> Dictionary:
	var blow := duel.strike()
	if blow.first:
		await _approach(blow.by)
	var a := _fighter(blow.by)
	var d := _fighter(1 - blow.by)
	var pace := 1.0 if a.mounted else 0.78
	var spot := a.x
	stage.pose(d, &"guard" if blow.result == Duel.BLOCK else &"stand")
	stage.pose(a, &"attack", 0)
	await _wait((0.15 if blow.heavy else 0.09) * pace)
	stage.pose(a, &"attack", 1)
	stage.glide(a, &"x", d.x - a.facing * _gap() * 0.86, 0.1 * pace, 2.0)
	if blow.heavy:
		stage.glide(a, &"lift", 22.0, 0.1 * pace, 0.5)
	if blow.result == Duel.DODGE:
		stage.ghost(d)
		stage.glide(d, &"x", d.x + a.facing * (74.0 if a.mounted else 58.0), 0.13 * pace, 0.5)
		if not d.mounted:
			stage.glide(d, &"lift", 26.0, 0.08, 0.5)
	await _wait(0.1 * pace)
	stage.pose(a, &"attack", 2)
	stage.glide(a, &"lift", 0.0, 0.05)
	var contact := Vector2(d.x - a.facing * 34.0, -150.0 if d.mounted else -88.0)
	match blow.result:
		Duel.HIT:
			d.flash = 1.0
			stage.cheering = blow.by
			stage.add(DuelFx.make(&"star", contact, 0.24, a.facing, 1.5 if blow.heavy else 1.0, Color(1.0, 0.9, 0.6)))
			stage.burst(&"spark", contact, 18 if blow.heavy else 10, a.facing, 560.0 if blow.heavy else 400.0, BLOOD)
			stage.glide(d, &"x", d.x + a.facing * (62.0 if blow.heavy else 24.0), 0.14, 0.4)
			stage.glide(d, &"tilt", a.facing * (0.2 if blow.heavy else 0.1), 0.05)
			stage.shake(10.0 if blow.heavy else 5.0)
			Sfx.play([&"clash_1", &"clash_2", &"clash_3"][duel.blows % 3], -3.0, 0.12)
			Sfx.play(&"hammer", -2.0 if blow.heavy else -8.0, 0.1)
			_hold = 0.14 if blow.heavy else 0.06
			_show_state()
		Duel.BLOCK:
			stage.burst(&"spark", contact - Vector2(a.facing * 14.0, 0), 14, 0.0, 480.0, Color(1.0, 0.92, 0.5))
			stage.add(DuelFx.make(&"star", contact - Vector2(a.facing * 14.0, 0), 0.16, a.facing, 0.7, DuelFx.WHITE))
			stage.glide(d, &"x", d.x + a.facing * 14.0, 0.1, 0.4)
			stage.glide(a, &"x", a.x - a.facing * 14.0, 0.1, 0.4)
			stage.shake(3.0)
			Sfx.play([&"clash_2", &"clash_3"][duel.blows % 2], 0.0, 0.18)
			_hold = 0.045
			_show_state()
		Duel.DODGE:
			stage.burst(&"dust", Vector2(d.x, -4.0), 5, a.facing, 110.0)
			Sfx.play(&"bow", -6.0, 0.2)
	await _wait(0.09 * pace)
	stage.pose(a, &"attack", 3)
	stage.glide(d, &"tilt", 0.0, 0.12)
	stage.glide(d, &"lift", 0.0, 0.08)
	if blow.over or blow.unhorsed:
		return blow
	await _wait((0.24 if blow.last else 0.07) * pace)
	stage.pose(d, &"stand")
	if not blow.last:  # stays on them for the next one
		stage.glide(d, &"x", clampf(d.x, spot - 260.0, spot + 260.0), 0.05)
	return blow


# --- The weapons' arts --------------------------------------------------------------------

func _use_art(side: int) -> Dictionary:
	_striking_art = true
	if side == Duel.OURS:
		_wanted = false
	var a := _fighter(side)
	var d := _fighter(1 - side)
	var weapon := duel.sides[side].general_weapon
	var color: Color = ART_COLORS.get(weapon, ART_COLORS[&""])
	# Room first: both step apart, the rage bursts out around the one who strikes.
	stage.pose(a, &"attack", 0)
	stage.pose(d, &"guard")
	var middle := clampf((a.x + d.x) * 0.5, -120.0, 120.0)
	for fighter in [a, d]:
		stage.glide(fighter, &"x", middle - fighter.facing * 270.0, 0.3, 0.5)
	stage.glide(stage, &"camera", Vector2(middle, 1.35), 0.3)
	stage.glide(stage, &"dim", 0.55, 0.3)
	stage.glide(a, &"glow", 1.0, 0.35)
	Sfx.play(&"stratagem")
	await _wait(0.36)
	_cut_in.show_words(duel.sides[side], side == Duel.OURS, _art_name(side))
	await _wait(0.12)
	stage.add(DuelFx.make(&"ring", Vector2(a.x, 0.0), 0.45, 1.0, 0.7, color))
	stage.shake(5.0)
	await _wait(0.28)
	var blow := duel.skill(side)
	match weapon:
		&"dao":
			await _art_wave(a, d, color)
		&"kiem":
			await _art_flurry(a, d, color)
		&"thuong":
			await _art_thrust(a, d, color)
		&"kich":
			await _art_whirl(a, d, color)
		&"chuy":
			await _art_quake(a, d)
		_:
			await _art_shock(a, d, color)
	_striking_art = false
	stage.cheering = side
	_show_state()
	stage.glide(a, &"glow", 0.0, 0.3)
	stage.glide(stage, &"dim", 0.0, 0.5)
	if blow.over or blow.unhorsed:
		return blow
	await _wait(0.5)
	stage.glide(d, &"tilt", 0.0, 0.2)
	for fighter in [a, d]:
		stage.pose(fighter, &"stand")
	# Whoever ended up behind the other turns round.
	a.facing = 1.0 if d.x > a.x else -1.0
	d.facing = -a.facing
	await _wait(0.3)
	return blow


## The art arrives: everything shakes, rocks fly, the ground opens.
func _slam(d: DuelStage.Fighter, way: float, push: float, power: float = 1.0) -> void:
	d.flash = 1.0
	stage.white = 0.85
	stage.shake(18.0 * power)
	stage.add(DuelFx.make(&"crack", Vector2(d.x, 4.0), 2.6, way, 1.5 * power))
	stage.add(DuelFx.make(&"ring", Vector2(d.x, 0.0), 0.5, way, power, Color(1.0, 0.92, 0.7)))
	stage.burst(&"rock", Vector2(d.x, -6.0), roundi(26 * power), 0.0, 980.0)
	stage.burst(&"dust", Vector2(d.x, -10.0), 24, 0.0, 300.0)
	stage.burst(&"spark", Vector2(d.x, -110.0), 20, way, 720.0, BLOOD)
	stage.glide(d, &"x", d.x + way * push, 0.3, 0.4)
	stage.glide(d, &"tilt", way * 0.28, 0.08)
	Sfx.play(&"cannon", -2.0)
	Sfx.play(&"demolish", -4.0)
	_hold = 0.17


## Đao: a green crescent tears a furrow through the ground.
func _art_wave(a: DuelStage.Fighter, d: DuelStage.Fighter, color: Color) -> void:
	stage.pose(a, &"attack", 1)
	stage.glide(a, &"lift", 46.0, 0.16, 0.5)
	await _wait(0.24)
	stage.pose(a, &"attack", 2)
	stage.glide(a, &"lift", 0.0, 0.07)
	await _wait(0.06)
	var far := absf(d.x - a.x) - 70.0
	var wave := DuelFx.make(&"wave", Vector2(a.x + a.facing * 60.0, 0.0), 0.42, a.facing, 1.0, color)
	wave.speed = Vector2(a.facing * far / 0.34, 0.0)
	stage.add(DuelFx.make(&"fissure", Vector2(a.x + a.facing * 60.0, 4.0), 2.4, a.facing, far))
	stage.add(wave)
	stage.shake(8.0)
	Sfx.play(&"clash_1")
	for i in 5:
		await _wait(0.066)
		stage.burst(&"rock", Vector2(a.x + a.facing * (60.0 + far * (i + 1) / 5.0), 0.0), 5, a.facing, 620.0)
	_slam(d, a.facing, 120.0)
	await _wait(0.1)
	stage.pose(a, &"attack", 3)


## Kiếm: gone past in a blink; the cuts open behind.
func _art_flurry(a: DuelStage.Fighter, d: DuelStage.Fighter, color: Color) -> void:
	stage.pose(a, &"attack", 1)
	await _wait(0.2)
	Sfx.play(&"bow")
	stage.pose(a, &"attack", 2)
	stage.glide(a, &"x", d.x + a.facing * 235.0, 0.13)
	stage.glide(stage, &"camera", Vector2(d.x + a.facing * 90.0, stage.camera.y), 0.25, 0.5)
	for i in 6:
		stage.ghost(a)
		await _wait(0.021)
	stage.pose(a, &"attack", 3)
	await _wait(0.3)
	for i in 7:
		var cut := DuelFx.make(&"slash", Vector2(d.x + randf_range(-26.0, 26.0), -118.0 + randf_range(-34.0, 34.0)), 0.36, 1.0,
				randf_range(0.8, 1.2), color)
		stage.add(cut)
		stage.burst(&"spark", cut.at, 5, 0.0, 420.0, color)
		d.flash = 0.7
		stage.shake(5.0)
		Sfx.play([&"clash_1", &"clash_2", &"clash_3"][i % 3], -4.0, 0.2)
		await _wait(0.07)
	await _wait(0.12)
	_slam(d, -a.facing, 60.0, 0.8)
	await _wait(0.1)


## Thương: a charge behind the point of the spear.
func _art_thrust(a: DuelStage.Fighter, d: DuelStage.Fighter, color: Color) -> void:
	stage.pose(a, &"attack", 1)
	stage.glide(a, &"x", a.x - a.facing * 90.0, 0.24, 0.5)
	await _wait(0.3)
	Sfx.play(&"charge")
	stage.pose(a, &"attack", 2)
	stage.glide(a, &"x", d.x - a.facing * _gap() * 0.62, 0.24, 1.7)
	for i in 8:
		stage.ghost(a)
		stage.add(DuelFx.make(&"cone", Vector2(a.x + a.facing * 130.0, -112.0), 0.07, a.facing, 1.0, color))
		stage.burst(&"dust", Vector2(a.x, -6.0), 4, -a.facing, 200.0)
		await _wait(0.03)
	_slam(d, a.facing, 230.0)
	stage.glide(a, &"x", a.x + a.facing * 90.0, 0.25, 0.4)
	await _wait(0.1)


## Kích: a whirlwind picks the enemy up and throws them down.
func _art_whirl(a: DuelStage.Fighter, d: DuelStage.Fighter, color: Color) -> void:
	stage.pose(a, &"walk")
	stage.glide(a, &"x", d.x - a.facing * _gap(), 0.22, 1.5)
	await _wait(0.22)
	stage.add(DuelFx.make(&"whirl", Vector2(d.x, 0.0), 1.0, a.facing, 1.0, color))
	stage.glide(d, &"lift", 170.0, 0.6, 0.6)
	for i in 8:
		stage.pose(a, &"attack", i % 4)
		stage.shake(4.0)
		stage.burst(&"rock", Vector2(d.x, 0.0), 3, 0.0, 700.0)
		stage.burst(&"dust", Vector2(d.x, -30.0), 4, 0.0, 260.0)
		d.flash = 0.5
		d.tilt = sin(i * 1.4) * 0.3
		Sfx.play(&"clash_%d" % (i % 3 + 1), -7.0, 0.2)
		await _wait(0.08)
	stage.pose(a, &"attack", 2)
	stage.glide(d, &"lift", 0.0, 0.1, 2.5)
	await _wait(0.1)
	_slam(d, a.facing, 70.0, 1.1)
	await _wait(0.1)


## Chùy: a leap, and the ground breaks where the mace lands.
func _art_quake(a: DuelStage.Fighter, d: DuelStage.Fighter) -> void:
	stage.pose(a, &"attack", 0)
	stage.glide(a, &"lift", 250.0, 0.34, 0.5)
	stage.glide(a, &"x", d.x - a.facing * _gap() * 0.7, 0.5)
	stage.burst(&"dust", Vector2(a.x, -4.0), 12, 0.0, 240.0)
	await _wait(0.36)
	stage.pose(a, &"attack", 1)
	await _wait(0.1)
	stage.glide(a, &"lift", 0.0, 0.1, 2.5)
	await _wait(0.1)
	stage.pose(a, &"attack", 2)
	stage.add(DuelFx.make(&"crack", Vector2(a.x + a.facing * 70.0, 6.0), 2.8, a.facing, 2.0))
	stage.glide(d, &"lift", 60.0, 0.12, 0.5)
	_slam(d, a.facing, 90.0, 1.3)
	await _wait(0.14)
	stage.glide(d, &"lift", 0.0, 0.12, 2.0)
	await _wait(0.12)


## A plain sword: the air itself is cut.
func _art_shock(a: DuelStage.Fighter, d: DuelStage.Fighter, color: Color) -> void:
	stage.pose(a, &"attack", 1)
	await _wait(0.22)
	stage.pose(a, &"attack", 2)
	for i in 3:
		stage.add(DuelFx.make(&"ring", Vector2(a.x + a.facing * (100.0 + i * 130.0), -70.0), 0.4, a.facing, 0.55 + i * 0.2, color))
		stage.shake(6.0)
		Sfx.play(&"clash_%d" % (i + 1), -4.0)
		await _wait(0.1)
	_slam(d, a.facing, 130.0, 0.9)
	await _wait(0.1)


# --- Down from the saddle -----------------------------------------------------------------

## The beaten rider is thrown off; the other jumps down after them.
func _unhorse(by: int) -> void:
	var a := _fighter(by)
	var d := _fighter(1 - by)
	var way := 1.0 if d.x > a.x else -1.0
	a.facing = way
	d.facing = -way
	stage.loose_horse(d, way)
	stage.pose(d, &"attack", 0)
	d.lift = 80.0
	d.flash = 1.0
	stage.glide(d, &"x", d.x + way * 190.0, 0.62)
	stage.glide(d, &"lift", 185.0, 0.26, 0.5)
	stage.glide(d, &"tilt", way * TAU * 0.75, 0.6)
	stage.glide(stage, &"camera", Vector2(d.x + way * 60.0, 1.6), 0.5)
	Sfx.play(&"near_horse")
	Sfx.play(&"general_fallen", -4.0)
	_pace = 0.6
	await _wait(0.26)
	stage.glide(d, &"lift", 0.0, 0.3, 2.0)
	await _wait(0.34)
	_pace = 1.0
	d.tilt = 0.0
	stage.pose(d, &"fall", 0)
	stage.shake(12.0)
	stage.burst(&"dust", Vector2(d.x, -6.0), 20, 0.0, 280.0)
	stage.burst(&"rock", Vector2(d.x, -4.0), 6, 0.0, 420.0)
	Sfx.play(&"demolish", -5.0)
	await _wait(0.45)
	stage.loose_horse(a, -way)
	stage.pose(a, &"attack", 1)
	a.lift = 80.0
	stage.glide(a, &"x", a.x + way * 80.0, 0.34)
	stage.glide(a, &"lift", 130.0, 0.14, 0.5)
	await _wait(0.15)
	stage.glide(a, &"lift", 0.0, 0.2, 2.0)
	await _wait(0.2)
	stage.pose(a, &"guard")
	stage.burst(&"dust", Vector2(a.x, -4.0), 10, 0.0, 180.0)
	Sfx.play(&"hammer", -7.0)
	await _wait(0.25)
	stage.pose(d, &"last", 0)
	await _wait(0.3)
	stage.pose(d, &"guard")
	await _wait(0.2)


# --- The end ------------------------------------------------------------------------------

func _end() -> void:
	_ending = true
	_skip.visible = false
	_pace = 0.35
	stage.white = 1.0
	stage.shake(16.0)
	await _wait(0.16)
	_pace = 1.0
	_bars.visible = false
	stage.begin_ink(duel.winner)
	stage.white = 1.0
	var a := _fighter(duel.winner)
	var d := _fighter(1 - duel.winner)
	await _wait(0.85)
	# One dash through each other.
	Sfx.play(&"clash_1", 2.0)
	for fighter in [a, d]:
		stage.pose(fighter, &"attack", 2)
		stage.glide(fighter, &"x", -fighter.x * 0.68, 0.1)
	for i in 5:
		stage.ghost(a)
		stage.ghost(d)
		await _wait(0.02)
	stage.ink_cut = stage.clock
	stage.shake(9.0)
	for fighter in [a, d]:
		stage.pose(fighter, &"attack", 3)
	_hold = 0.12
	await _wait(1.15)  # neither moves
	stage.pose(d, &"last", 0)
	Sfx.play(&"hammer", -6.0)
	stage.burst(&"spark", Vector2(d.x, -90.0), 26, d.facing, 520.0, DuelStage.VERMILION)
	await _wait(0.6)
	stage.glide(d, &"tilt", -d.facing * 0.8, 0.2, 2.0)
	await _wait(0.2)
	d.tilt = 0.0
	stage.pose(d, &"fall", 0)
	stage.burst(&"spark", Vector2(d.x, -10.0), 14, 0.0, 260.0, DuelStage.INK)
	stage.shake(8.0)
	Sfx.play(&"general_fallen")
	await _wait(0.45)
	stage.ink_crowd = true
	stage.pose(a, &"cheer")
	Sfx.sting(&"victory" if stage.ink_won else &"defeat")
	await _wait(0.3)
	for i in 2:  # one character after the other
		stage.stamps[i] = 0.0
		await _wait(DuelStage.STAMP_TIME)
		stage.shake(13.0)
		Sfx.play(&"cannon", -5.0, 0.0)
		await _wait(0.5)
	await _wait(END_WAIT - 1.0)
	_leave()

class_name BattleScreen
extends Control
## Full-screen battle (GDD §7.5): info | battlefield | info in a 10/80/10 split (the battlefield
## itself is 18/44/18), plus pause, speed, skip and retreat. Plays a BattleSimulator in real time
## and emits `finished` with the record once the result has been shown. Built in code.
## M20c (GDD §45c): the battle opens paused on a FormationPanel (when the player has two units or
## more to arrange); during it the player swaps rows (Q: Tiền ↔ Trung, W: Trung ↔ Hậu) and sends
## the cavalry round the enemy (E). Skipping hands the player's side to the AI.
## M25c (GDD §51c): in big battles a situation slows the battle down and a DecisionPanel offers two
## answers (keys 1 / 2); letting its time run out, skipping or the setting lets the machine answer.

signal finished(record: BattleRecord)

## Real seconds the result banner stays before `finished` is emitted.
const RESULT_DELAY := 2.4
## Real seconds the scroll about an order of ours stays open.
const DECREE_TIME := 1.2
## The music turns urgent once a side has less than this share of its soldiers still fighting (M22c).
const TENSE_SHARE := 0.4
## Terrain / weather icons in the top bar (M21b).
const FIELD_ICON_SIZE := 28
const FIELD_GAP := 24
## Battle seconds a stratagem message stays on screen.
const STRATAGEM_MESSAGE_TIME := 4.0
const STRATAGEM_COLOR := Color(1.0, 0.85, 0.35)
const BACKGROUND_COLOR := UiPalette.BACKDROP
const LOSS_COLOR := Color(1.0, 0.5, 0.45)

var _playback: BattlePlayback
## The battle side controlled by the player, drawn on the left.
var _player_side := BattleRecord.DEFENDER
## The field shown now: _field, or the wall in the first stage of a siege (M31b).
var _view: BattleView
var _field: BattleView
var _siege: SiegeView
## Everything over the field: cut-ins, scrolls, panels.
var _overlay: Control
## Real seconds left of the scene at the gate before a siege, and of the rush into the city.
var _intro := 0.0
var _rush := 0.0
var _cut_in: SkillCutIn
var _stratagem_cut_in: StratagemCutIn
var _tense := false
var _info_panels: Array[BattleInfoPanel] = []
var _time_label: Label
## Terrain and weather in the top bar.
var _field_row: Control
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _skip_button: Button
var _retreat_button: Button
var _decree: DecreeScroll
var _title := ""
var _result_timer := -1.0
## Stratagems used at the start of the battle (GDD §8, M11f), shown over the battlefield.
var _stratagem_label: Label
var _stratagem_timer := 0.0
## Real seconds between steel sounds while the lines fight (randomized a little).
const CLASH_INTERVAL := 0.28
var _clash_timer := 0.0
## M20c orders.
## The side panels and bars around the battlefield the formation panel stays clear of.
const FORMATION_AROUND := Vector2(272, 110)
var _formation: FormationPanel
var _order_buttons: Array[Button] = []
var _flank_button: Button
## The general's skill (M20d), hidden when the side has none.
var _skill_button: Button
const SWAP_ROWS: Array = [[UnitData.Row.FRONT, UnitData.Row.MIDDLE], [UnitData.Row.MIDDLE, UnitData.Row.BACK]]
## The side columns against a tenth of the screen: room for the longest unit names (M30i).
const INFO_SHARE := 1.2
const PAUSE_TEXT := "Tạm dừng (Space)"
const RESUME_TEXT := "Tiếp tục (Space)"
const RETREAT_TEXT := "Rút lui"
const RETREAT_AGAIN_TEXT := "Chắc chắn?"
const SWAP_TEXTS: Array[String] = ["Tiền ↔ Trung (Q)", "Trung ↔ Hậu (W)"]
const SWAP_KEYS: Array[Key] = [KEY_Q, KEY_W]
## The decision on screen (M25c), null when none.
var _decision: DecisionPanel


## `player_side` is the BattleRecord side the player commands; it is drawn on the left.
## `decisions`: a big battle where the player answers situations (M25c).
func start(simulator: BattleSimulator, player_side: int, title: String, decisions: bool = false) -> void:
	_playback = BattlePlayback.new(simulator)
	_player_side = player_side
	simulator.player_side = player_side
	if decisions:
		simulator.decision_side = player_side
		simulator.auto_decide = GameSettings.auto_decisions()
	theme = _dark_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)
	_title = title
	layout.add_child(_build_top_bar(title, simulator.record))
	layout.add_child(_build_middle(simulator))
	layout.add_child(_build_controls())
	_hold_button_widths(simulator)
	_select_speed(mini(GameSettings.battle_speed(), BattlePlayback.SPEEDS.size() - 1), false)
	Sfx.play(&"battle_start")
	if _siege != null:
		_playback.paused = true
		_pause_button.disabled = true
		_intro = SiegeView.INTRO_TIME
		_add_battle_line("Địch mở cổng nghênh chiến!" if simulator.record.siege.sally else "Địch đóng cổng cố thủ!")
		_stratagem_timer = SiegeView.INTRO_TIME
		return
	_begin_formation(simulator.record.sides[player_side])


## The gate has opened or shut (M31b): now the lines are arranged.
func _end_intro() -> void:
	_intro = 0.0
	_stratagem_label.text = ""
	_stratagem_timer = 0.0
	_playback.paused = false
	_pause_button.disabled = false
	if _playback.simulator.record.siege.sally:
		_enter_field()
	else:
		_siege.begin()
	_begin_formation(_playback.simulator.record.sides[_player_side])


## From the wall to the field or the city behind it.
func _enter_field() -> void:
	_rush = 0.0
	if _siege == null:
		return
	ScreenFade.cut()
	_siege.queue_free()
	_siege = null
	_view = _field
	_field.visible = true
	_field.settle()


## The first stage of a siege is on.
func _at_the_wall() -> bool:
	return _siege != null


## The pre-battle step: paused, the formation panel over the battlefield.
func _begin_formation(side: BattleSide) -> void:
	if FormationPanel.movable_units(side).size() < 2:
		return
	_playback.paused = true
	_formation = FormationPanel.new()
	_formation.siege = _at_the_wall()
	_formation.setup(side, get_viewport_rect().size - FORMATION_AROUND if is_inside_tree() else FormationPanel.MAX_SIZE)
	_formation.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_formation.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_formation.grow_vertical = Control.GROW_DIRECTION_BOTH
	_formation.changed.connect(func() -> void: _view.relayout())
	_formation.started.connect(_end_formation)
	_overlay.add_child(_formation)
	_pause_button.disabled = true


func _end_formation() -> void:
	if _formation == null:
		return
	_formation.apply_to_squads()
	_formation.queue_free()
	_formation = null
	_pause_button.disabled = false
	if not _playback.is_finished():
		_playback.paused = false


## A duel cannot be fled (M16e): the retreat button goes away.
func hide_retreat() -> void:
	_retreat_button.visible = false


func _process(delta: float) -> void:
	if _playback == null:
		return
	if _intro > 0.0:
		_intro -= delta
		_refresh_orders()
		_siege.play(delta)
		_shake_field(delta)
		if _intro <= 0.0:
			_end_intro()
		return
	if _rush > 0.0:
		if not _user_paused():
			_rush -= delta * sqrt(_playback.speed)
			_siege.play(delta * sqrt(_playback.speed))
		_shake_field(delta)
		if _rush <= 0.0:
			_enter_field()
		return
	# A general's skill holds the battle for a moment.
	var held := _cut_in.is_playing()
	_cut_in.advance(delta, _playback.speed)
	var events: Array[Dictionary] = []
	if not held:
		events = _playback.advance(delta)
	var battle_delta := 0.0 if _playback.paused or held else delta * _playback.pace()
	_view.update_view(battle_delta, events)
	_shake_field(delta)
	if _at_the_wall() and events.any(func(event: Dictionary) -> bool: return event.type == &"breached"):
		_rush = SiegeView.RUSH_TIME
		Sfx.play(&"demolish")
		Sfx.play(&"horn")
	if not _tense and not _playback.is_finished() and is_tense(_playback.simulator.record):
		_tense = true
		Sfx.music(&"battle_tense")
	_play_sounds(events, delta)
	_show_stratagems(events, battle_delta)
	_show_decision_lines(events)
	_show_weather(events)
	if is_instance_valid(_decision):
		_decision.advance(delta, _playback.paused or held)
	elif _playback.simulator.pending_decision != &"" and not _playback.is_finished():
		_show_decision(_playback.simulator.pending_decision)
	_refresh_orders()
	for panel in _info_panels:
		panel.refresh()
	var seconds := roundi(_playback.simulator.time)
	_time_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	if _playback.is_finished():
		if _result_timer < 0.0:
			_close_decision()
			_show_result()
		_result_timer -= delta
		if _result_timer <= 0.0:
			set_process(false)
			finished.emit(_playback.simulator.record)
			queue_free()


func _user_paused() -> bool:
	return _playback.paused


func _shake_field(delta: float) -> void:
	_view.position = _view.shake_offset(delta)
	_overlay.position = _view.position


## One side is close to breaking.
static func is_tense(record: BattleRecord) -> bool:
	for side in record.sides:
		var start := 0
		var fighting := 0
		for unit in side.units:
			start += unit.start_soldiers
			fighting += unit.alive() if unit.is_active() else 0
		if fighting < start * TENSE_SHARE:
			return true
	return false


## Sounds of the battle (M14a): one per simulator event, plus steel ringing now and then while the
## lines are in melee (CLASH_INTERVAL real seconds, faster at higher speeds).
func _play_sounds(events: Array[Dictionary], delta: float) -> void:
	for event in events:
		if event.side == BattleRecord.NO_SIDE:
			continue
		var side := _playback.simulator.record.sides[event.side]
		var unit: BattleSide.Unit = side.units[event.unit] if event.unit >= 0 and event.unit < side.units.size() else null
		match event.type:
			&"gun_volley":
				Sfx.play(&"cannon" if event.get("all_rows", false) else &"gun")
			&"arrow_volley":
				Sfx.play(&"crossbow" if unit != null and unit.data.armor_pierce > 0.0 else &"bow", -2.0)
			&"charge":
				Sfx.play(&"charge", -2.0)
			&"broken", &"retreat":
				Sfx.play(&"horn", -3.0)
			&"general_fallen":
				Sfx.play(&"general_fallen")
			&"stratagem":
				Sfx.play(&"stratagem")
			&"skill":
				Sfx.play(&"charge" if event.skill == GeneralSkill.CHARGE else &"horn", -2.0)
	if _playback.paused or _cut_in.is_playing() or _playback.is_finished() or not _playback.simulator.is_melee_started():
		return
	_clash_timer -= delta * sqrt(_playback.speed)
	if _clash_timer <= 0.0:
		_clash_timer = CLASH_INTERVAL * randf_range(0.6, 1.4)
		Sfx.play(StringName("clash_%d" % randi_range(1, 3)), -6.0, 0.12)


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_decision) and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_KP_1, KEY_KP_2]:
		_decision.answer(0 if event.keycode in [KEY_1, KEY_KP_1] else 1)
	elif event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if _intro > 0.0:
			_end_intro()
		elif _formation != null:
			_end_formation()
		else:
			_toggle_pause()
	elif event.pressed and not event.echo and _formation == null:
		for i in SWAP_KEYS.size():
			if event.keycode == SWAP_KEYS[i]:
				_order_swap(i)
		if event.keycode == KEY_E:
			_order_flank()
		if event.keycode == KEY_R:
			_order_skill()
	# The kingdom underneath must not react to keys while a battle is on screen.
	get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------

## The battle screen sits on dark wood (the info columns and bars around the battlefield): its
## labels are cream instead of the project theme's ink.
static func _dark_theme() -> Theme:
	var dark := Theme.new()
	dark.set_color("font_color", "Label", UiPalette.ON_WOOD)
	return dark


func _build_top_bar(title: String, record: BattleRecord) -> Control:
	var bar := _margin(HBoxContainer.new(), 8)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.get_child(0).add_child(title_label)
	_field_row = field_row(record, 20)
	bar.get_child(0).add_child(_field_row)
	_time_label = Label.new()
	_time_label.add_theme_font_size_override("font_size", 20)
	bar.get_child(0).add_child(_time_label)
	return bar


## The battle's terrain and weather as two icons with their names (M21b; no rules text).
static func field_row(record: BattleRecord, font_size: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var parts := [[BattleField.TERRAIN_ICONS[record.terrain], BattleField.TERRAIN_NAMES[record.terrain]],
			[BattleField.WEATHER_ICONS[record.weather], BattleField.WEATHER_NAMES[record.weather]]]
	if not record.siege.is_empty() and not record.siege.sally:
		parts[0] = [&"", "Thành trì cấp %d" % record.siege.level]
	for part in parts:
		var texture := GameArt.icon(part[0]) if part[0] != &"" else null
		if texture != null:
			var icon := TextureRect.new()
			icon.texture = texture
			icon.custom_minimum_size = Vector2(FIELD_ICON_SIZE, FIELD_ICON_SIZE)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(icon)
		var label := Label.new()
		label.text = part[1]
		label.add_theme_font_size_override("font_size", font_size)
		row.add_child(label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(FIELD_GAP, 0)
	row.add_child(spacer)
	return row


func _build_middle(simulator: BattleSimulator) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 0)
	var sides := [_player_side, 1 - _player_side]  # left, right
	for screen_side in 2:
		var panel := BattleInfoPanel.new()
		panel.setup(simulator.record.sides[sides[screen_side]], screen_side)
		_info_panels.append(panel)
	row.add_child(_info_column(_info_panels[0]))
	_view = BattleView.new()
	# In a plain holder: a container would put a shaken view back in place.
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_stretch_ratio = 8.0 / INFO_SHARE
	holder.clip_contents = true
	_view.clip_contents = true
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.setup(simulator, _player_side)
	holder.add_child(_view)
	_field = _view
	if not simulator.record.siege.is_empty():
		_siege = SiegeView.new()
		_siege.clip_contents = true
		_siege.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_siege.setup(simulator, _player_side)
		holder.add_child(_siege)
		_field.visible = false
		_view = _siege
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_overlay)
	row.add_child(holder)
	_cut_in = SkillCutIn.new()
	_cut_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_cut_in)
	_stratagem_cut_in = StratagemCutIn.new()
	_stratagem_cut_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_stratagem_cut_in)
	row.add_child(_info_column(_info_panels[1]))
	_stratagem_label = Label.new()
	_stratagem_label.add_theme_font_size_override("font_size", 24)
	_stratagem_label.add_theme_constant_override("outline_size", 8)
	_stratagem_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_stratagem_label.add_theme_color_override("font_color", STRATAGEM_COLOR)
	_stratagem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stratagem_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_stratagem_label.offset_top = 12
	_overlay.add_child(_stratagem_label)
	return row


## The cut-ins of skills and stratagems; the lines of text on the field fade after STRATAGEM_MESSAGE_TIME.
func _show_stratagems(events: Array[Dictionary], battle_delta: float) -> void:
	for event in events:
		if event.type == &"skill":
			_cut_in.show_skill(_playback.simulator.record.sides[event.side], event.side == _player_side)
			continue
		if event.type != &"stratagem":
			continue
		var side := _playback.simulator.record.sides[event.side]
		var stratagem_name := String(event.stratagem)
		for stratagem in side.stratagems:
			if stratagem.stratagem_id == event.stratagem:
				stratagem_name = stratagem.display_name
		_stratagem_cut_in.show_stratagem(side, event.side == _player_side, stratagem_name, event.get("chained", false))
	if _stratagem_timer > 0.0:
		_stratagem_timer -= battle_delta
		_stratagem_label.modulate.a = clampf(_stratagem_timer, 0.0, 1.0)
		if _stratagem_timer <= 0.0:
			_stratagem_label.text = ""


## The situation and its two answers over the battlefield (M25c); the battle slows down.
func _show_decision(situation: StringName) -> void:
	var record := _playback.simulator.record
	_decision = DecisionPanel.new()
	_decision.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_decision)
	_decision.setup(situation, record.sides[_player_side], record.sides[1 - _player_side])
	_decision.answered.connect(func(choice: int) -> void:
		if choice >= 0:
			_playback.simulator.decide(choice)
		else:
			_playback.simulator.decide_by_machine())
	Sfx.play(&"horn", -4.0)


func _close_decision() -> void:
	if is_instance_valid(_decision):
		_decision.queue_free()
	_decision = null


## Every answer of ours and whether it worked: a decree on the field for the player's own, a line of
## text for the machine's.
func _show_decision_lines(events: Array[Dictionary]) -> void:
	for event in events:
		if event.type == &"decision" and event.side == _player_side:
			var name := BattleDecision.choice_name(event.situation, event.choice)
			if not event.auto:
				_add_decree(name, "THÀNH CÔNG" if event.success else "THẤT BẠI", &"success" if event.success else &"failure",
						DECREE_TIME)
				Sfx.play(&"complete" if event.success else &"error", -2.0)
				continue
			_add_battle_line("%s thành công!" % name if event.get("success", true) else "%s thất bại, quân ta lúng túng!" % name)


## Only one scroll is open at a time; `hold` 0 = until the screen closes.
func _add_decree(title: String, word: String, seal: StringName, hold: float) -> void:
	if is_instance_valid(_decree):
		_decree.queue_free()
	_stratagem_cut_in.clear()
	_decree = DecreeScroll.new()
	_decree.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_decree)
	_decree.setup(title, word, seal, hold)


## The weather turned (M27c): a line over the field and the new icon in the top bar.
func _show_weather(events: Array[Dictionary]) -> void:
	for event in events:
		if event.type == &"weather":
			_add_battle_line(BattleField.CHANGE_LINES[event.weather])
			var row := field_row(_playback.simulator.record, 20)
			_field_row.add_sibling(row)
			_field_row.queue_free()
			_field_row = row


func _add_battle_line(line: String) -> void:
	_stratagem_label.text = line if _stratagem_label.text.is_empty() else _stratagem_label.text + "\n" + line
	_stratagem_timer = STRATAGEM_MESSAGE_TIME


## The info column scrolls, so a long army list never pushes the controls bar off screen.
func _info_column(panel: BattleInfoPanel) -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := _margin(panel, 6)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	return scroll


func _build_controls() -> Control:
	var bar := _margin(HBoxContainer.new(), 8)
	var row: HBoxContainer = bar.get_child(0)
	row.add_theme_constant_override("separation", 8)
	_pause_button = _button(Touch.keys(PAUSE_TEXT), _toggle_pause)
	row.add_child(_pause_button)
	for i in BattlePlayback.SPEEDS.size():
		var button := _button("x%d" % BattlePlayback.SPEEDS[i], _select_speed.bind(i))
		button.toggle_mode = true
		_speed_buttons.append(button)
		row.add_child(button)
	var gap := Control.new()
	gap.custom_minimum_size.x = 16
	row.add_child(gap)
	for i in SWAP_ROWS.size():
		var swap := _button(Touch.keys(SWAP_TEXTS[i]), _order_swap.bind(i))
		_order_buttons.append(swap)
		row.add_child(swap)
	_flank_button = _button(Touch.keys("Đánh vòng (E)"), _order_flank)
	row.add_child(_flank_button)
	_skill_button = _button("", _order_skill)
	row.add_child(_skill_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_skip_button = _button("Tới kết quả", _on_skip)
	row.add_child(_skip_button)
	_retreat_button = _button(RETREAT_TEXT, _on_retreat)
	_retreat_button.add_theme_color_override("font_color", LOSS_COLOR)
	row.add_child(_retreat_button)
	return bar


## Every button is as wide as the longest text it may show, so none pushes another (or the field)
## when it counts down or asks (M30i).
func _hold_button_widths(simulator: BattleSimulator) -> void:
	var skill := GeneralSkill.skill_name(simulator.skill_of(_player_side))
	var riders := simulator.record.sides[_player_side].units.size()
	_hold_width(_pause_button, [PAUSE_TEXT, RESUME_TEXT])
	for i in _order_buttons.size():
		_hold_width(_order_buttons[i], [SWAP_TEXTS[i], "%s (%ds)" % [Touch.strip_key_hint(SWAP_TEXTS[i]), 88]])
	_hold_width(_flank_button, ["Đánh vòng ×%d (E)" % (8 if riders < 10 else 88)])
	_hold_width(_skill_button, ["%s ×8 (R)" % skill])
	_hold_width(_retreat_button, [RETREAT_TEXT, RETREAT_AGAIN_TEXT])


static func _hold_width(button: Button, texts: Array[String]) -> void:
	var shown := button.text
	for text in texts:
		button.text = Touch.keys(text)
		button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, ceilf(button.get_minimum_size().x))
	button.text = shown


func _margin(child: Control, amount: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, amount)
	margin.add_child(child)
	return margin


func _button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 40)
	button.pressed.connect(on_pressed)
	return button


# --- Controls -----------------------------------------------------------------------------

func _toggle_pause() -> void:
	if _playback.is_finished():
		return
	_playback.paused = not _playback.paused
	_pause_button.text = Touch.keys(RESUME_TEXT if _playback.paused else PAUSE_TEXT)


## `remember`: keep it for the next battle (GameSettings, M18g).
func _select_speed(index: int, remember := true) -> void:
	_playback.speed = BattlePlayback.SPEEDS[index]
	if remember:
		GameSettings.set_battle_speed(index)
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == index)


func _order_swap(index: int) -> void:
	if _formation != null or _playback.is_finished():
		return
	var rows: Array = SWAP_ROWS[index]
	if _playback.simulator.swap_rows(_player_side, rows[0], rows[1]):
		Sfx.play(&"horn", -8.0)


func _order_flank() -> void:
	if _formation != null or _playback.is_finished():
		return
	if _playback.simulator.flank(_player_side) > 0:
		Sfx.play(&"charge", -4.0)


func _order_skill() -> void:
	if _formation != null or _playback.is_finished():
		return
	_playback.simulator.use_skill(_player_side)


## Cooldown and availability of the order buttons.
func _refresh_orders() -> void:
	var simulator := _playback.simulator
	var locked := _intro > 0.0 or _formation != null or _playback.is_finished()
	for button: Button in _order_buttons + [_flank_button]:
		button.visible = not _at_the_wall()
	var wait := simulator.swap_wait(_player_side)
	for i in _order_buttons.size():
		var button := _order_buttons[i]
		button.disabled = locked or not simulator.can_swap(_player_side)
		button.text = Touch.keys(SWAP_TEXTS[i]) if wait <= 0.0 else "%s (%ds)" % [Touch.strip_key_hint(SWAP_TEXTS[i]), ceili(wait)]
	var riders := simulator.flankers(_player_side).size()
	_flank_button.disabled = locked or riders == 0
	_flank_button.text = Touch.keys("Đánh vòng (E)") if riders == 0 else Touch.keys("Đánh vòng ×%d (E)" % riders)
	var skill := simulator.skill_of(_player_side)
	var side := simulator.record.sides[_player_side]
	_skill_button.visible = skill != &"" and not _at_the_wall()
	_skill_button.disabled = locked or not simulator.can_use_skill(_player_side)
	_skill_button.text = Touch.keys("%s (R)" % GeneralSkill.skill_name(skill))
	if side.skill_uses > 1 and side.skill_count > 0 and not side.skill_used:
		_skill_button.text = Touch.keys("%s ×%d (R)" % [GeneralSkill.skill_name(skill), side.skill_uses - side.skill_count])
	if side.skill_used:
		_skill_button.text = GeneralSkill.skill_name(skill)


func _on_skip() -> void:
	if _intro > 0.0:
		_end_intro()
	_end_formation()
	_close_decision()
	# The AI commands the player's side for the rest of the battle, but not its general's skill (M20d).
	_playback.simulator.skills_off = _player_side
	_playback.simulator.player_side = BattleRecord.NO_SIDE
	_playback.skip()
	_cut_in.clear()
	_stratagem_cut_in.clear()
	if _at_the_wall() and (_playback.simulator as SiegeSimulator).stage == SiegeSimulator.Stage.CITY:
		_enter_field()
	_view.snap_to_end()


## Retreat cannot be undone: the first click asks for confirmation.
func _on_retreat() -> void:
	if _playback.is_finished():
		return
	if _retreat_button.text == RETREAT_TEXT:
		_retreat_button.text = RETREAT_AGAIN_TEXT
		return
	_end_formation()
	_close_decision()
	_playback.simulator.decide_automatically()
	_playback.retreat(_player_side)


func _show_result() -> void:
	_result_timer = RESULT_DELAY
	for button in [_pause_button, _skip_button, _retreat_button]:
		button.disabled = true
	for button in _speed_buttons:
		button.disabled = true
	var record := _playback.simulator.record
	var won := record.winner == _player_side
	var word := "CHIẾN THẮNG" if won else "THẤT BẠI"
	if record.retreated_side == _player_side:
		word = "RÚT LUI"
	Sfx.sting(&"victory" if won and record.retreated_side != _player_side else &"defeat")
	_add_decree(_title, word, &"success" if won else &"failure", 0.0)

class_name BattleScreen
extends Control
## Full-screen battle (GDD §7.5): info | battlefield | info in a 10/80/10 split (the battlefield
## itself is 18/44/18), plus pause, speed, skip and retreat. Plays a BattleSimulator in real time
## and emits `finished` with the record once the result has been shown. Built in code.
## M20c (GDD §45c): the battle opens paused on a FormationPanel (when the player has two units or
## more to arrange); during it the player swaps rows (Q: Tiền ↔ Trung, W: Trung ↔ Hậu) and sends
## the cavalry round the enemy (E). Skipping hands the player's side to the AI.
## M25c (GDD §51c): in big battles the battle stops on a situation and a DecisionPanel offers two
## answers (keys 1 / 2); skipping or the setting lets the machine answer.

signal finished(record: BattleRecord)

## Real seconds the result banner stays before `finished` is emitted.
const RESULT_DELAY := 2.0
## The music turns urgent once a side has less than this share of its soldiers still fighting (M22c).
const TENSE_SHARE := 0.4
## Terrain / weather icons in the top bar (M21b).
const FIELD_ICON_SIZE := 28
const FIELD_GAP := 24
## Battle seconds a stratagem message stays on screen.
const STRATAGEM_MESSAGE_TIME := 4.0
const STRATAGEM_COLOR := Color(1.0, 0.85, 0.35)
const BACKGROUND_COLOR := UiPalette.BACKDROP
const WIN_COLOR := Color(0.55, 0.95, 0.55)
const LOSS_COLOR := Color(1.0, 0.5, 0.45)

var _playback: BattlePlayback
## The battle side controlled by the player, drawn on the left.
var _player_side := BattleRecord.DEFENDER
var _view: BattleView
var _cut_in: SkillCutIn
var _tense := false
var _info_panels: Array[BattleInfoPanel] = []
var _time_label: Label
## Terrain and weather in the top bar.
var _field_row: Control
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _skip_button: Button
var _retreat_button: Button
var _result_label: Label
var _result_timer := -1.0
## Stratagems used at the start of the battle (GDD §8, M11f), shown over the battlefield.
var _stratagem_label: Label
var _stratagem_timer := 0.0
## Real seconds between steel sounds while the lines fight (randomized a little).
const CLASH_INTERVAL := 0.28
var _clash_timer := 0.0
## M20c orders.
var _formation: FormationPanel
var _order_buttons: Array[Button] = []
var _flank_button: Button
## The general's skill (M20d), hidden when the side has none.
var _skill_button: Button
const SWAP_ROWS: Array = [[UnitData.Row.FRONT, UnitData.Row.MIDDLE], [UnitData.Row.MIDDLE, UnitData.Row.BACK]]
const SWAP_TEXTS: Array[String] = ["Tiền ↔ Trung (Q)", "Trung ↔ Hậu (W)"]
const SWAP_KEYS: Array[Key] = [KEY_Q, KEY_W]
## The decision on screen (M25c), null when none.
var _decision: PanelContainer
const DECISION_WIDTH := 620
const DECISION_COLOR := Color(1.0, 0.84, 0.35)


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
	layout.add_child(_build_top_bar(title, simulator.record))
	layout.add_child(_build_middle(simulator))
	layout.add_child(_build_controls())
	_select_speed(mini(GameSettings.battle_speed(), BattlePlayback.SPEEDS.size() - 1), false)
	Sfx.play(&"battle_start")
	_begin_formation(simulator.record.sides[player_side])


## The pre-battle step: paused, the formation panel over the battlefield.
func _begin_formation(side: BattleSide) -> void:
	if FormationPanel.movable_units(side).size() < 2:
		return
	_playback.paused = true
	_formation = FormationPanel.new()
	_formation.setup(side)
	_formation.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_formation.custom_minimum_size = Vector2(900, 0)
	_formation.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_formation.grow_vertical = Control.GROW_DIRECTION_BOTH
	_formation.changed.connect(func() -> void: _view.relayout())
	_formation.started.connect(_end_formation)
	_view.add_child(_formation)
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
	# A general's skill holds the battle for a moment.
	var held := _cut_in.is_playing()
	_cut_in.advance(delta, _playback.speed)
	var events: Array[Dictionary] = []
	if not held:
		events = _playback.advance(delta)
	var battle_delta := 0.0 if _playback.paused or held else delta * _playback.speed
	_view.update_view(battle_delta, events)
	_view.position = _view.shake_offset(delta)
	if not _tense and not _playback.is_finished() and is_tense(_playback.simulator.record):
		_tense = true
		Sfx.music(&"battle_tense")
	_play_sounds(events, delta)
	_show_stratagems(events, battle_delta)
	_show_decision_lines(events)
	_show_weather(events)
	if _decision == null and _playback.simulator.pending_decision != &"":
		_show_decision(_playback.simulator.pending_decision)
	_refresh_orders()
	for panel in _info_panels:
		panel.refresh()
	var seconds := roundi(_playback.simulator.time)
	_time_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	if _playback.is_finished():
		if _result_timer < 0.0:
			_show_result()
		_result_timer -= delta
		if _result_timer <= 0.0:
			set_process(false)
			finished.emit(_playback.simulator.record)
			queue_free()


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
	if _decision != null:
		if event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2, KEY_KP_1, KEY_KP_2]:
			_answer(0 if event.keycode in [KEY_1, KEY_KP_1] else 1)
		return
	if event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if _formation != null:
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
	for part in parts:
		var texture := GameArt.icon(part[0])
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
	holder.size_flags_stretch_ratio = 8.0
	holder.clip_contents = true
	_view.clip_contents = true
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.setup(simulator, _player_side)
	holder.add_child(_view)
	row.add_child(holder)
	_cut_in = SkillCutIn.new()
	_cut_in.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_cut_in)
	row.add_child(_info_column(_info_panels[1]))
	_result_label = Label.new()
	_result_label.add_theme_font_size_override("font_size", 48)
	_result_label.add_theme_constant_override("outline_size", 12)
	_result_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_label.visible = false
	_view.add_child(_result_label)
	_stratagem_label = Label.new()
	_stratagem_label.add_theme_font_size_override("font_size", 24)
	_stratagem_label.add_theme_constant_override("outline_size", 8)
	_stratagem_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_stratagem_label.add_theme_color_override("font_color", STRATAGEM_COLOR)
	_stratagem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stratagem_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_stratagem_label.offset_top = 12
	_view.add_child(_stratagem_label)
	return row


## Adds a line for each stratagem that worked; the lines fade after STRATAGEM_MESSAGE_TIME.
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
		if event.get("chained", false):
			_add_battle_line("Liên hoàn kế: tiếp ngay %s!" % stratagem_name)
		else:
			_add_battle_line("Mưu sĩ %s dùng %s!" % [side.advisor_name, stratagem_name])
	if _stratagem_timer > 0.0:
		_stratagem_timer -= battle_delta
		_stratagem_label.modulate.a = clampf(_stratagem_timer, 0.0, 1.0)
		if _stratagem_timer <= 0.0:
			_stratagem_label.text = ""


## The situation and its two answers over the battlefield (M25c); the battle waits.
func _show_decision(situation: StringName) -> void:
	_decision = PanelContainer.new()
	_decision.theme_type_variation = &"WoodPanel"
	_decision.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_decision.custom_minimum_size = Vector2(DECISION_WIDTH, 0)
	_decision.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_decision.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_decision.add_child(box)
	var title := Label.new()
	title.text = BattleDecision.TITLES[situation]
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", DECISION_COLOR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for choice in 2:
		var option := VBoxContainer.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(option)
		var button := _button(Touch.keys("%s (%d)" % [BattleDecision.choice_name(situation, choice), choice + 1]),
				_answer.bind(choice))
		button.custom_minimum_size = Vector2(0, 48)
		option.add_child(button)
		var text := Label.new()
		text.text = BattleDecision.describe(situation, choice)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(DECISION_WIDTH / 2 - 30, 0)
		text.add_theme_font_size_override("font_size", 15)
		option.add_child(text)
	_view.add_child(_decision)
	_pause_button.disabled = true
	Sfx.play(&"horn", -4.0)


func _answer(choice: int) -> void:
	if _decision == null:
		return
	_decision.queue_free()
	_decision = null
	_pause_button.disabled = false
	_playback.simulator.decide(choice)


func _close_decision() -> void:
	if _decision != null:
		_decision.queue_free()
		_decision = null
		_pause_button.disabled = false


## Every answer of ours (the machine's too) and whether it worked.
func _show_decision_lines(events: Array[Dictionary]) -> void:
	for event in events:
		if event.type == &"decision" and event.side == _player_side:
			var name := BattleDecision.choice_name(event.situation, event.choice)
			_add_battle_line("%s thành công!" % name if event.get("success", true) else "%s thất bại, quân ta lúng túng!" % name)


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
	var margin := _margin(panel, 8)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	return scroll


func _build_controls() -> Control:
	var bar := _margin(HBoxContainer.new(), 8)
	var row: HBoxContainer = bar.get_child(0)
	row.add_theme_constant_override("separation", 8)
	_pause_button = _button(Touch.keys("Tạm dừng (Space)"), _toggle_pause)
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
	_skip_button = _button("Bỏ qua tới kết quả", _on_skip)
	row.add_child(_skip_button)
	_retreat_button = _button("Rút lui", _on_retreat)
	_retreat_button.add_theme_color_override("font_color", LOSS_COLOR)
	row.add_child(_retreat_button)
	return bar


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
	_pause_button.text = Touch.keys("Tiếp tục (Space)" if _playback.paused else "Tạm dừng (Space)")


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
	var locked := _formation != null or _playback.is_finished()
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
	_skill_button.visible = skill != &""
	_skill_button.disabled = locked or not simulator.can_use_skill(_player_side)
	_skill_button.text = Touch.keys("%s (R)" % GeneralSkill.skill_name(skill))
	if side.skill_uses > 1 and side.skill_count > 0 and not side.skill_used:
		_skill_button.text = Touch.keys("%s ×%d (R)" % [GeneralSkill.skill_name(skill), side.skill_uses - side.skill_count])
	if side.skill_used:
		_skill_button.text = "%s (đã dùng)" % GeneralSkill.skill_name(skill)


func _on_skip() -> void:
	_end_formation()
	_close_decision()
	# The AI commands the player's side for the rest of the battle, but not its general's skill (M20d).
	_playback.simulator.skills_off = _player_side
	_playback.simulator.player_side = BattleRecord.NO_SIDE
	_playback.skip()
	_cut_in.clear()
	_view.snap_to_end()


## Retreat cannot be undone: the first click asks for confirmation.
func _on_retreat() -> void:
	if _playback.is_finished():
		return
	if _retreat_button.text == "Rút lui":
		_retreat_button.text = "Chắc chắn rút lui?"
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
	if record.retreated_side == _player_side:
		_result_label.text = "RÚT LUI"
	else:
		_result_label.text = "CHIẾN THẮNG" if won else "THẤT BẠI"
	Sfx.sting(&"victory" if won and record.retreated_side != _player_side else &"defeat")
	_result_label.add_theme_color_override("font_color", WIN_COLOR if won else LOSS_COLOR)
	_result_label.visible = true

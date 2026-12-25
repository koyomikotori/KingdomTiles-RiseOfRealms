class_name ExpeditionScreen
extends Control
## The full-screen replay of one expedition stage (ExpeditionView) with speed buttons and a skip,
## then the stage's statistics (GDD §15 M14i). Its own music. `closed` when the player is done.

signal closed
## A dungeon floor is won and there is one below (M23c): the player goes on, or home with the loot.
signal dungeon_choice(deeper: bool)
## The player answered the general who bars the way (open_challenge); the screen is gone.
signal challenge_answered(accept: bool)

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
const STATS_COLUMNS: Array[String] = ["Đơn vị", "Còn", "Lính", "Mất", "Hạ"]
const STATS_KEYS: Array[String] = ["name", "left", "start", "lost", "kills"]
## The stats paper: what happened on the left (wrapped at this width), the team on the right.
const SUMMARY_WIDTH := 420

var _view: ExpeditionView
var _report: Dictionary
var _speed_buttons: Array[Button] = []
var _skip_button: Button
var _stats_shown := false
## Waiting for the challenger or their answer (open_challenge).
var _challenge := false
## The leading counselor (KingdomState.counselor), who comments on the stage (M16i).
var counselor := Counselor.LINH_NHI


## `report`: the stage (Expedition.run_stage, plus "rewards" when it was the last one).
func open(report: Dictionary, stages: int) -> void:
	_report = report
	var battles: Array[BattleRecord] = []
	battles.assign(report.battles)
	# The duel had its own screen (DuelScreen).
	if report.get("duel", {}).get("index", -1) >= 0:
		battles.remove_at(report.duel.index)
	var dungeon: bool = report.get("dungeon", false)
	# No sky and no open ground down in a dungeon.
	var layout := _build(dungeon, report.stage, stages, battles[0] if not battles.is_empty() and not dungeon else null)
	_view.setup(battles, _stage_text(dungeon, report.stage, stages))
	_view.finished.connect(_show_stats)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for i in SPEEDS.size():
		var button := _button("x%d" % SPEEDS[i], _select_speed.bind(i))
		button.toggle_mode = true
		_speed_buttons.append(button)
		row.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_skip_button = _button("Bỏ qua tới kết quả", func() -> void: _view.skip())
	row.add_child(_skip_button)
	layout.add_child(_margin(row, 8))
	_select_speed(mini(GameSettings.battle_speed(), SPEEDS.size() - 1), false)


## A general bars the way of `trip` (Expedition.challenger): the team on the march meets them, then
## a DuelWindow asks. A click or a key hurries the march.
func open_challenge(state: KingdomState, trip: Expedition) -> void:
	_challenge = true
	var dungeon := trip is Dungeon
	_build(dungeon, trip.stage, trip.stages, null)
	_view.setup_standoff(trip.standoff(state), _stage_text(dungeon, trip.stage, trip.stages))
	_view.met.connect(func() -> void:
		var window := DuelWindow.new()
		add_child(window)
		window.open(trip.general, trip.challenger, not dungeon)
		window.answered.connect(func(accept: bool) -> void:
			challenge_answered.emit(accept)
			queue_free())
		Sfx.play(&"horn"))


static func _stage_text(dungeon: bool, stage: int, stages: int) -> String:
	return "%s %d/%d" % ["Tầng" if dungeon else "Ải", stage + 1, stages]


## The background, the title bar (with `field`'s terrain and weather) and the view; the caller fills the view.
func _build(dungeon: bool, stage: int, stages: int, field: BattleRecord) -> VBoxContainer:
	theme = BattleScreen._dark_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = BattleScreen.BACKGROUND_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)
	var title := Label.new()
	title.text = "%s — %s" % ["Hầm ngục" if dungeon else "Thảo phạt quân nổi loạn", _stage_text(dungeon, stage, stages)]
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header := HBoxContainer.new()
	header.add_child(title)
	if field != null:
		header.add_child(BattleScreen.field_row(field, 20))
	layout.add_child(_margin(header, 8))
	_view = ExpeditionView.new()
	_view.dungeon = dungeon
	_view.depth = stage / maxf(1.0, stages - 1)
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_view)
	Sfx.music(&"expedition")
	return layout


## `remember`: keep it for the next battle (GameSettings, M18g).
func _select_speed(index: int, remember := true) -> void:
	_view.set_speed(SPEEDS[index])
	if remember:
		GameSettings.set_battle_speed(index)
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == index)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		if _challenge:
			_view.skip()
		elif _stats_shown:
			# In a dungeon the player has to choose.
			if not _has_choice():
				_close()
		else:
			_view.skip()
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _challenge and event is InputEventMouseButton and event.pressed:
		_view.skip()


## The stage's statistics on paper over the replay: battles, the team's units, rewards.
func _show_stats() -> void:
	if _stats_shown:
		return
	_stats_shown = true
	_skip_button.disabled = true
	var dim := ColorRect.new()
	dim.color = UiPalette.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.theme = null
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(_margin(column, 20))
	var won: bool = _report.won
	var dungeon: bool = _report.get("dungeon", false)
	var title := _paper_label("%s %d: %s" % ["Tầng" if dungeon else "Ải", _report.stage + 1,
			"thất bại" if not won else "sạch bóng cướp!" if dungeon else "vượt ải!"], 22)
	title.add_theme_color_override("font_color", UiPalette.GOOD if won else UiPalette.WARNING)
	column.add_child(title)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	column.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(SUMMARY_WIDTH, 0)
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	var topic := &"expedition_failed" if not won else (&"expedition_cleared"
			if not _report.get("rewards", {}).is_empty() else &"expedition_stage_won")
	if dungeon:
		topic = &"dungeon_failed" if not won else &"dungeon_cleared" if _report.get("cleared", false) else &"dungeon_floor_won"
	var counsel := Counsel.lines(topic, counselor)
	if not counsel.is_empty():
		var box := CounselBox.new()
		box.setup(counsel, SUMMARY_WIDTH)
		left.add_child(box)
	for line in dungeon_lines(_report) if dungeon else summary_lines(_report, false):
		var label := _paper_label(line, 15)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(label)
	var rewards: Dictionary = _report.get("rewards", {})
	if not rewards.is_empty():
		left.add_child(_reward_view(rewards))
	elif _has_choice():
		left.add_child(_reward_view(_report.loot, "Đồ đang mang"))
	columns.add_child(VSeparator.new())
	var grid := GridContainer.new()
	grid.columns = STATS_COLUMNS.size()
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	for heading in STATS_COLUMNS:
		grid.add_child(_paper_label(heading, 14, UiPalette.MUTED))
	for row in unit_rows(_report):
		for key in STATS_KEYS:
			var label := _paper_label(str(row[key]), 14)
			if key == "left" and row.left_count < row.squads:
				label.add_theme_color_override("font_color", UiPalette.WARNING)
			grid.add_child(label)
	columns.add_child(grid)
	if _has_choice():
		var choices := HBoxContainer.new()
		choices.alignment = BoxContainer.ALIGNMENT_END
		choices.add_theme_constant_override("separation", 12)
		choices.add_child(_button("Mang đồ về", _choose.bind(false)))
		choices.add_child(_button("Xuống tầng %d" % (_report.stage + 2), _choose.bind(true)))
		column.add_child(choices)
	else:
		var close := _button(Touch.keys("Đóng (Enter)"), _close)
		close.size_flags_horizontal = Control.SIZE_SHRINK_END
		column.add_child(close)
	ScreenFit.shrink_to_fit(panel, get_viewport_rect().size)


func _has_choice() -> bool:
	return _report.get("dungeon", false) and not _report.finished


func _choose(deeper: bool) -> void:
	if not deeper:
		Sfx.music(&"kingdom")
	dungeon_choice.emit(deeper)
	queue_free()


func _close() -> void:
	Sfx.music(&"kingdom")
	closed.emit()
	queue_free()


## The rewards with icons: resources, items, scrolls, experience.
func _reward_view(rewards: Dictionary, title: String = "Phần thưởng") -> RequirementView:
	var view := RequirementView.new()
	view.header(title)
	var amounts: Dictionary[StringName, int] = {}
	amounts.assign(rewards.resources)
	view.amounts("Thu được", amounts)
	for item: Item in rewards.items:
		view.gain("%s (%s)" % [item.display_name, item.rarity_text()])
	if rewards.get("scrolls", 0) > 0:
		view.line(&"scroll", "Bí kíp đột phá +%d" % rewards.scrolls)
	if rewards.get("xp_officer", 0) > 0:
		view.gain("Kinh nghiệm: tướng sĩ +%d, lính +%d" % [rewards.xp_officer, rewards.xp_squad])
	return view


## A dungeon floor's result in a few lines (M23c).
static func dungeon_lines(report: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var battles: Array = report.battles
	var duel: Dictionary = report.get("duel", {})
	var waves := battles.slice(duel.get("index", -1) + 1)
	var won := waves.filter(func(record: BattleRecord) -> bool: return record.winner == BattleRecord.ATTACKER).size()
	lines.append("Thắng %d/%d đợt." % [won, report.waves])
	lines.append_array(duel_lines(duel))
	if report.boss != "":
		lines.append("Thủ lĩnh %s%s." % [report.boss, " đã gục" if report.won else " vẫn còn đó"])
	if report.get("healed", 0) > 0:
		lines.append("Nghỉ chân: %d lính trở lại hàng ngũ." % report.healed)
	if not report.won:
		lines.append("Cả đội bỏ đồ lại chạy ra ngoài." if won < waves.size() else "Không còn đội nào để đi tiếp.")
	if report.general_fate == &"wounded":
		lines.append("Tướng dẫn đội bị thương.")
	return lines


## What became of the challenge ([] without one).
static func duel_lines(duel: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if duel.is_empty():
		return lines
	if not duel.accepted:
		lines.append("%s ra thách đấu, ta không nhận lời." % duel.rebel)
	elif duel.won:
		lines.append("%s thách đấu và tử trận dưới tay tướng ta%s." % [duel.rebel,
				", để lại %s (%s)" % [duel.loot.display_name, duel.loot.rarity_text()] if duel.loot != null else ""])
	else:
		lines.append("%s thách đấu và %s tướng ta." % [duel.rebel, "chém chết" if duel.fate == &"dead" else "đánh bị thương"])
	return lines


## The stage's result in a few lines: battles, the duel and the rebel general, fates, and (with
## `with_rewards`) the rewards when the expedition is over.
static func summary_lines(report: Dictionary, with_rewards: bool = true) -> Array[String]:
	var lines: Array[String] = []
	var battles: Array = report.battles
	var duel: Dictionary = report.get("duel", {})
	var won := 0
	for b in battles.size():
		if b != duel.get("index", -1):
			won += 1 if battles[b].winner == BattleRecord.ATTACKER else 0
	var fought := battles.size() - (1 if duel.get("index", -1) >= 0 else 0)
	lines.append("Trận đã đánh: %d · thắng %d." % [fought, won])
	var changes: Array[String] = []
	if report.get("team_morale", 0) != 0:
		changes.append("quân ta %+d" % report.team_morale)
	if report.get("rebel_morale", 0) != 0:
		changes.append("quân nổi loạn %+d" % report.rebel_morale)
	if not changes.is_empty():
		lines.append("Nhuệ khí tối đa trong ải này: %s." % ", ".join(changes))
	lines.append_array(duel_lines(duel))
	if report.get("boss", "") != "":
		lines.append("Tướng nổi loạn %s xuất hiện cuối ải%s." % [report.boss,
				" và bị bắt sống, giải về ngục" if report.get("captured", "") != "" else " và đã bị đánh bại" if report.won else ""])
	match report.get("general_fate", &"none"):
		&"dead":
			lines.append("Tướng dẫn đội đã tử trận!")
		&"wounded":
			lines.append("Tướng dẫn đội bị thương, nghỉ %d lượt." % Generals.WOUND_TURNS)
	if report.get("advisor_fate", &"none") == &"wounded":
		lines.append("Mưu sĩ bị thương, nghỉ %d lượt." % Advisors.WOUND_TURNS)
	if report.won and not report.get("finished", false):
		lines.append("Cả đội đã hồi phục; lượt sau tiến vào ải tiếp theo.")
	var rewards: Dictionary = report.get("rewards", {})
	if not rewards.is_empty():
		lines.append("Đội thảo phạt trở về%s." % (": vùng nổi loạn đã được dẹp yên" if report.get("cleared", false) else ""))
		if report.has("relation"):
			lines.append("Các gia tộc cảm kích: quan hệ +%d với mọi gia tộc." % report.relation)
	if not rewards.is_empty() and with_rewards:
		var amounts: Dictionary[StringName, int] = {}
		amounts.assign(rewards.resources)
		var text := UiFormat.amounts(amounts, ResourceTypeData.load_all())
		if not text.is_empty():
			lines.append("Thu được: %s." % text)
		var items: Array = rewards.items
		if not items.is_empty():
			lines.append("Trang bị: %s." % ", ".join(items.map(func(item: Item) -> String:
				return "%s (%s)" % [item.display_name, item.rarity_text()])))
		if rewards.get("scrolls", 0) > 0:
			lines.append("Bí kíp đột phá: +%d." % rewards.scrolls)
		if rewards.xp_officer > 0:
			lines.append("Kinh nghiệm: tướng sĩ +%d, lính +%d." % [rewards.xp_officer, rewards.xp_squad])
	return lines


## One row per kind of unit in the team over the stage's battles (the duel left out):
## {"name", "squads", "left_count", "left": "kept/squads", "start", "lost", "kills"}.
static func unit_rows(report: Dictionary) -> Array[Dictionary]:
	var squads := {}
	var order: Array = []
	var battles: Array = report.battles
	var duel_index: int = report.get("duel", {}).get("index", -1)
	for b in battles.size():
		if b == duel_index:
			continue
		var record: BattleRecord = battles[b]
		var side := record.sides[BattleRecord.ATTACKER]
		for unit in side.units:
			var key: Variant = unit.squad if unit.squad != null else "guard"
			if not squads.has(key):
				order.append(key)
				squads[key] = {"name": "Cận vệ của %s" % side.general_name if unit.is_general_guard else unit.data.display_name,
						"start": unit.start_soldiers, "lost": 0, "kills": 0, "kept": true}
			var entry: Dictionary = squads[key]
			entry.lost += unit.lost()
			entry.kills += roundi(unit.kills)
			if unit.alive() == 0 or unit.broken or record.winner != BattleRecord.ATTACKER:
				entry.kept = false
	var rows := {}
	var names: Array = []
	for key in order:
		var entry: Dictionary = squads[key]
		if not rows.has(entry.name):
			names.append(entry.name)
			rows[entry.name] = {"name": entry.name, "squads": 0, "left_count": 0, "start": 0, "lost": 0, "kills": 0}
		var row: Dictionary = rows[entry.name]
		row.squads += 1
		row.left_count += 1 if entry.kept else 0
		row.start += entry.start
		row.lost += entry.lost
		row.kills += entry.kills
	var result: Array[Dictionary] = []
	for name in names:
		var row: Dictionary = rows[name]
		row["left"] = "%d/%d" % [row.left_count, row.squads]
		result.append(row)
	return result


func _paper_label(text: String, font_size: int, color: Color = UiPalette.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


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
	button.custom_minimum_size = Vector2(120, 40)
	button.pressed.connect(on_pressed)
	return button

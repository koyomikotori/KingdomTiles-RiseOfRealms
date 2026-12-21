class_name BattleReport
extends Control
## Modal post-battle summary: winner, losses and damage per unit type for both sides (one row
## per type, not per squad: a big late-game army made the table long and slow),
## and what the kingdom gained or lost. Built in code; emits `closed` when dismissed.

signal closed

const WIN_COLOR := UiPalette.GOOD
const LOSS_COLOR := UiPalette.WARNING
## Gap around the panel as a share of the screen: 15% left/right, 6% top/bottom.
const PANEL_MARGIN := Vector2(0.15, 0.06)

var _layout: VBoxContainer


## `raid` is the dictionary returned by RaidSystem.apply_outcome; `extra_lines` go after the losses.
func show_raid(raid: Dictionary, resource_types: Array[ResourceTypeData], units: Dictionary[StringName, UnitData],
		extra_lines: Array[String] = []) -> void:
	var lines := army_loss_lines(raid, units)
	lines.append_array(extra_lines)
	var lost := UiFormat.amounts(raid.resources_lost, resource_types)
	if not lost.is_empty():
		lines.append("Bị cướp mất: %s." % lost)
	var reward := UiFormat.amounts(raid.reward, resource_types)
	if not reward.is_empty():
		lines.append("Chiến lợi phẩm: %s." % reward)
	show_battle("Đánh lui quân cướp!" if raid.won else "Thất thủ trước quân cướp!", raid.won,
			"Quân cướp tấn công đầu lượt.", raid.record, BattleRecord.DEFENDER, lines)


## Generic report: `player_side` is the BattleRecord side the kingdom fought on (its table comes
## first); `lines` describe what the kingdom gained or lost.
func show_battle(title_text: String, won: bool, intro: String, record: BattleRecord, player_side: int,
		lines: Array[String]) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = UiPalette.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	# Sized as a share of the screen so it grows and shrinks with the window like the battle screen.
	var panel := PanelContainer.new()
	panel.anchor_left = PANEL_MARGIN.x
	panel.anchor_right = 1.0 - PANEL_MARGIN.x
	panel.anchor_top = PANEL_MARGIN.y
	panel.anchor_bottom = 1.0 - PANEL_MARGIN.y
	# The paper panel comes from the project theme (GDD §13).
	add_child(panel)
	WindowPop.play(self, panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)
	_layout = layout

	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", WIN_COLOR if won else LOSS_COLOR)
	layout.add_child(title)
	# Tables and outcome scroll when there are many units; the title and button stay in place.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	box.add_child(_label("%s Phe %s %s (sau %d giây)." % [intro,
			record.sides[record.loser()].display_name.to_lower(), _end_reason_text(record.end_reason),
			roundi(record.duration)]))

	for side in [record.sides[player_side], record.sides[1 - player_side]]:
		box.add_child(_side_table(side))
	if not lines.is_empty():
		box.add_child(_label("\n".join(lines)))

	var button := Button.new()
	button.text = Touch.keys("Tiếp tục (Enter)")
	button.custom_minimum_size = Vector2(0, 40)
	button.pressed.connect(close)
	layout.add_child(button)


## The counselors' words (Counsel.lines, M16i) under the title, outside the scrolling tables.
func add_counsel(lines: Array[Dictionary]) -> void:
	if lines.is_empty() or _layout == null:
		return
	var box := CounselBox.new()
	box.setup(lines, get_viewport_rect().size.x * (1.0 - 2.0 * PANEL_MARGIN.x) - 60.0)
	_layout.add_child(box)
	_layout.move_child(box, 1)


## Lines for the kingdom's losses from a BattleOutcome.apply_to_army result.
func army_loss_lines(losses: Dictionary, units: Dictionary[StringName, UnitData]) -> Array[String]:
	var lines: Array[String] = []
	if not losses.casualties.is_empty():
		lines.append("Tử trận: %s." % _unit_counts(losses.casualties, units))
	if not losses.scattered.is_empty():
		lines.append("Mất (đơn vị bị vỡ hoặc tan rã): %s." % _unit_counts(losses.scattered, units))
	if not losses.retreat_losses.is_empty():
		lines.append("Mất khi rút lui (50%%): %s." % _unit_counts(losses.retreat_losses, units))
	return lines


static func _end_reason_text(reason: BattleRecord.EndReason) -> String:
	match reason:
		BattleRecord.EndReason.NO_ARMY:
			return "không có quân để chiến đấu"
		BattleRecord.EndReason.ALL_BROKEN:
			return "bị vỡ hoặc tiêu diệt toàn bộ"
		BattleRecord.EndReason.RETREAT:
			return "rút lui"
	return "không hạ được địch trước khi hết giờ"


func close() -> void:
	closed.emit()
	queue_free()


func _side_table(side: BattleSide) -> Control:
	var box := VBoxContainer.new()
	var header := _label("%s — còn %d/%d" % [side.display_name, side.alive_total(), side.start_total()])
	header.add_theme_font_size_override("font_size", 17)
	box.add_child(header)
	if side.units.is_empty():
		box.add_child(_label("(không có quân)"))
		return box
	var grid := GridContainer.new()
	grid.columns = COLUMNS.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	box.add_child(grid)
	for text in COLUMNS:
		var cell := _cell(text)
		cell.add_theme_color_override("font_color", UiPalette.MUTED)
		grid.add_child(cell)
	var rows := unit_type_rows(side)
	var best := best_row(rows)
	for index in rows.size():
		var row: Dictionary = rows[index]
		var cells: Array[String] = ["★ " + row.name if index == best else row.name, str(row.squads),
				"%d/%d" % [row.alive, row.start], str(row.lost)]
		for kind in BattleSimulator.KILL_KINDS:
			cells.append(str(roundi(row.kills_by[kind])))
		cells.append(str(row.broken))
		for text in cells:
			var cell := _cell(text)
			if index == best:
				cell.add_theme_color_override("font_color", UiPalette.ACCENT)
			grid.add_child(cell)
	if side.stratagem_kills >= 0.5:
		box.add_child(_label("Mưu kế hạ %d lính địch." % roundi(side.stratagem_kills)))
	return box


## The report's table columns (M21a: kills split by how they were dealt, KILL_KINDS order).
const COLUMNS: Array[String] = ["Loại quân", "Số đội", "Còn / đầu", "Tử trận", "Hạ: cận chiến", "Bắn", "Xung kích",
		"Đội vỡ"]


## The row that took down the most enemy soldiers (★ in the table), or -1 when nobody did.
static func best_row(rows: Array[Dictionary]) -> int:
	var best := -1
	for index in rows.size():
		if rows[index].kills >= 0.5 and (best == -1 or rows[index].kills > rows[best].kills):
			best = index
	return best


## The side's units added up per unit type (allies' lent units apart, per lending clan), in the
## order they first appear: {name, squads, start, lost, alive, kills, kills_by (KILL_KINDS), broken}.
static func unit_type_rows(side: BattleSide) -> Array[Dictionary]:
	var rows: Dictionary = {}
	for unit in side.units:
		var key := "%s/%s" % [unit.data.unit_id, unit.ally.clan_id if unit.ally != null else &""]
		if not rows.has(key):
			rows[key] = {"name": unit.data.display_name + (" · " + unit.ally.display_name if unit.ally != null else ""),
					"squads": 0, "start": 0, "lost": 0, "alive": 0, "kills": 0.0, "broken": 0,
					"kills_by": {&"melee": 0.0, &"ranged": 0.0, &"charge": 0.0}}
		var row: Dictionary = rows[key]
		row.squads += 1
		row.start += unit.start_soldiers
		row.lost += unit.lost()
		row.alive += unit.alive()
		row.kills += unit.kills
		for kind in unit.kills_by:
			row.kills_by[kind] += unit.kills_by[kind]
		if unit.broken:
			row.broken += 1
	var result: Array[Dictionary] = []
	result.assign(rows.values())
	return result


## Table cell that shares the panel width with the other columns.
func _cell(text: String) -> Label:
	var label := _label(text, false)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _unit_counts(counts: Dictionary, units: Dictionary[StringName, UnitData]) -> String:
	var parts: Array[String] = []
	for unit_id in counts:
		var unit: UnitData = units.get(unit_id)
		parts.append("%d %s" % [counts[unit_id], unit.display_name if unit != null else String(unit_id)])
	return ", ".join(parts)


## Table cells must not wrap: a wrapping label inside a GridContainer collapses to zero width.
func _label(text: String, wrap: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

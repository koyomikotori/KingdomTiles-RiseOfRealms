class_name StatsWindow
extends ModalWindow
## "Thống kê ván chơi" (GDD §41, M18h), opened from the end screen: tabs Diễn biến (charts),
## Quân sự, Kinh tế, Tướng sĩ, Ngoại giao & Thiên hạ. The rows are built by static functions
## (tested); a number a game saved before M18h never counted shows "—".

const TITLE := "Thống kê ván chơi"
const TABS: Array[String] = ["Diễn biến", "Quân sự", "Kinh tế", "Tướng sĩ", "Ngoại giao & Thiên hạ"]
const TABS_HEIGHT := 440.0
const VALUE_WIDTH := 150.0
const SERIES_COLORS := {"land": UiPalette.GOOD, "soldiers": UiPalette.ACCENT, "wealth": UiPalette.GOLD}
const MISSING := "—"

var _tabs: TabContainer


func open(state: KingdomState) -> void:
	var body := build_frame(TITLE, UiPalette.ACCENT, 0.5)
	var subtitle := _label("%s · Độ khó %s · %d lượt" % [state.kingdom_name, Difficulty.NAMES[state.difficulty],
			state.turn], 15)
	subtitle.add_theme_color_override("font_color", MUTED_COLOR)
	body.add_child(subtitle)
	_tabs = TabContainer.new()
	flex(_tabs, TABS_HEIGHT)
	body.add_child(_tabs)
	_fill_charts(_page(TABS[0]), state.game_stats)
	_fill_rows(_page(TABS[1]), military_rows(state))
	var economy := _page(TABS[2])
	_fill_rows(economy, economy_rows(state))
	_fill_resources(economy, state)
	var officers := _page(TABS[3])
	_fill_rows(officers, officer_rows(state))
	_fill_best(officers, state)
	var realm := _page(TABS[4])
	_fill_rows(realm, realm_rows(state))
	if not state.realm.active:
		var note := _label("Chưa vào giai đoạn Phân Chia Thiên Hạ.", 14)
		note.add_theme_color_override("font_color", MUTED_COLOR)
		realm.add_child(note)


## "12.345", or MISSING for GameStats.UNKNOWN.
static func number(value: int) -> String:
	if value < 0:
		return MISSING
	var digits := str(value)
	var result := ""
	while digits.length() > 3:
		result = "." + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return digits + result


## [[caption, value text], …] for the Quân sự tab.
static func military_rows(state: KingdomState) -> Array:
	var stats := state.game_stats
	var won: int = state.stats.battles_won
	var lost: int = state.stats.battles_lost
	var biggest := stats.value("biggest_battle")
	return [
		["Trận thắng", number(won)],
		["Trận thua", number(lost)],
		["Tỉ lệ thắng", "%d%%" % roundi(100.0 * won / (won + lost)) if won + lost > 0 else MISSING],
		["Lính địch hạ được", number(stats.value("enemy_killed"))],
		["Lính ta mất", number(stats.value("soldiers_lost"))],
		["Trận lớn nhất", "%s lính hai bên" % number(biggest) if biggest > 0 else number(biggest)],
		["Đội lính đã tuyển", number(stats.value("squads_recruited"))],
		["Quân hiện có", "%s lính (%d đơn vị)" % [number(state.army.count_soldiers()), state.army.count_squads()]],
		["Tổng tướng tử trận", number(state.stats.commanders_lost)],
		["Lần lính đào ngũ", number(state.stats.deserted)],
	]


static func economy_rows(state: KingdomState) -> Array:
	var stats := state.game_stats
	return [
		["Mảnh đất đã đặt", number(stats.value("pieces_placed"))],
		["Công trình đã xây", number(stats.value("buildings_built"))],
		["Cấp thành", number(state.castle_level)],
		["Lãnh thổ", "%s ô" % number(state.board.count_owned_cells())],
	]


## [[resource name, earned text, spent text], …] in the resources' order.
static func resource_rows(state: KingdomState) -> Array:
	var stats := state.game_stats
	var rows := []
	for type in ResourceTypeData.load_all():
		var id := type.resource_id
		if not stats.complete:
			rows.append([type.display_name, MISSING, MISSING])
		elif stats.earned.has(id) or stats.spent.has(id):
			rows.append([type.display_name, number(stats.earned.get(id, 0)), number(stats.spent.get(id, 0))])
	return rows


static func officer_rows(state: KingdomState) -> Array:
	var stats := state.game_stats
	return [
		["Tướng đã thu nạp", number(stats.value("generals_joined"))],
		["Mưu sĩ đã thu nạp", number(stats.value("advisors_joined"))],
		["Tướng sĩ hiện có", "%d tướng, %d mưu sĩ" % [state.generals.generals.size(), state.advisors.advisors.size()]],
		["Đồ đã rèn", number(state.stats.items_forged)],
		["Tỉ thí thắng", number(state.stats.spars_won)],
		["Đấu trí thắng", number(state.stats.memories_won)],
	]


static func realm_rows(state: KingdomState) -> Array:
	var annexed := 0
	var allies := 0
	for clan in state.diplomacy.clans.values():
		annexed += 1 if clan.annexed else 0
		allies += 1 if clan.is_allied() else 0
	var rows := [
		["Gia tộc sáp nhập", "%d / %d" % [annexed, state.diplomacy.clans.size()]],
		["Gia tộc đồng minh", number(allies)],
		["Sự kiện đã giải quyết", number(state.stats.events_answered)],
		["Lần mua ở chợ đen", number(state.stats.market_buys)],
		["Thảo phạt trọn", number(state.stats.expeditions_cleared)],
		["Đấu tay đôi thắng", number(state.stats.duels_won)],
	]
	var realm := state.realm
	if realm.active:
		var destroyed := 0
		for nation: Realm.Nation in realm.nations.values():
			destroyed += 1 if nation.destroyed and not Realm.is_outsider(nation.id) else 0
		rows.append_array([
			["Trấn đang giữ", "%d / %d" % [realm.count_owned(Realm.PLAYER), realm.towns.size()]],
			["Trấn đã chiếm", number(state.game_stats.value("towns_taken"))],
			["Nước đã diệt", number(destroyed)],
			["Chư hầu", number(realm.vassals().size())],
		])
	return rows


## A tab page (scrolling on its own) named `title`.
func _page(title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	_tabs.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	return box


func _heading(box: VBoxContainer, text: String) -> void:
	var heading := _label(text, 16, false)
	heading.add_theme_color_override("font_color", UiPalette.HEADER)
	box.add_child(heading)


## Two columns: caption, value (right-aligned).
func _fill_rows(box: VBoxContainer, rows: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for row: Array in rows:
		var caption := _label(row[0], 15, false)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(caption)
		var value := _label(row[1], 15, false)
		value.custom_minimum_size.x = VALUE_WIDTH
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if row[1] == MISSING:
			value.add_theme_color_override("font_color", MUTED_COLOR)
		grid.add_child(value)


func _fill_charts(box: VBoxContainer, stats: GameStats) -> void:
	for key: String in GameStats.SERIES:
		var values: Array = stats.history[key]
		var last := " (hiện: %s)" % number(values.back()) if not values.is_empty() else ""
		_heading(box, GameStats.SERIES[key] + last)
		var chart := LineChart.new()
		chart.setup(stats.turns, values, SERIES_COLORS[key])
		box.add_child(chart)
	if not stats.complete and not stats.turns.is_empty():
		var note := _label("Bản lưu cũ: biểu đồ bắt đầu từ lượt %d." % stats.turns[0], 13)
		note.add_theme_color_override("font_color", MUTED_COLOR)
		box.add_child(note)


func _fill_resources(box: VBoxContainer, state: KingdomState) -> void:
	box.add_child(HSeparator.new())
	_heading(box, "Tài nguyên cả ván")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	box.add_child(grid)
	for text in ["", "Thu vào", "Chi ra / bị cướp"]:
		var head := _label(text, 14, false)
		head.add_theme_color_override("font_color", MUTED_COLOR)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if text != "" else HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(head)
	for row: Array in resource_rows(state):
		var name_label := _label(row[0], 15, false)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		for i in [1, 2]:
			var value := _label(row[i], 15, false)
			value.custom_minimum_size.x = VALUE_WIDTH * 0.8
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.add_theme_color_override("font_color", UiPalette.GOOD if i == 1 else UiPalette.WARNING)
			grid.add_child(value)


## The best general (GameStats.best_general): portrait, name, stars and record.
func _fill_best(box: VBoxContainer, state: KingdomState) -> void:
	box.add_child(HSeparator.new())
	_heading(box, "Tướng xuất sắc nhất")
	var best := state.game_stats.best_general(state.generals.generals) if state.game_stats.complete else null
	if best == null:
		var none := _label("Chưa có (bản lưu cũ không ghi lại)." if not state.game_stats.complete
				else "Chưa có tướng nào thắng trận khi cầm quân.", 14)
		none.add_theme_color_override("font_color", MUTED_COLOR)
		box.add_child(none)
		return
	var portrait := PortraitView.new()
	portrait.setup(best, 1.0, state.player_color)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _label("%s  %s" % [best.name, "★".repeat(best.stars)], 17, false)
	name_label.add_theme_color_override("font_color", best.name_color())
	info.add_child(name_label)
	var gone := not state.generals.generals.has(best)
	info.add_child(_label("Cầm quân %d trận, thắng %d" % [best.battles_led, best.battles_won], 15, false))
	info.add_child(_label("Quân dưới trướng hạ %s lính địch" % number(best.kills), 15, false))
	if gone:
		var note := _label("Đã không còn trong hàng tướng.", 13, false)
		note.add_theme_color_override("font_color", MUTED_COLOR)
		info.add_child(note)
	box.add_child(_row([portrait, info]))

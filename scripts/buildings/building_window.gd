class_name BuildingWindow
extends ModalWindow
## Opens when a building on the board is tapped (Kairosoft style): its information and upgrade
## tabs (the castle also has "Chiêu hiền" to recruit generals and advisors, GDD §8 M11d/M11f;
## they are managed in the "Tướng sĩ" side tab, M12c), and the actions below (upgrade, move,
## demolish). While it is being built or upgraded (M12d) it only shows the turns left and
## "Phá hủy" / "Hủy nâng cấp". Every action first explains what it will do and waits for "Xác nhận".

## A tab was opened (its title), for the counselor's introductions (M23d).
signal tab_shown(title: String)
## The player confirmed moving the building at `origin`; the kingdom scene lets them pick the spot.
signal move_requested(origin: Vector2i)
## The building was demolished, or its upgrade called off; `refund` is what came back.
signal demolished(building_name: String, refund: Dictionary)
## An upgrade was paid and started (the window closes); `text` says when it will be finished.
signal construction_started(text: String)

const ACCENT := UiPalette.ACCENT
## Every tab page (and the confirm line under it) shares one fixed area: pages scroll instead of
## growing, so the window keeps its size and place whatever tab or confirm is showing and never
## gets taller than the screen (ScreenFit would shrink it). Preferred height on a tall screen.
const AREA_HEIGHT := 470
## Screen height the rest of the window needs (title, status, buttons; ModalWindow.fit_height).
const AREA_RESERVED := 250
## One width for every building window, wide enough for the cost and unit chips.
const WIDTH_SHARE_BUILDING := 0.52
const CANDIDATE_PORTRAIT_SCALE := 1

enum Action { NONE, UPGRADE, MOVE, DEMOLISH, CUSTOM, CANCEL_UPGRADE }

const FORGE_TAB := "Rèn"
const POLICY_TAB := "Quốc sách"
## Captured enemy generals (GDD §52a, M26a).
const PRISON_TAB := "Ngục"
const PRISON_BUTTON_SIZE := Vector2(124, 40)
const RESEARCH_TAB := "Nghiên cứu"
## What a one-of-a-kind building can be told to do (BuildingJobs, M28b), by building.
const JOB_TABS: Dictionary[StringName, String] = {BuildingJobs.INFIRMARY: "Chữa gấp", BuildingJobs.TEMPLE: "Làm lễ",
		BuildingJobs.MAGISTRATE: "Xử án", BuildingJobs.ACADEMY: "Giảng tập"}
## The two ways a building may go from level 3 on, until one is chosen.
const PATH_TAB := "Chọn hướng"

var _state: KingdomState
var _origin: Vector2i
var _resource_types: Array[ResourceTypeData] = ResourceTypeData.load_all()
var _is_castle := false
var _building: BuildingData
var _tabs: TabContainer
var _info: Label
var _upgrade: Label
## Icons for what a building gives and needs (RequirementView, M16c), under _info / _upgrade.
var _info_view: RequirementView
var _upgrade_view: RequirementView
var _upgrade_button: Button
## What CUSTOM does once confirmed (recruit, refresh, appoint, dismiss).
var _recruit_box: VBoxContainer
var _prison_box: VBoxContainer
## The castle's national policies (GDD §47d, M21d).
var _policy_box: VBoxContainer
## The Học quán's techniques (GDD §47e, M21e).
var _research_box: VBoxContainer
var _job_box: VBoxContainer
var _path_box: VBoxContainer
## The forge's "Rèn" tab (GDD §8 "Trang bị", M12e) and what it is set to make.
var _forge_box: VBoxContainer
## What each column is set to make: {"kind", "slot"}.
var _forge_picks: Array[Dictionary] = [{"kind": &"general", "slot": &"weapon"}, {"kind": &"general", "slot": &"armor"},
		{"kind": &"general", "slot": &"accessory"}]


## `start_tab` names the tab to show first ("" = the first one).
func open(state: KingdomState, origin: Vector2i, start_tab: String = "") -> void:
	_state = state
	_origin = origin
	var cell := state.board.get_cell(origin)
	_is_castle = cell.building_id == BoardData.CASTLE_ID
	_building = state.buildings.get(cell.building_id)
	var body := build_frame(_title(), ACCENT, WIDTH_SHARE_BUILDING)
	if _turns_left() > 0:
		_open_construction(body, cell)
		return
	var area := VBoxContainer.new()
	area.custom_minimum_size = Vector2(0, fit_height(AREA_HEIGHT, AREA_RESERVED))
	area.add_theme_constant_override("separation", 8)
	body.add_child(area)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(_tabs)
	_info = _tab_label("Thông tin")
	if _is_castle:
		_info.get_parent().add_child(_ruler_row())
		_info.get_parent().move_child(_info, -1)
	_info_view = _view_under(_info)
	# Buildings that never level up get no Upgrade tab (M16c).
	if _is_castle or (_building != null and _building.is_upgradable()):
		_upgrade = _tab_label("Nâng cấp")
		_upgrade_view = _view_under(_upgrade)
	if cell.building_id == KingdomState.FORGE_ID:
		_forge_box = _tab_box(FORGE_TAB)
		_tabs.current_tab = _tabs.get_tab_count() - 1
		state.equipment.changed.connect(_refresh)
	if cell.building_id == Research.ACADEMY_ID:
		_research_box = _tab_box(RESEARCH_TAB)
		_tabs.current_tab = _tabs.get_tab_count() - 1
		state.research.changed.connect(_refresh)
	if JOB_TABS.has(cell.building_id):
		_job_box = _tab_box(JOB_TABS[cell.building_id])
		if cell.building_id != Research.ACADEMY_ID:
			_tabs.current_tab = _tabs.get_tab_count() - 1
		state.jobs.changed.connect(_refresh)
	if state.can_choose_path(origin):
		_path_box = _tab_box(PATH_TAB)
		_tabs.current_tab = _tabs.get_tab_count() - 1
	if _is_castle:
		_recruit_box = _tab_box("Chiêu hiền")
		state.generals.changed.connect(_refresh)
		state.advisors.changed.connect(_refresh)
		_policy_box = _tab_box(POLICY_TAB)
		state.policies.changed.connect(_refresh)
		# Tabs that have not opened yet (Unlocks, M23d).
		_tabs.set_tab_hidden(_tabs.get_tab_count() - 2, not state.unlocks.is_open(Unlocks.OFFICERS))
		_tabs.set_tab_hidden(_tabs.get_tab_count() - 1, not state.unlocks.is_open(Unlocks.POLICIES))
		_prison_box = _tab_box(PRISON_TAB)
		state.prison.changed.connect(_refresh)
		state.hostages.changed.connect(_refresh)
		_tabs.set_tab_hidden(_tabs.get_tab_count() - 1, not state.unlocks.is_open(Unlocks.OFFICERS))
	_tabs.tab_changed.connect(func(tab: int) -> void: tab_shown.emit(_tabs.get_tab_title(tab)))
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) == start_tab:
			_tabs.current_tab = i
	if _is_castle or (_building != null and _building.is_upgradable()):
		_upgrade_button = add_action("Nâng cấp", _ask.bind(Action.UPGRADE))
	if not _is_castle:
		add_action("Di chuyển", _do.bind(Action.MOVE))
		add_action("Phá hủy", _ask.bind(Action.DEMOLISH), true)
	state.stockpile.changed.connect(_refresh)
	_refresh()


## Turns left on this building's (or the castle's) construction; 0 when it is working.
func _turns_left() -> int:
	return _state.castle_turns if _is_castle else _state.board.get_cell(_origin).building_turns


## Under construction: what is being built, the turns left and the one action that remains.
func _open_construction(body: VBoxContainer, cell: CellData) -> void:
	var upgrading := _is_castle or cell.building_upgrading
	var target := _state.castle_level + 1 if _is_castle else cell.building_level + 1
	var text := "Đang nâng cấp lên cấp %d." % target if upgrading else "Đang xây nền móng."
	text += "\nHoàn thành sau %d lượt (lượt %d)." % [_turns_left(), _state.turn + _turns_left()]
	text += "\nTrong lúc thi công công trình không hoạt động." if not _is_castle \
			else "\nThành vẫn giữ các giới hạn của cấp %d; Chiêu hiền và Quốc sách mở lại khi nâng cấp xong." % _state.castle_level
	text += "\nĐội thợ: %d/%d đang làm." % [_state.builders_busy(), _state.builder_limit()]
	body.add_child(_label(text, 15))
	if upgrading:
		add_action("Hủy nâng cấp", _ask.bind(Action.CANCEL_UPGRADE), true)
	else:
		add_action("Phá hủy", _ask.bind(Action.DEMOLISH), true)


## The ruler at the top of the castle's info tab (M16h): portrait (as big as the Chiêu hiền
## ones), name, look and background with its advantages (M18d).
func _ruler_row() -> Control:
	var ruler := _state.ruler
	var portrait := PortraitView.new()
	portrait.setup(ruler, 1.0, _state.player_color)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(_label("%s\n%s" % [_state.ruler_title(), ruler.describe()], 15, false))
	var renown := _state.renown
	var rank_text := "Danh vọng %d" % renown.points
	if renown.next_points() > 0 and not _state.victory.emperor:
		rank_text += "/%d" % renown.next_points()
	lines.add_child(_label(rank_text, 15, false))
	var origin := _state.origin()
	if not origin.is_empty():
		var advantages := _label(RulerOrigin.summary(origin), 13)
		advantages.add_theme_color_override("font_color", MUTED_COLOR)
		lines.add_child(advantages)
	var row := _row([portrait, lines])
	row.add_theme_constant_override("separation", 12)
	return row


## Homes keep their people while they are upgraded; everything else stops working.
func _upgrade_pause() -> String:
	return "" if not _building.people.is_empty() else " (ngừng hoạt động trong lúc nâng cấp)"


func _title() -> String:
	if _is_castle:
		return "Thành chính cấp %d" % _state.castle_level
	return _name() if _building != null else "Công trình"


## What it is called at its present level.
func _name() -> String:
	return _building.name_at(_state.board.get_building_level(_origin), _state.board.get_building_path(_origin))


## A tab page that scrolls inside the fixed area (long lists: three advisors with their stratagems).
func _tab_box(title: String, separation: int = 8) -> VBoxContainer:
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
	box.add_theme_constant_override("separation", separation)
	scroll.add_child(box)
	return box


## A scrolling tab page starting with a text label (Thông tin, Nâng cấp).
func _tab_label(title: String) -> Label:
	var label := _label("", 14)
	_tab_box(title, 6).add_child(label)
	return label


## A RequirementView under a tab's label (_tab_label).
func _view_under(label: Label) -> RequirementView:
	var view := RequirementView.new()
	label.get_parent().add_child(view)
	return view


func _refresh() -> void:
	var cell := _state.board.get_cell(_origin)
	var terrain: TerrainData = _state.terrains.get(cell.terrain_id)
	var lines: Array[String] = []
	_info_view.clear()
	if _is_castle:
		lines.append("Trung tâm của vương quốc. Không thể phá hủy hay di chuyển; mất hết đất xung quanh mà thua thêm một trận xâm lược thì thành thất thủ.")
		_info_view.header("Hiện có")
		_info_view.gain("Chỗ cho đơn vị lính: %d (gồm doanh trại và cấp thành)" % _state.get_squad_capacity())
		if _state.unlocks.is_open(Unlocks.OFFICERS):
			_info_view.gain("Tướng và mưu sĩ tuyển được: tới %d sao" % _state.castle_level)
			var commander := _state.generals.commander
			_info_view.gain("Tổng tướng: %s" % ("%s %s" % [commander.name, commander.star_text()]
					if commander != null else "chưa có"))
	elif _building != null:
		lines.append(_building.description)
		var place := "Ô (%d, %d), %s%s" % [_origin.x, _origin.y, terrain.display_name if terrain != null else "đất hoang",
				" ◆" if cell.is_key else ""]
		if _building.is_upgradable():
			place += " · Cấp %d/%d" % [cell.building_level, _building.max_level()]
		var most := BuildRules.limit(_building, _state.castle_level)
		if most > 0:
			place += " · Đang có %d/%d" % [BuildRules.count(_state.board, _building), most]
		lines.append(place)
		_fill_building_effects(_info_view, cell, cell.building_level, false)
	_info.text = "\n".join(lines)
	if not _is_castle:
		_refresh_building_upgrade(cell)
		if _forge_box != null:
			_refresh_forge()
		if _research_box != null:
			_refresh_research()
		if _job_box != null:
			_refresh_job()
		if _path_box != null:
			_refresh_paths()
		return
	_refresh_generals()
	_refresh_policies()
	_refresh_prison()
	_refresh_castle_upgrade()


## What a building does at `level`: output per turn (with the share from the fields around it),
## replenishment, effects, units it opens and its upkeep (GDD §8). `next`: the upgrade preview.
func _fill_building_effects(view: RequirementView, cell: CellData, level: int, next: bool) -> void:
	var stopped := not _state.buildings_supplied and not next
	var produced: Dictionary[StringName, int]
	if next:
		produced = Economy.building_yield(_building, cell.is_key, level)
		Economy.add_into(produced, Economy.field_yield(_state.board, _building, _origin))
	else:
		produced = Economy.production(_state.board, _building, cell)
	# Unpaid, the food buildings go on at half (M29a); the others show what they would make.
	var half := stopped and not _state.working_production(cell).is_empty()
	if half:
		produced = _state.working_production(cell)
	var effects := _building.effect_lines(level)
	# New units only in the upgrade preview; the army tab lists what can be recruited now.
	# Units that still need another building are only counted.
	var unlocked: Array[UnitData] = []
	var waiting := 0
	if next:
		for unit in _units_unlocked(level):
			if _other_buildings_ready(unit):
				unlocked.append(unit)
			else:
				waiting += 1
	var has_effects := not produced.is_empty() or _building.replenish_per_level > 0.0 or not effects.is_empty() \
			or (_building.enables_replenishment and level > 1) \
			or not unlocked.is_empty() or waiting > 0 or _building.building_id == KingdomState.FORGE_ID
	if has_effects:
		view.header("Cấp %d nhận được" % level if next else "Tác dụng")
	if next and level == _building.grown_level:
		view.gain("Trở thành %s" % _building.grown_name)
	if not produced.is_empty():
		view.amounts("Mỗi lượt:", produced, true)
		if not next and _building.field_resource != &"":
			var fields := Economy.field_yield(_state.board, _building, _origin)
			view.note("Trong đó từ ô đất xung quanh: %s." % (UiFormat.amounts(fields, _resource_types, true)
					if not fields.is_empty() else "chưa có"))
	if _building.enables_replenishment and KingdomState.reserve_on:
		# M24b (GDD §50b): barracks train the reserve instead of a replenish share.
		var trains := KingdomState.RESERVE_TRAIN_BASE + KingdomState.RESERVE_TRAIN_PER_LEVEL * level
		var room := KingdomState.RESERVE_PER_BARRACKS_LEVEL * level
		view.gain("Luyện %d → %d lính dự bị mỗi lượt" % [trains - KingdomState.RESERVE_TRAIN_PER_LEVEL, trains]
				if next and level > 1 else "Luyện %d lính dự bị mỗi lượt" % trains)
		view.gain("Kho dự bị +%d" % (KingdomState.RESERVE_PER_BARRACKS_LEVEL if next and level > 1 else room))
	elif _building.replenish_per_level > 0.0:
		var share := _percent(_building.replenish_per_level * level)
		view.gain("Tăng tốc hồi quân %s → %s" % [_percent(_building.replenish_per_level * (level - 1)), share]
				if next else "Tăng tốc hồi quân %s" % share)
	if _building.enables_replenishment and level > 1:
		var training := roundi(Experience.TRAINING_XP_PER_LEVEL * (level - 1))
		view.gain("Huấn luyện +%d → +%d kinh nghiệm mỗi lượt" % [training - roundi(Experience.TRAINING_XP_PER_LEVEL), training]
				if next else "Huấn luyện +%d kinh nghiệm mỗi lượt" % training)
		if level == Experience.ELITE_TRAINING_LEVEL:
			view.gain("Huấn luyện lính lên tới %s" % Experience.SQUAD_LEVEL_NAMES.back())
	for effect in effects:
		view.gain(effect)
	for line in _building.path_lines(cell.building_path) if not next else ([] as Array[String]):
		view.gain("%s: %s" % [_name(), line])
	if next and level == BuildingData.PATH_LEVEL and _building.has_paths():
		view.gain("Chọn hướng: %s hoặc %s" % [_building.path_names[0], _building.path_names[1]])
	if _building.building_id == KingdomState.FORGE_ID:
		view.gain("Rèn cùng lúc %d món" % Equipment.forge_columns(level))
		view.gain(_forge_odds_text(level))
	view.units("Mở tuyển:", unlocked)
	if waiting > 0:
		view.note("+%d loại lính khác khi có thêm công trình quân sự." % waiting)
	if has_effects and stopped:
		view.requirement("Chỉ còn một nửa vì thiếu phí duy trì" if half else "Đang ngừng vì thiếu phí duy trì", false)
	elif has_effects and not next and _state.buildings_worn and level >= BuildingData.MATERIAL_FROM:
		view.requirement("Chỉ còn nửa tác dụng vì thiếu vật liệu duy trì", false)
	var upkeep := _building.upkeep_at(level)
	if not upkeep.is_empty():
		view.header("Phí duy trì")
		view.amounts("Mỗi lượt:", upkeep)


## The castle's Upgrade tab: requirements (✓ / ✗), cost, turns and what the new level gives.
func _refresh_castle_upgrade() -> void:
	_upgrade_view.clear()
	var next := _state.next_castle_level()
	if next == null:
		_upgrade.text = "Thành chính đã đạt cấp cao nhất (%d)." % _state.castle_level
		_upgrade_button.disabled = true
		return
	_upgrade.text = "Lên cấp %d" % next.level
	var view := _upgrade_view
	view.header("Yêu cầu")
	if next.required_clans > 0 and KingdomState.castle_needs_clans:
		var united := _state.diplomacy.count_united()
		view.requirement("Thôn tính hoặc liên minh %d vùng gia tộc (đang có %d)" % [next.required_clans, united],
				united >= next.required_clans)
	_builders_requirement(view)
	view.header("Chi phí")
	view.costs(_state.castle_upgrade_cost(), _state.stockpile)
	view.line(&"time", "%d lượt" % _state.castle_upgrade_turns())
	_fill_castle_gains(view, next)
	_upgrade_button.disabled = _state.check_castle_upgrade() != KingdomState.CastleResult.OK


func _fill_castle_gains(view: RequirementView, next: CastleLevelData) -> void:
	view.header("Cấp %d nhận được" % next.level)
	view.gain("+%d chỗ cho đơn vị lính" % next.squad_capacity)
	view.gain("+1 chỗ cho mỗi loại công trình, +1 đội thợ")
	view.gain("Công trình nâng được tới cấp %d" % next.level)
	view.gain("Tuyển tướng và mưu sĩ tới %d sao" % next.level)
	if not _state.realm.active and Generals.cap_for(next.level) > Generals.cap_for(next.level - 1):
		view.gain("Nuôi tối đa %d tướng" % Generals.cap_for(next.level))
	if not _state.realm.active and Advisors.cap_for(next.level) > Advisors.cap_for(next.level - 1):
		view.gain("Nuôi tối đa %d mưu sĩ" % Advisors.cap_for(next.level))
	# M20a: the land tab's next-turn pieces and hold slot.
	var preview := KingdomState.PREVIEW_CASTLE_LEVELS.find(next.level)
	if preview >= 0:
		view.gain("Xem trước %d mảnh đất của lượt sau" % (preview + 1))
	if next.level == KingdomState.HOLD_CASTLE_LEVEL:
		view.gain("Mở ô Giữ: cất một mảnh đất sang lượt sau (phím H)")


## "✓ Đội thợ rảnh (1/3 đang làm)".
func _builders_requirement(view: RequirementView) -> void:
	view.requirement("Có đội thợ rảnh (%d/%d đang làm)" % [_state.builders_busy(), _state.builder_limit()],
			_state.has_free_builder())


## The Upgrade tab of a building: requirements (✓ / ✗), cost, turns and the next level (GDD §8).
## "+1.5%" (one decimal only when needed).
static func _percent(share: float) -> String:
	var text := String.num(share * 100, 1)
	return "+%s%%" % text.trim_suffix(".0")


func _refresh_building_upgrade(cell: CellData) -> void:
	if _upgrade == null:
		return
	_upgrade_view.clear()
	var result := _state.check_building_upgrade(_origin)
	var level := cell.building_level
	if result == KingdomState.UpgradeResult.MAX_LEVEL:
		_upgrade.text = "Đã đạt cấp cao nhất (%d)." % level
		_upgrade_button.disabled = true
		return
	_upgrade.text = "Lên cấp %d" % (level + 1)
	var view := _upgrade_view
	view.header("Yêu cầu")
	var castle_needed := level + 1 + _building.castle_level_gap
	view.requirement("Thành chính cấp %d (đang cấp %d)" % [castle_needed, _state.castle_level],
			_state.castle_level >= castle_needed)
	_builders_requirement(view)
	if result == KingdomState.UpgradeResult.FORGING:
		view.requirement("Xưởng đang rèn: chờ rèn xong", false)
	if result == KingdomState.UpgradeResult.REBELS:
		view.requirement("Quân nổi loạn đang chiếm ô này: thảo phạt trước", false)
	view.header("Chi phí")
	view.costs(_state.building_upgrade_cost(_origin), _state.stockpile)
	view.line(&"time", "%d lượt%s" % [_state.building_upgrade_turns(_origin), _upgrade_pause()])
	_fill_building_effects(view, cell, level + 1, true)
	_upgrade_button.disabled = result != KingdomState.UpgradeResult.OK


## Whether the kingdom already has every other building `unit` needs (so this upgrade alone opens it).
func _other_buildings_ready(unit: UnitData) -> bool:
	for building_id in unit.required_buildings:
		if building_id != _building.building_id \
				and _state.board.highest_building_level(building_id) < unit.required_buildings[building_id]:
			return false
	return true


## The unit types this building opens at exactly `level` (GDD §8, M13); other buildings they also
## need are left to the army tab.
func _units_unlocked(level: int) -> Array[UnitData]:
	var list: Array[UnitData] = []
	for unit: UnitData in _state.units.values():
		if unit.required_buildings.get(_building.building_id, 0) == level:
			list.append(unit)
	return list


## First step of a costly action: the confirmation window (GDD §34) with what it costs and gives.
func _ask(action: Action) -> void:
	match action:
		Action.UPGRADE:
			if _is_castle:
				var next := _state.next_castle_level()
				if next == null:
					return
				ConfirmWindow.ask(self, "Nâng cấp thành chính", "Nâng thành chính lên cấp %d?" % next.level,
						func(view: RequirementView) -> void:
							view.costs(_state.castle_upgrade_cost(), _state.stockpile, "Chi phí:")
							view.line(&"time", "Xong sau %d lượt" % _state.castle_upgrade_turns())
							_fill_castle_gains(view, next),
						"Nâng cấp", _do.bind(action))
			else:
				var cell := _state.board.get_cell(_origin)
				ConfirmWindow.ask(self, "Nâng cấp", "Nâng %s lên cấp %d?" % [_name(), cell.building_level + 1],
						func(view: RequirementView) -> void:
							view.costs(_state.building_upgrade_cost(_origin), _state.stockpile, "Chi phí:")
							view.line(&"time", "Xong sau %d lượt%s" % [_state.building_upgrade_turns(_origin), _upgrade_pause()])
							_fill_building_effects(view, cell, cell.building_level + 1, true),
						"Nâng cấp", _do.bind(action))
		Action.CANCEL_UPGRADE:
			var cell := _state.board.get_cell(_origin)
			var cost := _state.next_castle_level().cost if _is_castle else _building.upgrade_cost(cell.building_level + 1)
			var back := _state.half_refund(cost)
			ConfirmWindow.ask(self, "Hủy nâng cấp", "Hủy nâng cấp? Công trình giữ cấp hiện tại.",
					func(view: RequirementView) -> void:
						view.amounts("Hoàn lại:", back, true)
						view.note("Chỉ hoàn lại một nửa chi phí."),
					"Hủy nâng cấp", _do.bind(action), true)
		Action.DEMOLISH:
			var refund := _state.demolish_refund(_building.building_id)
			ConfirmWindow.ask(self, "Phá hủy", "Phá hủy %s?" % (_name() + (" đang xây" if _turns_left() > 0 else "")),
					func(view: RequirementView) -> void:
						view.amounts("Hoàn lại:", refund, true)
						view.requirement("Không thể hoàn tác", false),
					"Phá hủy", _do.bind(action), true)


func _do(action: Action) -> void:
	match action:
		Action.UPGRADE:
			if _is_castle and _state.upgrade_castle() == KingdomState.CastleResult.OK:
				Sfx.play(&"build")
				construction_started.emit("Bắt đầu nâng thành chính lên cấp %d, xong sau %d lượt." % [
						_state.castle_level + 1, _state.castle_turns])
				close()
			elif not _is_castle and _state.upgrade_building(_origin) == KingdomState.UpgradeResult.OK:
				Sfx.play(&"build")
				construction_started.emit("Bắt đầu nâng %s lên cấp %d, xong sau %d lượt." % [_name(),
						_state.board.get_building_level(_origin) + 1, _turns_left()])
				close()
			else:
				_refresh()
		Action.CANCEL_UPGRADE:
			var refund := _state.cancel_castle_upgrade() if _is_castle else _state.cancel_upgrade(_origin)
			demolished.emit("Đã hủy nâng cấp %s" % ("thành chính" if _is_castle else _name()), refund)
			close()
		Action.MOVE:
			move_requested.emit(_origin)
			close()
		Action.DEMOLISH:
			Sfx.play(&"demolish")
			demolished.emit("Đã phá hủy %s" % _name(), _state.demolish(_origin))
			close()


## The confirmation window for the castle tabs: `question`, optional icon lines from `fill`.
func _ask_custom(question: String, on_confirm: Callable, fill: Callable = Callable(), title: String = "Xác nhận",
		confirm_text: String = "Xác nhận", danger: bool = false) -> void:
	ConfirmWindow.ask(self, title, question, fill, confirm_text, on_confirm, danger)


# --- Forge -------------------------------------------------------------------------------

## Opens the Rèn tab with its first free column set to make `kind`'s `slot` (from an officer's
## Trang bị tab, M14h). While the forge is being built or upgraded the window only shows the
## construction view.
func preset_forge(kind: StringName, slot: StringName) -> void:
	var column := maxi(0, _state.equipment.free_column(_state.forge_level()))
	_forge_picks[column] = {"kind": kind, "slot": slot}
	if _forge_box == null:
		return
	_refresh()


## Three columns side by side (M28a): each makes a new item or merges three; under them the cost and
## odds they share.
func _refresh_forge() -> void:
	for child in _forge_box.get_children():
		_forge_box.remove_child(child)
		child.queue_free()
	var equipment := _state.equipment
	var level := _state.forge_level()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 8)
	_forge_box.add_child(columns)
	for column in Equipment.MAX_COLUMNS:
		columns.add_child(_forge_column(column, level))
	var view := RequirementView.new()
	_forge_box.add_child(view)
	view.requirement("Kho đồ còn chỗ (%d/%d món)" % [equipment.items.size() + equipment.forge_jobs.size(),
			Equipment.MAX_STORAGE], equipment.has_room())
	view.costs(Equipment.forge_cost(level), _state.stockpile, "Mỗi món rèn mới:")
	view.gain(_forge_odds_text(level))


func _forge_odds_text(level: int) -> String:
	var odds := Equipment.forge_odds(level)
	var total := 0
	for weight: int in odds:
		total += weight
	var parts: Array[String] = []
	for rarity in odds.size():
		parts.append("%s %d%%" % [Item.RARITY_NAMES[rarity], roundi(100.0 * odds[rarity] / total)])
	return "1 món ngẫu nhiên: %s" % ", ".join(parts)


func _forge_column(column: int, level: int) -> Control:
	var equipment := _state.equipment
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(150, 262)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	var job := equipment.job_in(column)
	if not job.is_empty():
		_show_forge_job(box, job)
		return card
	if column >= Equipment.forge_columns(level):
		var empty := ItemIcon.new()
		empty.setup(null, 3)
		empty.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(empty)
		box.add_child(_centered("Mở ở xưởng cấp %d" % (column + 1), UiPalette.MUTED))
		return card
	# Who it is for, then which item (pictures), then the two things the column can do, apart.
	var pick := _forge_picks[column]
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 0)
	box.add_child(kinds)
	for kind in Item.KINDS:
		kinds.add_child(_forge_choice("Tướng" if kind == &"general" else "Mưu sĩ", pick.kind == kind, func() -> void:
			pick.kind = kind
			_refresh_forge()))
	box.add_child(_gap(4))
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 6)
	box.add_child(slots)
	for slot in Item.SLOTS:
		slots.add_child(_forge_slot_button(pick, slot))
	box.add_child(_centered(_forge_slot_name(pick.kind, pick.slot), UiPalette.HEADER))
	var start := _button("Rèn", _ask_forge.bind(column, level))
	start.custom_minimum_size = Vector2(0, 42)
	start.disabled = equipment.check_forge(_state.stockpile, level, column) != Equipment.Result.OK
	box.add_child(start)
	var rest := _gap(8)
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(rest)
	box.add_child(HSeparator.new())
	var merge := _button("Ghép", _open_merge.bind(column))
	merge.custom_minimum_size = Vector2(96, 34)
	merge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	merge.disabled = equipment.is_merging()
	box.add_child(merge)
	return card


## One of the three items to pick, as its picture; the chosen one is lit.
func _forge_slot_button(pick: Dictionary, slot: StringName) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = pick.slot == slot
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(46, 46)
	button.tooltip_text = _forge_slot_name(pick.kind, slot)
	var icon := TextureRect.new()
	icon.texture = GameArt.item_icon(_forge_icon(pick.kind, slot))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	icon.modulate = Color.WHITE if pick.slot == slot else Color(1, 1, 1, 0.55)
	button.add_child(icon)
	button.pressed.connect(func() -> void:
		pick.slot = slot
		_refresh_forge())
	return button


## A general's weapon type is rolled when it is finished: a sword stands for it.
func _forge_icon(kind: StringName, slot: StringName) -> StringName:
	return &"kiem" if kind == &"general" and slot == &"weapon" else StringName("%s_%s" % [kind, slot])


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _ask_forge(column: int, level: int) -> void:
	var pick := _forge_picks[column]
	var question := "Rèn %s cho %s?" % [_forge_slot_name(pick.kind, pick.slot).to_lower(),
			"tướng" if pick.kind == &"general" else "mưu sĩ"]
	_ask_custom(question, func() -> void:
		var started := _state.start_forge(pick.kind, pick.slot, column)
		_forge_started(started),
		func(view: RequirementView) -> void:
			view.costs(Equipment.forge_cost(level), _state.stockpile, "Chi phí:")
			view.line(&"time", "Xong sau %d lượt" % Equipment.FORGE_TURNS)
			view.gain(_forge_odds_text(level)), "Rèn đồ", "Rèn")


func _forge_started(result: Equipment.Result) -> void:
	if result == Equipment.Result.OK:
		set_status("Bắt đầu rèn, xong sau %d lượt." % Equipment.FORGE_TURNS)
		Sfx.play(&"forge")
		_refresh_forge()
	else:
		set_status(Equipment.describe(result), false)


func _open_merge(column: int) -> void:
	var window := ForgeMergeWindow.new()
	add_child(window)
	window.open(_state)
	window.chosen.connect(func(items: Array[Item]) -> void:
		_forge_started(_state.equipment.start_merge(_state.forge_level(), items, column)))


## The job in progress in one column: what is being made, for whom, and when it is ready.
func _show_forge_job(box: VBoxContainer, job: Dictionary) -> void:
	if job.has("items"):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for item: Item in job.items:
			var part := ItemIcon.new()
			part.setup(item, 2)
			row.add_child(part)
		box.add_child(row)
		box.add_child(_centered("Đang ghép 1 món %s" % Item.RARITY_NAMES[Equipment.merged_rarity(job.items[0].rarity)]))
	else:
		var icon := ItemIcon.new()
		icon.setup_type(_forge_icon(job.kind, job.slot), 3)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)
		box.add_child(_centered("Đang rèn %s cho %s" % [_forge_slot_name(job.kind, job.slot).to_lower(),
				"tướng" if job.kind == &"general" else "mưu sĩ"]))
	box.add_child(_centered("Còn %d lượt" % job.turns, UiPalette.HEADER))


func _centered(text: String, color: Color = UiPalette.TEXT) -> Label:
	var label := _label(text, 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	return label


func _forge_choice(text: String, chosen: bool, on_pressed: Callable) -> Button:
	var button := _choice_button(text, chosen, on_pressed)
	button.custom_minimum_size = Vector2(0, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


## "Vũ khí (đao, thương…)" for generals, "Quạt / Bút" … for advisors.
func _forge_slot_name(kind: StringName, slot: StringName) -> String:
	if kind == &"advisor":
		return {&"weapon": "Quạt / Bút", &"armor": "Áo bào", &"accessory": "Ấn / Ngọc bội"}[slot]
	return Item.SLOT_NAMES[slot]


func _choice_button(text: String, chosen: bool, on_pressed: Callable) -> Button:
	var button := _button(text, on_pressed)
	button.toggle_mode = true
	button.button_pressed = chosen
	button.custom_minimum_size = Vector2(110, 36)
	return button


# --- Ways and jobs (GDD §54d, M28b) -------------------------------------------------------

func _clear_box(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


## A card with a title and what it gives; returns the box to add the rest to.
func _choice_card(parent: Control, title: String, gains: Array[String]) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var head := _label(title, 18)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_color_override("font_color", ACCENT)
	box.add_child(head)
	var view := RequirementView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(view)
	for text in gains:
		view.gain(text)
	return box


func _card_row(box: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	return row


func _refresh_paths() -> void:
	_clear_box(_path_box)
	var row := _card_row(_path_box)
	for path in [1, 2]:
		var box := _choice_card(row, _building.path_names[path - 1], _building.path_lines(path))
		box.add_child(_button("Chọn", _ask_path.bind(path)))


func _ask_path(path: int) -> void:
	var path_name := _building.path_names[path - 1]
	_ask_custom("%s thành %s?" % [_name(), path_name], func() -> void:
		if _state.choose_path(_origin, path):
			Sfx.play(&"level_up")
			construction_started.emit("Đã lập %s." % path_name)
			close(),
		func(view: RequirementView) -> void:
			for line in _building.path_lines(path):
				view.gain(line)
			view.requirement("Chọn rồi không đổi được", false),
		"Chọn hướng", "Chọn")


func _refresh_job() -> void:
	_clear_box(_job_box)
	match _building.building_id:
		BuildingJobs.TEMPLE:
			_refresh_rites()
		BuildingJobs.MAGISTRATE:
			var order: int = Population.MEMORY[Population.TRIAL]
			var box := _choice_card(_job_box, "Xử án", ["+%d lòng dân, mỗi lượt phai 1" % order] as Array[String])
			_job_button(box, BuildingJobs.TRIAL_COST, _state.jobs.check_trial(_state), func() -> void:
				if _state.jobs.hold_trial(_state) == BuildingJobs.Result.OK:
					_job_done("Đã xử án, dân chúng hài lòng."))
		BuildingJobs.INFIRMARY:
			_refresh_healing()
		BuildingJobs.ACADEMY:
			_refresh_teaching()


func _job_done(text: String) -> void:
	Sfx.play(&"level_up")
	set_status(text)


func _refresh_rites() -> void:
	var jobs := _state.jobs
	if jobs.rite != &"":
		_job_box.add_child(_colored("%s: còn %d lượt" % [BuildingJobs.RITES[jobs.rite].name, jobs.rite_turns], UiPalette.GOOD))
	var row := _card_row(_job_box)
	for id in BuildingJobs.RITES:
		var rite: Dictionary = BuildingJobs.RITES[id]
		var box := _choice_card(row, rite.name, [rite.text] as Array[String])
		_job_button(box, BuildingJobs.RITE_COST, jobs.check_rite(_state), func() -> void:
			if jobs.hold_rite(_state, id) == BuildingJobs.Result.OK:
				_job_done("Đã làm lễ %s." % String(rite.name).to_lower()))


## The cost and the button of a card; while the building rests, the turns left instead.
func _job_button(box: VBoxContainer, cost: Dictionary[StringName, int], result: BuildingJobs.Result, on_pressed: Callable) -> void:
	var left := _state.jobs.rest_left(_state, _building.building_id)
	if left > 0:
		box.add_child(_centered("Làm lại sau %d lượt" % left, UiPalette.HEADER))
		return
	var view := RequirementView.new()
	view.costs(cost, _state.stockpile, "Chi phí:")
	box.add_child(view)
	var button := _button("Làm", on_pressed)
	button.disabled = result != BuildingJobs.Result.OK
	box.add_child(button)


func _refresh_healing() -> void:
	var left := _state.jobs.rest_left(_state, _building.building_id)
	if left > 0:
		_job_box.add_child(_colored("Làm lại sau %d lượt" % left, UiPalette.HEADER))
	var hurt := BuildingJobs.wounded(_state)
	if hurt.is_empty():
		_job_box.add_child(_muted("Không có ai bị thương."))
	for officer in hurt:
		var button := _button("Chữa", func() -> void:
			if _state.jobs.heal(_state, officer) == BuildingJobs.Result.OK:
				_job_done("%s đã khỏi." % officer.name))
		button.disabled = _state.jobs.check_heal(_state, officer) != BuildingJobs.Result.OK
		_job_box.add_child(_officer_job_row(officer, "Bị thương, còn %d lượt" % officer.wounded_turns,
				BuildingJobs.heal_cost(officer), button))


func _refresh_teaching() -> void:
	var learning := BuildingJobs.student(_state)
	if learning != null:
		_job_box.add_child(_officer_job_row(learning, "Đang học: còn %d lượt, nhận %d kinh nghiệm" % [
				learning.study_turns, learning.study_xp], {}, null))
		return
	var view := RequirementView.new()
	view.gain("+%d kinh nghiệm sau %d lượt, trong lúc học không làm việc khác" % [
			BuildingJobs.teach_xp(_state.board.get_building_level(_origin)), BuildingJobs.TEACH_TURNS])
	view.costs(BuildingJobs.TEACH_COST, _state.stockpile, "Chi phí:")
	_job_box.add_child(view)
	var pupils := BuildingJobs.pupils(_state)
	if pupils.is_empty():
		_job_box.add_child(_muted("Chưa có ai học được lúc này."))
	for officer in pupils:
		var button := _button("Cho học", func() -> void:
			if _state.jobs.teach(_state, officer) == BuildingJobs.Result.OK:
				_job_done("%s bắt đầu học." % officer.name))
		button.disabled = _state.jobs.check_teach(_state, officer) != BuildingJobs.Result.OK
		_job_box.add_child(_officer_job_row(officer, officer.level_text(), {}, button))


## Portrait, name, one line and what it costs, then the button.
func _officer_job_row(officer: Officer, line: String, cost: Dictionary[StringName, int], button: Button) -> Control:
	var portrait := PortraitView.new()
	portrait.setup(officer, CANDIDATE_PORTRAIT_SCALE)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := _label("%s %s · %s" % [officer.name, officer.star_text(), "Tướng" if officer is General else "Mưu sĩ"], 15)
	head.add_theme_color_override("font_color", officer.name_color())
	column.add_child(head)
	column.add_child(_muted(line))
	if not cost.is_empty():
		var view := RequirementView.new()
		view.costs(cost, _state.stockpile, "Chi phí:")
		column.add_child(view)
	var row := _row([portrait, column])
	if button != null:
		button.custom_minimum_size = Vector2(110, 40)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	return row


# --- Techniques (the Học quán) -------------------------------------------------------------

## Three columns, one per branch, a card per technique from tier 1 down.
func _refresh_research() -> void:
	for child in _research_box.get_children():
		_research_box.remove_child(child)
		child.queue_free()
	var grid := GridContainer.new()
	grid.columns = Research.BRANCHES.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_research_box.add_child(grid)
	for branch in Research.BRANCHES:
		var head := _label(branch, 15)
		head.add_theme_color_override("font_color", ACCENT)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(head)
	for tier in Research.TIERS:
		for branch in Research.BRANCHES.size():
			grid.add_child(_tech_card(Research.at(branch, tier)))


func _tech_card(id: StringName) -> Control:
	var research := _state.research
	var tech := Research.LIST[id]
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(150, 0)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)
	box.add_child(_label(tech.name, 15))
	box.add_child(_label(tech.text, 13))
	var missing := research.missing(id)
	if research.has(id):
		box.add_child(_colored("Đã nghiên cứu", UiPalette.GOOD))
	elif research.current == id:
		box.add_child(_colored("Đang nghiên cứu: còn %d lượt" % research.turns_left, ACCENT))
	elif not missing.is_empty() or _state.castle_level < Research.castle_level_for(id):
		var needs: Array[String] = []
		for need in missing:
			needs.append(Research.LIST[need].name)
		if _state.castle_level < Research.castle_level_for(id):
			needs.append("thành cấp %d" % Research.castle_level_for(id))
		box.add_child(_colored("Cần %s" % ", ".join(needs), UiPalette.WARNING))
	else:
		var button := _button("Nghiên cứu", _ask_research.bind(id))
		button.custom_minimum_size = Vector2(0, 34)
		button.disabled = research.current != &""
		box.add_child(button)
	return card


func _colored(text: String, color: Color) -> Label:
	var label := _label(text, 13)
	label.add_theme_color_override("font_color", color)
	return label


func _ask_research(id: StringName) -> void:
	_ask_custom("Nghiên cứu %s?" % Research.LIST[id].name, func() -> void:
		var started := _state.research.start(_state, id)
		if started == Research.Result.OK:
			set_status("Bắt đầu nghiên cứu %s, xong sau %d lượt." % [Research.LIST[id].name, _state.research.turns_left])
			Sfx.play(&"build")
		elif started == Research.Result.CANNOT_AFFORD:
			set_status("Không đủ tài nguyên.", false),
		func(view: RequirementView) -> void:
			view.line(&"gain", Research.LIST[id].text, UiPalette.GOOD)
			view.costs(Research.cost(id), _state.stockpile, "Chi phí:")
			view.line(&"time", "Xong sau %d lượt" % Research.turns_for(_state, id)), RESEARCH_TAB, "Nghiên cứu")


# --- National policies (castle only) ------------------------------------------------------

## The slots, then every policy by group: two cards a row with its gain, its burden and a button.
func _refresh_policies() -> void:
	for child in _policy_box.get_children():
		_policy_box.remove_child(child)
		child.queue_free()
	var policies := _state.policies
	var slots := Policies.slots(_state)
	_policy_box.add_child(_label("Ô Quốc sách: %d/%d" % [policies.active.size(), slots] if slots > 0
			else "Ô Quốc sách đầu tiên mở khi thăng %s." % Renown.RANK_NAMES[1], 15))
	var upkeep := RequirementView.new()
	upkeep.amounts("Duy trì mỗi Quốc sách, mỗi lượt:", Policies.upkeep_each(_state))
	if not policies.supplied:
		upkeep.requirement("Đang ngừng vì thiếu phí duy trì", false)
	_policy_box.add_child(upkeep)
	for group in Policies.GROUPS.size():
		var head := RequirementView.new()
		head.header(Policies.GROUPS[group])
		head.costs(Policies.cost(_state, group), _state.stockpile, "Ban hành:")
		_policy_box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		_policy_box.add_child(grid)
		for id in Policies.LIST:
			if Policies.LIST[id].group == group:
				grid.add_child(_policy_card(id))


func _policy_card(id: StringName) -> Control:
	var policies := _state.policies
	var policy := Policies.LIST[id]
	var enacted := policies.active.has(id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)
	var title := _label(policy.name, 15)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var locked := policies.turns_locked(id, _state.turn)
	var button := _button("Ban hành", _ask_enact.bind(id))
	button.disabled = policies.check_enact(_state, id) != Policies.Result.OK
	if enacted:
		title.add_theme_color_override("font_color", ACCENT)
		button = _button("Bãi bỏ" if locked == 0 else "Còn %d lượt" % locked, _ask_repeal.bind(id))
		button.disabled = locked > 0
	button.custom_minimum_size = Vector2(104, 34)
	box.add_child(_row([title, button]))
	var view := RequirementView.new()
	_policy_lines(view, id)
	box.add_child(view)
	return card


func _policy_lines(view: RequirementView, id: StringName) -> void:
	view.line(&"gain", Policies.LIST[id].gain, UiPalette.GOOD)
	view.line(&"cross", Policies.LIST[id].burden, UiPalette.WARNING)


func _ask_enact(id: StringName) -> void:
	_ask_custom("Ban hành %s?" % Policies.LIST[id].name, func() -> void:
		if _state.policies.enact(_state, id) == Policies.Result.OK:
			set_status("Đã ban hành %s." % Policies.LIST[id].name)
			Sfx.play(&"level_up"),
		func(view: RequirementView) -> void:
			_policy_lines(view, id)
			view.costs(Policies.cost(_state, Policies.LIST[id].group), _state.stockpile, "Chi phí:")
			view.amounts("Duy trì mỗi lượt:", Policies.upkeep_each(_state))
			view.line(&"time", "Giữ ít nhất %d lượt" % Policies.MIN_TURNS), POLICY_TAB, "Ban hành")


func _ask_repeal(id: StringName) -> void:
	_ask_custom("Bãi bỏ %s?" % Policies.LIST[id].name, func() -> void:
		if _state.policies.repeal(_state, id) == Policies.Result.OK:
			set_status("Đã bãi bỏ %s." % Policies.LIST[id].name),
		func(view: RequirementView) -> void:
			view.note("Không hoàn lại chi phí ban hành."), POLICY_TAB, "Bãi bỏ", true)


# --- Prison (castle only, GDD §52a, M26a) ---------------------------------------------------

func _refresh_prison() -> void:
	var prison := _state.prison
	for child in _prison_box.get_children():
		_prison_box.remove_child(child)
		child.queue_free()
	_prison_box.add_child(_muted("Tù binh (tướng, mưu sĩ địch): %d/%d. Mỗi lượt thử chiêu hàng mỗi người một lần." % [
			prison.captives.size(), Prison.CAPACITY]))
	if prison.captives.is_empty():
		_prison_box.add_child(_muted("Ngục đang trống."))
	for captive in prison.captives:
		var general := captive.officer
		var buttons: Array = []
		var recruit := _button("Chiêu hàng", _try_recruit.bind(captive))
		var check := prison.check_recruit(_state, captive)
		recruit.disabled = check != Prison.Result.OK
		buttons.append(recruit)
		if Prison.can_bargain(captive):
			var bargain := prison.check_bargain(_state, captive) == Prison.Result.OK
			var ransom := Prison.ransom(captive)
			var release := _button("Thả", _ask_custom.bind("Thả %s về?" % general.name, _release.bind(captive),
					func(view: RequirementView) -> void:
						view.note("Quan hệ với %s +%d." % [Prison.origin_text(_state, captive), Prison.RELEASE_RELATION]), "Thả tù binh", "Thả"))
			release.disabled = not bargain
			buttons.append(release)
			var ransom_button := _button("Đòi chuộc", _ask_custom.bind("Đòi chuộc %s?" % general.name, _ransom.bind(captive),
					func(view: RequirementView) -> void:
						view.amounts("Thu về:", ransom, true), "Đòi chuộc", "Đòi chuộc"))
			ransom_button.disabled = not bargain
			buttons.append(ransom_button)
		var execute := _button("Chém", _ask_custom.bind("Chém %s?" % general.name, _execute.bind(captive),
				_execute_lines.bind(captive), "Xử chém", "Chém", true))
		buttons.append(execute)
		for button: Button in buttons:
			button.custom_minimum_size = PRISON_BUTTON_SIZE
			button.size_flags_horizontal = Control.SIZE_FILL
		var reason := ""
		match check:
			Prison.Result.TRIED:
				reason = "Lượt này đã thử chiêu hàng."
			Prison.Result.NO_ROOM:
				reason = ("Đã đủ %d mưu sĩ." % _state.advisors.max_advisors) if general is Advisor \
					else ("Đã đủ %d tướng." % _state.generals.max_generals)
			Prison.Result.CANNOT_AFFORD:
				reason = "Không đủ tài nguyên để chiêu hàng."
		var text := "%s · %s · %s %d lượt" % [general.name + " " + general.star_text(),
				Prison.origin_text(_state, captive), "con tin," if captive.hostage else "bị giam",
				captive.turns_held(_state.turn)]
		text += "\n" + captive_stats(general)
		var row := _candidate_row(general, text, reason, [], Prison.recruit_cost(captive), {}, "Chiêu hàng:")
		# Every captive's buttons on the same 2 × 2 grid of equal buttons, so the rows line up.
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		grid.custom_minimum_size.x = PRISON_BUTTON_SIZE.x * 2 + 6
		grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for button: Button in buttons:
			grid.add_child(button)
		row.add_child(grid)
		_prison_box.add_child(row)
	_add_hostages_abroad()


## A captive's stats line: a general's might and command, an advisor's three stats; the passive.
static func captive_stats(officer: Officer) -> String:
	if officer is Advisor:
		var advisor := officer as Advisor
		return "Nội chính %d · Ngoại giao %d · Mưu lược %d · Nội tại %s" % [advisor.admin, advisor.diplomacy,
				advisor.strategy, AdvisorPassive.passive_name(advisor.passive)]
	var general := officer as General
	return "Võ lực %d · Thống suất %d · Nội tại %s" % [general.might, general.command,
			GeneralPassive.passive_name(general.passive)]


## M27a: our officers held as hostages by clans, each with a ransom button.
func _add_hostages_abroad() -> void:
	var hostages := _state.hostages
	if hostages.abroad.is_empty():
		return
	_prison_box.add_child(HSeparator.new())
	_prison_box.add_child(_muted("Người của ta đang làm con tin: chuộc về được sau %d lượt, về thì trung thành còn một nửa. Ta tuyên chiến với nơi giữ họ thì họ bị giết." % Hostages.RANSOM_WAIT))
	for entry in hostages.abroad:
		var officer := entry.officer
		var clan_name: String = _state.diplomacy.clans[entry.clan].data.display_name if _state.diplomacy.clans.has(entry.clan) else "Gia tộc"
		var check := hostages.check_ransom(_state, entry)
		var label := "Đón về" if entry.free else "Chuộc về"
		var button := _button(label, _ransom_hostage.bind(entry))
		button.disabled = check != Hostages.Result.OK
		button.custom_minimum_size = PRISON_BUTTON_SIZE
		var reason := "" if check == Hostages.Result.OK else Hostages.describe(check)
		var where := "%s đã mất, được thả tự do" % clan_name if entry.free else "ở %s từ lượt %d" % [clan_name, entry.turn]
		if check == Hostages.Result.TOO_SOON:
			reason = "Còn %d lượt nữa mới chuộc được." % entry.turns_left(_state.turn)

		var text := "%s %s · %s" % [officer.name, officer.star_text(), where]
		var row := _candidate_row(officer, text, reason, [], Hostages.ransom_cost(entry), {}, "Tiền chuộc:")
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
		_prison_box.add_child(row)


func _ransom_hostage(entry: Hostages.Abroad) -> void:
	var name := entry.officer.name
	if _state.hostages.ransom(_state, entry):
		set_status("%s đã về." % name)
		Sfx.play(&"level_up")


func _execute_lines(view: RequirementView, captive: Prison.Captive) -> void:
	match captive.kind:
		Prison.CLAN:
			var extra := Prison.HOSTAGE_EXECUTE_RELATION if captive.hostage else 0
			var extra_others := Prison.HOSTAGE_EXECUTE_OTHERS if captive.hostage else 0
			view.note("Quan hệ với %s %d, các gia tộc khác %d%s." % [Prison.origin_text(_state, captive),
					Prison.EXECUTE_RELATION + extra, Prison.EXECUTE_OTHERS + extra_others,
					"; quân của họ mất nhuệ khí tới khi có tướng mới" if captive.officer is General else ""])
			if captive.hostage:
				view.note("Chém con tin là phản bội lời giao ước: mọi gia tộc giận nặng hơn.")
		Prison.NATION:
			view.note("Quan hệ với %s %d." % [Prison.origin_text(_state, captive), Prison.EXECUTE_RELATION])
		Prison.BANDITS when captive.officer is General:
			view.note("Đạo tặc yếu đi và ít cướp phá trong %d lượt." % EventBattles.BANDIT_WIN_TURNS)


func _try_recruit(captive: Prison.Captive) -> void:
	var name := captive.officer.name
	if _state.prison.try_recruit(_state, captive):
		set_status("%s đã quy hàng!" % name)
		Sfx.play(&"level_up")
	else:
		set_status("%s không chịu quy hàng." % name, false)


func _release(captive: Prison.Captive) -> void:
	var name := captive.officer.name
	if _state.prison.release(_state, captive):
		set_status("Đã thả %s." % name)


func _ransom(captive: Prison.Captive) -> void:
	var name := captive.officer.name
	if _state.prison.take_ransom(_state, captive):
		set_status("Đã nhận tiền chuộc %s." % name)
		Sfx.play(&"coins")


func _execute(captive: Prison.Captive) -> void:
	var name := captive.officer.name
	if _state.prison.execute(_state, captive):
		set_status("Đã xử chém %s." % name)


# --- Generals (castle only) ---------------------------------------------------------------

func _refresh_generals() -> void:
	var generals := _state.generals
	var advisors := _state.advisors
	for child in _recruit_box.get_children():
		_recruit_box.remove_child(child)
		child.queue_free()
	_recruit_box.add_child(_muted("Ứng viên tướng và mưu sĩ tới %d sao (cấp thành). Đang có %d/%d tướng, %d/%d mưu sĩ. Danh sách mới sau %d lượt." % [
			_state.castle_level, generals.generals.size(), generals.max_generals, advisors.advisors.size(),
			advisors.max_advisors, maxi(0, Generals.CANDIDATE_TURNS - (_state.turn - generals.candidates_turn))]))
	for i in generals.candidates.size():
		var candidate := generals.candidates[i]
		var is_advisor := candidate is Advisor
		var role := "mưu sĩ" if is_advisor else "tướng"
		var cost := generals.cost_of(candidate)
		var result := generals.check_recruit(_state.stockpile, i)
		var hire_upkeep := generals.ranks[candidate.stars].upkeep
		var button := _button("Tuyển", _ask_custom.bind("Tuyển %s %s %s?" % [role, candidate.name, candidate.star_text()],
				_recruit.bind(i), func(view: RequirementView) -> void:
					view.costs(cost, _state.stockpile, "Chi phí:")
					view.amounts("Phí nuôi mỗi lượt:", hire_upkeep), "Chiêu hiền", "Tuyển"))
		button.disabled = result != Generals.RecruitResult.OK
		button.custom_minimum_size = Vector2(110, 44)
		var reason := ""
		if result == Generals.RecruitResult.NO_ROOM:
			reason = "Đã đủ %d mưu sĩ." % advisors.max_advisors if is_advisor else "Đã đủ %d tướng." % generals.max_generals
		var upkeep := generals.ranks[candidate.stars].upkeep
		if is_advisor:
			_recruit_box.add_child(_advisor_row(candidate as Advisor, reason, [button], cost, upkeep))
		else:
			_recruit_box.add_child(_general_row(candidate as General, reason, [button], cost, upkeep))
	var refresh := _button("Làm mới ngay (%s)" % UiFormat.amounts(Generals.REFRESH_COST, _resource_types),
			_ask_custom.bind("Đổi danh sách ứng viên ngay?", _buy_refresh, func(view: RequirementView) -> void:
				view.costs(Generals.REFRESH_COST, _state.stockpile, "Chi phí:"), "Làm mới ứng viên", "Làm mới"))
	refresh.disabled = not _state.stockpile.can_afford(Generals.REFRESH_COST)
	_recruit_box.add_child(refresh)


## Name, stars, the three stats and the stratagems, plus a line and buttons.
func _advisor_row(advisor: Advisor, extra: String, buttons: Array, cost: Dictionary[StringName, int] = {},
		upkeep: Dictionary[StringName, int] = {}) -> Control:
	var names: Array[String] = []
	for id in advisor.stratagems:
		var stratagem: StratagemData = _state.advisors.stratagems.get(id)
		names.append(stratagem.display_name if stratagem != null else String(id))
	var text := "Mưu sĩ %s %s · Nội chính %d · Ngoại giao %d · Mưu lược %d\nMưu kế: %s" % [advisor.name,
			advisor.star_text(), advisor.admin, advisor.diplomacy, advisor.strategy, ", ".join(names)]
	text += "\nNội tại %s: %s" % [AdvisorPassive.passive_name(advisor.passive),
			AdvisorPassive.describe(advisor.passive, advisor.passive_rank())]
	return _candidate_row(advisor, text, extra, buttons, cost, upkeep)


## Name, stars, stats and passive (M20e), plus a line and buttons.
func _general_row(general: General, extra: String, buttons: Array, cost: Dictionary[StringName, int] = {},
		upkeep: Dictionary[StringName, int] = {}) -> Control:
	var text := "%s %s · Võ lực %d · Thống suất %d" % [general.name, general.star_text(), general.might, general.command]
	text += "\nNội tại %s: %s" % [GeneralPassive.passive_name(general.passive),
			GeneralPassive.describe(general.passive, GeneralTree.rank(general, GeneralTree.PASSIVE))]
	return _candidate_row(general, text, extra, buttons, cost, upkeep)


## Portrait, then the text and a muted line, then the buttons.
## `cost` / `upkeep` show as resource chips (green or red by the stockpile) under the text.
func _candidate_row(officer: Officer, text: String, extra: String, buttons: Array,
		cost: Dictionary[StringName, int] = {}, upkeep: Dictionary[StringName, int] = {},
		cost_caption := "Giá:") -> Control:
	var portrait := PortraitView.new()
	portrait.setup(officer, CANDIDATE_PORTRAIT_SCALE)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _label(text, 14)
	name_label.add_theme_color_override("font_color", officer.name_color())
	column.add_child(name_label)
	column.add_child(_muted(LifeWish.line(officer)))
	if not cost.is_empty():
		var view := RequirementView.new()
		view.costs(cost, _state.stockpile, cost_caption)
		view.amounts("Nuôi mỗi lượt:", upkeep)
		column.add_child(view)
	if extra != "":
		column.add_child(_muted(extra))
	var row := _row([portrait, column])
	for button: Button in buttons:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	return row


func _muted(text: String) -> Label:
	var label := _label(text, 13)
	label.add_theme_color_override("font_color", MUTED_COLOR)
	return label


func _recruit(index: int) -> void:
	var name := _state.generals.candidates[index].name
	if _state.generals.recruit(_state.stockpile, index) == Generals.RecruitResult.OK:
		set_status("%s đã gia nhập!" % name)
		Sfx.play(&"level_up")


func _buy_refresh() -> void:
	_state.generals.buy_refresh(_state.stockpile, _state.castle_level, _state.turn)

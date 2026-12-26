class_name OfficerWindow
extends ModalWindow
## Phủ tướng sĩ (GDD §46.6, M20g): every general and advisor in one window, opened on one of them.
## Left: the roster (portrait, name, stars, role, "●" while points are left or a limit break is
## possible); picking a row shows that officer without closing the window. Middle: their name and
## the tabs Tổng quan (stats with item bonuses, passive, skill or stratagems, level, limit break,
## upkeep), Kỹ năng (the tree: GeneralTree M20e / AdvisorTree M20f, Tẩy tủy) and Trang bị (M12e:
## slots, storage, swaps, the forge). Right, "Giao việc": portrait, role, Tỉ thí / Đấu trí, Làm
## tổng tướng or the posts, in the realm phase the army an advisor follows as strategist (Realm,
## M20g), and Sa thải. ← / → pick the previous / next officer of the roster.

const STAT_BAR_WIDTH := 160
## The tab pages keep this height whatever they show (their content scrolls).
const TABS_HEIGHT := 480
## Kỹ năng tab: the passive line keeps two lines of room and the details beside the tree scroll
## in a box as tall as the tree, so picking a node never changes the tab's layout.
const PASSIVE_HEIGHT := 48
## The window's share of the screen width (one size for every officer and tab).
const WIDTH_SHARE_OFFICER := 0.96
## The roster (left) and the Giao việc column (right) keep these widths.
const LIST_WIDTH := 220
const SIDE_WIDTH := 210
const LIST_ROW_HEIGHT := 58
## The roster's mark for unspent points or a possible limit break.
const NOTICE_COLOR := Color("d23a2a")

## "Đến xưởng rèn" in the Trang bị tab: the kingdom scene opens the forge's Rèn tab for this
## officer's kind and the slot shown (M14h).
signal forge_requested(kind: StringName, slot: StringName)
## "Tỉ thí" for a general (Spar, M16j): the kingdom scene closes this window and opens the SparScreen.
signal spar_requested(general: General)
## "Đấu trí" for an advisor (MemoryMatch, M16k): the kingdom scene closes this window and opens
## the MemoryScreen.
signal memory_requested(advisor: Advisor)

## Two lines for what an advisor's post does, and the worn item's lines (more only with a set).
const POST_HEIGHT := 38.0
const WORN_HEIGHT := 84.0

var _state: KingdomState
var _officer: Officer
var _resource_types: Array[ResourceTypeData] = ResourceTypeData.load_all()
var _tabs: TabContainer
var _stats: VBoxContainer
var _name_label: Label
var _list: VBoxContainer
var _side: VBoxContainer
var _equip_box: VBoxContainer
## The Kỹ năng tab and the tree node shown there.
var _skills_box: VBoxContainer
var _tree_node: StringName = GeneralTree.MIGHT
## The slot shown in the Trang bị tab.
var _slot: StringName = &"weapon"


func open(state: KingdomState, officer: Officer) -> void:
	_state = state
	var body := build_frame("Phủ tướng sĩ", UiPalette.HEADER, WIDTH_SHARE_OFFICER)
	var row := _row([])
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	_list = _column(row, LIST_WIDTH)
	_main_column(row)
	_side = _column(row, SIDE_WIDTH)
	state.generals.changed.connect(_refresh)
	state.advisors.changed.connect(_refresh)
	state.equipment.changed.connect(_refresh)
	# Cost chips turn green or red with the stockpile (RequirementView, M16c).
	state.stockpile.changed.connect(_refresh)
	show_officer(officer)


## Shows `officer` in this window (same tab).
func show_officer(officer: Officer) -> void:
	if officer != _officer:
		_tree_node = GeneralTree.MIGHT if officer is General else AdvisorTree.ADMIN
		_slot = &"weapon"
	_officer = officer
	_refresh()


## A fixed-width column that scrolls as tall as the tabs.
func _column(row: HBoxContainer, width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.custom_minimum_size = Vector2(width, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	return box


func _main_column(row: HBoxContainer) -> void:
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(main)
	_name_label = _label("", 18, false)
	main.add_child(_name_label)
	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flex(_tabs, TABS_HEIGHT)
	main.add_child(_tabs)
	_stats = _tab(_tabs, "Tổng quan")
	_skills_box = _tab(_tabs, "Kỹ năng")
	_equip_box = _tab(_tabs, "Trang bị")


## Generals, then advisors: the roster's order.
func _all_officers() -> Array[Officer]:
	var result: Array[Officer] = []
	result.append_array(_state.generals.generals)
	result.append_array(_state.advisors.advisors)
	return result


## Shows the officer `step` places away in the roster (wrapping around).
func _switch(step: int) -> void:
	var officers := _all_officers()
	var index := officers.find(_officer)
	if officers.size() < 2 or index == -1:
		return
	show_officer(officers[posmod(index + step, officers.size())])


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_switch(-1 if event.keycode == KEY_LEFT else 1)
		get_viewport().set_input_as_handled()
		return
	super(event)


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	tabs.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The scrollbar's room is always kept, so a page growing past the bottom never narrows it.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	margin.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	return box


static func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if not _is_still_here():
		var left := _all_officers()
		if left.is_empty():
			close()
			return
		_officer = left[0]
	_name_label.text = "%s %s" % [_officer.name, _officer.star_text()]
	_name_label.add_theme_color_override("font_color", _officer.name_color())
	_fill_list()
	_fill_side()
	_clear(_stats)
	if _officer is General:
		_fill_general(_officer as General)
	else:
		_fill_advisor(_officer as Advisor)
	_add_loyalty()
	_stats.add_child(_muted(_officer.level_text()))
	_add_limit_break()
	if _officer.points > 0:
		var points := _label("Còn %d điểm cộng: nâng chỉ số hoặc kỹ năng ở tab Kỹ năng." % _officer.points, 13)
		points.add_theme_color_override("font_color", UiPalette.ACCENT)
		_stats.add_child(points)
	var upkeep := RequirementView.new()
	upkeep.amounts("Phí nuôi mỗi lượt:", _state.generals.ranks[_officer.stars].upkeep)
	_stats.add_child(upkeep)
	_fill_skills(_officer)
	_fill_equipment()


# --- Roster (M20g) --------------------------------------------------------------------------

func _fill_list() -> void:
	_clear(_list)
	var generals := _state.generals
	_list.add_child(_section("Tướng (%d/%d)" % [generals.generals.size(), generals.max_generals]))
	for general in generals.generals:
		_list.add_child(_list_row(general))
	var advisors := _state.advisors
	_list.add_child(_section("Mưu sĩ (%d/%d)" % [advisors.advisors.size(), advisors.max_advisors]))
	for advisor in advisors.advisors:
		_list.add_child(_list_row(advisor))


func _section(text: String) -> Label:
	var label := _label(text, 15, false)
	label.add_theme_color_override("font_color", UiPalette.HEADER)
	return label


## A row like a button (on release, so dragging the list scrolls it): face, name, role; the
## officer shown sits on wood.
func _list_row(officer: Officer) -> Control:
	var chosen := officer == _officer
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"WoodPanel" if chosen else &"InsetPanel"
	panel.custom_minimum_size = Vector2(0, LIST_ROW_HEIGHT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and Rect2(Vector2.ZERO, panel.size).has_point(event.position):
			show_officer(officer))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var face := PortraitView.new()
	face.setup(officer, 0.5)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var title := FitLabel.of(officer.name, 13, UiPalette.ON_WOOD if chosen else officer.name_color())
	var role := _label("%d★ · %s" % [officer.stars, role_text(_state, officer)], 11, false)
	role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for label in [title, role]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if chosen:
			label.theme_type_variation = &"WoodLabel"
		column.add_child(label)
	if not chosen:
		role.add_theme_color_override("font_color", MUTED_COLOR)
	if officer.points > 0 or _state.check_limit_break(officer) == LimitBreak.Result.OK:
		var mark := _label("●", 14, false)
		mark.add_theme_color_override("font_color", NOTICE_COLOR)
		mark.tooltip_text = "Còn điểm cộng" if officer.points > 0 else "Có thể đột phá"
		row.add_child(mark)
	return panel


## "Tổng tướng" / "Dự bị", the post or "Quân sư", then away or wounded.
## M27b: the general's corps honor title and wins, with the next level's goal.
static func honor_text(general: General) -> String:
	var title := Honors.title(general)
	var next := Honors.next_wins(general)
	var wins := "%d trận thắng cùng bộ" % general.honor_wins + (" (bậc sau: %d)" % next if next > 0 else "")
	return ("Danh hiệu: %s · %s" % [title, wins]) if title != "" else ("Chiến công: " + wins)


static func role_text(state: KingdomState, officer: Officer) -> String:
	var role := ""
	if officer is General:
		role = "Tổng tướng" if officer == state.generals.commander else "Dự bị"
	elif state.realm.strategist_of(officer as Advisor) != null:
		role = "Quân sư"
	else:
		var post: StringName = (officer as Advisor).post
		role = Advisors.POST_NAMES[post] if post != Advisor.NO_POST else "Chưa giữ chức"
	if Loyalty.tier(officer) < 2:
		role += " · " + Loyalty.tier_name(officer).to_lower()
	if officer.away and not role.begins_with("Quân sư"):
		return "%s · %s" % [role, officer.away_title()]
	if officer.wounded_turns > 0:
		return "%s · bị thương %d lượt" % [role, officer.wounded_turns]
	return role


# --- Giao việc (M20g) -------------------------------------------------------------------------

func _fill_side() -> void:
	_clear(_side)
	var holder := CenterContainer.new()
	var portrait := PortraitView.new()
	portrait.setup(_officer, 1.5)
	holder.add_child(portrait)
	_side.add_child(holder)
	var role := _label(role_text(_state, _officer), 14)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side.add_child(role)
	if _officer is General:
		var honor := _label(honor_text(_officer as General), 13)
		honor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		honor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		honor.add_theme_color_override("font_color", UiPalette.ACCENT if Honors.level(_officer) > 0 else MUTED_COLOR)
		_side.add_child(honor)
	if _state.unlocks.is_open(Unlocks.GAMES):
		_add_spar()
	_add_reward()
	_side.add_child(HSeparator.new())
	_side.add_child(_section("Giao việc"))
	if _officer is General:
		var general := _officer as General
		var commander := _side_button("Làm tổng tướng", _make_commander)
		commander.disabled = general == _state.generals.commander or general.away
		if general == _state.generals.commander:
			commander.tooltip_text = "Đang là tổng tướng."
	else:
		_fill_posts(_officer as Advisor)
	_side.add_child(HSeparator.new())
	var dismiss := _side_button("Sa thải", _dismiss)
	dismiss.disabled = _officer.away
	dismiss.add_theme_color_override("font_color", UiPalette.WARNING)
	if _officer.away:
		_side.add_child(_muted("Đang vắng mặt: không sa thải được."))


func _side_button(text: String, on_pressed: Callable) -> Button:
	var button := _button(text, on_pressed)
	button.custom_minimum_size = Vector2(0, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	_side.add_child(button)
	return button


## Tỉ thí (generals) or Đấu trí (advisors) and why not / the XP it gives.
func _add_spar() -> void:
	var general := _officer is General
	var button := _side_button("Tỉ thí" if general else "Đấu trí", func() -> void:
		close()
		if _officer is General:
			spar_requested.emit(_officer as General)
		else:
			memory_requested.emit(_officer as Advisor))
	button.tooltip_text = "Tỉ thí võ công với một võ nhân giang hồ để lấy kinh nghiệm." if general \
			else "Đấu trí lật thẻ với Chúa công để lấy kinh nghiệm."
	var reason := ""
	if general:
		var spar := _state.check_spar(_officer as General)
		button.disabled = spar != Spar.Result.OK
		reason = Spar.describe(spar, _officer as General, _state.turn) if spar != Spar.Result.OK \
				else "Thắng +%d KN, thua +%d KN" % [Spar.xp_reward(_officer as General, true), Spar.xp_reward(_officer as General, false)]
	else:
		var advisor := _officer as Advisor
		var memory := _state.check_memory(advisor)
		button.disabled = memory != MemoryMatch.Result.OK
		reason = MemoryMatch.describe(memory, advisor, _state.turn) if memory != MemoryMatch.Result.OK \
				else "Chúa công thắng +%d KN, thua +%d KN" % [MemoryMatch.xp_reward(advisor, true), MemoryMatch.xp_reward(advisor, false)]
	var line := _muted(reason)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side.add_child(line)


## Ban thưởng (Loyalty, M21f): why not, or what it gives.
func _add_reward() -> void:
	var button := _side_button("Ban thưởng", _ask_reward)
	var result := Loyalty.check_reward(_state, _officer)
	button.disabled = result == Loyalty.Result.FULL or result == Loyalty.Result.COOLDOWN
	var reason := "+%d trung thành" % Loyalty.REWARD
	if result == Loyalty.Result.FULL:
		reason = "Trung thành đã tối đa"
	elif result == Loyalty.Result.COOLDOWN:
		reason = "Chờ %d lượt nữa" % Loyalty.reward_wait(_state, _officer)
	var line := _muted(reason)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_side.add_child(line)


func _ask_reward() -> void:
	var officer := _officer
	ConfirmWindow.ask(self, "Ban thưởng", "Ban thưởng cho %s?" % officer.name, func(view: RequirementView) -> void:
		view.costs(Loyalty.reward_cost(officer), _state.stockpile, "Chi phí:")
		view.gain("Trung thành %d → %d" % [officer.loyalty, mini(Loyalty.MOST, officer.loyalty + Loyalty.REWARD)]),
		"Ban thưởng", func() -> void:
			if Loyalty.reward(_state, officer) == Loyalty.Result.OK:
				Sfx.play(&"coins")
				set_status("%s cảm kích ơn chúa công." % officer.name)
			else:
				set_status("Không đủ tài nguyên.", false))


## Trung thành and the lifelong wish, under the stats.
func _add_loyalty() -> void:
	_stat_row("Trung thành", _officer.loyalty, Loyalty.MOST, false, Callable())
	var effect := Loyalty.effect_text(_officer)
	var mood := _label(Loyalty.tier_name(_officer) + (": " + effect if effect != "" else ""), 13)
	mood.add_theme_color_override("font_color", [UiPalette.WARNING, UiPalette.WARNING, UiPalette.MUTED,
			UiPalette.GOOD][Loyalty.tier(_officer)])
	_stats.add_child(mood)
	var wish := _label(LifeWish.line(_officer), 13)
	if _officer.wish_done:
		wish.add_theme_color_override("font_color", UiPalette.GOOD)
	_stats.add_child(wish)


## The three posts, then (in the realm phase) the armies a strategist may follow (Realm, M20g).
func _fill_posts(advisor: Advisor) -> void:
	var advisors := _state.advisors
	_side.add_child(_label("Chức ở triều:", 13))
	for post_id in Advisors.POSTS:
		var button := _side_button(Advisors.POST_NAMES[post_id], advisors.assign.bind(advisor, post_id))
		button.disabled = advisor.post == post_id or advisor.away
		if advisor.post == post_id:
			button.tooltip_text = "Đang giữ chức này."
	var realm := _state.realm
	if not realm.active:
		return
	var following := realm.strategist_of(advisor)
	if following != null:
		_side.add_child(_label("Quân sư đạo quân %s." % (following.general.name if following.general != null else "?"), 13))
		var recall := _side_button("Về triều", func() -> void:
			if realm.recall_strategist(_state, following) == Realm.Result.OK:
				set_status("%s đã về triều; giao chức cho họ ở trên." % advisor.name))
		recall.disabled = realm.check_recall_strategist(following) != Realm.Result.OK
		if recall.disabled:
			recall.tooltip_text = "Chỉ về được khi đạo quân ở kinh đô."
		return
	_side.add_child(_label("Làm quân sư (rời chức ở triều):", 13))
	if realm.forces.is_empty():
		_side.add_child(_muted("Chưa có đạo quân nào."))
	for force in realm.forces:
		var name := force.general.name if force.general != null else "?"
		var button := _side_button("Đạo %d · %s" % [force.flag + 1, name], func() -> void:
			if realm.set_strategist(_state, force, advisor) == Realm.Result.OK:
				set_status("%s theo đạo quân %s làm quân sư." % [advisor.name, name]))
		var result := realm.check_strategist(_state, force, advisor)
		button.disabled = result != Realm.Result.OK
		button.tooltip_text = "Đạo quân %s%s." % [name, ", thay quân sư %s" % force.advisor.name if force.advisor != null else ""]
		if result == Realm.Result.NOT_AT_CAPITAL:
			button.tooltip_text = "Đạo quân phải ở kinh đô."
		elif result == Realm.Result.ADVISOR_BUSY:
			button.tooltip_text = "Mưu sĩ đang bị thương hoặc vắng mặt."


func _fill_general(general: General) -> void:
	# M20e: points go to the stats in the Kỹ năng tab (the tree's roots); here they are only shown.
	_stat_row("Võ lực", general.might, general.stat_cap(Generals.STAT_MAX), false, Callable(), general.item_bonus(&"might"))
	_stat_row("Thống suất", general.command, general.stat_cap(Generals.STAT_MAX), false, Callable(), general.item_bonus(&"command"))
	var armor := general.item_bonus(&"guard_armor")
	if armor > 0:
		_stats.add_child(_muted("Giáp cận vệ +%d: phòng thủ cận vệ +%d%%, khả năng tử trận %d%%." % [armor,
				roundi(armor * Generals.ARMOR_DEFENSE * 100), roundi(Generals.death_chance(general, _state.building_effect(&"commander_survival")) * 100)]))
	_stats.add_child(_label(passive_text(general), 13))
	_stats.add_child(_label(skill_text(general), 13))
	var learned := GeneralTree.summary(general)
	_stats.add_child(_label("Cây kỹ năng: %s" % (learned if learned != "" else "chưa nâng nút nào"), 13))


## The general's passive (M20e): name, rank and what it does now.
static func passive_text(general: General) -> String:
	var rank := GeneralTree.rank(general, GeneralTree.PASSIVE)
	return "Nội tại %s (bậc %d): %s" % [GeneralPassive.passive_name(general.passive), rank,
			GeneralPassive.describe(general.passive, rank, GeneralTree.passive_scale(general))]


## The general's battle skill (M20d): name, rank on the tree and what it does now.
static func skill_text(general: General) -> String:
	var skill := GeneralSkill.of(general, true)
	var rank := GeneralTree.rank(general, GeneralTree.SKILL)
	var weapon: String = Item.WEAPON_NAMES.get(general.weapon_type(), "không vũ khí")
	var uses := GeneralTree.UNRIVALED_USES if GeneralTree.has(general, GeneralTree.UNRIVALED) else 1
	return "Kỹ năng %s (%s, bậc %d, mỗi trận %d lần): %s" % [GeneralSkill.skill_name(skill), weapon, rank, uses,
			GeneralSkill.describe(skill, GeneralSkill.power(skill, rank) * ItemSet.skill_scale(general))]


func _fill_advisor(advisor: Advisor) -> void:
	var advisors := _state.advisors
	# M20f: points go to the stats in the Kỹ năng tab (the tree's roots); here they are only shown.
	for stat in Advisors.STAT_IDS:
		_stat_row(Advisors.STAT_NAMES[stat], advisor.get_stat(stat), advisor.stat_cap(Advisors.STAT_MAX),
				false, Callable(), advisor.item_bonus(stat))
	_stats.add_child(_label(advisor_passive_text(advisor), 13))
	# There without a post too, so giving one moves nothing under it.
	var post := _label(Advisors.describe_post(advisor.post, advisor.power_for(advisor.post))
			if advisor.post != Advisor.NO_POST else "Chưa giữ chức.", 13)
	post.custom_minimum_size.y = POST_HEIGHT
	_stats.add_child(post)
	_stats.add_child(_label("Mưu kế (tự dùng khi theo quân, giữ chức Quân sự):", 13))
	for line in stratagem_lines(advisor, advisors.stratagems):
		_stats.add_child(_muted(line))
	var learned := AdvisorTree.summary(advisor)
	_stats.add_child(_label("Cây kỹ năng: %s" % (learned if learned != "" else "chưa nâng nút nào"), 13))


## The advisor's passive (M20f): name, rank and what it does now.
static func advisor_passive_text(advisor: Advisor) -> String:
	var rank := advisor.passive_rank()
	return "Nội tại %s (bậc %d): %s" % [AdvisorPassive.passive_name(advisor.passive), rank,
			AdvisorPassive.describe(advisor.passive, rank)]


## One line per known stratagem: name, when it is used, what it does (the innate one marked).
static func stratagem_lines(advisor: Advisor, data: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	for id in advisor.stratagems:
		var stratagem: StratagemData = data.get(id)
		if stratagem != null:
			lines.append("%s%s (%s) — %s" % [stratagem.display_name, " ★" if id == advisor.innate else "",
					stratagem.trigger_text(), stratagem.describe(advisor.power_for(&"military"))])
	return lines


## "Name  [bar]  7/10 (+2)  [+1]" — the bracket is what the worn items add.
func _stat_row(stat_name: String, value: int, most: int, can_add: bool, add: Callable, bonus: int = 0) -> void:
	var name_label := _label(stat_name, 14, false)
	name_label.custom_minimum_size = Vector2(96, 0)
	var bar := ProgressBar.new()
	bar.max_value = most
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(STAT_BAR_WIDTH, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value_label := _label("%d/%d%s" % [value, most, " (+%d)" % bonus if bonus > 0 else ""], 14, false)
	if bonus > 0:
		value_label.add_theme_color_override("font_color", UiPalette.GOOD)
	var row := _row([name_label, bar, value_label])
	if _officer.points > 0 and add.is_valid():
		var plus := _button("+1", add)
		plus.custom_minimum_size = Vector2(56, 36)
		plus.disabled = not can_add
		row.add_child(plus)
	_stats.add_child(row)


# --- Kỹ năng (M20e) -------------------------------------------------------------------------

## The passive, the points left and Tẩy tủy, the tree, then the chosen node's ranks and button.
## Generals (GeneralTree) and advisors (AdvisorTree, M20f).
func _fill_skills(general: Officer) -> void:
	for child in _skills_box.get_children():
		_skills_box.remove_child(child)
		child.queue_free()
	var passive_icon := TextureRect.new()
	passive_icon.texture = GameArt.icon(SkillTreeView.icon_id(general, GeneralTree.PASSIVE if general is General
			else AdvisorTree.PASSIVE, &""))
	passive_icon.custom_minimum_size = Vector2(48, 48)
	passive_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	passive_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var passive := _label(passive_text(general as General) if general is General
			else advisor_passive_text(general as Advisor), 14)
	passive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	passive.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	passive.custom_minimum_size.y = PASSIVE_HEIGHT
	passive.max_lines_visible = 2
	_skills_box.add_child(_row([passive_icon, passive]))
	var tree := SkillTreeView.new()
	tree.setup(general)
	tree.selected = _tree_node
	tree.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tree.node_pressed.connect(func(node: StringName) -> void:
		_tree_node = node
		_refresh())
	var details := _tree_details(general, _tree_node, tree.custom_minimum_size.y)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := _row([tree, details])
	row.add_theme_constant_override("separation", 12)
	_skills_box.add_child(row)


## Beside the tree: the points left, the chosen node (name, tier, rank, what each rank does — the
## current one in green —, why it cannot be raised, "Nâng (1 điểm)"), then Tẩy tủy.
func _tree_details(general: Officer, node: StringName, height: float) -> Control:
	var tree := SkillTreeView.tree_of(general)
	var column := VBoxContainer.new()
	column.custom_minimum_size.y = height
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# The text scrolls in the space the buttons leave; the buttons stay at the bottom.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var points := _label("Điểm còn: %d · đã nâng: %d" % [general.points, tree.spent(general)], 14)
	points.add_theme_color_override("font_color", UiPalette.ACCENT if general.points > 0 else UiPalette.MUTED)
	box.add_child(points)
	box.add_child(HSeparator.new())
	var rank: int = tree.rank(general, node)
	var most: int = tree.max_rank(general, node)
	var root: bool = tree.is_root(node)
	var title := _label("%s · %s%d/%d" % [tree.node_name(node), "" if root else "bậc ", rank, most], 15)
	title.add_theme_color_override("font_color", UiPalette.HEADER)
	box.add_child(title)
	if root:
		var bonus := general.item_bonus(node)
		box.add_child(_label(tree.describe(general, node, rank), 13))
		if bonus > 0:
			box.add_child(_muted("Trang bị +%d (tính khi mở nút)." % bonus))
	else:
		for r in range(1, most + 1):
			var line := _label("Bậc %d: %s" % [r, tree.describe(general, node, r)], 13)
			line.add_theme_color_override("font_color", UiPalette.GOOD if r == rank else UiPalette.MUTED)
			box.add_child(line)
	var needs: Array = tree.requirement_lines(general, node)
	if not needs.is_empty() and rank < most:
		var view := RequirementView.new()
		for need: Array in needs:
			view.requirement(need[0], need[1])
		box.add_child(view)
	var result: int = tree.check_raise(general, node)
	if result in [tree.Result.NO_POINTS, tree.Result.MAXED]:
		box.add_child(_muted(tree.describe_result(result)))
	var raise := _button("Nâng (1 điểm)", func() -> void:
		if _state.raise_tree(general, node) == 0:
			Sfx.play(&"upgrade"))
	raise.custom_minimum_size = Vector2(0, 40)
	raise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raise.disabled = result != 0
	var reset := _button("Tẩy tủy (%d Bí kíp)" % KingdomState.RESET_SCROLLS, _ask_tree_reset)
	reset.tooltip_text = "Trả lại mọi điểm đã nâng ở các nút (chỉ số giữ nguyên%s; đang có %d Bí kíp)." % [
			"" if general is General else ", quên các mưu kế đã học", _state.scrolls]
	reset.disabled = _state.check_tree_reset(general) != KingdomState.ResetResult.OK or general.away
	reset.custom_minimum_size = Vector2(0, 40)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# One above the other, so the details column stays narrow enough for the hall's middle.
	column.add_child(raise)
	column.add_child(reset)
	return column


func _ask_tree_reset() -> void:
	var general := _officer
	var spent: int = SkillTreeView.tree_of(general).spent(general)
	ConfirmWindow.ask(self, "Tẩy tủy", "Tẩy tủy cho %s?" % general.name, func(view: RequirementView) -> void:
		view.line(&"scroll", "%d Bí kíp (đang có %d)" % [KingdomState.RESET_SCROLLS, _state.scrolls])
		view.gain("Trả lại %d điểm đã nâng ở các nút" % spent)
		view.note("Chỉ số đã cộng giữ nguyên." if general is General
				else "Chỉ số đã cộng giữ nguyên; chỉ còn mưu kế bẩm sinh."),
		"Tẩy tủy", func() -> void:
			if _state.reset_tree(general) == KingdomState.ResetResult.OK:
				set_status("%s đã tẩy tủy, có lại %d điểm." % [general.name, general.points]))


# --- Trang bị (M12e) ------------------------------------------------------------------------

## The three slots (pressing one shows it), the chosen slot's item and the storage items that fit.
func _fill_equipment() -> void:
	for child in _equip_box.get_children():
		_equip_box.remove_child(child)
		child.queue_free()
	var equipment := _state.equipment
	var slots := _row([])
	slots.add_theme_constant_override("separation", 12)
	_equip_box.add_child(slots)
	for slot in Item.SLOTS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = slot == _slot
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2.ONE * (ItemIcon.SIZE * 2 + 12)
		button.pressed.connect(func() -> void:
			_slot = slot
			_fill_equipment())
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(center)
		var icon := ItemIcon.new()
		icon.setup(_officer.items.get(slot), 2)
		center.add_child(icon)
		column.add_child(button)
		var caption := _label(Item.SLOT_NAMES[slot], 13, false)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(caption)
		slots.add_child(column)
	var worn: Item = _officer.items.get(_slot)
	var take_off := _button("Tháo ra", func() -> void:
		var result := equipment.unequip(_officer, _slot)
		if result != Equipment.Result.OK:
			set_status(Equipment.describe(result), false))
	take_off.custom_minimum_size = Vector2(120, 36)
	take_off.disabled = worn == null
	var forge_at := _state.forge_origin()
	var has_forge := forge_at != KingdomState.NO_FORGE
	var forge_busy := has_forge and _state.board.get_cell(forge_at).building_turns > 0
	var forge := _button("Đến xưởng rèn: rèn %s" % Item.SLOT_NAMES[_slot].to_lower(), func() -> void:
		forge_requested.emit(&"advisor" if _officer is Advisor else &"general", _slot))
	forge.custom_minimum_size = Vector2(0, 36)
	forge.disabled = not has_forge or forge_busy
	if not has_forge:
		forge.tooltip_text = "Chưa có Xưởng rèn khí giới (thành cấp 3)."
	elif forge_busy:
		forge.tooltip_text = "Xưởng rèn đang xây hoặc nâng cấp."
	# The buttons right under the slots, the item's lines below them: another slot moves neither.
	_equip_box.add_child(_row([take_off, forge]))
	if not has_forge:
		_equip_box.add_child(_muted("Chưa có Xưởng rèn khí giới (thành cấp 3)."))
	var about := VBoxContainer.new()
	about.custom_minimum_size.y = WORN_HEIGHT
	_equip_box.add_child(about)
	if worn != null:
		about.add_child(_item_title(worn))
		for line in worn.describe_lines():
			about.add_child(_muted(line))
		_add_set(worn, about)
	else:
		about.add_child(_muted("%s: trống." % Item.SLOT_NAMES[_slot]))
	_equip_box.add_child(HSeparator.new())
	_equip_box.add_child(_label("Kho đồ %d/%d — hợp với ô %s:" % [equipment.items.size(), Equipment.MAX_STORAGE,
			Item.SLOT_NAMES[_slot].to_lower()], 13))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_equip_box.add_child(list)
	var fitting := equipment.items.filter(func(item: Item) -> bool: return item.fits(_officer) and item.slot == _slot)
	fitting.sort_custom(func(a: Item, b: Item) -> bool: return a.rarity > b.rarity)
	if fitting.is_empty():
		list.add_child(_muted("Chưa có món nào. Rèn ở Xưởng rèn khí giới, hoặc thắng trận để có chiến lợi phẩm."))
	for item: Item in fitting:
		list.add_child(_storage_row(item))
	var others := _other_officers().filter(func(other: Officer) -> bool: return other.items.has(_slot))
	if not others.is_empty():
		_equip_box.add_child(HSeparator.new())
		_equip_box.add_child(_label("Đang ở trên người khác — đổi nhanh sang %s:" % _officer.name, 13))
		for other: Officer in others:
			_equip_box.add_child(_worn_row(other))


## The worn item's set: how many pieces are on, and what 2 and 3 give (green once they work).
func _add_set(item: Item, box: VBoxContainer) -> void:
	if item.set_id == &"":
		return
	var pieces := ItemSet.count(_officer, item.set_id)
	var title := _label("Bộ %s %d/%d" % [ItemSet.title_of(item.set_id), pieces, ItemSet.PIECES], 14)
	title.add_theme_color_override("font_color", UiPalette.HEADER)
	box.add_child(title)
	for need: int in [ItemSet.SMALL, ItemSet.PIECES]:
		var line := _muted("%d món: %s" % [need, ItemSet.describe(item.set_id, need)])
		if pieces >= need:
			line.add_theme_color_override("font_color", UiPalette.GOOD)
		box.add_child(line)


## Another slot already wears a piece of this item's set.
func _matches_set(item: Item) -> bool:
	return item.set_id != &"" and _officer.items.values().any(func(worn: Item) -> bool:
		return worn.slot != item.slot and worn.set_id == item.set_id)


## The kingdom's other generals (or advisors, for an advisor).
func _other_officers() -> Array:
	var all: Array = _state.advisors.advisors if _officer is Advisor else _state.generals.generals
	return all.filter(func(other: Officer) -> bool: return other != _officer)


## An item another officer wears: their face and a short line about them, the item, and a button
## that moves it here (what this officer wore in that slot goes to them).
func _worn_row(other: Officer) -> Control:
	var item: Item = other.items[_slot]
	var face := PortraitView.new()
	face.setup(other, 0.5)
	var role := ""
	if other is General:
		role = "Tổng tướng" if other == _state.generals.commander else "Dự bị"
	else:
		role = Advisors.POST_NAMES[other.post] if other.post != Advisor.NO_POST else "Chưa giữ chức"
	var icon := ItemIcon.new()
	icon.setup(item, 2)
	icon.highlight = _matches_set(item)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	column.add_child(_muted("%s %s · %s · Cấp %d" % [other.name, other.star_text(), role, other.level]))
	column.add_child(_item_title(item))
	column.add_child(_muted(" · ".join(item.describe_lines())))
	var swap := _button("Đổi", func() -> void:
		var result := _state.equipment.swap(other, _officer, _slot)
		if result == Equipment.Result.OK:
			set_status("Đã lấy %s từ %s." % [item.display_name, other.name])
		else:
			set_status(Equipment.describe(result), false))
	swap.custom_minimum_size = Vector2(100, 36)
	swap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := _row([face, icon, column, swap])
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	return row


func _storage_row(item: Item) -> Control:
	var icon := ItemIcon.new()
	icon.setup(item, 2)
	icon.highlight = _matches_set(item)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	column.add_child(_item_title(item))
	column.add_child(_muted(" · ".join(item.describe_lines())))
	var wear := _button("Đeo", func() -> void:
		var result := _state.equipment.equip(_officer, item)
		if result != Equipment.Result.OK:
			set_status(Equipment.describe(result), false))
	wear.custom_minimum_size = Vector2(80, 36)
	var dismantle := _button("Phân rã", func() -> void:
		ConfirmWindow.ask(self, "Phân rã", "Phân rã %s? Món đồ sẽ mất hẳn." % item.display_name,
				func(view: RequirementView) -> void:
					view.amounts("Lấy lại:", _state.equipment.dismantle_value(item), true),
				"Phân rã", func() -> void:
					var refund := _state.equipment.dismantle(item, _state.stockpile)
					set_status("Đã phân rã %s, lấy lại %s." % [item.display_name, UiFormat.amounts(refund, _resource_types)]),
				true))
	dismantle.custom_minimum_size = Vector2(100, 36)
	for button in [wear, dismantle]:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := _row([icon, column, wear, dismantle])
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	return row


## The item's name in its rarity's color, with the rarity.
func _item_title(item: Item) -> Label:
	var title := _label("%s (%s)" % [item.display_name, item.rarity_text()], 14)
	title.add_theme_color_override("font_color", UiPalette.ink(Item.RARITY_COLORS[item.rarity]))
	return title


func _muted(text: String) -> Label:
	var label := _label(text, 13)
	label.add_theme_color_override("font_color", UiPalette.MUTED)
	return label


## "Đột phá 1/3": the next break's requirements (✓ / ✗), cost chips and gains, then its button.
func _add_limit_break() -> void:
	var most := LimitBreak.max_breaks(_officer)
	if most == 0:
		return
	var view := RequirementView.new()
	_stats.add_child(view)
	view.header("Đột phá %d/%d" % [_officer.breaks, most])
	if _officer.breaks >= most:
		view.note("Đã đột phá hết số lần của bậc %d sao." % _officer.stars)
		return
	view.requirement("Đạt cấp tối đa (%d/%d)" % [_officer.level, _officer.max_level()],
			_officer.level >= _officer.max_level())
	var needed := LimitBreak.scrolls_needed(_officer)
	view.requirement("Bí kíp đột phá: %d/%d" % [_state.scrolls, needed], _state.scrolls >= needed)
	if _officer.away:
		view.requirement(_officer.away_title(), false)
	view.header("Chi phí")
	view.costs(LimitBreak.cost(_officer), _state.stockpile)
	view.header("Nhận được")
	var cap := _officer.stat_cap(Generals.STAT_MAX)
	view.gain("Chỉ số tối đa %d → %d" % [cap, cap + LimitBreak.STAT_STEP])
	view.gain("Cấp tối đa %d → %d" % [_officer.max_level(), _officer.max_level() + LimitBreak.LEVEL_STEP])
	var button := _button("Đột phá", _ask_limit_break)
	button.custom_minimum_size = Vector2(160, 40)
	button.disabled = _state.check_limit_break(_officer) != LimitBreak.Result.OK
	_stats.add_child(_row([button]))


## A break spends a lot: the confirmation window shows the cost and the gains first (GDD §34).
func _ask_limit_break() -> void:
	var cap := _officer.stat_cap(Generals.STAT_MAX)
	ConfirmWindow.ask(self, "Đột phá", "Đột phá cho %s?" % _officer.name, func(view: RequirementView) -> void:
		view.costs(LimitBreak.cost(_officer), _state.stockpile, "Chi phí:")
		view.line(&"scroll", "%d Bí kíp đột phá (đang có %d)" % [LimitBreak.scrolls_needed(_officer), _state.scrolls])
		view.gain("Chỉ số tối đa %d → %d" % [cap, cap + LimitBreak.STAT_STEP])
		view.gain("Cấp tối đa %d → %d" % [_officer.max_level(), _officer.max_level() + LimitBreak.LEVEL_STEP]),
		"Đột phá", _limit_break)


func _limit_break() -> void:
	var result := _state.limit_break(_officer)
	if result == LimitBreak.Result.OK:
		Sfx.play(&"upgrade")
		set_status("%s đã đột phá: chỉ số tối đa %d, cấp tối đa %d." % [_officer.name,
				_officer.stat_cap(Generals.STAT_MAX), _officer.max_level()])
	else:
		set_status(LimitBreak.describe(result), false)
		_refresh()


func _is_still_here() -> bool:
	if _officer is General:
		return _state.generals.generals.has(_officer)
	return _state.advisors.advisors.has(_officer)


func _make_commander() -> void:
	_state.generals.set_commander(_officer as General)
	set_status("%s giờ là tổng tướng." % _officer.name)


## Dismissal cannot be undone: the confirmation window asks first (GDD §34).
func _dismiss() -> void:
	ConfirmWindow.ask(self, "Sa thải", "Sa thải %s %s?" % [_officer.name, _officer.star_text()],
			func(view: RequirementView) -> void:
				view.note("Trang bị đang đeo được cất về kho.")
				view.requirement("Không thể hoàn tác", false),
			"Sa thải", _dismiss_now, true)


func _dismiss_now() -> void:
	# Their items go back to storage.
	_state.dismiss_officer(_officer)

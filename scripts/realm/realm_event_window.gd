class_name RealmEventWindow
extends ModalWindow
## A disaster, a contested throne or how it was settled, the seal of the realm, or a town freed from
## the horde (M27e, GDD §53e; the horde itself: HordeWindow): the piece of the
## realm map it happens on, the answers with what each costs, and which advisor to send along. The
## odds are never shown; an advisor's points are. After an answer its outcome is told, then "Đóng".

const WIDTH := 0.88
const MAP_SIZE := Vector2(300, 300)
const MAP_ZOOM := 2.3
const PORTRAIT := 0.5
const STAT_NAMES: Dictionary[StringName, String] = {&"admin": "Nội chính", &"military": "Mưu lược",
		&"diplomacy": "Ngoại giao"}

var _state: KingdomState
var _events: RealmEvents
var _story: Label
var _choices: HBoxContainer
var _helpers: VBoxContainer
var _advisor: Advisor
var _gift: CheckBox
var _done: Button


func open(state: KingdomState) -> void:
	_state = state
	_events = state.realm.events
	var realm := state.realm
	var kind := _events.pending[0]
	var frame := build_frame(_events.headline(realm), UiPalette.WARNING if kind == RealmEvents.DISASTER else UiPalette.GOLD, WIDTH, false)
	var body := _build_body(frame, _place(realm, kind), MAP_ZOOM)
	_story = _label("", 16)
	body.add_child(_story)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	body.add_child(_choices)
	_helpers = VBoxContainer.new()
	body.add_child(_helpers)
	_done = add_action("Đóng", close)
	_done.hide()
	# Its room is there from the start: "Đóng" comes with the answer.
	_actions.custom_minimum_size.y = _done.custom_minimum_size.y
	match kind:
		RealmEvents.DISASTER:
			_story.text = _events.story(realm)
			var options := _events.disaster_options(realm, state)
			for option in options:
				_choices.add_child(_card(option, _answer_disaster.bind(option.id)))
			if options.any(func(option: Dictionary) -> bool: return option.stat != &""):
				_add_helpers([&"admin"])
		RealmEvents.SUCCESSION:
			_story.text = _events.story(realm)
			_fill_succession()
		RealmEvents.CROWNED:
			_show_crowned()
		RealmEvents.SEAL:
			_story.text = _events.story(realm)
			_done.show()
		RealmEvents.SEAL_WON:
			_story.text = _events.story(realm)
			_show_seal()
		RealmEvents.FREED:
			_story.text = _events.story(realm)
			var owner := _events.hordes.freed_owner(realm)
			_choices.add_child(_card(RealmEvents._option(&"give", "Trả lại %s" % owner.name, {}, ["%s mang ơn ta" % owner.name]),
					_answer_freed.bind(true)))
			_choices.add_child(_card(RealmEvents._option(&"keep", "Giữ lấy"), _answer_freed.bind(false)))


## The map on the left; returns the column beside it.
func _build_body(frame: Control, town: int, zoom: float) -> VBoxContainer:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	frame.add_child(columns)
	_add_map(columns, town, zoom)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(body)
	return body


static func _place(realm: Realm, kind: StringName) -> int:
	var events := realm.events
	if kind == RealmEvents.DISASTER:
		return RealmMap.town_id(events.asked_disaster().region, RealmMap.CAPITAL)
	if kind in [RealmEvents.SEAL, RealmEvents.SEAL_WON]:
		return events.seal.town
	if kind == RealmEvents.FREED:
		return events.hordes.freed[0]
	return realm.nations[events.crisis.nation if kind == RealmEvents.SUCCESSION else events.crowned.nation].capital()


func _add_map(body: Control, town: int, zoom: float) -> void:
	var map := RealmMapView.new()
	map.custom_minimum_size = MAP_SIZE
	map.realm = _state.realm
	map.player_color = _state.player_color
	map.castle_level = _state.castle_level
	map.kingdom_name = _state.kingdom_name
	map.turn = _state.turn
	map.zoom = zoom
	body.add_child(map)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Its size comes with the first layout, and the view keeps its center inside the map for it.
	map.resized.connect(func() -> void: map.focus_town(town))
	map.focus_town(town)


## One answer: its button, then what it costs and brings.
func _card(option: Dictionary, on_pressed: Callable, officer: Officer = null) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	if officer != null:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var portrait := PortraitView.new()
		portrait.setup(officer, 0.75, _color())
		row.add_child(portrait)
		var name_line := _label(officer.name, 15)
		name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name_line)
		column.add_child(row)
	var button := _button(option.text, on_pressed)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(120, 48)
	button.disabled = option.blocked != ""
	column.add_child(button)
	var view := RequirementView.new()
	column.add_child(view)
	if not option.cost.is_empty():
		view.costs(option.cost, _state.stockpile)
	if option.people > 0:
		view.line(&"people", "+%d dân" % option.people)
	for note: String in option.notes:
		view.line(&"scroll", note)
	return card


func _color() -> Color:
	var events := _state.realm.events
	if events.crisis != null:
		return _state.realm.nations[events.crisis.nation].color
	return _state.realm.nations[events.crowned.nation].color if not events.crowned.is_empty() else _state.player_color


func _fill_succession() -> void:
	var crisis := _events.crisis
	var at_war := _state.realm.diplomacy.at_war(Realm.PLAYER, crisis.nation)
	for side in [RealmEvents.PRINCE, RealmEvents.UNCLE]:
		var notes: Array[String] = ["Danh chính ngôn thuận"]
		if side == RealmEvents.UNCLE:
			notes = ["Thế yếu hơn, nên trả ơn bằng vật tư"]
		if at_war:
			notes.append("Đình chiến tới khi có vua mới")
		var title: String = "Ủng hộ Thái tử" if side == RealmEvents.PRINCE else "Ủng hộ Hoàng thúc"
		_choices.add_child(_card(RealmEvents._option(side, title, {}, notes), _answer_succession.bind(side), crisis.claimant(side)))
	var outside: Array[String] = []
	if at_war:
		outside.append("Chiến tranh vẫn tiếp diễn")
	_choices.add_child(_card(RealmEvents._option(&"", "Đứng ngoài", {}, outside), _answer_succession.bind(&"")))
	_gift = CheckBox.new()
	_gift.text = "Gửi thêm vật tư cho người ta ủng hộ"
	_gift.focus_mode = Control.FOCUS_NONE
	# Plain ink on the paper: the theme's button frame hides the text of a ticked box.
	for style in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_gift.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for part in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_gift.add_theme_color_override(part, UiPalette.TEXT)
	_gift.add_theme_constant_override("outline_size", 0)
	_gift.disabled = not _state.stockpile.can_afford(RealmEvents.gift_cost())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_gift)
	var cost := RequirementView.new()
	cost.costs(RealmEvents.gift_cost(), _state.stockpile)
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cost)
	_helpers.add_child(row)
	_add_helpers([&"military"])


## The advisors at hand with their points in `stats`, the best first; none picked = nobody goes.
func _add_helpers(stats: Array[StringName]) -> void:
	var ready := _state.advisors.advisors.filter(func(advisor: Advisor) -> bool: return advisor.is_ready())
	if ready.is_empty():
		return
	ready.sort_custom(func(a: Advisor, b: Advisor) -> bool: 
		return stats.map(a.stat_for).max() > stats.map(b.stat_for).max())
	_helpers.add_child(_label("Cử mưu sĩ giúp sức (vắng %d lượt)" % RealmEvents.HELPER_TURNS, 14))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	_helpers.add_child(flow)
	var cards: Array[Button] = []
	for advisor: Advisor in ready:
		var card := officer_card(advisor, " · ".join(stats.map(func(stat: StringName) -> String:
				return "%s %d" % [STAT_NAMES[stat], advisor.stat_for(stat)])), _state.player_color)
		if stats.size() > 1:
			card.custom_minimum_size.x = 245
		cards.append(card)
		card.toggled.connect(func(on: bool) -> void:
			_advisor = advisor if on else null
			for other in cards:
				if other != card:
					other.set_pressed_no_signal(false))
		flow.add_child(card)


## A toggle with a small portrait, the name and one line; also used by TournamentWindow.
static func officer_card(officer: Officer, text: String, color: Color) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(190, 58)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -4
	var portrait := PortraitView.new()
	portrait.setup(officer, PORTRAIT, color)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Array in [[officer.name, 14, UiPalette.ON_WOOD], [text, 12, UiPalette.ON_WOOD_MUTED]]:
		var label := Label.new()
		label.text = line[0]
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", line[2])
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(label)
	row.add_child(info)
	card.add_child(row)
	return card


func _answer_disaster(id: StringName) -> void:
	var helps := id in [RealmEvents.AID, RealmEvents.REFUGE]
	_tell(_events.answer_disaster(_state.realm, _state, id, _advisor if helps else null))


func _answer_succession(side: StringName) -> void:
	_tell(_events.answer_succession(_state.realm, _state, side, _gift.button_pressed and side != &"",
			_advisor if side != &"" else null))


func _answer_freed(give: bool) -> void:
	_tell(_events.hordes.answer_freed(_state.realm, _state, give))


## What the seal does for its new master.
func _show_seal() -> void:
	var view := RequirementView.new()
	_helpers.add_child(view)
	var realm := _state.realm
	var ours := _events.seal.holder == Realm.PLAYER
	var lines: Array[String] = []
	if ours:
		if not realm.vassals().is_empty():
			lines.append("Mọi chư hầu trung thành %+d" % RealmSeal.OUR_LOYALTY)
		lines.append_array(["Các trấn bớt nổi loạn", "Các nước dễ quy phục hơn"])
	elif _events.seal.holder != Realm.HORDE:
		if not realm.vassals().is_empty():
			lines.append("Mọi chư hầu trung thành %d, hồi lại dần một nửa" % RealmSeal.THEIR_LOYALTY)
		lines.append("Các trấn ta chiếm dễ nổi loạn hơn, nguôi dần sau %d lượt" % RealmSeal.FADE)
	for text in lines:
		view.line(&"gain" if ours else &"cross", text, UiPalette.GOOD if ours else UiPalette.WARNING)
	_done.show()


func _tell(result: Dictionary) -> void:
	if result.is_empty():
		Sfx.play(&"error")
		return
	Sfx.play(&"complete" if result.good else &"horn")
	_choices.hide()
	_helpers.hide()
	_story.text = result.text
	_story.add_theme_color_override("font_color", UiPalette.TEXT if result.good else UiPalette.WARNING)
	_done.show()


func _show_crowned() -> void:
	var crowned := _events.crowned
	var realm := _state.realm
	var nation: Realm.Nation = realm.nations[crowned.nation]
	_choices.hide()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var portrait := PortraitView.new()
	portrait.setup(crowned.king, 1.0, nation.color)
	row.add_child(portrait)
	var view := RequirementView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(view)
	_helpers.add_child(row)
	var right: bool = crowned.right
	_story.text = ("%s %s lên ngôi. Người ta giúp đã thắng, tân vương không quên ơn." if right
			else "%s %s lên ngôi. Ta đã giúp nhầm người, tân vương ghi hận.") % [
			"Thái tử" if crowned.winner == RealmEvents.PRINCE else "Hoàng thúc", crowned.king.name]
	var color := UiPalette.GOOD if right else UiPalette.WARNING
	var icon := &"gain" if right else &"cross"
	if crowned.vassal:
		view.line(icon, "Trung thành %s %+d" % [nation.name, RealmEvents.CROWN_LOYALTY if right else -RealmEvents.CROWN_LOYALTY], color)
	else:
		view.line(icon, "Quan hệ với %s %+d" % [nation.name, RealmEvents.CROWN_RELATION if right else RealmEvents.CROWN_WRONG], color)
		if right and realm.diplomacy.pact(Realm.PLAYER, nation.id) == RealmDiplomacy.Pact.NAP:
			view.line(icon, "Bất tương xâm %d lượt" % RealmEvents.CROWN_NAP, color)
	view.amounts("", crowned.goods, true)
	_done.show()


func close() -> void:
	if not _events.pending.is_empty() and _events.pending[0] in [RealmEvents.CROWNED, RealmEvents.SEAL, RealmEvents.SEAL_WON]:
		_events.dismiss()
	super()

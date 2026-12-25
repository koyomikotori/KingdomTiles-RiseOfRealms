class_name ClanPanel
extends VBoxContainer
## Right-hand column of the world map: a summary of the selected clan (relation with its
## breakdown, treaties, war) and one button per diplomatic action. Each button opens a
## DiplomacyDialog in the middle of the screen (Shogun 2 style) where the action is set up.
## Buttons that cannot be used are disabled with the reason underneath. No hover needed
## (touch-ready).

## The player confirmed an attack on this clan; the kingdom scene runs the battle.
signal attack_requested(clan_id: StringName, party: Array)

const MUTED_COLOR := UiPalette.MUTED
const WARNING_COLOR := UiPalette.WARNING

## Where dialogs are added (the world map screen, so they cover it).
var dialog_host: Control
var _state: KingdomState
var _diplomacy: Diplomacy
var _wars: Wars
var _alliances: Alliances
var _resource_types: Array[ResourceTypeData] = []
var _clan_id: StringName = &""
var _dialog: DiplomacyDialog

var _hint: Label
var _details: VBoxContainer
var _name_label: Label
var _leader_portrait: PortraitView
var _leader_label: Label
var _description: Label
var _info: Label
var _relation_bar: ProgressBar
var _relation_label: Label
var _relation_toggle: Button
var _relation_details_label: Label
var _goods: Label
var _standing: Label
## One entry per action: {"button": Button, "reason": Label, "update": Callable(button, reason)}.
var _commands: Array[Dictionary] = []


func setup(state: KingdomState, resource_types: Array[ResourceTypeData]) -> void:
	_state = state
	_diplomacy = state.diplomacy
	_wars = state.wars
	_alliances = state.alliances
	_resource_types = resource_types
	add_theme_constant_override("separation", 8)
	_hint = _label("Chạm vào một gia tộc trên bản đồ để xem thông tin và ra lệnh ngoại giao.", 14)
	add_child(_hint)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	_details.visible = false
	add_child(_details)
	_build_details()
	_diplomacy.changed.connect(refresh)
	_wars.changed.connect(refresh)
	state.stockpile.changed.connect(refresh)


func show_clan(clan_id: StringName) -> void:
	_clan_id = clan_id
	refresh()


## Opens the dialog for one action (also used by previews).
func open_dialog(dialog: DiplomacyDialog) -> void:
	if _dialog != null:
		_dialog.close()
	_dialog = dialog
	dialog_host.add_child(dialog)
	dialog.open(_state, _resource_types, _clan_id)
	dialog.closed.connect(func() -> void: _dialog = null)
	if dialog is AttackDialog:
		dialog.attack_confirmed.connect(func(id: StringName, party: Array) -> void: attack_requested.emit(id, party))


func refresh() -> void:
	_hint.visible = _clan_id == &""
	_details.visible = _clan_id != &""
	if _clan_id == &"":
		return
	var clan := _diplomacy.clans[_clan_id]
	var data := clan.data
	_name_label.text = data.display_name
	_name_label.add_theme_color_override("font_color", UiPalette.ink(data.color))
	var front_now := _wars.fronts[_clan_id]
	_leader_portrait.visible = not front_now.annexed
	_leader_label.visible = not front_now.annexed
	if not front_now.annexed:
		_leader_portrait.setup(_state.clan_leaders.leader_of(_state, _clan_id), 0.6, data.color)
		_leader_portrait.queue_redraw()
		_leader_label.text = _state.clan_leaders.title_of(_state, _clan_id)
	_description.text = data.description
	var front := _wars.fronts[_clan_id]
	_info.text = "%s · %s · Quân: %d/%d lính" % [_distance_text(), ClanData.PERSONALITY_NAMES[data.personality],
			front.strength, front.max_strength]
	var officers := _state.clan_officers.describe(_clan_id, _wars, _state.difficulty)
	if not officers.is_empty():
		_info.text += "\n" + officers
	var tier := Diplomacy.tier_for(clan.relation)
	_relation_bar.value = clan.relation
	var fill := StyleBoxFlat.new()
	fill.bg_color = WorldMapView.TIER_COLORS[tier]
	_relation_bar.add_theme_stylebox_override("fill", fill)
	_relation_label.text = "Quan hệ: %d (%s)" % [clan.relation, Diplomacy.TIER_NAMES[tier]]
	var target := _diplomacy.target_relation(_clan_id)
	_relation_label.text += "\nVề lâu dài: %d" % target if target != clan.relation else "\nỔn định ở mức này"
	var details := _relation_details()
	_relation_details_label.text = details
	# Hovering shows the same breakdown on desktop; the toggle is for touch screens.
	for control: Control in [_relation_label, _relation_bar]:
		control.tooltip_text = details
	_goods.text = "Dư: %s · Thiếu: %s\nBạn bè: %s" % [_resource_names(data.surplus), _resource_names(data.deficit),
			_clan_names(data.friends)]
	_standing.text = _standing_text()
	_standing.add_theme_color_override("font_color", WARNING_COLOR if front.at_war else UiPalette.TEXT)
	for command in _commands:
		var button: Button = command.button
		var reason: Label = command.reason
		button.visible = not front.annexed
		reason.text = ""
		if button.visible:
			command.update.call(button, reason)
		reason.visible = button.visible and not reason.text.is_empty()


## How far the clan is on the campaign map (GDD §15): bordering, within reach, or too far.
func _distance_text() -> String:
	if _diplomacy.clans[_clan_id].annexed:
		return "Lãnh thổ của bạn"
	var steps := _diplomacy.distance(_clan_id)
	if steps == 1:
		return "Giáp ranh"
	if steps <= Diplomacy.REACH:
		return "Cách %d vùng" % steps
	return "Cách %d vùng (quá xa)" % steps


## War or peace, then every treaty with its turns left.
func _standing_text() -> String:
	var clan := _diplomacy.clans[_clan_id]
	var front := _wars.fronts[_clan_id]
	if front.annexed:
		return "Đã sáp nhập vào vương quốc."
	var parts: Array[String] = []
	if front.at_war:
		parts.append("Đang chiến tranh!")
	elif front.truce_turns > 0:
		parts.append("Hòa bình (đình chiến còn %d lượt)" % front.truce_turns)
	else:
		parts.append("Hòa bình")
	if clan.is_allied():
		parts.append("Đồng minh (còn %d lượt)" % clan.alliance_turns)
	if clan.has_pact():
		parts.append("Bất tương xâm (còn %d lượt)" % clan.pact_turns)
	if clan.tribute_peace > 0:
		parts.append("Đã nhận cống, không động binh (còn %d lượt)" % clan.tribute_peace)
	# M27a: hostages either way keep them quiet.
	for entry in _state.hostages.held_by(_clan_id):
		parts.append("Đang giữ %s làm con tin" % entry.officer.name)
	for captive in _state.prison.captives:
		if captive.hostage and captive.kind == Prison.CLAN and captive.from == _clan_id:
			parts.append("Con tin của họ trong ngục ta: %s" % captive.officer.name)
	if _state.hostages.promised.has(_clan_id):
		parts.append("Đã hứa nộp cống, giao vào cuối lượt")
	var agreement := clan.agreement
	if agreement != null:
		parts.append("Hợp đồng (còn %d lượt)" % agreement.turns_left)
	var text := " · ".join(parts)
	var extra := _clan_war_lines()
	return text if extra.is_empty() else text + "
" + "
".join(extra)


## M19a (GDD §42): the clan's war with another clan (both strengths) and the clans it absorbed.
func _clan_war_lines() -> Array[String]:
	var lines: Array[String] = []
	var war := _state.clan_wars.war_of(_clan_id) if _state != null else null
	if war != null:
		var enemy := war.enemy_of(_clan_id)
		lines.append("Đang giao chiến với %s (%s, %d lượt): sức mạnh %d so với %d." % [
				_diplomacy.clans[enemy].data.display_name,
				"bị tấn công" if war.defender == _clan_id else "đi đánh", war.turns,
				_wars.fronts[_clan_id].strength, _wars.fronts[enemy].strength])
	if _wars.at_war_with(_clan_id):
		var joined := _wars.joined_ally(_clan_id)
		var passage := _wars.passage_ally(_clan_id)
		if joined != &"":
			lines.append("Ta tham chiến cùng đồng minh %s." % _diplomacy.clans[joined].data.display_name)
		elif passage != &"":
			lines.append("Mượn đường qua đất %s." % _diplomacy.clans[passage].data.display_name)
		elif not _wars.is_neighbor(_clan_id):
			lines.append("Không có đường tới họ.")
	if _state != null:
		for entry in _state.clan_wars.visible_feuds():
			if entry.hater == _clan_id:
				lines.append("Căm ghét %s vì liên minh với ta (%d, đến %d thì khởi binh)." % [
						_diplomacy.clans[entry.ally].data.display_name, entry.value, ClanWars.FEUD_WAR])
			elif entry.ally == _clan_id:
				lines.append("Bị %s căm ghét vì liên minh với ta (%d, đến %d thì bị đánh)." % [
						_diplomacy.clans[entry.hater].data.display_name, entry.value, ClanWars.FEUD_WAR])
	var absorbed := ClanWars.absorbed_by(_diplomacy, _clan_id)
	if not absorbed.is_empty():
		lines.append("Đã thôn tính: %s (giữ %d vùng)." % [_clan_names(absorbed),
				_diplomacy.clans[_clan_id].squares().size()])
	return lines


## Every point of the relation, gains first then losses (Diplomacy.relation_factors), summing to it.
func _relation_details() -> String:
	var clan := _diplomacy.clans[_clan_id]
	var step: int = Diplomacy.DRIFT_PER_TURN[clan.data.personality]
	var gains: Array[String] = []
	var losses: Array[String] = []
	for factor in _diplomacy.relation_factors(_clan_id):
		var line := "  %+d  %s" % [factor.amount, Diplomacy.FACTOR_NAMES.get(factor.id, String(factor.id))]
		if factor.fading:
			line += " (mờ dần %d/lượt)" % step
		elif factor.id == &"wariness" and _diplomacy.wariness_target(_clan_id) != clan.wariness:
			line += " (sẽ thành %+d)" % -_diplomacy.wariness_target(_clan_id)
		if factor.id == &"wariness" and _diplomacy.feared_neighbor(_clan_id) != &"":
			line += ", sợ %s hơn" % _diplomacy.clans[_diplomacy.feared_neighbor(_clan_id)].data.display_name
		(gains if factor.amount > 0 else losses).append(line)
	var lines: Array[String] = []
	if not gains.is_empty():
		lines.append("Cộng:")
		lines.append_array(gains)
	if not losses.is_empty():
		lines.append("Trừ:")
		lines.append_array(losses)
	lines.append("= %d (%s)" % [clan.relation, Diplomacy.TIER_NAMES[Diplomacy.tier_for(clan.relation)]])
	return "\n".join(lines)


func _on_relation_toggle_pressed() -> void:
	_relation_details_label.visible = not _relation_details_label.visible
	_relation_toggle.text = "Chi tiết quan hệ ▴" if _relation_details_label.visible else "Chi tiết quan hệ ▾"


# --- Commands -----------------------------------------------------------------------------
# Each update shows or enables its button and writes the reason when it cannot be used. The
# dialogs re-check everything; these only keep the column honest at a glance. During a war the
# peaceful actions that cannot work anyway (trade, agreement, treaties) are hidden.

func _update_trade(button: Button, reason: Label) -> void:
	button.visible = not _wars.at_war_with(_clan_id)
	button.disabled = _diplomacy.get_tier(_clan_id) < Diplomacy.MIN_TRADE_TIER
	if button.disabled:
		reason.text = Diplomacy.describe_trade(Diplomacy.TradeResult.REFUSED)


func _update_gift(button: Button, reason: Label) -> void:
	var clan := _diplomacy.clans[_clan_id]
	var limit := clan.gift_gain_this_turn >= Diplomacy.MAX_GIFT_GAIN_PER_TURN
	var sated: bool = clan.memories.get(Diplomacy.MEMORY_GIFT, 0) >= Diplomacy.GIFT_MEMORY_CAP
	button.disabled = limit or sated
	if button.disabled:
		reason.text = Diplomacy.describe_gift(Diplomacy.GiftResult.LIMIT_REACHED if limit else Diplomacy.GiftResult.SATED)


## M18c: only for bordering clans that are neither at war nor allied.
func _update_tribute(button: Button, reason: Label) -> void:
	var clan := _diplomacy.clans[_clan_id]
	button.visible = _wars.is_neighbor(_clan_id) and not _wars.at_war_with(_clan_id) and not clan.is_allied()
	var result := Tribute.check(_state, _clan_id)
	button.disabled = result != Tribute.Result.OK
	if button.visible and button.disabled:
		reason.text = Tribute.describe(result)


func _update_agreement(button: Button, reason: Label) -> void:
	var clan := _diplomacy.clans[_clan_id]
	button.visible = not _wars.at_war_with(_clan_id)
	button.disabled = false
	if clan.agreement != null:
		var renewable := clan.agreement.turns_left <= Diplomacy.AGREEMENT_RENEW_TURNS
		button.text = "Hợp đồng giao thương (%s)" % ("gia hạn được" if renewable else "đang chạy")
		return
	button.text = "Hợp đồng giao thương"
	if _diplomacy.get_tier(_clan_id) < Diplomacy.MIN_TRADE_TIER:
		button.disabled = true
		reason.text = Diplomacy.describe_proposal(Diplomacy.ProposalResult.REFUSED)
	elif clan.proposed_this_turn:
		button.disabled = true
		reason.text = Diplomacy.describe_proposal(Diplomacy.ProposalResult.ASKED_THIS_TURN)


func _update_pact(button: Button, reason: Label) -> void:
	var clan := _diplomacy.clans[_clan_id]
	button.visible = not _wars.at_war_with(_clan_id) and not clan.is_allied()
	button.text = "Bất tương xâm (đang có)" if clan.has_pact() else "Bất tương xâm"
	var result := _alliances.check_pact(_clan_id)
	button.disabled = not clan.has_pact() and result != Alliances.PactResult.OK
	if clan.has_pact():
		reason.text = "Còn %d lượt." % clan.pact_turns
	elif button.disabled:
		reason.text = Alliances.describe_pact(result)


func _update_alliance(button: Button, reason: Label) -> void:
	var clan := _diplomacy.clans[_clan_id]
	button.visible = not _wars.at_war_with(_clan_id)
	button.text = "Liên minh (đang liên minh)" if clan.is_allied() else "Liên minh"
	# While allied the dialog is where to renew or cancel it.
	var result := _alliances.check_alliance(_clan_id)
	button.disabled = not clan.is_allied() and result != Alliances.AllianceResult.OK
	if button.disabled:
		reason.text = Alliances.describe_alliance(result)


func _update_declare(button: Button, reason: Label) -> void:
	var result := _wars.check_declare(_clan_id)
	# Through an ally's land: the passage command below (M19b).
	button.visible = not _wars.at_war_with(_clan_id) and result != Wars.DeclareResult.NEEDS_PASSAGE
	var ally := _wars.joinable_ally(_clan_id)
	button.text = "Tham chiến cùng %s" % _diplomacy.clans[ally].data.display_name \
			if ally != &"" and not _wars.is_neighbor(_clan_id) else "Tuyên chiến"
	button.disabled = result != Wars.DeclareResult.OK
	if button.visible and button.disabled:
		reason.text = Wars.describe_declare(result)


## M19b: a clan next to an ally but not to us, or a war whose way was lost.
func _update_passage(button: Button, reason: Label) -> void:
	var at_war := _wars.at_war_with(_clan_id)
	button.visible = not _wars.passage_options(_clan_id).is_empty() \
			and (at_war or _wars.check_declare(_clan_id) == Wars.DeclareResult.NEEDS_PASSAGE)
	button.text = "Xin mượn đường" if at_war else "Tuyên chiến (mượn đường đồng minh)"
	var wait := _wars.fronts[_clan_id].passage_cooldown
	button.disabled = wait > 0
	if button.visible and wait > 0:
		reason.text = "Đồng minh vừa từ chối cho mượn đường, đợi %d lượt." % wait


func _update_attack(button: Button, reason: Label) -> void:
	button.visible = _wars.at_war_with(_clan_id)
	var result := _wars.check_attack(_clan_id, _state.army.count_squads() > 0)
	button.disabled = result != Wars.AttackResult.OK
	if button.visible and button.disabled:
		reason.text = Wars.describe_attack(result)


func _update_peace(button: Button, reason: Label) -> void:
	button.visible = _wars.at_war_with(_clan_id)
	button.disabled = _wars.fronts[_clan_id].peace_offered_this_turn
	if button.visible and button.disabled:
		reason.text = Wars.describe_peace(Wars.PeaceResult.ASKED_THIS_TURN)


# --- Building -----------------------------------------------------------------------------

func _build_details() -> void:
	_name_label = _label("", 20)
	# M26b: the clan leader's portrait and name beside the clan's name.
	_leader_portrait = PortraitView.new()
	_leader_label = _label("", 14)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(_name_label)
	names.add_child(_leader_label)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(_leader_portrait)
	head.add_child(names)
	_details.add_child(head)
	_description = _label("", 13)
	_description.add_theme_color_override("font_color", MUTED_COLOR)
	_details.add_child(_description)
	_info = _label("", 13)
	_details.add_child(_info)
	_relation_label = _label("", 14)
	_relation_label.mouse_filter = Control.MOUSE_FILTER_PASS  # for its tooltip
	_details.add_child(_relation_label)
	_relation_bar = ProgressBar.new()
	_relation_bar.min_value = Diplomacy.MIN_RELATION
	_relation_bar.max_value = Diplomacy.MAX_RELATION
	_relation_bar.show_percentage = false
	_relation_bar.custom_minimum_size = Vector2(0, 12)
	_details.add_child(_relation_bar)
	_relation_toggle = _button("Chi tiết quan hệ ▾", _on_relation_toggle_pressed)
	_relation_toggle.custom_minimum_size = Vector2(0, 32)
	_relation_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_details.add_child(_relation_toggle)
	_relation_details_label = _label("", 13)
	_relation_details_label.visible = false
	_details.add_child(_relation_details_label)
	_goods = _label("", 13)
	_details.add_child(_goods)
	_details.add_child(HSeparator.new())
	_standing = _label("", 15)
	_details.add_child(_standing)

	_add_command("Tấn công", AttackDialog, _update_attack, true)
	_add_command("Nghị hòa", PeaceDialog, _update_peace)
	_add_command("Trao đổi", TradeDialog, _update_trade)
	_add_command("Tặng quà", GiftDialog, _update_gift)
	_add_command("Hợp đồng giao thương", AgreementDialog, _update_agreement)
	_add_command("Liên minh", AllianceDialog, _update_alliance)
	_add_command("Bất tương xâm", PactDialog, _update_pact)
	_add_command("Đòi cống nạp", TributeDialog, _update_tribute, true)
	_add_command("Tuyên chiến", DeclareWarDialog, _update_declare, true)
	_add_command("Tuyên chiến (mượn đường đồng minh)", PassageDialog, _update_passage, true)


func _add_command(text: String, dialog_script: GDScript, update: Callable, danger: bool = false) -> void:
	var button := _button(text, func() -> void: open_dialog(dialog_script.new()))
	if danger:
		button.add_theme_color_override("font_color", UiPalette.WARNING_ON_WOOD)
	_details.add_child(button)
	var reason := _label("", 12)
	reason.add_theme_color_override("font_color", WARNING_COLOR)
	_details.add_child(reason)
	_commands.append({"button": button, "reason": reason, "update": update})


## Labels inside a row must not wrap: a wrapping label in an HBoxContainer collapses to zero width.
func _label(text: String, font_size: int, wrap: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 44)
	button.pressed.connect(on_pressed)
	return button


func _resource_name(resource_id: StringName) -> String:
	for type in _resource_types:
		if type.resource_id == resource_id:
			return type.display_name
	return String(resource_id)


func _resource_names(ids: Array[StringName]) -> String:
	var names: Array[String] = []
	for resource_id in ids:
		names.append(_resource_name(resource_id))
	return ", ".join(names) if not names.is_empty() else "—"


func _clan_names(ids: Array[StringName]) -> String:
	var names: Array[String] = []
	for clan_id in ids:
		if _diplomacy.clans.has(clan_id):
			names.append(_diplomacy.clans[clan_id].data.display_name)
	return ", ".join(names) if not names.is_empty() else "—"

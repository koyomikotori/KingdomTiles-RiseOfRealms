class_name PassageDialog
extends DiplomacyDialog
## Asking an ally to let the army through its land to a clan the kingdom does not border (GDD §43,
## M19b): which ally, what tribute, the acceptance chance shown first. Accepted = war is declared
## (or, for a war whose way was lost, the way is open again).

var _info: Label
var _ally_row: HBoxContainer
var _ally_option: OptionButton
var _tribute_amount: SpinBox
var _tribute_option: OptionButton
var _consequences: Label
var _preview: Label
var _ask_button: Button
var _options: Array[StringName] = []


func _title() -> String:
	return "Mượn đường đánh %s" % clan_data().display_name


func _shows_stockpile() -> bool:
	return true


func _build(content: VBoxContainer) -> void:
	_info = _label("", 15)
	content.add_child(_info)
	_ally_option = OptionButton.new()
	_ally_option.focus_mode = Control.FOCUS_NONE
	_ally_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ally_option.item_selected.connect(func(_index: int) -> void: refresh())
	_options = state.wars.passage_options(clan_id)
	for ally in _options:
		_ally_option.add_item("%s (quan hệ %d)" % [_clan_name(ally), state.diplomacy.clans[ally].relation])
	_ally_row = _row([_label("Xin đồng minh", 15, false), _ally_option])
	_ally_row.visible = _options.size() > 1
	content.add_child(_ally_row)
	_tribute_amount = _amount_box(0)
	_tribute_option = _resource_option(0)
	content.add_child(_row([_label("Cống nạp (không bắt buộc)", 15, false), _tribute_amount, _tribute_option]))
	_preview = _label("", 15)
	content.add_child(_preview)
	_consequences = _label("", 13)
	content.add_child(_consequences)


func _build_actions() -> void:
	_ask_button = add_action("Xin mượn đường", _on_ask_pressed, true)


func _ally() -> StringName:
	return _options[_ally_option.selected] if not _options.is_empty() else &""


func _tribute() -> Dictionary[StringName, int]:
	var tribute: Dictionary[StringName, int] = {}
	if int(_tribute_amount.value) > 0:
		tribute[_selected_resource(_tribute_option)] = int(_tribute_amount.value)
	return tribute


func _refresh() -> void:
	var ally := _ally()
	# Once the way is open there is nothing left to ask.
	if ally == &"" or state.wars.has_path(clan_id):
		_ask_button.disabled = true
		_consequences.visible = false
		set_preview(_preview, "Đường đã mở: có thể đem quân tấn công %s." % clan_data().display_name
				if state.wars.has_path(clan_id) else Wars.describe_passage(Wars.PassageResult.NOT_POSSIBLE),
				state.wars.has_path(clan_id))
		return
	_info.text = ("Gia tộc %s giáp đồng minh %s. Phải xin %s cho dẫn quân qua lãnh thổ của họ.\n"
			+ "Đồng ý thì mượn được đường suốt cuộc chiến, chừng nào còn liên minh. Cống nạp chỉ phải trả khi họ đồng ý; "
			+ "bị từ chối thì %d lượt sau mới được hỏi lại.") % [clan_data().display_name, _clan_name(ally), _clan_name(ally),
			Wars.PASSAGE_RETRY_TURNS]
	var at_war := state.wars.at_war_with(clan_id)
	_consequences.visible = not at_war
	if not at_war:
		_consequences.text = "Được mượn đường là tuyên chiến ngay. " \
				+ "\n".join(DeclareWarDialog.consequence_lines(state, clan_id, ally))
	var tribute := _tribute()
	var result := state.wars.check_passage(state.stockpile, ally, clan_id, tribute)
	_ask_button.disabled = result != Wars.PassageResult.OK
	if result != Wars.PassageResult.OK:
		var text := Wars.describe_passage(result)
		if result == Wars.PassageResult.COOLDOWN:
			text += " Còn %d lượt." % state.wars.fronts[clan_id].passage_cooldown
		set_preview(_preview, text, false)
		return
	var chance := state.wars.passage_chance(ally, tribute)
	# A 0% request can only be refused and would block asking for a few turns.
	_ask_button.disabled = chance <= 0.0
	set_preview(_preview, "Khả năng %s đồng ý: %s (%d%%)." % [_clan_name(ally), Diplomacy.chance_name(chance),
			roundi(chance * 100)], chance > 0.0)


func _on_ask_pressed() -> void:
	var was_at_war := state.wars.at_war_with(clan_id)
	var result := state.wars.ask_passage(state.rng, state.stockpile, _ally(), clan_id, _tribute())
	set_status("Họ đồng ý cho mượn đường." if was_at_war and result == Wars.PassageResult.OK
			else Wars.describe_passage(result), result == Wars.PassageResult.OK)

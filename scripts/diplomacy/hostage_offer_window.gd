class_name HostageOfferWindow
extends ModalWindow
## A clan that agreed to pay tribute sends its general as a hostage instead (GDD §53a, M27a),
## shown at the start of the turn: take them into the prison, or insist on the goods. Not closable.

const WIDTH := 0.46

var _state: KingdomState


func open(state: KingdomState) -> void:
	_state = state
	var clan_id: StringName = state.hostages.offer.clan
	var clan := state.diplomacy.clans[clan_id].data
	var general := state.hostages.offer_officer(state)
	var amounts: Dictionary[StringName, int] = {}
	amounts.assign(state.hostages.offer.amounts)
	var body := build_frame("%s gửi con tin" % clan.display_name, UiPalette.ACCENT,
			WIDTH, false)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var portrait := PortraitView.new()
	portrait.setup(general, 1.0, clan.color)
	row.add_child(portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_label("%s %s" % [general.name, general.star_text()], 18))
	column.add_child(_label(BuildingWindow.captive_stats(general), 13))
	var words := _label("Thay cho hàng cống đã hứa, %s gửi %s của họ sang làm con tin." % [clan.display_name,
			"mưu sĩ" if general is Advisor else "tướng"], 14)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(words)
	row.add_child(column)
	body.add_child(row)
	var view := RequirementView.new()
	body.add_child(view)
	view.header("Nhận con tin")
	view.gain("%s vào ngục, như tù binh: chiêu hàng, thả, đòi chuộc hay chém đều được" % general.name)
	view.gain("Còn giữ con tin thì %s không động binh với ta" % clan.display_name)
	view.note("Chém con tin thì %s giận thêm %d, mọi gia tộc khác thêm %d." % [clan.display_name,
			Prison.HOSTAGE_EXECUTE_RELATION, Prison.HOSTAGE_EXECUTE_OTHERS])
	view.header("Đòi hàng cống")
	view.amounts("Họ nộp:", amounts, true)
	view.note("Quan hệ với %s %d." % [clan.display_name, Hostages.REFUSE_RELATION])
	var check := state.hostages.check_take_offer(state)
	if check != Hostages.Result.OK:
		var reason := _label(Hostages.describe(check), 14)
		reason.add_theme_color_override("font_color", WARNING_COLOR)
		body.add_child(reason)
	add_action("Đòi hàng cống", _decide.bind(false))
	var take := add_action("Nhận con tin", _decide.bind(true))
	take.disabled = check != Hostages.Result.OK


func _decide(take: bool) -> void:
	if take:
		_state.hostages.take_offer(_state)
		Sfx.play(&"event")
	else:
		_state.hostages.refuse_offer(_state)
		Sfx.play(&"coins")
	close()

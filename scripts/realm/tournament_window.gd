class_name TournamentWindow
extends ModalWindow
## The tournament of the realm (M27e, GDD §53e): the bracket of eight, whom to send, then each round
## until we are out or the champion. `wants_fight` is true when it closes for our next match.

const WIDTH := 0.72

var wants_fight := false
var _state: KingdomState
var _tournament: Tournament
var _picked: General
var _enter: Button


func open(state: KingdomState) -> void:
	_state = state
	_tournament = state.realm.events.tournament
	var body := build_frame("Đại hội tỉ võ", UiPalette.GOLD, WIDTH, false)
	var bracket := TournamentBracket.new()
	bracket.setup(state, _tournament)
	body.add_child(bracket)
	if _tournament.over:
		_fill_end(body)
	elif _tournament.general == null:
		_fill_entry(body)
	else:
		var rival: Dictionary = _tournament.fighters[_tournament.rival_index()]
		body.add_child(_label("%s: %s gặp %s của %s." % [Tournament.ROUND_NAMES[_tournament.round_index()],
				_tournament.general.name, rival.name, TournamentBracket.home_name(state, rival)], 16))
		add_action("Lên võ đài", _fight)


func _fill_entry(body: Control) -> void:
	var ready := _state.generals.generals.filter(func(general: General) -> bool: return Tournament.check(_state, general))
	if ready.is_empty():
		body.add_child(_label("Không có tướng nào rảnh để dự.", 15))
	else:
		body.add_child(_label("Cử một tướng đi tranh tài:", 15))
		ready.sort_custom(func(a: General, b: General) -> bool: return a.total_might() > b.total_might())
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 6)
		body.add_child(flow)
		var cards: Array[Button] = []
		for general: General in ready:
			var card := RealmEventWindow.officer_card(general, "Võ lực %d · Thống suất %d" % [general.total_might(), general.total_command()],
					_state.player_color)
			card.custom_minimum_size.x = 212
			cards.append(card)
			card.toggled.connect(func(on: bool) -> void:
				_picked = general if on else null
				_enter.disabled = _picked == null
				for other in cards:
					if other != card:
						other.set_pressed_no_signal(false))
			flow.add_child(card)
		var prize := RequirementView.new()
		prize.line(&"achievement_military", "Vô địch: một món Huyền thoại")
		prize.amounts("", Tournament.PRIZE, true)
		body.add_child(prize)
	add_action("Không dự", _leave)
	if not ready.is_empty():
		_enter = add_action("Cử đi", _send)
		_enter.disabled = true


func _fill_end(body: Control) -> void:
	var general := _tournament.general
	if general == null or not _tournament.is_champion():
		body.add_child(_label("%s dừng bước ở vòng %s." % [general.name if general != null else "Tướng ta",
				Tournament.ROUND_NAMES[clampi(_tournament.rounds.size() - 2, 0, Tournament.ROUNDS - 1)].to_lower()], 16))
	else:
		var title := _label("%s vô địch thiên hạ!" % general.name, 20)
		title.add_theme_color_override("font_color", UiPalette.GOOD)
		body.add_child(title)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var icon := ItemIcon.new()
		icon.setup(_tournament.prize.item)
		row.add_child(icon)
		var view := RequirementView.new()
		view.line(&"gain", _tournament.prize.item.display_name)
		view.amounts("", _tournament.prize.goods, true)
		view.line(&"gain", "%s: trung thành +%d, thêm kinh nghiệm" % [general.name, Tournament.LOYALTY])
		if not _tournament.prize.refund.is_empty():
			view.note("Kho trang bị đầy: món này đã được tháo ra lấy vật liệu.")
		row.add_child(view)
		body.add_child(row)
	add_action("Đóng", _leave)


func _send() -> void:
	if _picked == null or not _tournament.enter(_state, _picked):
		Sfx.play(&"error")
		return
	_fight()


func _fight() -> void:
	wants_fight = true
	close()


func _leave() -> void:
	_state.realm.events.dismiss()
	close()

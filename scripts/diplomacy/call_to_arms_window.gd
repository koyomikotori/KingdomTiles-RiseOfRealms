class_name CallToArmsWindow
extends ModalWindow
## An ally attacked because of its alliance with the kingdom calls for help (GDD §43, M19b), shown at
## the start of the turn: join its war, or lose the alliance. Not closable: the player decides.

const WIDTH := 0.5

var _state: KingdomState


func open(state: KingdomState, counsel: Array[Dictionary] = []) -> void:
	_state = state
	var ally: StringName = state.clan_wars.pending_call.ally
	var enemy: StringName = state.clan_wars.pending_call.enemy
	var ally_name := state.diplomacy.clans[ally].data.display_name
	var enemy_name := state.diplomacy.clans[enemy].data.display_name
	var body := build_frame("Đồng minh %s cầu cứu!" % ally_name, UiPalette.WARNING, WIDTH, false)
	if not counsel.is_empty():
		var box := CounselBox.new()
		box.setup(counsel, get_viewport_rect().size.x * WIDTH - 60.0)
		body.add_child(box)
		body.add_child(HSeparator.new())
	body.add_child(_label("%s vốn ghét ta, thấy %s liên minh với ta nên đã khởi binh đánh họ." % [enemy_name, ally_name], 15))
	var view := RequirementView.new()
	body.add_child(view)
	view.line(&"achievement_military", "Quân %s: %d lính · quân %s: %d lính" % [enemy_name,
			state.wars.fronts[enemy].strength, ally_name, state.wars.fronts[ally].strength])
	view.header("Tham chiến")
	view.gain("Tuyên chiến với %s, không cần giáp ranh hay mượn đường" % enemy_name)
	view.gain("Quan hệ với %s +%d, họ gửi %d%% quân vào mỗi trận ta đánh %s" % [ally_name, ClanWars.COMMON_ENEMY_RELATION,
			roundi(Alliances.JOINT_HELP_SHARE * 100), enemy_name])
	view.note("%s thua thì đất về tay %s, ta lấy chiến lợi phẩm. Các gia tộc khác bớt tin ta vì gây chiến." % [enemy_name, ally_name])
	view.header("Từ chối")
	view.note("Liên minh với %s tan vỡ (mất +%d), quan hệ %d nữa." % [ally_name, Diplomacy.ALLIANCE_BASE_BONUS,
			ClanWars.CALL_REFUSED_RELATION])
	add_action("Từ chối", _decide.bind(false))
	add_action("Tham chiến", _decide.bind(true))


func _decide(accepted: bool) -> void:
	_state.clan_wars.answer_call(_state, accepted)
	Sfx.play(&"event" if accepted else &"error")
	close()

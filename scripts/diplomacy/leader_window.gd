class_name LeaderWindow
extends ModalWindow
## An annexed clan's leader (GDD §52b, M26b), shown after the annexing battle's report: their
## portrait and last words; when they ask to serve, Nhận / Từ chối (they join as a general or an
## advisor, Nhận locked without room), otherwise only OK. Not closable while they ask.

const WIDTH := 0.42

var _state: KingdomState
var _clan_id: StringName
var _accept: Button


func open(state: KingdomState, clan_id: StringName, joins: bool) -> void:
	_state = state
	_clan_id = clan_id
	var data := state.diplomacy.clans[clan_id].data
	var leaders := state.clan_leaders
	var leader := leaders.leader_of(state, clan_id)
	var body := build_frame(leaders.title_of(state, clan_id), data.color, WIDTH, not joins)
	var portrait := PortraitView.new()
	portrait.setup(leader, 1.0, data.color)
	var words := _label("“%s”" % leaders.line(state, clan_id, &"join" if joins else &"leave"), 16)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := _row([portrait, words])
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	if not joins:
		var note := _label("%s rời đi." % leader.name, 14)
		note.add_theme_color_override("font_color", MUTED_COLOR)
		body.add_child(note)
		return
	var role := ClanLeaders.role_name(leader)
	body.add_child(_label("%s %s xin về làm %s cho %s." % [leader.name, leader.star_text(), role,
			Counsel.kingdom_label(state.kingdom_name)], 15))
	var probe: Officer = General.new() if leader is General else Advisor.new()
	if not state.generals.has_room_for(probe):
		var full := _label("Đã đủ %s, không nhận thêm được." % role, 14)
		full.add_theme_color_override("font_color", WARNING_COLOR)
		body.add_child(full)
	add_action("Từ chối", close)
	_accept = add_action("Nhận", _on_accept)
	_accept.disabled = not state.generals.has_room_for(probe)


func _on_accept() -> void:
	if _state.clan_leaders.accept(_state, _clan_id):
		Sfx.play(&"level_up")
		close()

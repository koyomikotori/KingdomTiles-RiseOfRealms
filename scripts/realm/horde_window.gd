class_name HordeWindow
extends RealmEventWindow
## The horde at the border (M27e, GDD §53e): where it rides on a piece of the realm map and what we may
## do about it, each once a wave. It stays open after an answer; the realm screen opens it again while
## any of the horde is left. The odds are never shown.

const HORDE_ZOOM := 1.5
const STATS: Array[StringName] = [&"diplomacy", &"military"]


func open(state: KingdomState) -> void:
	_state = state
	_events = state.realm.events
	var frame := build_frame("Man tộc xâm lấn", UiPalette.WARNING, WIDTH, false)
	var body := _build_body(frame, _aim(state.realm), HORDE_ZOOM)
	_story = _label(story(state.realm), 16)
	body.add_child(_story)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	body.add_child(_choices)
	_helpers = VBoxContainer.new()
	body.add_child(_helpers)
	add_action("Đóng", close)
	_fill()


static func story(realm: Realm) -> String:
	var riders := Hordes.armies(realm)
	var aims: Array[String] = []
	var soldiers := 0
	for army in riders:
		soldiers += army.soldiers
		if army.has_target() and not aims.has(realm.towns[army.target].name):
			aims.append(realm.towns[army.target].name)
	return "%d đạo Man tộc, tổng cộng %d lính.%s" % [riders.size(), soldiers,
			" Sắp đánh: %s." % ", ".join(aims) if not aims.is_empty() else ""]


static func _aim(realm: Realm) -> int:
	for army in Hordes.armies(realm):
		if army.has_target():
			return army.target
	for army in Hordes.armies(realm):
		if army.town >= 0:
			return army.town
	return Realm.HOME_CAPITAL


func _fill() -> void:
	for box: Control in [_choices, _helpers]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_advisor = null
	var options := _events.hordes.options(_state.realm, _state)
	for option in options:
		var card := _card(option, _answer.bind(option.id))
		_choices.add_child(card)
	if options.any(func(option: Dictionary) -> bool: return option.blocked == ""):
		_add_helpers(STATS)


func _answer(id: StringName) -> void:
	var result := _events.hordes.answer(_state.realm, _state, id, _advisor)
	if result.is_empty():
		Sfx.play(&"error")
		return
	Sfx.play(&"complete" if result.good else &"horn")
	_story.text = result.text
	_story.add_theme_color_override("font_color", UiPalette.TEXT if result.good else UiPalette.WARNING)
	_fill()


func close() -> void:
	if not _events.pending.is_empty() and _events.pending[0] == RealmEvents.HORDE:
		_events.dismiss()
	super()

class_name CouncilWindow
extends ModalWindow
## The vassals' council (M27d, GDD §53d): the hall with every king at their place (CouncilHall), the
## one who steps forward and their words, and the answers with what each costs and whose loyalty it
## moves. After an answer the king replies; the next petition follows, then "Bãi triều". Not
## closable before every petition is answered.

const WIDTH := 0.66
## Room for the longest answers, so every petition of a council has the same window.
const CHOICES_HEIGHT := 164.0

var _state: KingdomState
var _hall: CouncilHall
var _title_line: Label
var _speech: Label
var _choices: HBoxContainer
var _next: Button


func open(state: KingdomState) -> void:
	_state = state
	var body := build_frame("Hội đồng chư hầu", UiPalette.GOLD, WIDTH, false)
	_hall = CouncilHall.new()
	_hall.setup(state)
	body.add_child(_hall)
	_title_line = _label("", 17)
	_title_line.add_theme_color_override("font_color", UiPalette.HEADER)
	body.add_child(_title_line)
	_speech = _label("", 16)
	_speech.custom_minimum_size.y = 44
	body.add_child(_speech)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	_choices.custom_minimum_size.y = CHOICES_HEIGHT
	body.add_child(_choices)
	_next = add_action("Bãi triều", _go_on)
	_actions.custom_minimum_size.y = _next.custom_minimum_size.y
	_show_petition()


func _show_petition() -> void:
	var realm := _state.realm
	var council := realm.council
	var petition := council.petitions[0]
	var nation: Realm.Nation = realm.nations[petition.nation]
	_hall.speak(nation, {})
	_title_line.text = "%s — vua %s, %s" % [VassalCouncil.TITLES[petition.kind], nation.vassal.name, nation.name]
	_speech.text = "“%s”" % VassalCouncil.speech(realm, petition)
	_next.hide()
	_clear_choices()
	var options := council.options(realm, _state, petition)
	for i in options.size():
		_choices.add_child(_card(options[i], i))


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


## One answer: its button, what it costs and gives, and whose loyalty it moves.
func _card(option: Dictionary, index: int) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var button := _button(option.text, _answer.bind(index))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(120, 52)
	button.disabled = option.blocked != ""
	column.add_child(button)
	var view := RequirementView.new()
	column.add_child(view)
	if not option.cost.is_empty():
		view.costs(option.cost, _state.stockpile)
	view.amounts("", option.goods, true)
	for id: StringName in option.loyalty:
		var change: int = option.loyalty[id]
		view.line(&"gain" if change > 0 else &"cross", "Trung thành %s %+d" % [_state.realm.nations[id].name.trim_suffix(" Quốc"), change],
				UiPalette.GOOD if change > 0 else UiPalette.WARNING)
	for note: String in option.notes:
		view.line(&"scroll", note)
	if option.blocked != "" and option.cost.is_empty():
		view.line(&"cross", option.blocked, UiPalette.WARNING)
	return card


func _answer(index: int) -> void:
	var realm := _state.realm
	var council := realm.council
	var nation: Realm.Nation = realm.nations[council.petitions[0].nation]
	var picked := council.answer(realm, _state, index)
	if picked.is_empty():
		Sfx.play(&"error")
		return
	var change: int = picked.loyalty.get(nation.id, 0)
	Sfx.play(&"complete" if change >= 0 else &"stratagem")
	_hall.speak(nation, picked.loyalty)
	_speech.text = "“%s”" % VassalCouncil.reply(nation, change)
	_clear_choices()
	council.drop_stale(realm)
	_next.text = "Bãi triều" if council.petitions.is_empty() else "Mời người kế tiếp"
	_next.show()


func _go_on() -> void:
	if _state.realm.council.petitions.is_empty():
		close()
	else:
		_show_petition()

class_name FestivalWindow
extends ModalWindow
## Tết or Trung Thu (GDD §53h): three ways to hold it with what each costs and brings, or leaving it to the
## people. Hội võ goes on to pick a general and whether to fight by hand: `bout` is then set when the
## window closes (already over when the general fought alone). Also shows how a bout ended.

const WIDTH := 0.74
const PICKER_COLUMNS := 4
const ICONS: Dictionary[StringName, StringName] = {Festivals.FEAST: &"people", Festivals.TROOPS: &"achievement_military",
		Festivals.GIFTS: &"renown", Festivals.LANTERNS: &"people", Festivals.BOUT: &"achievement_officers",
		Festivals.ENVOYS: &"achievement_diplomacy"}

var bout: FestivalBout
var _state: KingdomState
var _cards: HBoxContainer
var _picker: VBoxContainer
var _picked: General
var _by_hand: Button
var _alone: Button
var _back: Button
var _free: Button


func open(state: KingdomState) -> void:
	_state = state
	var festival := state.festivals.pending
	var body := build_frame(Festivals.NAMES[festival], UiPalette.GOLD, WIDTH, false)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 10)
	body.add_child(_cards)
	for choice: StringName in Festivals.CHOICES[festival]:
		_cards.add_child(_card(choice))
	if Festivals.CHOICES[festival].has(Festivals.BOUT):
		# As tall as the general picker that takes its place: a line and rows of PICKER_COLUMNS cards.
		var rows := ceili(FestivalBout.fighters(state).size() / float(PICKER_COLUMNS))
		_cards.custom_minimum_size.y = 34.0 + 64.0 * rows
	_picker = VBoxContainer.new()
	_picker.add_theme_constant_override("separation", 10)
	_picker.hide()
	body.add_child(_picker)
	_free = add_action("%s (+%d lòng dân)" % [Festivals.TITLES[Festivals.FREE], Population.MEMORY[Population.FESTIVAL]],
			_pick.bind(Festivals.FREE))


## What `choice` brings.
static func effect_text(state: KingdomState, choice: StringName) -> String:
	match choice:
		Festivals.FEAST:
			return "+%d lòng dân, mỗi lượt phai 1" % Population.MEMORY[Population.FEAST]
		Festivals.TROOPS:
			return "Quân ta +%d nhuệ khí trong %d lượt" % [Festivals.TROOPS_MORALE, Festivals.EFFECT_TURNS]
		Festivals.GIFTS:
			return "Mọi tướng và mưu sĩ +%d trung thành" % Festivals.LOYALTY
		Festivals.LANTERNS:
			return "Dân tăng gấp đôi trong %d lượt" % Festivals.EFFECT_TURNS
		Festivals.BOUT:
			return "Cử một tướng lên võ đài, thắng thì nhận một món %s" % Item.RARITY_NAMES[FestivalBout.prize_rarity(state)]
		Festivals.ENVOYS:
			return "Quan hệ +%d với %d %s" % [Festivals.RELATION, Festivals.guests(state).size(),
					"nước" if state.realm.active else "gia tộc giáp ranh"]
	return ""


func _card(choice: StringName) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var blocked := _state.festivals.blocked(_state, choice)
	var button := _button(Festivals.TITLES[choice], _pick.bind(choice))
	button.custom_minimum_size = Vector2(200, 48)
	button.disabled = blocked != ""
	column.add_child(button)
	var view := RequirementView.new()
	view.costs(Festivals.cost(_state, choice), _state.stockpile)
	if blocked != "" and _state.stockpile.can_afford(Festivals.cost(_state, choice)):
		view.note(blocked)
	else:
		view.line(ICONS[choice], effect_text(_state, choice))
	if choice == Festivals.LANTERNS and KingdomState.population_on:
		view.note("Nhà còn chỗ cho %d người" % maxi(0, Population.room(_state) - _state.population.people))
	column.add_child(view)
	return card


func _pick(choice: StringName) -> void:
	if choice == Festivals.BOUT:
		_show_picker()
		return
	if not _state.festivals.hold(_state, choice):
		Sfx.play(&"error")
		return
	Sfx.play(&"complete")
	close()


func _show_picker() -> void:
	_cards.hide()
	_free.hide()
	_picker.show()
	if _back != null:
		for button in [_back, _alone, _by_hand]:
			button.show()
		return
	_picker.add_child(_label("Cử một tướng lên võ đài:", 16))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	_picker.add_child(flow)
	var cards: Array[Button] = []
	for general in FestivalBout.fighters(_state):
		var card := RealmEventWindow.officer_card(general, "Võ lực %d · Thống suất %d" % [general.total_might(), general.total_command()],
				_state.player_color)
		card.custom_minimum_size.x = 212
		cards.append(card)
		card.toggled.connect(func(on: bool) -> void:
			_picked = general if on else null
			_by_hand.disabled = _picked == null
			_alone.disabled = _picked == null
			for other in cards:
				if other != card:
					other.set_pressed_no_signal(false))
		flow.add_child(card)
	_back = add_action("Quay lại", _hide_picker)
	_alone = add_action("Để tướng tự đấu (dễ thua hơn)", _fight.bind(true))
	_by_hand = add_action("Tự tay đánh", _fight.bind(false))
	_alone.disabled = true
	_by_hand.disabled = true


func _hide_picker() -> void:
	_picker.hide()
	for button in [_back, _alone, _by_hand]:
		button.hide()
	_cards.show()
	_free.show()


func _fight(alone: bool) -> void:
	if _picked == null or not _state.festivals.hold(_state, Festivals.BOUT):
		Sfx.play(&"error")
		return
	bout = FestivalBout.new(_picked, _state.rng.randi())
	if alone:
		bout.fight_alone(_state, _state.rng)
	close()


## How the bout ended and the prize.
func open_result(ended: FestivalBout) -> void:
	var body := build_frame("Hội võ Trung Thu", UiPalette.GOLD, 0.42, false)
	var title := _label("%s %s" % [ended.general.name, "thắng trận!" if ended.won else "thua trận."], 20)
	title.add_theme_color_override("font_color", UiPalette.GOOD if ended.won else UiPalette.WARNING)
	body.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var view := RequirementView.new()
	if ended.won:
		var icon := ItemIcon.new()
		icon.setup(ended.prize.item)
		row.add_child(icon)
		view.line(&"gain", "%s (%s)" % [ended.prize.item.display_name, ended.prize.item.rarity_text()])
	row.add_child(view)
	view.line(&"gain", "%s nhận %d kinh nghiệm" % [ended.general.name, ended.gained.get("xp", 0)])
	if ended.won and not ended.prize.get("refund", {}).is_empty():
		view.note("Kho trang bị đầy: món này đã được tháo ra lấy vật liệu.")
	Sfx.play(&"complete" if ended.won else &"error")
	add_action("Đóng", close)

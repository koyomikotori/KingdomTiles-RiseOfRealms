class_name DungeonWindow
extends ModalWindow
## Tapping a dungeon on our land (GDD §49c, M23c): its floors, then the general to send with their
## whole corps (GDD §50a, M24a), or no general and up to Dungeon.MAX_TEAM garrison squads.
## "Vào hầm" starts the trip (KingdomState.start_dungeon) and emits `entered`.

signal entered

const LIST_HEIGHT := 290

var _state: KingdomState
var _mark: MapFinds.Mark
var _general: General
var _chosen: Array[Army.Squad] = []
var _box: VBoxContainer
var _enter_button: Button


func open(state: KingdomState, mark: MapFinds.Mark) -> void:
	_state = state
	_mark = mark
	var body := build_frame("Hầm ngục: %d tầng" % Dungeon.floors_for(state.castle_level), UiPalette.WARNING, 0.56)
	var danger := _label("Bỏ mặc thì cướp tràn ra sau %d lượt, đông gấp đôi đạo tặc thường." % mark.turns_left, 15)
	danger.add_theme_color_override("font_color", UiPalette.WARNING)
	body.add_child(danger)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	flex(scroll, LIST_HEIGHT)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	_enter_button = add_action("Vào hầm", _enter)
	# To start with: the free general with the most stars and their corps, or the first garrison squads.
	for general in state.generals.generals:
		if state.general_free(general) and (_general == null or general.stars > _general.stars):
			_general = general
	if _general != null:
		_chosen = state.army.corps_of(_general)
	else:
		for squad in state.army.garrison():
			if _chosen.size() < Dungeon.MAX_TEAM:
				_chosen.append(squad)
	_refresh()


func _refresh() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_box.add_child(_label("Tướng dẫn đội:", 15, false))
	var generals := HFlowContainer.new()
	_box.add_child(generals)
	generals.add_child(_choice("Không cử", _general == null, func() -> void:
		_general = null
		_chosen.clear()
		_refresh()))
	for general in _state.generals.generals:
		var button := _choice("%s %s · %d đơn vị" % [general.name, general.star_text(), _state.army.corps_of(general).size()],
				_general == general, func() -> void:
			_general = general
			_chosen = _state.army.corps_of(general)
			_refresh())
		button.disabled = not _state.general_free(general)
		generals.add_child(button)
	var squads := GridContainer.new()
	squads.columns = 2
	if _general != null:
		_box.add_child(_label("Bộ của %s (%d đơn vị):" % [_general.name, _chosen.size()], 15, false))
		_box.add_child(squads)
		for squad in _chosen:
			var unit := _state.units[squad.unit_id]
			squads.add_child(_label("• %s (%d/%d)" % [unit.display_name, squad.soldiers, unit.squad_size], 15, false))
		if _chosen.is_empty():
			_box.add_child(_label("Bộ của %s chưa có đơn vị nào: giao quân ở tab Quân đội." % _general.name, 14))
		_finish()
		return
	_box.add_child(_label("Quân trấn thủ (%d/%d đơn vị):" % [_chosen.size(), Dungeon.MAX_TEAM], 15, false))
	_box.add_child(squads)
	for squad in _state.army.garrison():
		var unit := _state.units[squad.unit_id]
		var button := _choice("%s (%d/%d)" % [unit.display_name, squad.soldiers, unit.squad_size], _chosen.has(squad),
				_toggle.bind(squad))
		button.custom_minimum_size.x = 260
		button.disabled = squad.away or (not _chosen.has(squad) and _chosen.size() >= Dungeon.MAX_TEAM)
		squads.add_child(button)
	_finish()


func _finish() -> void:
	var result := _state.check_dungeon(_general, _chosen)
	_enter_button.disabled = result != KingdomState.ExpeditionResult.OK
	set_status("" if result == KingdomState.ExpeditionResult.OK else KingdomState.describe_expedition(result), true)


func _toggle(squad: Army.Squad) -> void:
	if _chosen.has(squad):
		_chosen.erase(squad)
	else:
		_chosen.append(squad)
	_refresh()


func _choice(text: String, chosen: bool, on_pressed: Callable) -> Button:
	var button := _button("✓ " + text if chosen else text, on_pressed)
	button.toggle_mode = true
	button.button_pressed = chosen
	button.custom_minimum_size = Vector2(140, 38)
	return button


func _enter() -> void:
	var result := _state.start_dungeon(_mark, _general, _chosen)
	if result != KingdomState.ExpeditionResult.OK:
		set_status(KingdomState.describe_expedition(result), false)
		return
	close()
	entered.emit()

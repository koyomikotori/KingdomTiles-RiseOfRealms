class_name DungeonWindow
extends ModalWindow
## Tapping a dungeon on our land (GDD §49c, M23c): its floors, then the general and the squads to send.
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
	body.add_child(_label("Mỗi tầng %d đợt cướp, càng sâu càng khó. Qua mỗi tầng, các đội hồi %d%% quân số." % [
			Dungeon.waves_for(state.castle_level), roundi(Dungeon.HEAL_SHARE * 100)], 15))
	body.add_child(_label("Thua: mất hết đồ nhặt được, mỗi đội còn một nửa quân, tướng bị thương.", 15))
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
	# To start with: the free general with the most stars and the first free squads.
	for general in state.generals.generals:
		if general.is_ready() and (_general == null or general.stars > _general.stars):
			_general = general
	for squad in state.army.squads:
		if not squad.away and _chosen.size() < Dungeon.MAX_TEAM:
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
		_refresh()))
	for general in _state.generals.generals:
		var button := _choice("%s %s" % [general.name, general.star_text()], _general == general, func() -> void:
			_general = general
			_refresh())
		button.disabled = not general.is_ready()
		generals.add_child(button)
	_box.add_child(_label("Lính (%d/%d đơn vị):" % [_chosen.size(), Dungeon.MAX_TEAM], 15, false))
	var squads := GridContainer.new()
	squads.columns = 2
	_box.add_child(squads)
	for squad in _state.army.squads:
		var unit := _state.units[squad.unit_id]
		var button := _choice("%s (%d/%d)" % [unit.display_name, squad.soldiers, unit.squad_size], _chosen.has(squad),
				_toggle.bind(squad))
		button.custom_minimum_size.x = 260
		button.disabled = squad.away or (not _chosen.has(squad) and _chosen.size() >= Dungeon.MAX_TEAM)
		squads.add_child(button)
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

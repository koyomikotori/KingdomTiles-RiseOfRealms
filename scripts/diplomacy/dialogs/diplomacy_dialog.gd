class_name DiplomacyDialog
extends ModalWindow
## Window for one diplomatic action with one clan (trade, gift, treaty, war…), Shogun 2 style:
## the clan panel only lists the actions and each opens one of these. Subclasses fill _build(),
## _build_actions() and _refresh(); every action still goes through Diplomacy / Wars / Alliances.
## Actions that use resources show the kingdom's stockpile at the top.

const DEFAULT_AMOUNT := 5

var state: KingdomState
var clan_id: StringName
var resource_types: Array[ResourceTypeData] = []
var _stock: RequirementView
## M26b: the clan leader (portrait + name, then the answer to an offer or a declaration), there from
## the start in the dialogs they answer in (_leader_answers), so the answer moves nothing (M30i).
var _leader_box: HBoxContainer
var _leader_words: Label


func open(p_state: KingdomState, p_resource_types: Array[ResourceTypeData], p_clan_id: StringName) -> void:
	state = p_state
	resource_types = p_resource_types
	clan_id = p_clan_id
	var body := build_frame(_title(), clan_data().color)
	_stock = RequirementView.new()
	_stock.visible = _shows_stockpile()
	body.add_child(_stock)
	body.add_child(HSeparator.new())
	_leader_box = HBoxContainer.new()
	_leader_box.add_theme_constant_override("separation", 10)
	_leader_box.visible = _leader_answers()
	var portrait := PortraitView.new()
	portrait.setup(state.clan_leaders.leader_of(state, clan_id), 0.6, clan_data().color)
	_leader_box.add_child(portrait)
	_leader_words = _label(state.clan_leaders.title_of(state, clan_id), 15)
	_leader_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_leader_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_leader_box.add_child(_leader_words)
	body.add_child(_leader_box)
	_build(body)
	_build_actions()
	state.diplomacy.changed.connect(refresh)
	state.wars.changed.connect(refresh)
	state.stockpile.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _shows_stockpile():
		_stock.clear()
		_stock.stock(state.stockpile, "Kho")
	_refresh()


## The leader answers with a line of `topic` (ClanLeaders, leaders.json).
func leader_says(topic: StringName) -> void:
	var words := state.clan_leaders.line(state, clan_id, topic)
	if words.is_empty():
		return
	_leader_words.text = "%s: “%s”" % [state.clan_leaders.title_of(state, clan_id), words]


func clan_data() -> ClanData:
	return state.diplomacy.clans[clan_id].data


# --- For subclasses -----------------------------------------------------------------------

func _title() -> String:
	return clan_data().display_name


func _shows_stockpile() -> bool:
	return false


## Whether the clan's leader answers here (leader_says).
func _leader_answers() -> bool:
	return false


## Adds the form to `content`.
func _build(_content: VBoxContainer) -> void:
	pass


## Adds the action buttons (left of "Đóng") with add_action().
func _build_actions() -> void:
	pass


## Updates previews and which actions are possible.
func _refresh() -> void:
	pass


func _amount_box(value: int = DEFAULT_AMOUNT, min_value: int = 0, max_value: int = 999) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = min_value
	box.max_value = max_value
	box.value = value
	box.custom_minimum_size = Vector2(110, 0)
	box.value_changed.connect(func(_value: float) -> void: refresh())
	return box


func _resource_option(selected: int) -> OptionButton:
	var option := OptionButton.new()
	option.focus_mode = Control.FOCUS_NONE
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for type in resource_types:
		option.add_item(type.display_name)
	option.select(mini(selected, resource_types.size() - 1))
	option.item_selected.connect(func(_index: int) -> void: refresh())
	return option


func _selected_resource(option: OptionButton) -> StringName:
	return resource_types[option.selected].resource_id


func _resource_name(resource_id: StringName) -> String:
	for type in resource_types:
		if type.resource_id == resource_id:
			return type.display_name
	return String(resource_id)


func _resource_names(ids: Array[StringName]) -> String:
	var names: Array[String] = []
	for resource_id in ids:
		names.append(_resource_name(resource_id))
	return ", ".join(names) if not names.is_empty() else "—"


func _clan_name(id: StringName) -> String:
	return state.diplomacy.clans[id].data.display_name

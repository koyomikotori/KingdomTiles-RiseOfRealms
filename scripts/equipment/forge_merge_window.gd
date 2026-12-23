class_name ForgeMergeWindow
extends ModalWindow
## Picks the stored items the forge merges (M28a, GDD §54b): three of one rarity become a random one
## of the next, Sử thi at most. The stored items lie in rows by rarity; picking another rarity
## starts over.

signal chosen(items: Array[Item])

const WIDTH := 0.6

var _state: KingdomState
var _picked: Array[Item] = []
var _cards: Dictionary = {}  # Item -> Button
var _view: RequirementView
var _start: Button


func open(state: KingdomState) -> void:
	_state = state
	var body := build_frame("Ghép %d món cùng độ hiếm" % Equipment.MERGE_COUNT, UiPalette.GOLD, WIDTH)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = fit_height(330, 330)
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for rarity in range(Item.Rarity.COMMON, Item.Rarity.EPIC + 1):
		var alike := state.equipment.items.filter(func(item: Item) -> bool: return item.rarity == rarity)
		if alike.is_empty():
			continue
		var title := _label("%s (%d)" % [Item.RARITY_NAMES[rarity], alike.size()], 15)
		title.add_theme_color_override("font_color", UiPalette.ink(Item.RARITY_COLORS[rarity]))
		list.add_child(title)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		list.add_child(flow)
		for item: Item in alike:
			flow.add_child(_card(item, alike.size() >= Equipment.MERGE_COUNT))
	if _cards.is_empty():
		list.add_child(_label("Kho đồ chưa có món nào ghép được.", 14))
	body.add_child(HSeparator.new())
	_view = RequirementView.new()
	body.add_child(_view)
	_start = add_action("Ghép", _merge, true)
	_refresh()


func _card(item: Item, enough: bool) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.focus_mode = Control.FOCUS_NONE
	card.disabled = not enough
	card.custom_minimum_size = Vector2(210, 60)
	card.tooltip_text = "\n".join(item.describe_lines())
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -4
	var icon := ItemIcon.new()
	icon.setup(item, 2)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := _label("%s\n%s" % [item.display_name, " · ".join([item.describe_lines()[0], ItemSet.title_of(item.set_id)].filter(func(part: String) -> bool: return part != ""))], 13, false)
	text.add_theme_color_override("font_color", UiPalette.ON_WOOD if enough else UiPalette.ON_WOOD_MUTED)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	card.add_child(row)
	card.pressed.connect(_toggle.bind(item))
	_cards[item] = card
	return card


func _toggle(item: Item) -> void:
	if _picked.has(item):
		_picked.erase(item)
	else:
		if not _picked.is_empty() and _picked[0].rarity != item.rarity:
			_picked.clear()
		if _picked.size() >= Equipment.MERGE_COUNT:
			_picked.pop_front()
		_picked.append(item)
	_refresh()


func _refresh() -> void:
	for item: Item in _cards:
		_cards[item].set_pressed_no_signal(_picked.has(item))
	_view.clear()
	_view.requirement("Đã chọn %d/%d món" % [_picked.size(), Equipment.MERGE_COUNT], _picked.size() == Equipment.MERGE_COUNT)
	if not _picked.is_empty():
		_view.gain("1 món %s ngẫu nhiên, xong sau %d lượt" % [
				Item.RARITY_NAMES[Equipment.merged_rarity(_picked[0].rarity)], Equipment.FORGE_TURNS])
	_start.disabled = _picked.size() != Equipment.MERGE_COUNT


func _merge() -> void:
	if _picked.size() != Equipment.MERGE_COUNT:
		return
	close()
	chosen.emit(_picked)

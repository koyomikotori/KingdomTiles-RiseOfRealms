class_name DuelCompare
extends HBoxContainer
## The two generals of a duel side by side (GDD §21, M27g): portrait, name, stars and level, Võ lực
## and Thống suất with the worn items (the higher of the two in green), and the equipment they wear.
## For a paper background. Used by DuelWindow and the events with a duel (EventWindow).

const CARD_WIDTH := 270
const VERSUS_SIZE := 30
## What one worn item takes, and the gap between two.
const ITEM_HEIGHT := 24
const GAP := 4


## `picking`: ours changes with the player's pick, so there is always room for every item and what is
## below never moves.
func setup(ours: General, foe: General, foe_color: Color, picking: bool = false) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	add_child(_card(ours, foe, KingdomState.shown_color, picking))
	var versus := _text("VS", VERSUS_SIZE, UiPalette.ACCENT)
	versus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(versus)
	add_child(_card(foe, ours, foe_color, picking))


func _card(general: General, other: General, color: Color, picking: bool) -> Control:
	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.add_theme_constant_override("separation", GAP)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	card.add_child(head)
	var portrait := PortraitView.new()
	portrait.setup(general, 1.0, color)
	head.add_child(portrait)
	var facts := VBoxContainer.new()
	facts.add_theme_constant_override("separation", 2)
	facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(facts)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_child(FitLabel.of(general.name, 18, UiPalette.TEXT, 12))
	facts.add_child(_text("%s · Cấp %d" % [general.star_text(), general.level], 14, UiPalette.MUTED))
	for stat: Array in [["Võ lực", general.total_might(), other.total_might()],
			["Thống suất", general.total_command(), other.total_command()]]:
		var better: bool = stat[1] > stat[2]
		facts.add_child(_text("%s %d" % [stat[0], stat[1]], 16, UiPalette.GOOD if better else UiPalette.TEXT))
	card.add_child(HSeparator.new())
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", GAP)
	if picking:
		items.custom_minimum_size.y = Item.SLOTS.size() * (ITEM_HEIGHT + GAP) - GAP
	card.add_child(items)
	for slot in Item.SLOTS:
		if general.items.has(slot):
			items.add_child(_item_row(general.items[slot]))
	if general.items.is_empty():
		items.add_child(_text("Không mang trang bị", 14, UiPalette.MUTED))
	return card


static func _item_row(item: Item) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := ItemIcon.new()
	icon.setup(item, 1)
	row.add_child(icon)
	row.add_child(FitLabel.of("%s (%s)" % [item.display_name, item.rarity_text()], 14, UiPalette.TEXT))
	return row


static func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

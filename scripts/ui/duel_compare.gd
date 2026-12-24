class_name DuelCompare
extends HBoxContainer
## The two generals of a duel side by side (GDD §21, M27g): portrait, name, stars and level, Võ lực
## and Thống suất with the worn items (the higher of the two in green), and the equipment they wear.
## For a paper background. Used by DuelWindow and the events with a duel (EventWindow).

const CARD_WIDTH := 270
const VERSUS_SIZE := 30


func setup(ours: General, foe: General, foe_color: Color) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	add_child(_card(ours, foe, KingdomState.shown_color))
	var versus := _text("VS", VERSUS_SIZE, UiPalette.ACCENT)
	versus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(versus)
	add_child(_card(foe, ours, foe_color))


func _card(general: General, other: General, color: Color) -> Control:
	var card := VBoxContainer.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	card.add_theme_constant_override("separation", 4)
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
	facts.add_child(_text(general.name, 18, UiPalette.TEXT))
	facts.add_child(_text("%s · Cấp %d" % [general.star_text(), general.level], 14, UiPalette.MUTED))
	for stat: Array in [["Võ lực", general.total_might(), other.total_might()],
			["Thống suất", general.total_command(), other.total_command()]]:
		var better: bool = stat[1] > stat[2]
		facts.add_child(_text("%s %d" % [stat[0], stat[1]], 16, UiPalette.GOOD if better else UiPalette.TEXT))
	card.add_child(HSeparator.new())
	for slot in Item.SLOTS:
		if general.items.has(slot):
			card.add_child(_item_row(general.items[slot]))
	if general.items.is_empty():
		card.add_child(_text("Không mang trang bị", 14, UiPalette.MUTED))
	return card


static func _item_row(item: Item) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := ItemIcon.new()
	icon.setup(item, 1)
	row.add_child(icon)
	row.add_child(_text("%s (%s)" % [item.display_name, item.rarity_text()], 14, UiPalette.TEXT))
	return row


static func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

class_name PickCard
extends Button
## One choice in a grid of people to send (attack, expedition, dungeon, a duel event): portrait,
## name, a smaller note under it and a mark at the right. Every card keeps its size whatever it
## says, so picking someone never moves the rest of the window (M30h).

const PORTRAIT := 0.5
const TALL := 60.0
const LOW := 50.0
const MARK_WIDTH := 20.0
const MARK_COLOR := Color(1.0, 0.86, 0.4)


## `officer` null: no portrait, a lower card.
static func of(title: String, note: String, mark: String, chosen: bool, on_pressed: Callable, officer: Officer = null) -> PickCard:
	var card := PickCard.new()
	card.toggle_mode = true
	card.button_pressed = chosen
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = TALL if officer != null else LOW
	card.pressed.connect(on_pressed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.offset_bottom = -4  # the thick lower edge of a button
	if officer != null:
		var portrait := PortraitView.new()
		portrait.setup(officer, PORTRAIT)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(portrait)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	lines.add_child(FitLabel.of(title, 15, UiPalette.ON_WOOD))
	if note != "":
		lines.add_child(FitLabel.of(note, 12, UiPalette.ON_WOOD_MUTED))
	var sign_label := Label.new()
	sign_label.text = mark
	sign_label.custom_minimum_size.x = MARK_WIDTH
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sign_label.add_theme_color_override("font_color", MARK_COLOR)
	row.add_child(sign_label)
	return card


## The grid the cards go in: columns of equal width.
static func grid(columns: int) -> GridContainer:
	var result := GridContainer.new()
	result.columns = columns
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_constant_override("h_separation", 6)
	result.add_theme_constant_override("v_separation", 6)
	return result


## Greys the card out.
func lock() -> void:
	disabled = true
	modulate.a = 0.6


## Why a general cannot be sent now.
static func busy_text(general: General) -> String:
	if general.away:
		return general.away_text()
	if general.wounded_turns > 0:
		return "Bị thương, còn %d lượt" % general.wounded_turns
	return "Lượt này đã ra trận"

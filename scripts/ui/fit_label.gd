class_name FitLabel
extends Label
## A one-line label that takes a smaller letter size when its text is too wide for the room it
## gets, down to `smallest`, so names are never cut off (M30f).

var largest := 14
var smallest := 10


static func of(p_text: String, font_size: int, color: Color, p_smallest: int = 10) -> FitLabel:
	var label := FitLabel.new()
	label.text = p_text
	label.largest = font_size
	label.smallest = p_smallest
	label.clip_text = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	# Keeps its line height whatever the letter size, so rows never jump.
	label.custom_minimum_size.y = label.get_theme_font("font").get_height(font_size)
	label.resized.connect(label.fit)
	return label


func fit() -> void:
	if size.x <= 0.0:
		return
	var wanted := size_for(text, get_theme_font("font"), size.x, largest, smallest)
	if wanted != get_theme_font_size("font_size"):
		add_theme_font_size_override("font_size", wanted)


## The same for a button with clip_text: its letters shrink before its text is cut.
static func fit_button(button: Button, p_largest: int, p_smallest: int = 10) -> void:
	button.resized.connect(func() -> void:
		var room := button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x
		var wanted := size_for(button.text, button.get_theme_font("font"), room, p_largest, p_smallest)
		if room > 0.0 and wanted != button.get_theme_font_size("font_size"):
			button.add_theme_font_size_override("font_size", wanted))


static func size_for(p_text: String, font: Font, width: float, p_largest: int, p_smallest: int) -> int:
	for font_size in range(p_largest, p_smallest, -1):
		if font.get_string_size(p_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			return font_size
	return p_smallest

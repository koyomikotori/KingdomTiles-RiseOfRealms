class_name KeyHint
extends Label
## The shortcut of a button, small in its top right corner (M30d). Hidden while playing by finger.


static func add(button: Button, key: String) -> KeyHint:
	var hint := KeyHint.new()
	hint.text = key
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.98, 0.86, 0.5))
	hint.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.04))
	hint.add_theme_constant_override("outline_size", 4)
	button.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_right = -5
	hint.offset_top = -1
	return hint



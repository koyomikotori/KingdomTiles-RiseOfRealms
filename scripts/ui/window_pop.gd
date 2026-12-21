class_name WindowPop
extends RefCounted
## How a window opens (M22d, GDD §48d): it fades in while its panel grows the last bit to full size.
## Only looks: the window takes input from the first frame.

const TIME := 0.12
const FROM_SCALE := 0.94


## `window` covers the screen (with its dimmed background), `panel` is the paper inside it.
static func play(window: Control, panel: Control) -> void:
	if not window.is_inside_tree():
		return
	window.modulate.a = 0.0
	window.create_tween().tween_method(func(share: float) -> void:
		window.modulate.a = share
		# On top of the size that fits the screen, which may change while the window lays itself out.
		ScreenFit.shrink_to_fit(panel, window.get_viewport_rect().size)
		panel.scale *= lerpf(FROM_SCALE, 1.0, share), 0.0, 1.0, TIME)

class_name RollingLabel
extends Label
## A number that counts up or down to its new value, tinted green or red meanwhile (M22d, GDD §48d).
## The first value just shows.

const ROLL_TIME := 0.5
const TINT_TIME := 0.9
const UP := Color(0.62, 0.95, 0.5)
const DOWN := Color(1.0, 0.5, 0.42)

## The real value; the text may still be on its way there.
var value := 0
var _known := false
var _shown := 0.0
var _tint := Color.WHITE
var _tween: Tween


func roll_to(amount: int) -> void:
	if _known and amount == value:
		return
	if not _known or not is_inside_tree():
		_known = true
		value = amount
		_show(amount)
		return
	_tint = UP if amount > value else DOWN
	value = amount
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_method(_show, _shown, float(amount), ROLL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_show_tint, 1.0, 0.0, TINT_TIME)


func _show(amount: float) -> void:
	_shown = amount
	text = UiFormat.short(roundi(amount))


func _show_tint(share: float) -> void:
	if share <= 0.0:
		remove_theme_color_override("font_color")
	else:
		add_theme_color_override("font_color", UiPalette.ON_WOOD.lerp(_tint, share))

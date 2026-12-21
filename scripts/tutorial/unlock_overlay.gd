class_name UnlockOverlay
extends TutorialOverlay
## The counselor's one line when a part of the game opens (GDD §49d, M23d), with the tutorial's
## pointer on the new button. One part at a time, once the tutorial is over and no window has been
## open for SETTLE seconds (the turn start opens several in a row).

## The box for `part` just came up: the kingdom scene makes the new button blink.
signal shown(part: StringName)

const SETTLE := 0.4

var _calm := 0.0
var _announced := &""


func _poll() -> void:
	pass


func _process(delta: float) -> void:
	super(delta)
	if _state == null or not is_processing():
		return
	_calm = _calm + delta if visible else 0.0
	_box.visible = _calm >= SETTLE
	if _box.visible and _announced != _shown_key:
		_announced = _shown_key
		Sfx.play(&"reveal")
		shown.emit(_shown_key)


func _is_running() -> bool:
	return _state.unlocks.active


func _key() -> StringName:
	return &"" if _state.tutorial.is_active() else _state.unlocks.current()


func _target_id() -> StringName:
	return _shown_key


func _fill() -> void:
	_title.text = Unlocks.TITLES[_shown_key]
	_say("unlock_" + _shown_key)
	_next_button.text = "Đã rõ"
	_skip_button.visible = false


func _on_next() -> void:
	_state.unlocks.introduced(_shown_key)


func _draw() -> void:
	if _box.visible:
		super()

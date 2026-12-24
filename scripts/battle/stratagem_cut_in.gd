class_name StratagemCutIn
extends Control
## A strategist's stratagem over the battlefield (GDD §51c): the portrait slides in from their side and
## a scroll in the side's color unrolls beside it with the stratagem's name. The battle goes on
## meanwhile; several wait their turn, shorter the more are waiting.

const PORTRAIT_SCALE := 1.5
const HOLD := 0.95
## Of HOLD while others wait.
const HURRIED := 0.6
const SLIDE := 0.22
const EDGE := 18.0
## How far the scroll reaches behind the portrait.
const TUCK := 14.0

## Waiting and current: {"side": BattleSide, "left": bool, "title": String, "name": String}.
var _queue: Array[Dictionary] = []
var _scroll: DecreeScroll
var _portrait: PortraitView
var _age := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = PortraitView.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.visible = false
	add_child(_portrait)


## `left`: the side stands on the left of the screen.
func show_stratagem(side: BattleSide, left: bool, stratagem_name: String, chained: bool) -> void:
	var title := "Liên hoàn kế" if chained else "%s hiến kế" % side.advisor_name if side.advisor_name != "" else "Diệu kế"
	_queue.append({"side": side, "left": left, "title": title, "name": stratagem_name})
	if _queue.size() == 1:
		_begin()


func is_playing() -> bool:
	return not _queue.is_empty()


func clear() -> void:
	_queue.clear()
	_portrait.visible = false
	if is_instance_valid(_scroll):
		_scroll.queue_free()
	_scroll = null


func _begin() -> void:
	_age = 0.0
	var side: BattleSide = _queue[0].side
	_portrait.visible = side.advisor_officer != null
	if _portrait.visible:
		_portrait.setup(side.advisor_officer, PORTRAIT_SCALE, side.color)
		_portrait.size = _portrait.custom_minimum_size
	_scroll = DecreeScroll.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scroll)
	move_child(_scroll, 0)
	_scroll.silk = side.color.darkened(0.35)
	_scroll.setup(_queue[0].title, _queue[0].name, &"", HOLD * (HURRIED if _queue.size() > 1 else 1.0))
	_place()


func _process(delta: float) -> void:
	if _queue.is_empty():
		return
	_age += delta
	if not is_instance_valid(_scroll) or _scroll.is_over():
		_queue.pop_front()
		_portrait.visible = false
		if not _queue.is_empty():
			_begin()
		return
	_place()


func _place() -> void:
	var left: bool = _queue[0].left
	var width := _portrait.custom_minimum_size.x if _portrait.visible else 0.0
	var from_edge := EDGE + width - TUCK + _scroll.full_width() * 0.5 + DecreeScroll.ROLLER
	_scroll.center_x = from_edge if left else size.x - from_edge
	var shown := ease(clampf(_age / SLIDE, 0.0, 1.0), 0.3) * _scroll.closing()
	var x := lerpf(-width, EDGE, shown)
	_portrait.position = Vector2(x if left else size.x - x - width,
			_scroll.center().y - _portrait.custom_minimum_size.y * 0.5)

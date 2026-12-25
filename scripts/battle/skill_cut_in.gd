class_name SkillCutIn
extends Control
## A general using their battle skill (M22c, GDD §48c): a band in the side's color sweeps across the
## battlefield from that side with the portrait, the skill's name and the general's. The battle
## screen holds the battle while one is_playing(); several wait their turn.

## Seconds in, held and out at x1 speed; SPEED_TIME shortens them at faster speeds.
const SLIDE := 0.18
const HOLD := 0.64
const SPEED_TIME := {1.0: 1.0, 2.0: 0.8, 4.0: 0.6}
const BAND_HEIGHT := 168.0
const PORTRAIT_SCALE := 1.5
const SLANT := 60.0
const NAME_SIZE := 46
const GENERAL_SIZE := 22
const GOLD := Color(1.0, 0.85, 0.35)

## Waiting and current: {"side": BattleSide, "left": bool, "title": String}.
var _queue: Array[Dictionary] = []
var _age := 0.0
var _portrait: PortraitView


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = PortraitView.new()
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.visible = false
	add_child(_portrait)


## `left`: the side stands on the left of the screen. Nothing for a side without a skill or general.
func show_skill(side: BattleSide, left: bool) -> void:
	if side.general_officer == null or side.skill == &"":
		return
	show_words(side, left, GeneralSkill.skill_name(side.skill))


## The same band with any words: a duel's weapon art (M30e).
func show_words(side: BattleSide, left: bool, title: String) -> void:
	_queue.append({"side": side, "left": left, "title": title})
	if _queue.size() == 1:
		_begin()


func is_playing() -> bool:
	return not _queue.is_empty()


func clear() -> void:
	_queue.clear()
	_portrait.visible = false
	queue_redraw()


## Called every frame with real seconds and the battle's speed.
func advance(delta: float, speed: float) -> void:
	if _queue.is_empty():
		return
	_age += delta / float(SPEED_TIME.get(speed, 1.0))
	if _age >= SLIDE * 2.0 + HOLD:
		_queue.pop_front()
		_portrait.visible = false
		if not _queue.is_empty():
			_begin()
	_place()
	queue_redraw()


func _begin() -> void:
	_age = 0.0
	var side: BattleSide = _queue[0].side
	_portrait.setup(side.general_officer, PORTRAIT_SCALE, side.color)
	_portrait.size = _portrait.custom_minimum_size
	_portrait.visible = true
	_place()


## 0 = off its own edge, 1 = in place, 2 = gone past the other edge.
func _progress() -> float:
	if _age < SLIDE:
		return ease(_age / SLIDE, 0.4)
	return 1.0 + ease(maxf(0.0, _age - SLIDE - HOLD) / SLIDE, 2.5)


func _shift() -> float:
	var from := -1.0 if _queue[0].left else 1.0
	return from * size.x * (1.0 - _progress())


func _place() -> void:
	if _queue.is_empty():
		return
	var width := _portrait.custom_minimum_size.x
	var x := size.x * 0.5 - 250.0 if _queue[0].left else size.x * 0.5 + 250.0 - width
	_portrait.position = Vector2(x + _shift(), (size.y - _portrait.custom_minimum_size.y) * 0.5)


func _draw() -> void:
	if _queue.is_empty():
		return
	var side: BattleSide = _queue[0].side
	var left: bool = _queue[0].left
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.3 * (1.0 - absf(1.0 - _progress()))))
	var shift := _shift()
	var top := (size.y - BAND_HEIGHT) * 0.5
	var bottom := top + BAND_HEIGHT
	var lean := SLANT if left else -SLANT
	for band: Array in [[0.0, GOLD], [5.0, side.color.darkened(0.55)]]:
		var inset: float = band[0]
		draw_colored_polygon(PackedVector2Array([Vector2(shift - SLANT + lean, top + inset), Vector2(shift + size.x + SLANT + lean, top + inset),
				Vector2(shift + size.x + SLANT - lean, bottom - inset), Vector2(shift - SLANT - lean, bottom - inset)]), band[1])
	var font := get_theme_default_font()
	var title: String = _queue[0].title
	for line: Array in [[title, NAME_SIZE, GOLD, 12.0], [side.general_name, GENERAL_SIZE, Color.WHITE, 48.0]]:
		var width := font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1]).x
		var x := size.x * 0.5 - 80.0 if left else size.x * 0.5 + 80.0 - width
		var at := Vector2(x + shift, size.y * 0.5 + float(line[3]))
		draw_string_outline(font, at, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], 10, Color(0, 0, 0, 0.85))
		draw_string(font, at, line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, line[1], line[2])

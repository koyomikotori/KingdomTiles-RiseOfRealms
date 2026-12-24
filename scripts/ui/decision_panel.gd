class_name DecisionPanel
extends Control
## A mid-battle decision over the lower part of the battlefield (GDD §51c, M25c/M27g): the general
## (the strategist once the general has fallen) leans in and calls out the situation, next to two
## OrderCards. The battle goes on slowly behind it (BattlePlayback.DECISION_PACE); the bar over the
## cards runs out after TIME seconds and the machine then decides, so watching needs no click.

## 0 or 1; -1 when the time ran out.
signal answered(choice: int)

const TIME := 8.0
const PORTRAIT_SCALE := 1.35
const SLIDE_TIME := 0.25
const SHOUT_WIDTH := 210.0
const GAP := 14.0
const BOTTOM := 18.0
const BAR_HEIGHT := 6.0
const PAPER := Color(0.97, 0.92, 0.8)

const SHOUTS: Dictionary[StringName, String] = {
	BattleDecision.FRONT_SHAKEN: "Quân ta núng thế rồi, xin hạ lệnh!",
	BattleDecision.FLANKED: "Phía sau có địch, xin hạ lệnh!",
	BattleDecision.ENEMY_BREAKING: "Thời cơ đây rồi, xin hạ lệnh!",
	BattleDecision.GENERAL_FALLEN: "Ba quân đang chờ lệnh!",
}

var _cards: Array[OrderCard] = []
var _portrait: PortraitView
var _shout: VBoxContainer
var _left := TIME
var _age := 0.0
var _done := false
## Everything stands on this, shrunk on a narrow battlefield.
var _board: Control


func setup(situation: StringName, ours: BattleSide, enemy: BattleSide) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	var speaker: Officer = ours.general_officer if not ours.general_fallen else null
	if speaker == null:
		speaker = ours.advisor_officer
	if speaker != null:
		_portrait = PortraitView.new()
		_portrait.setup(speaker, PORTRAIT_SCALE, ours.color)
		_portrait.size = _portrait.custom_minimum_size
		_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_board.add_child(_portrait)
	_shout = VBoxContainer.new()
	_shout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shout.custom_minimum_size = Vector2(SHOUT_WIDTH - 24.0, 0)
	_shout.size = Vector2(SHOUT_WIDTH - 24.0, 0)
	for line: Array in [[BattleDecision.TITLES[situation], 18, UiPalette.WARNING], [SHOUTS[situation], 14, UiPalette.TEXT]]:
		var label := Label.new()
		label.text = line[0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(SHOUT_WIDTH - 24.0, 0)
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", line[2])
		_shout.add_child(label)
	_board.add_child(_shout)
	for choice in 2:
		var card := OrderCard.new()
		card.setup(situation, choice, ours.color, enemy.color)
		card.chosen.connect(answer.bind(choice))
		_board.add_child(card)
		_cards.append(card)
	_place()


func answer(choice: int) -> void:
	if _done:
		return
	_done = true
	for i in 2:
		_cards[i].leave(i == choice)
	if choice >= 0:
		Sfx.play(&"recruit", -3.0)
	answered.emit(choice)


func is_answered() -> bool:
	return _done


## Every frame with real seconds; `paused`: the player paused the battle, the clock waits too.
func advance(delta: float, paused: bool) -> void:
	_age += delta
	for card in _cards:
		card.advance(delta)
	if _done:
		if _cards[0].is_gone():
			queue_free()
	elif not paused:
		_left -= delta
		if _left <= 0.0:
			answer(-1)
	_place()
	_board.queue_redraw()


func _width() -> float:
	var speaker := _portrait.size.x if _portrait != null else 0.0
	return speaker + SHOUT_WIDTH + (OrderCard.CARD_SIZE.x + GAP) * 2.0


func _place() -> void:
	var fit := minf(1.0, (size.x - 20.0) / _width()) if size.x > 0.0 else 1.0
	_board.scale = Vector2.ONE * fit
	_board.position = Vector2((size.x - _width() * fit) * 0.5, size.y - (OrderCard.CARD_SIZE.y + BOTTOM) * fit)
	var slide := ease(clampf(_age / SLIDE_TIME, 0.0, 1.0), 0.35)
	if _done:
		slide *= clampf(1.0 - (_age - SLIDE_TIME), 0.0, 1.0)
	var x := 0.0
	var fade := 1.0
	if _done:
		fade = clampf(_cards[0].modulate.a, 0.0, 1.0)
	if _portrait != null:
		_portrait.position = Vector2(-(1.0 - slide) * 260.0 * float(not _done), OrderCard.CARD_SIZE.y - _portrait.size.y)
		_portrait.modulate.a = fade
		x = _portrait.size.x
	_shout.position = Vector2(x + 14.0, OrderCard.CARD_SIZE.y - _shout.size.y - 40.0)
	_shout.modulate.a = fade * slide if not _done else fade
	x += SHOUT_WIDTH + GAP
	for card in _cards:
		card.place(Vector2(x, 0))
		x += OrderCard.CARD_SIZE.x + GAP


func _draw_board() -> void:
	var alpha := _shout.modulate.a
	var bubble := Rect2(_shout.position, _shout.size).grow_individual(12, 9, 12, 10)
	var tail := bubble.position.y + bubble.size.y * 0.6
	_board.draw_rect(Rect2(bubble.position + Vector2(3, 4), bubble.size), Color(0, 0, 0, 0.3 * alpha))
	if _portrait != null:
		_board.draw_colored_polygon(PackedVector2Array([Vector2(bubble.position.x - 14, tail + 6), Vector2(bubble.position.x, tail - 8),
				Vector2(bubble.position.x, tail + 10)]), Color(PAPER, alpha))
	_board.draw_rect(bubble, Color(PAPER, alpha))
	_board.draw_rect(bubble, Color(OrderCard.EDGE, alpha), false, 2.0)
	if _done:
		return
	var bar := Rect2(bubble.position.x, bubble.end.y + 8.0, bubble.size.x, BAR_HEIGHT)
	_board.draw_rect(bar.grow(2.0), Color(0, 0, 0, 0.55 * alpha))
	_board.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_left / TIME, 0.0, 1.0), bar.size.y)), Color(OrderCard.GOLD, alpha))

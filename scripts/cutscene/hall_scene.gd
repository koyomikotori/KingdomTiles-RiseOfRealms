class_name HallScene
extends Cutscene
## The throne hall (M28c): a messenger with news of the realm (M27e), the vassal kings coming in one by one before the council's petitions, or
## one of our generals receiving the seal of a vassal kingdom.

const GROUND := 200.0
## The ruler sits facing us; the throne's foot, and how often they blink.
const RULER_AT := Vector2(0, 212)
const THRONE_SCALE := 2.0
const BLINK_EVERY := 2.6
const BLINK_TIME := 0.13
const WALK_TIME := 1.0
const BOW_TIME := 0.5
## Kings beyond this many come without a guard.
const MAX_GUARDED := 6
const CROWNED_AT := Vector2(-205, 296)
const OATH := "Thần nguyện trấn giữ bờ cõi, không phụ ơn Chúa công!"

var _state: KingdomState
## The kings of a council, in the order they come in; empty at a crowning.
var _kings: Array[Realm.Nation] = []
var _petition: Dictionary = {}
var _crowned: Realm.Nation
var _message := ""


## The council: `petition` (VassalCouncil) is what the first speaker comes forward with.
static func of_council(state: KingdomState, petition: Dictionary) -> HallScene:
	var scene := HallScene.new()
	scene._state = state
	scene._petition = petition
	scene._kings = state.realm.vassals()
	return scene


## `nation` was just given to its new king.
static func of_crowning(state: KingdomState, nation: Realm.Nation) -> HallScene:
	var scene := HallScene.new()
	scene._state = state
	scene._crowned = nation
	return scene


## A messenger runs in, kneels and says `text` (an event of the realm, M27e).
static func of_message(state: KingdomState, text: String) -> HallScene:
	var scene := HallScene.new()
	scene._state = state
	scene._message = text
	return scene


func _compose() -> void:
	if _message != "":
		_compose_message()
	elif _crowned != null:
		_compose_crowning()
	else:
		_compose_council()


## Where king `i` stands: left, right, left… away from the throne.
func king_spot(i: int) -> Vector2:
	var per_side := maxi(1, ceili(_kings.size() / 2.0))
	var step := minf(120.0, (half_width - 150.0) / per_side)
	var side := -1.0 if i % 2 == 0 else 1.0
	return Vector2(side * (125.0 + step * (i / 2 + 0.35)), 268.0 + 14.0 * (i / 2 % 2))


func _compose_council() -> void:
	title = "Hội đồng chư hầu"
	var gap := minf(0.6, 2.6 / maxi(1, _kings.size()))
	var arrived := 0.3
	var speaker: Actor
	cue(0.1, &"horn")
	for i in _kings.size():
		var nation := _kings[i]
		var spot := king_spot(i)
		var side := signf(spot.x)
		var start := 0.3 + gap * i
		var king := add_officer(nation.vassal, nation.color, Vector2(side * (half_width + 40.0), spot.y))
		king.walk_to(spot, start, WALK_TIME)
		king.facing = -side
		arrived = start + WALK_TIME
		king.bow = Vector2(arrived, arrived + BOW_TIME)
		if _kings.size() <= MAX_GUARDED:
			var guard := add_soldier(&"spearman", nation.color, Vector2(side * (half_width + 85.0), spot.y - 8.0))
			guard.walk_to(spot + Vector2(side * 40.0, -8.0), start, WALK_TIME)
			guard.facing = -side
		if nation.id == _petition.get("nation", &""):
			speaker = king
	var speech_at := arrived + BOW_TIME + 0.1
	if speaker != null:
		speaker.walk_to(Vector2(signf(speaker.place.x) * 205.0, 316.0), speech_at, 0.5)
		say(speaker, VassalCouncil.speech(_state.realm, _petition), speech_at + 0.6)
		speech_at += 0.6
	length = speech_at + 1.3


func _compose_message() -> void:
	var spots: Array[float] = [150.0, -400.0, 215.0, -460.0, 280.0]
	var court := best_officers(_state, spots.size())
	for i in court.size():
		add_officer(court[i], _state.player_color, Vector2(spots[i], 262.0 + 12.0 * (i % 2)))
	var messenger := add_soldier(&"spearman", _state.player_color, Vector2(-half_width - 40.0, 312.0))
	messenger.walk_to(Vector2(-205, 312), 0.2, 0.9)
	messenger.facing = 1.0
	say(messenger, _message, 1.35)
	length = 3.4
	messenger.kneel = Vector2(1.1, length - 0.1)
	cue(0.1, &"horn")


func _compose_crowning() -> void:
	var king := _crowned.vassal
	length = 5.2
	title = "Vua %s" % _crowned.name
	line = "%s nhận ấn, trấn giữ một phương" % king.name
	title_at = 3.3
	var spots: Array[float] = [150.0, 210.0, -330.0, 270.0, -390.0]
	var guests := best_officers(_state, spots.size(), king)
	for i in guests.size():
		add_officer(guests[i], _state.player_color, Vector2(spots[i], 262.0 + 12.0 * (i % 2))).cheer_from = 3.5
	var general := add_officer(king, _state.player_color, Vector2(-half_width - 40.0, CROWNED_AT.y))
	general.walk_to(CROWNED_AT, 0.3, 1.2)
	general.facing = 1.0
	general.kneel = Vector2(1.6, 3.3)
	general.retint_at = 3.2
	general.new_tints = GameArt.unit_tints(_crowned.color, king.look)
	say(general, OATH, 3.8)
	cue(0.1, &"horn")
	cue(2.9, &"star")
	cue(3.2, &"rank_up")


func _paint_set(c: CanvasItem) -> void:
	var wide := half_width + 40.0
	c.draw_rect(Rect2(-wide, 0, wide * 2.0, GROUND), CouncilHall.WALL)
	for x in range(ceili(-wide / 28.0), ceili(wide / 28.0)):
		c.draw_rect(Rect2(x * 28.0, 0, 2, GROUND), CouncilHall.WALL_DARK)
	c.draw_rect(Rect2(-wide, 0, wide * 2.0, 12), CouncilHall.WALL_DARK)
	c.draw_rect(Rect2(-wide, 12, wide * 2.0, 3), CouncilHall.GOLD)
	c.draw_rect(Rect2(-wide, GROUND, wide * 2.0, HEIGHT - GROUND), CouncilHall.FLOOR)
	for i in 6:
		c.draw_rect(Rect2(-wide, GROUND + 24.0 * i, wide * 2.0, 1), CouncilHall.FLOOR.darkened(0.25))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-60, GROUND), Vector2(60, GROUND), Vector2(105, HEIGHT),
			Vector2(-105, HEIGHT)]), CouncilHall.CARPET)
	# A screen behind the throne, and the dais under it.
	c.draw_rect(Rect2(-86, 72, 172, GROUND - 72), CouncilHall.GOLD.darkened(0.45))
	c.draw_rect(Rect2(-82, 76, 164, GROUND - 76), CouncilHall.WALL_DARK.darkened(0.25))
	for fold: float in [-43.0, 41.0]:
		c.draw_rect(Rect2(fold, 76, 2, GROUND - 76), CouncilHall.GOLD.darkened(0.45))
	for step in 2:
		c.draw_rect(Rect2(-90 - step * 16, GROUND - 6 + step * 9, 180 + step * 32, 9), CouncilHall.GOLD.darkened(0.45))
		c.draw_rect(Rect2(-90 - step * 16, GROUND - 6 + step * 9, 180 + step * 32, 2), CouncilHall.GOLD)
	_paint_ruler(c)
	var x := 126.0
	while x < wide:
		for side: float in [-1.0, 1.0]:
			c.draw_rect(Rect2(side * x - 10, 15, 20, GROUND - 9), CouncilHall.PILLAR)
			c.draw_rect(Rect2(side * x - 10, 15, 5, GROUND - 9), CouncilHall.PILLAR.lightened(0.15))
			c.draw_rect(Rect2(side * x - 14, 15, 28, 7), CouncilHall.GOLD.darkened(0.2))
			c.draw_rect(Rect2(side * x - 14, GROUND, 28, 9), CouncilHall.PILLAR.darkened(0.4))
		x += 150.0
	for i in _kings.size():
		_banner(c, king_spot(i).x, _kings[i].color, clampf((time - 0.3 - i * 0.2) / 0.4, 0.0, 1.0))
	if _crowned != null:
		_banner(c, CROWNED_AT.x - 74.0, _crowned.color, clampf((time - 3.2) / 0.5, 0.0, 1.0))


func _paint_ruler(c: CanvasItem) -> void:
	var preset := _state.ruler.preset if _state.ruler != null else 0
	var frame := 1 if fposmod(time, BLINK_EVERY) > BLINK_EVERY - BLINK_TIME else 0
	for layer: String in ["", "_team"]:
		var strip := GameArt.throne(preset, layer)
		if strip == null:
			continue
		var tall := Vector2(strip.get_width() * 0.5, strip.get_height())
		c.draw_texture_rect_region(strip, Rect2(RULER_AT - Vector2(tall.x * 0.5, tall.y) * THRONE_SCALE, tall * THRONE_SCALE),
				Rect2(Vector2(tall.x * frame, 0), tall), _state.player_color if layer != "" else Color.WHITE)


## A nation's banner unrolling from the beam.
func _banner(c: CanvasItem, x: float, color: Color, open: float) -> void:
	if open <= 0.0:
		return
	var low := 24.0 + 88.0 * open
	c.draw_rect(Rect2(x - 20, 20, 40, 4), CouncilHall.GOLD)
	c.draw_rect(Rect2(x - 17, 24, 34, low - 24.0), color)
	c.draw_rect(Rect2(x - 17, 24, 4, low - 24.0), color.lightened(0.2))
	c.draw_colored_polygon(PackedVector2Array([Vector2(x - 17, low), Vector2(x + 17, low), Vector2(x, low + 14)]), color)


## The seal going from the ruler's hand to the kneeling general's.
func _paint_front(c: CanvasItem) -> void:
	if _crowned == null or time < 1.9 or time > 3.3:
		return
	var share := smoothstep(0.0, 1.0, clampf((time - 1.9) / 1.0, 0.0, 1.0))
	var at := (RULER_AT + Vector2(-42, -56)).lerp(CROWNED_AT + Vector2(20, -46), share) - Vector2(0, sin(share * PI) * 24.0)
	for ray in 8:
		c.draw_line(at, at + Vector2.from_angle(ray * TAU / 8.0 + time) * 20.0, Color(GOLD, 0.45), 3.0)
	c.draw_rect(Rect2(at - Vector2(9, 3), Vector2(18, 11)), Color(0.35, 0.2, 0.06))
	c.draw_rect(Rect2(at - Vector2(7, 1), Vector2(14, 7)), GOLD)
	c.draw_rect(Rect2(at - Vector2(4, 9), Vector2(8, 7)), GOLD.darkened(0.15))

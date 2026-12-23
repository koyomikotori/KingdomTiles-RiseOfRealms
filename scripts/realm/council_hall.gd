class_name CouncilHall
extends Control
## The throne hall of the vassals' council (M27d): pillars, banners in every nation's color, the
## ruler on the dais in the middle and the kings on both sides, each with a loyalty bar. The one
## speaking stands larger, in the light; loyalty that moved floats over the portraits. Drawn in code.

const HEIGHT := 236.0
const RULER_SCALE := 0.95
const KING_SCALE := 0.62
const SPEAKER_SCALE := 0.8
const FLOAT_TIME := 1.6
const WALL := Color(0.36, 0.16, 0.12)
const WALL_DARK := Color(0.26, 0.11, 0.09)
const PILLAR := Color(0.55, 0.13, 0.1)
const FLOOR := Color(0.42, 0.29, 0.18)
const CARPET := Color(0.62, 0.12, 0.1)
const GOLD := Color(0.92, 0.72, 0.3)

var _state: KingdomState
var _kings: Array[Realm.Nation] = []
var _portraits: Dictionary = {}  # Realm.Nation -> PortraitView
var _ruler: PortraitView
var _speaker: Realm.Nation
## nation id -> loyalty change floating up, and how long it has been.
var _changes: Dictionary = {}
var _float_age := FLOAT_TIME


func setup(state: KingdomState) -> void:
	_state = state
	custom_minimum_size.y = HEIGHT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_kings = state.realm.vassals()
	if state.ruler != null:
		_ruler = PortraitView.new()
		_ruler.setup(state.ruler, RULER_SCALE, state.player_color)
		_ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_ruler)
	for nation in _kings:
		var portrait := PortraitView.new()
		portrait.setup(nation.vassal, KING_SCALE, nation.color)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(portrait)
		_portraits[nation] = portrait
	resized.connect(_place)


## `nation` steps forward; `changes` (nation id -> loyalty change) float up.
func speak(nation: Realm.Nation, changes: Dictionary) -> void:
	_speaker = nation
	_changes = changes
	_float_age = 0.0
	for king: Realm.Nation in _portraits:
		_portraits[king].setup(king.vassal if king.vassal != null else _portraits[king]._officer,
				SPEAKER_SCALE if king == nation else KING_SCALE, king.color)
		_portraits[king].modulate = Color.WHITE if king == nation else Color(0.78, 0.74, 0.74)
	_place()


func _process(delta: float) -> void:
	if _float_age < FLOAT_TIME:
		_float_age += delta
		queue_redraw()


## Where king `i` stands (middle of the portrait): left, right, left… away from the throne.
func _spot(i: int) -> Vector2:
	var per_side := maxi(1, ceili(_kings.size() / 2.0))
	var room := size.x * 0.5 - 80.0
	var step := minf(104.0, room / per_side)
	var side := -1.0 if i % 2 == 0 else 1.0
	return Vector2(size.x * 0.5 + side * (82.0 + step * (i / 2 + 0.5)), HEIGHT * 0.62)


func _place() -> void:
	if _ruler != null:
		_put(_ruler, Vector2(size.x * 0.5, HEIGHT * 0.4), RULER_SCALE)
	for i in _kings.size():
		var portrait: PortraitView = _portraits[_kings[i]]
		_put(portrait, _spot(i), portrait.art_scale)
	queue_redraw()


static func _put(portrait: PortraitView, middle: Vector2, art_scale: float) -> void:
	portrait.size = Vector2.ONE * PortraitView.SIZE * art_scale
	portrait.position = (middle - portrait.size * 0.5).round()


func _draw() -> void:
	var ground := HEIGHT * 0.6
	draw_rect(Rect2(0, 0, size.x, ground), WALL)
	for x in range(0, ceili(size.x), 24):
		draw_rect(Rect2(x, 0, 2, ground), WALL_DARK)
	draw_rect(Rect2(0, 0, size.x, 12), WALL_DARK)
	draw_rect(Rect2(0, 12, size.x, 3), GOLD)
	draw_rect(Rect2(0, ground, size.x, HEIGHT - ground), FLOOR)
	for i in 4:
		draw_rect(Rect2(0, ground + (HEIGHT - ground) * i / 4.0, size.x, 1), FLOOR.darkened(0.25))
	var middle := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 50, ground), Vector2(middle + 50, ground),
			Vector2(middle + 74, HEIGHT), Vector2(middle - 74, HEIGHT)]), CARPET)
	# The dais and the throne's back behind the ruler.
	draw_rect(Rect2(middle - 62, 24, 124, ground - 10), GOLD.darkened(0.35))
	draw_rect(Rect2(middle - 57, 29, 114, ground - 15), CARPET.darkened(0.3))
	draw_rect(Rect2(middle - 80, ground - 4, 160, 14), GOLD.darkened(0.45))
	draw_rect(Rect2(middle - 80, ground - 4, 160, 3), GOLD)
	for side in [-1.0, 1.0]:
		for k in 3:
			var x: float = middle + side * (104.0 + k * 190.0)
			draw_rect(Rect2(x - 9, 15, 18, ground + 6 - 15), PILLAR)
			draw_rect(Rect2(x - 9, 15, 4, ground + 6 - 15), PILLAR.lightened(0.15))
			draw_rect(Rect2(x - 12, 15, 24, 6), GOLD.darkened(0.2))
			draw_rect(Rect2(x - 12, ground, 24, 8), PILLAR.darkened(0.4))
	var font := get_theme_default_font()
	for i in _kings.size():
		var nation := _kings[i]
		var portrait: PortraitView = _portraits[nation]
		var spot := _spot(i)
		# Its banner hangs behind.
		draw_rect(Rect2(spot.x - 13, 18, 26, 44), nation.color)
		draw_colored_polygon(PackedVector2Array([Vector2(spot.x - 13, 62), Vector2(spot.x + 13, 62), Vector2(spot.x, 72)]), nation.color)
		draw_rect(Rect2(spot.x - 15, 16, 30, 3), GOLD)
		if nation == _speaker:
			draw_circle(spot, portrait.size.x * 0.68, Color(1.0, 0.88, 0.5, 0.28))
		var bar := Rect2(spot.x - 32, HEIGHT - 34, 64, 7)
		draw_rect(bar.grow(1.5), Color(0.12, 0.07, 0.05))
		var share := nation.loyalty / float(Realm.LOYALTY_MAX)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)),
				Color(0.85, 0.25, 0.2) if nation.loyalty < Realm.PLOT_BELOW else Color(0.95, 0.75, 0.25) if nation.loyalty < 50
				else Color(0.4, 0.8, 0.35))
		_centered(font, nation.name.trim_suffix(" Quốc"), Vector2(spot.x, HEIGHT - 9), 13, UiPalette.ON_WOOD)
	for i in _kings.size():
		var change: int = _changes.get(_kings[i].id, 0)
		if change != 0 and _float_age < FLOAT_TIME:
			var portrait: PortraitView = _portraits[_kings[i]]
			_centered(font, "%+d" % change, Vector2(_spot(i).x, portrait.position.y - 2.0 - 16.0 * _float_age), 20,
					Color(0.55, 1.0, 0.45) if change > 0 else Color(1.0, 0.45, 0.35), clampf((FLOAT_TIME - _float_age) * 2.0, 0.0, 1.0))


func _centered(font: Font, text: String, foot: Vector2, font_size: int, color: Color, alpha: float = 1.0) -> void:
	var at := foot - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.8 * alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))

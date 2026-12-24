class_name FestivalView
extends Node2D
## The kingdom map on a festival (GDD §53h): lanterns hang by every home and across the castle, with
## pots of peach and apricot blossom at Tết. A child of the BoardView; empty on ordinary days. Looks only.

const SCALE := 2.0
const SWAY := 0.12

var festival: StringName = &"":
	set(value):
		festival = value
		visible = value != &""
		queue_redraw()
var _areas: Array[Rect2] = []
var _castle := Rect2()
var _time := 0.0


func _init() -> void:
	visible = false


## Building sites and closed buildings stay bare.
func set_board(board: BoardData) -> void:
	var areas: Dictionary[Vector2i, Rect2i] = {}
	for cell in board.get_all_cells():
		if cell.has_building() and not cell.is_idle():
			var part := Rect2i(cell.coord, Vector2i.ONE)
			areas[cell.building_origin] = areas[cell.building_origin].merge(part) if areas.has(cell.building_origin) else part
	_areas.clear()
	_castle = Rect2()
	for origin in areas:
		var area := Rect2(BoardView.cell_to_local(areas[origin].position), Vector2(areas[origin].size) * BoardView.TILE_SIZE)
		if board.get_cell(origin).building_id == BoardData.CASTLE_ID:
			_castle = area
		else:
			_areas.append(area)
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var lamp := GameArt.map_sprite(&"star_lantern" if festival == Festivals.MOON else &"lantern")
	var small := GameArt.map_sprite(&"star_small" if festival == Festivals.MOON else &"lantern_small")
	for i in _areas.size():
		var area := _areas[i]
		for side: float in [0.0, 1.0]:
			_hang(small, area.position + Vector2(lerpf(7.0, area.size.x - 7.0, side), 10), i + side)
		if festival == Festivals.TET:
			_stand(GameArt.map_sprite(&"peach_pot" if i % 2 == 0 else &"apricot_pot"),
					area.position + Vector2(8.0, area.size.y + 1.0))
	if not _castle.has_area():
		return
	# A string of lanterns across the front of the castle.
	var from := _castle.position + _castle.size * Vector2(-0.04, 0.3)
	var to := _castle.position + _castle.size * Vector2(1.04, 0.3)
	var sag := _castle.size.y * 0.16
	var rope := PackedVector2Array()
	for i in 13:
		rope.append(from.lerp(to, i / 12.0) + Vector2(0, sin(i / 12.0 * PI) * sag))
	draw_polyline(rope, Color(0.25, 0.13, 0.08), 1.5)
	for i in 5:
		_hang(GameArt.map_sprite(&"lantern") if i % 2 == 0 else lamp, rope[2 + i * 2], i * 1.3)
	if festival == Festivals.TET:
		for side: float in [0.0, 1.0]:
			_stand(GameArt.map_sprite(&"peach_pot" if side == 0.0 else &"apricot_pot"),
					_castle.position + Vector2(_castle.size.x * lerpf(0.12, 0.88, side), _castle.size.y + 3.0))


func _hang(sprite: Texture2D, at: Vector2, offset: float) -> void:
	if sprite == null:
		return
	draw_set_transform(at, sin(_time * 1.8 + offset) * SWAY, Vector2.ONE * SCALE)
	draw_texture(sprite, Vector2(-sprite.get_width() * 0.5, 0))
	draw_set_transform(Vector2.ZERO)


func _stand(sprite: Texture2D, feet: Vector2) -> void:
	if sprite == null:
		return
	draw_set_transform(feet, 0.0, Vector2.ONE * SCALE)
	draw_texture(sprite, Vector2(-sprite.get_width() * 0.5, -sprite.get_height()))
	draw_set_transform(Vector2.ZERO)

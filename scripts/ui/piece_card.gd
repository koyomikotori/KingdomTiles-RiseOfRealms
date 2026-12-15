class_name PieceCard
extends Button
## Side-panel button showing a small picture of one land piece. Toggled on while selected.

## Tiles at the board's ×2 scale (GDD §13).
const PREVIEW_CELL := 32
const CARD_HEIGHT := 96
const CARD_PADDING := 16
const SELECTED_BORDER_COLOR := Color(0.6, 0.17, 0.11)

var _piece: LandPiece
var _terrains: Dictionary[StringName, TerrainData] = {}
## Tile size of the picture: PREVIEW_CELL, smaller for the held piece and the next turn's (M20a).
var _cell := PREVIEW_CELL


func setup(piece: LandPiece, terrains: Dictionary[StringName, TerrainData], shape_name: String,
		cell: int = PREVIEW_CELL) -> void:
	_piece = piece
	_terrains = terrains
	_cell = cell
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	var height := CARD_HEIGHT if cell == PREVIEW_CELL else cell * 3 + CARD_PADDING
	custom_minimum_size = Vector2(0, maxi(height, piece.get_size().y * cell + CARD_PADDING))
	tooltip_text = _build_tooltip(shape_name)
	queue_redraw()


func _draw() -> void:
	if _piece == null:
		return
	var piece_px := Vector2(_piece.get_size() * _cell)
	var top_left := (size - piece_px) * 0.5
	for i in _piece.offsets.size():
		var rect := Rect2(top_left + Vector2(_piece.offsets[i] * _cell), Vector2.ONE * _cell)
		if not BoardView.draw_terrain(self, rect, _piece.terrains[i]):
			var terrain: TerrainData = _terrains.get(_piece.terrains[i])
			draw_rect(rect, terrain.color if terrain != null else Color.MAGENTA)
		draw_rect(rect, Color(0, 0, 0, 0.45), false, 1.0)
		if _piece.is_key_cell(i):
			BoardView.draw_key_marker(self, rect)
	if button_pressed:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-3), SELECTED_BORDER_COLOR, false, 3.0)


func _build_tooltip(shape_name: String) -> String:
	var names: Array[String] = []
	for i in _piece.terrains.size():
		var terrain: TerrainData = _terrains.get(_piece.terrains[i])
		var label := terrain.display_name if terrain != null else String(_piece.terrains[i])
		if _piece.is_key_cell(i):
			label += " ◆"
		names.append(label)
	return "%s: %s" % [shape_name, ", ".join(names)]

class_name MapFindsView
extends Node2D
## The marks on our land (MapFinds, GDD §49c): a bobbing exclamation mark or chest, a dungeon's mouth
## standing still, with a badge counting its last turns. A child of the BoardView, above the
## walkers; the kingdom scene handles the taps. Read-only.

const ART_SCALE := 2.0
## Marks take about two thirds of a cell and stand this far above its bottom edge.
const FOOT := 8.0
const BOB := 2.0
const BOB_SPEED := 3.5
const SHADOW := Color(0, 0, 0, 0.3)
## A mark's last turns are counted on it from here.
const WARN_TURNS := 3

var _state: KingdomState
var _drawn := false


func setup(state: KingdomState) -> void:
	_state = state


func _process(_delta: float) -> void:
	if _state != null and (_drawn or not _state.finds.marks.is_empty()):
		_drawn = not _state.finds.marks.is_empty()
		queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	var seconds := Time.get_ticks_msec() / 1000.0
	var tile := float(BoardView.TILE_SIZE)
	for mark in _state.finds.marks:
		var texture := GameArt.map_sprite(StringName("find_%s" % mark.kind))
		if texture == null:
			continue
		var area := texture.get_size() * ART_SCALE
		var corner := BoardView.cell_to_local(mark.coord)
		var foot := corner + Vector2(tile * 0.5, tile - FOOT)
		if mark.kind != MapFinds.DUNGEON:
			draw_rect(Rect2(foot + Vector2(-area.x * 0.3, -6.0), Vector2(area.x * 0.6, 4.0)), SHADOW)
			foot.y -= 5.0 + BOB * (1.0 + sin(seconds * BOB_SPEED + mark.coord.x))
		draw_texture_rect(texture, Rect2((foot - Vector2(area.x * 0.5, area.y)).round(), area), false)
		if mark.turns_left <= WARN_TURNS:
			var badge := GameArt.turns_badge(mark.turns_left)
			if badge != null:
				var badge_size := badge.get_size() * ART_SCALE
				draw_texture_rect(badge, Rect2(corner + Vector2(tile - badge_size.x, 0), badge_size), false)

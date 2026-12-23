class_name TournamentBracket
extends Control
## The bracket of a Tournament: four fighters on each side, the winners moving in toward the final in
## the middle. Drawn from Tournament.rounds; read-only.

const HEIGHT := 262.0
const BOX := Vector2(158, 46)
const SMALL := Vector2(112, 34)
const LINE := Color(0.5, 0.38, 0.24)
const SPRITE_SCALE := 1.0

var _state: KingdomState
var _tournament: Tournament


func setup(state: KingdomState, tournament: Tournament) -> void:
	_state = state
	_tournament = tournament
	custom_minimum_size.y = HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func home_name(state: KingdomState, fighter: Dictionary) -> String:
	if fighter.from == Realm.PLAYER:
		return state.kingdom_name
	return state.realm.nations[fighter.from].name if state.realm.nations.has(fighter.from) else ""


## The middle of the box of place `at` in round `index` (0: the eight … 3: the champion).
func spot(index: int, at: int) -> Vector2:
	if index >= Tournament.ROUNDS:
		return Vector2(size.x * 0.5, 34.0)
	var per_side := 4 >> index
	var side := 0 if at < per_side else 1
	var row := at % per_side
	var step := HEIGHT / per_side
	var inward := BOX.x * 0.5 + 3.0 if index == 0 else BOX.x + 22.0 + SMALL.x * 0.5 if index == 1 else size.x * 0.5 - SMALL.x * 0.5 - 14.0
	return Vector2(inward if side == 0 else size.x - inward, step * (row + 0.5))


func _draw() -> void:
	for index in Tournament.ROUNDS:
		for at in Tournament.FIGHTERS >> index:
			if index < Tournament.ROUNDS - 1:
				_connect(index, at)
	for index in Tournament.ROUNDS:
		for at in Tournament.FIGHTERS >> index:
			_box(index, at)
	var font := get_theme_default_font()
	var middle := spot(Tournament.ROUNDS, 0)
	_centered(font, "Vô địch", middle + Vector2(0, -16), 13, UiPalette.MUTED)
	var champion := _who(Tournament.ROUNDS, 0)
	_centered(font, _tournament.fighters[champion].name if champion >= 0 else "?", middle + Vector2(0, 6), 18,
			UiPalette.HEADER)


func _who(index: int, at: int) -> int:
	return _tournament.rounds[index][at] if index < _tournament.rounds.size() and at < _tournament.rounds[index].size() else -1


func _connect(index: int, at: int) -> void:
	var from := spot(index, at)
	var to := spot(index + 1, at / 2)
	var elbow := (from.x + to.x) * 0.5
	var won := _who(index, at) >= 0 and _who(index, at) == _who(index + 1, at / 2)
	var color := UiPalette.GOLD if won else LINE
	draw_polyline(PackedVector2Array([from, Vector2(elbow, from.y), Vector2(elbow, to.y), to]), color, 4.0 if won else 2.0)


func _box(index: int, at: int) -> void:
	var middle := spot(index, at)
	var tall := BOX if index == 0 else SMALL
	var rect := Rect2(middle - tall * 0.5, tall)
	var who := _who(index, at)
	var ours := who == Tournament.OURS
	var gone := who >= 0 and index + 1 < _tournament.rounds.size() and _who(index + 1, at / 2) != who
	draw_rect(rect.grow(2.0), UiPalette.GOLD if ours else LINE)
	draw_rect(rect, Color(0.98, 0.93, 0.78) if who >= 0 else Color(0.87, 0.79, 0.62))
	if who < 0:
		return
	var fighter := _tournament.fighters[who]
	var ink := Color(UiPalette.TEXT, 0.45 if gone else 1.0)
	var font := get_theme_default_font()
	if index > 0:
		_centered(font, _shown_name(fighter), middle + Vector2(0, 5), 13, ink)
		return
	var foot := Vector2(rect.position.x + 20.0, rect.end.y - 4.0)
	if ours:
		if _tournament.general != null:
			var general := _tournament.general
			GameArt.draw_unit(self, GameArt.foot_sprite(general.look, general.weapon_type(), general.stars), foot, 0.0,
					Vector2.ONE * SPRITE_SCALE, &"stand", 0, GameArt.unit_tints(_state.player_color, general.look), 0.0, ink.a)
	else:
		GameArt.draw_unit(self, StringName("npc_%s" % fighter.kind), foot, 0.0, Vector2.ONE * SPRITE_SCALE, &"stand", 0,
				GameArt.unit_tints(SparScreen.RIVAL_COLOR, OfficerLook.from_seed(fighter.name)), 0.0, ink.a)
	draw_string(font, rect.position + Vector2(40, 20), _shown_name(fighter), HORIZONTAL_ALIGNMENT_LEFT, tall.x - 42.0, 14, ink)
	draw_string(font, rect.position + Vector2(40, 37), home_name(_state, fighter), HORIZONTAL_ALIGNMENT_LEFT, tall.x - 42.0, 11,
			Color(UiPalette.MUTED, ink.a))


func _shown_name(fighter: Dictionary) -> String:
	return fighter.name if fighter.name != "" else "Tướng ta"


func _centered(font: Font, text: String, at: Vector2, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, at - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

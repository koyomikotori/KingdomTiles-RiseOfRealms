class_name SkillTreeView
extends Control
## The general's skill tree drawn as nodes (GDD §46.2, M20e): the two roots Võ lực and Thống suất
## on top (their stat under them), their branches below, the passive in the middle and the three
## ultimates at the bottom (LAYOUT), joined by elbow lines (EDGES). Each node has an icon
## (assets/icons/<icon_id>.png, two letters when missing) and rank pips; nodes that cannot open
## yet are faded, the chosen node outlined. Reads the general; pressing a node only emits
## node_pressed (the officer window shows its details and the raise button).

signal node_pressed(node: StringName)

const NODE_SIZE := 50
const ICON_SIZE := 48
const COLUMN := 60
const ROW_HEIGHT := 80
const TOP := 4
const WIDTH := COLUMN * 5
const LOCKED_ALPHA := 0.4
const PIP_RADIUS := 3.5
## node -> (column, row), columns 0–4.
const LAYOUT: Dictionary[StringName, Vector2] = {
	GeneralTree.MIGHT: Vector2(0.5, 0), GeneralTree.COMMAND: Vector2(3.5, 0),
	GeneralTree.SKILL: Vector2(0, 1), GeneralTree.GUARD_ELITE: Vector2(1, 1),
	GeneralTree.DISCIPLINE: Vector2(3, 1), GeneralTree.MANEUVER: Vector2(4, 1),
	GeneralTree.VALOR: Vector2(0, 2), GeneralTree.PASSIVE: Vector2(2, 2),
	GeneralTree.STEADY: Vector2(3, 2), GeneralTree.SWIFT: Vector2(4, 2),
	GeneralTree.UNRIVALED: Vector2(0.5, 3), GeneralTree.VETERAN: Vector2(2, 3), GeneralTree.LEGION: Vector2(3.5, 3),
}
## Lines drawn (parent, child); the exact requirements are in GeneralTree.REQUIRES.
const EDGES: Array = [
	[GeneralTree.MIGHT, GeneralTree.SKILL], [GeneralTree.MIGHT, GeneralTree.GUARD_ELITE],
	[GeneralTree.COMMAND, GeneralTree.DISCIPLINE], [GeneralTree.COMMAND, GeneralTree.MANEUVER],
	[GeneralTree.SKILL, GeneralTree.VALOR], [GeneralTree.DISCIPLINE, GeneralTree.STEADY],
	[GeneralTree.MANEUVER, GeneralTree.SWIFT],
	[GeneralTree.GUARD_ELITE, GeneralTree.PASSIVE], [GeneralTree.DISCIPLINE, GeneralTree.PASSIVE],
	[GeneralTree.VALOR, GeneralTree.UNRIVALED], [GeneralTree.PASSIVE, GeneralTree.VETERAN],
	[GeneralTree.STEADY, GeneralTree.LEGION],
]

var general: General
var selected: StringName = GeneralTree.MIGHT
## The skill the general brings (GeneralSkill.of), for its icon.
var skill: StringName = &""
var _rects: Dictionary[StringName, Rect2] = {}


func setup(p_general: General) -> void:
	general = p_general
	skill = GeneralSkill.of(general, true)
	custom_minimum_size = Vector2(WIDTH, TOP + ROW_HEIGHT * 4 - 8)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rects.clear()
	for node in LAYOUT:
		var spot: Vector2 = LAYOUT[node]
		var center := Vector2(COLUMN * (spot.x + 0.5), TOP + ROW_HEIGHT * spot.y + NODE_SIZE / 2.0)
		_rects[node] = Rect2(center - Vector2.ONE * NODE_SIZE / 2.0, Vector2.ONE * NODE_SIZE)
	queue_redraw()


## The icon file for `node` (skills and passives by their own id).
static func icon_id(p_general: General, node: StringName, p_skill: StringName) -> StringName:
	match node:
		GeneralTree.SKILL:
			return StringName("skill_" + String(p_skill))
		GeneralTree.PASSIVE:
			return StringName("passive_" + String(p_general.passive))
	return StringName("tree_" + String(node))


func node_rect(node: StringName) -> Rect2:
	return _rects.get(node, Rect2())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for node in _rects:
			if _rects[node].grow(4).has_point(event.position):
				selected = node
				queue_redraw()
				node_pressed.emit(node)
				accept_event()
				return


func _draw() -> void:
	if general == null:
		return
	var font := get_theme_default_font()
	for edge: Array in EDGES:
		var from := _rects[edge[0]]
		var to := _rects[edge[1]]
		var live := GeneralTree.is_root(edge[0]) or GeneralTree.points_in(general, edge[0]) > 0
		var color := UiPalette.HEADER if live else UiPalette.BAR_BACKGROUND
		var a := Vector2(from.get_center().x, from.end.y + 11)
		var b := Vector2(to.get_center().x, to.position.y)
		var bend := b.y - 8.0
		draw_polyline(PackedVector2Array([a, Vector2(a.x, bend), Vector2(b.x, bend), b]), color, 2.0)
	var taken := GeneralTree.ultimate(general)
	for node in _rects:
		_draw_node(node, font, taken)


func _draw_node(node: StringName, font: Font, taken: StringName) -> void:
	var rect := _rects[node]
	var rank := GeneralTree.rank(general, node)
	var most := GeneralTree.max_rank(general, node)
	var usable := GeneralTree.is_open(general, node) and (taken == &"" or taken == node or not node in GeneralTree.ULTIMATES)
	var alpha := 1.0 if usable or rank > 0 else LOCKED_ALPHA
	var back := Color(0.98, 0.93, 0.8, alpha) if rank > 0 else Color(0.85, 0.79, 0.66, alpha)
	draw_rect(rect, back)
	var edge := UiPalette.GOLD if rank >= most else UiPalette.HEADER
	edge.a = alpha
	draw_rect(rect, edge, false, 2.0)
	if node == selected:
		draw_rect(rect.grow(3), UiPalette.ACCENT, false, 2.0)
	var texture := GameArt.icon(icon_id(general, node, skill))
	var icon_rect := Rect2(rect.get_center() - Vector2.ONE * ICON_SIZE / 2.0, Vector2.ONE * ICON_SIZE)
	if texture != null:
		draw_texture_rect(texture, icon_rect, false, Color(1, 1, 1, alpha))
	else:
		var letters := GeneralTree.node_name(node).left(2).to_upper()
		draw_string(font, Vector2(rect.position.x, rect.get_center().y + 7), letters, HORIZONTAL_ALIGNMENT_CENTER,
				rect.size.x, 20, Color(UiPalette.TEXT, alpha))
	if GeneralTree.is_root(node):
		# The stat itself under a root, items in brackets.
		var bonus := general.item_bonus(node)
		var text := "%d/%d" % [rank, most] + (" (+%d)" % bonus if bonus > 0 else "")
		draw_string(font, Vector2(rect.position.x - 20, rect.end.y + 13), text, HORIZONTAL_ALIGNMENT_CENTER,
				rect.size.x + 40, 12, UiPalette.HEADER)
		return
	var pips_width := (most - 1) * PIP_RADIUS * 3.0
	for i in most:
		var center := Vector2(rect.get_center().x - pips_width / 2.0 + i * PIP_RADIUS * 3.0, rect.end.y + 6)
		if i < rank:
			draw_circle(center, PIP_RADIUS, Color(UiPalette.GOLD, alpha))
		draw_arc(center, PIP_RADIUS, 0, TAU, 12, Color(UiPalette.HEADER, alpha), 1.0, true)

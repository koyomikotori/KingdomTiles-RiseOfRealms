class_name SkillTreeView
extends Control
## An officer's skill tree drawn as nodes (GDD §46, M20e generals / M20f advisors): the stat roots
## on top (their stat under them), their branches below, the passive and the ultimates (the
## tree class's LAYOUT), joined by elbow lines (EDGES). `tree` is GeneralTree or AdvisorTree; both
## have the same static functions. Each node has an icon (assets/icons/<icon_id>.png, two letters
## when missing) and rank pips; nodes that cannot open yet are faded, the chosen node outlined.
## Reads the officer; pressing a node only emits node_pressed (the officer window shows its
## details and the raise button).

signal node_pressed(node: StringName)

const NODE_SIZE := 50
const ICON_SIZE := 48
## Every tree is this wide, so the officer window keeps one size for generals (5 columns) and
## advisors (6 columns): the columns share it.
const WIDTH := 330
const ROW_HEIGHT := 80
const TOP := 4
const LOCKED_ALPHA := 0.4
const PIP_RADIUS := 3.5
## The generals' tree: node -> (column, row), columns 0–4.
const GENERAL_LAYOUT: Dictionary[StringName, Vector2] = {
	GeneralTree.MIGHT: Vector2(0.5, 0), GeneralTree.COMMAND: Vector2(3.5, 0),
	GeneralTree.SKILL: Vector2(0, 1), GeneralTree.GUARD_ELITE: Vector2(1, 1),
	GeneralTree.DISCIPLINE: Vector2(3, 1), GeneralTree.MANEUVER: Vector2(4, 1),
	GeneralTree.VALOR: Vector2(0, 2), GeneralTree.PASSIVE: Vector2(2, 2),
	GeneralTree.STEADY: Vector2(3, 2), GeneralTree.SWIFT: Vector2(4, 2),
	GeneralTree.UNRIVALED: Vector2(0.5, 3), GeneralTree.VETERAN: Vector2(2, 3), GeneralTree.LEGION: Vector2(3.5, 3),
}
## Lines drawn (parent, child); the exact requirements are in GeneralTree.REQUIRES.
const GENERAL_EDGES: Array = [
	[GeneralTree.MIGHT, GeneralTree.SKILL], [GeneralTree.MIGHT, GeneralTree.GUARD_ELITE],
	[GeneralTree.COMMAND, GeneralTree.DISCIPLINE], [GeneralTree.COMMAND, GeneralTree.MANEUVER],
	[GeneralTree.SKILL, GeneralTree.VALOR], [GeneralTree.DISCIPLINE, GeneralTree.STEADY],
	[GeneralTree.MANEUVER, GeneralTree.SWIFT],
	[GeneralTree.GUARD_ELITE, GeneralTree.PASSIVE], [GeneralTree.DISCIPLINE, GeneralTree.PASSIVE],
	[GeneralTree.VALOR, GeneralTree.UNRIVALED], [GeneralTree.PASSIVE, GeneralTree.VETERAN],
	[GeneralTree.STEADY, GeneralTree.LEGION],
]

var general: Officer
## GeneralTree or AdvisorTree.
var tree: GDScript = GeneralTree
var selected: StringName = GeneralTree.MIGHT
## The skill the general brings (GeneralSkill.of), for its icon.
var skill: StringName = &""
var _rects: Dictionary[StringName, Rect2] = {}
var _layout: Dictionary[StringName, Vector2] = {}
var _edges: Array = []
var _column := 66.0


## The tree class of an officer.
static func tree_of(officer: Officer) -> GDScript:
	return AdvisorTree if officer is Advisor else GeneralTree


func setup(p_general: Officer) -> void:
	general = p_general
	tree = tree_of(general)
	if general is General:
		skill = GeneralSkill.of(general as General, true)
		_layout = GENERAL_LAYOUT
		_edges = GENERAL_EDGES
	else:
		_layout = AdvisorTree.LAYOUT
		_edges = AdvisorTree.EDGES
	var columns := 0.0
	for spot: Vector2 in _layout.values():
		columns = maxf(columns, spot.x + 1)
	_column = WIDTH / columns
	custom_minimum_size = Vector2(WIDTH, TOP + ROW_HEIGHT * 4 - 8)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rects.clear()
	for node in _layout:
		var spot: Vector2 = _layout[node]
		var center := Vector2(_column * (spot.x + 0.5), TOP + ROW_HEIGHT * spot.y + NODE_SIZE / 2.0)
		_rects[node] = Rect2(center - Vector2.ONE * NODE_SIZE / 2.0, Vector2.ONE * NODE_SIZE)
	queue_redraw()


## The icon file for `node` (skills and passives by their own id; advisors' icons start with "a").
static func icon_id(p_general: Officer, node: StringName, p_skill: StringName) -> StringName:
	if p_general is Advisor:
		if node == AdvisorTree.PASSIVE:
			return StringName("apassive_" + String((p_general as Advisor).passive))
		return StringName("atree_" + String(node))
	match node:
		GeneralTree.SKILL:
			return StringName("skill_" + String(p_skill))
		GeneralTree.PASSIVE:
			return StringName("passive_" + String((p_general as General).passive))
	return StringName("tree_" + String(node))


func node_rect(node: StringName) -> Rect2:
	return _rects.get(node, Rect2())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for node in _rects:
			if _rects[node].grow(4).has_point(event.position):
				# Accepted first: the window rebuilds its page on node_pressed, and an event whose control
				# left the tree meanwhile would go on to the map underneath.
				accept_event()
				selected = node
				queue_redraw()
				node_pressed.emit(node)
				return


func _draw() -> void:
	if general == null:
		return
	var font := get_theme_default_font()
	for edge: Array in _edges:
		var from := _rects[edge[0]]
		var to := _rects[edge[1]]
		var live: bool = tree.is_root(edge[0]) or tree.points_in(general, edge[0]) > 0
		var color := UiPalette.HEADER if live else UiPalette.BAR_BACKGROUND
		var a := Vector2(from.get_center().x, from.end.y + 11)
		var b := Vector2(to.get_center().x, to.position.y)
		var bend := b.y - 8.0
		draw_polyline(PackedVector2Array([a, Vector2(a.x, bend), Vector2(b.x, bend), b]), color, 2.0)
	var taken: StringName = tree.ultimate(general)
	for node in _rects:
		_draw_node(node, font, taken)


func _draw_node(node: StringName, font: Font, taken: StringName) -> void:
	var rect := _rects[node]
	var rank: int = tree.rank(general, node)
	var most: int = tree.max_rank(general, node)
	var usable: bool = tree.is_open(general, node) and (taken == &"" or taken == node or not (node in GeneralTree.ULTIMATES or node in AdvisorTree.ULTIMATES))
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
		var letters: String = tree.node_name(node).left(2).to_upper()
		draw_string(font, Vector2(rect.position.x, rect.get_center().y + 7), letters, HORIZONTAL_ALIGNMENT_CENTER,
				rect.size.x, 20, Color(UiPalette.TEXT, alpha))
	if tree.is_root(node):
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

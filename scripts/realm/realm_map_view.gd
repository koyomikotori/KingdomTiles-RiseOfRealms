class_name RealmMapView
extends Control
## Draws the realm map (Phân Chia Thiên Hạ, GDD §33, M18f-a) on paper, fitted to the view: the land
## around each town tinted by its owner (territory, M18g: blobs that follow the towns, borders
## darker), the roads, a castle per town in the style of the nation that built it (GDD §58a), flying its
## owner's banner (capitals bigger, with a crown), enemy garrisons, and the kingdom's armies as flags.
## Armies with an order (GDD §34, M18g) fly a ringed flag and a dashed line that crawls and blinks
## toward where they go (green march, red siege, gold the way home, purple an interception).
## The nations' armies (M18f-b1) fly their nation's flags on the left of a town, an attack they
## announced drawn as a red dashed line with an arrow; the number under a town counts its garrison
## and armies.
## A click on a town emits `town_clicked`. Read-only: the screen decides what a click does.
## M19b (GDD §44): the 3 × 3 map is bigger than the view: drag (mouse or finger) to move it, the
## wheel / a pinch / a trackpad gesture to zoom between the whole map (MIN_ZOOM) and MAX_ZOOM; it
## opens at DEFAULT_ZOOM on the kingdom's capital.
## M22c (GDD §48c): the land changes with the season (RealmScenery, SeasonOverlay), RealmMapFx draws
## the smoke, carts and clouds on top, and play_since replays what happened since the player last
## looked: the armies march along their roads, then the towns that changed hands lower the old flag
## and raise the new one while its color spreads. A press ends the replay.

signal town_clicked(town: int)

const ART_SCALE := 2.0
## The nations' castles and the kingdom's own (GDD §58a): the capitals' pictures are bigger, not scaled up.
const CASTLE_SCALE := 1.7
const HOME_CASTLE_SCALE := 2.1
## Army flags stand this much farther out and higher at a capital, clear of its bigger castle.
const CAPITAL_ROOM := Vector2(8, 14)
const ROAD_COLOR := Color(0.47, 0.32, 0.18, 0.8)
## Territory: one cell per TERRITORY_CELL map units, tinted by the nearest town's owner up to
## TERRITORY_REACH away; border cells darker.
const TERRITORY_CELL := 5.0
const TERRITORY_REACH := 120.0
## The tint fades out over the last TERRITORY_FADE map units of its reach.
const TERRITORY_FADE := 35.0
const TERRITORY_SMOOTH := 4
const TERRITORY_ALPHA := 0.24
const BORDER_ALPHA := 0.55
## Room around the map for the outer towns' labels (map units).
const PAD := Vector2(70, 40)
const SELECTED_COLOR := Color(0.85, 0.6, 0.12)
const MOVE_COLOR := Color(0.2, 0.6, 0.25)
const ATTACK_COLOR := Color(0.8, 0.15, 0.1)
const LABEL_OUTLINE := Color(0.96, 0.92, 0.8, 0.9)
## Town names of the bloc against us (M19b: instead of a "Khối chống ta" line under the capital).
const BLOC_LABEL_COLOR := Color(0.78, 0.08, 0.06)
const LABEL_FONT_SIZE := 13
const SMALL_FONT_SIZE := 11
## Garrison numbers under enemy towns.
const BADGE_FONT_SIZE := 13
## A click this close (map units) to a town picks it.
const PICK_RADIUS := 34.0
const BACKGROUND_COLOR := Color(0.91, 0.84, 0.66)
const HOME_COLOR := Color(0.78, 0.55, 0.1)
const INTERCEPT_COLOR := Color(0.55, 0.2, 0.65)
const HOLD_COLOR := Color(0.45, 0.42, 0.38)
const ENEMY_ATTACK_COLOR := Color(0.75, 0.05, 0.05)
const VASSAL_ATTACK_COLOR := Color(0.85, 0.62, 0.1)
## Order lines: dash length and gap (map units), crawl speed, blink period (seconds).
const ORDER_DASH := 10.0
const ORDER_GAP := 7.0
const ORDER_SPEED := 22.0
const ORDER_BLINK := 0.9
## Room between our armies' flags.
const FLAG_STEP := 26.0
## More armies than this in a town stand in a second row, so they do not cover the next town's name.
const FLAGS_PER_ROW := 3
## Dust behind a marching army: puffs, how long each hangs in the air (seconds).
const DUST_PUFFS := 7
const DUST_TIME := 0.7
const DUST_COLOR := Color(0.62, 0.5, 0.34, 0.8)
## Zoom over the scale that fits the whole map; a wheel step; a press moving farther is a drag.
const MIN_ZOOM := 1.0
const MAX_ZOOM := 2.2
const DEFAULT_ZOOM := 1.5
const WHEEL_ZOOM := 1.15
const DRAG_SLOP := 8.0
## The replay: seconds for the marches and for the towns changing hands, then for the view to go
## back where it was; room left around what it shows (map units).
const MARCH_TIME := 1.8
const CAPTURE_TIME := 1.4
const RETURN_TIME := 0.4
const REPLAY_ROOM := 90.0
const FLAG_HEIGHT := 46.0
## The paper's color by season (Seasons.Season).
const GROUND_TINTS: Array[Color] = [Color(0.66, 0.9, 0.5, 0.14), Color(0.62, 0.8, 0.3, 0.12),
		Color(0.95, 0.6, 0.2, 0.05), Color(0.92, 0.96, 1.0, 0.5)]

var zoom := DEFAULT_ZOOM
## The map point (map units) shown in the middle of the view.
var center := Vector2.ZERO
var _placed := false
var _pressing := false
var _dragging := false
var _press_position := Vector2.ZERO

var _time := 0.0

var realm: Realm
var castle_level := 1
var player_color := KingdomState.PLAYER_COLOR
var kingdom_name := ""
var selected_town := -1
## The selected army's town, its reachable neighbors drawn as rings.
var selected_force: Realm.Force
## The town picked as the selected army's goal (-1: none); its way is drawn when it is not next door.
var march_goal := -1
## [position, text, color] of the turn counts, drawn over everything.
var _way_labels: Array[Array] = []
## The current turn, for the revolt chance under captured towns.
var turn := 0
## What the replay shows (RealmSnapshot.moves / flips) and how far it is (seconds; -1: none).
var _moves: Dictionary[RefCounted, Array] = {}
var _flips: Dictionary[int, StringName] = {}
var _replay_age := -1.0
## The view is on what the replay shows; where it goes back to, and how long that still takes.
var _framed := false
var _rest_center := Vector2.ZERO
var _rest_zoom := DEFAULT_ZOOM
var _return_left := 0.0
## The town to show first, once the view has its size.
var _focus := Realm.HOME_CAPITAL
## The land without the towns changing hands, theirs in the old colors, theirs in the new ones.
var _replay_land: Array[ImageTexture] = []
var _season: SeasonOverlay
## The town each territory cell belongs to (-1: none), the same in every game.
static var _nearest := PackedInt32Array()
var _territory: ImageTexture
var _territory_key := ""
var _plate: StyleBoxFlat
var _badge_box: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	add_child(RealmEventFx.new(self))
	add_child(RealmMapFx.new(self))
	_season = SeasonOverlay.new()
	add_child(_season)
	resized.connect(func() -> void:
		if not _placed and size.x > 0.0:
			_placed = true
			focus_town(_focus)
			_frame_replay()
		_clamp_center()
		queue_redraw())
	var touch := get_node_or_null("/root/TouchInput")
	if touch != null:
		touch.pinched.connect(func(at: Vector2, factor: float) -> void:
			if is_visible_in_tree() and get_global_rect().has_point(at):
				zoom_at(at - global_position, factor))


## Order lines move: redraw while any army has an order, and during the replay.
func _process(delta: float) -> void:
	if realm != null and turn > 0:
		_season.show_season(Seasons.of(turn), false)
	if is_replaying():
		if _framed:
			_replay_age += delta
			_time += delta
			if _replay_age >= _march_time() + (CAPTURE_TIME if not _flips.is_empty() else 0.0):
				end_replay()
		queue_redraw()
		return
	if _return_left > 0.0:
		var share := minf(1.0, delta / _return_left)
		_return_left -= delta
		zoom = lerpf(zoom, _rest_zoom, share)
		center = center.lerp(_rest_center, share)
		_clamp_center()
		queue_redraw()
	if realm == null or (not _previewing() and not realm.forces.any(func(force: Realm.Force) -> bool: return force.has_order())
			and not realm.armies.any(func(army: NationArmy) -> bool: return army.has_target())):
		return
	_time += delta
	queue_redraw()


# --- The replay (M22c) -----------------------------------------------------------------------

## Shows what changed since `before` was taken; nothing when nothing did or map effects are off.
func play_since(before: RealmSnapshot) -> void:
	if not GameSettings.map_effects():
		return
	_moves = before.moves(realm)
	_flips = before.flips(realm)
	if _moves.is_empty() and _flips.is_empty():
		return
	_replay_age = 0.0
	if not _flips.is_empty():
		var old: Array[StringName] = []
		for town in realm.towns:
			old.append(_flips.get(town.id, town.owner))
		_replay_land = [_land_texture(_owners(), false), _land_texture(old, true), _land_texture(_owners(), true)]
	_frame_replay()


func is_replaying() -> bool:
	return _replay_age >= 0.0


func end_replay() -> void:
	if not is_replaying():
		return
	_replay_age = -1.0
	_moves.clear()
	_flips.clear()
	_replay_land.clear()
	if _framed:
		_return_left = RETURN_TIME
	_framed = false
	queue_redraw()


func _march_time() -> float:
	return MARCH_TIME if not _moves.is_empty() else 0.0


## How far the towns have changed hands, 0..1.
func _capture_share() -> float:
	return clampf((_replay_age - _march_time()) / CAPTURE_TIME, 0.0, 1.0)


## Moves the view so that everything the replay shows is in it.
func _frame_replay() -> void:
	if not is_replaying() or not _placed or _framed:
		return
	_framed = true
	_rest_center = center
	_rest_zoom = zoom
	var shown: Array[int] = _flips.keys()
	for army in _moves:
		for town: int in _moves[army]:
			shown.append(town)
	var area := Rect2(RealmMap.position(shown[0]), Vector2.ZERO)
	for town in shown:
		area = area.expand(RealmMap.position(town))
	area = area.grow(REPLAY_ROOM)
	zoom = clampf(minf(size.x / area.size.x, size.y / area.size.y) / _fit_scale(), MIN_ZOOM, DEFAULT_ZOOM)
	center = area.get_center()
	_clamp_center()


## Where a marching army's flag stands right now.
func _march_position(army: RefCounted) -> Vector2:
	return _march_ground(army, _replay_age) + Vector2(0, -absf(sin(_replay_age * 12.0)) * 3.0)


## The way it walks, in the army's color with an arrow at the end, and the dust it kicks up.
func _draw_march_trail(army: RefCounted, color: Color) -> void:
	var path: Array = _moves[army]
	for i in path.size() - 1:
		_dash(RealmMap.position(path[i]), RealmMap.position(path[i + 1]), Color(color.darkened(0.2), 0.9), 5.0)
	var to := RealmMap.position(path[-1])
	_arrow(to, (to - RealmMap.position(path[-2])).normalized(), color.darkened(0.2), 1.3)
	var born := floorf(_replay_age / DUST_TIME * DUST_PUFFS)
	for i in DUST_PUFFS:
		var start := (born - i) * DUST_TIME / DUST_PUFFS
		var age := (_replay_age - start) / DUST_TIME
		if start < 0.0 or age > 1.0:
			continue
		var side := (int(born) - i) % 3 - 1.0
		var at := _march_ground(army, start) + Vector2(side * 5.0, 1.0 - age * 9.0 + side * 2.0)
		var width := 4.0 + age * 8.0
		draw_rect(Rect2(at - Vector2.ONE * width * 0.5, Vector2.ONE * width), Color(DUST_COLOR, DUST_COLOR.a * (1.0 - age)))


## Where the army stands on its road `age` seconds into the replay.
func _march_ground(army: RefCounted, age: float) -> Vector2:
	var path: Array = _moves[army]
	var along := smoothstep(0.0, 1.0, age / MARCH_TIME) * (path.size() - 1)
	var leg := mini(int(along), path.size() - 2)
	return RealmMap.position(path[leg]).lerp(RealmMap.position(path[leg + 1]), along - leg)


func _is_marching(army: RefCounted) -> bool:
	return is_replaying() and _moves.has(army) and _replay_age < MARCH_TIME


func _draw_marches() -> void:
	# Every trail first, so no flag is under another army's dust.
	for army in _moves:
		if _is_marching(army):
			_draw_march_trail(army, realm.nations[(army as NationArmy).nation].color if army is NationArmy
					else Realm.flag_color(army as Realm.Force))
	for army in _moves:
		if not _is_marching(army):
			continue
		if army is NationArmy:
			_draw_pennant(_march_position(army), army as NationArmy)
		else:
			var force := army as Realm.Force
			ArmyFlag.draw_flag(self, _march_position(army), Realm.flag_color(force), force.flag + 1)


## The towns changing hands: the old color fades as the new one spreads from the town.
func _draw_captured_land() -> void:
	var share := _capture_share()
	var whole := Rect2(Vector2.ZERO, RealmMap.MAP_SIZE)
	draw_texture_rect(_replay_land[0], whole, false)
	draw_texture_rect(_replay_land[1], whole, false, Color(1, 1, 1, 1.0 - share))
	var radius := TERRITORY_REACH * smoothstep(0.3, 1.0, share)
	if radius < 1.0:
		return
	var map := PackedVector2Array([whole.position, Vector2(whole.end.x, 0), whole.end, Vector2(0, whole.end.y)])
	for town in _flips:
		var circle := PackedVector2Array()
		for i in 32:
			circle.append(RealmMap.position(town) + Vector2.from_angle(i * TAU / 32) * radius)
		for points in Geometry2D.intersect_polygons(circle, map):
			var uvs := PackedVector2Array()
			for point in points:
				uvs.append(point / RealmMap.MAP_SIZE)
			draw_colored_polygon(points, Color.WHITE, uvs, _replay_land[2])


func _draw_capture_flags() -> void:
	var share := _capture_share()
	for town in _flips:
		var foot := RealmMap.position(town) + Vector2(0, -18)
		var top := foot - Vector2(0, FLAG_HEIGHT)
		draw_line(foot, top, Color(0.25, 0.17, 0.1), 3.0)
		var old := share < 0.45
		var height := 1.0 - share / 0.45 if old else minf(1.0, (share - 0.45) / 0.4)
		var at := foot.lerp(top, 0.3 + 0.7 * height)
		var wave := sin(_replay_age * 9.0) * 2.0
		var cloth := PackedVector2Array([at, at + Vector2(14, wave), at + Vector2(28, -wave), at + Vector2(28, 17 - wave),
				at + Vector2(14, 17 + wave), at + Vector2(0, 17)])
		draw_colored_polygon(cloth, _owner_color(_flips[town] if old else realm.towns[town].owner))
		cloth.append(at)
		draw_polyline(cloth, Color(0.15, 0.09, 0.05), 1.5)


## The color a town is shown in: its owner's before until the old flag is down.
func _shown_color(town: Realm.Town) -> Color:
	if is_replaying() and _flips.has(town.id) and _capture_share() < 0.45:
		return _owner_color(_flips[town.id])
	return realm.owner_color(town, player_color)


func _owner_color(owner: StringName) -> Color:
	return player_color if owner == Realm.PLAYER else realm.nations[owner].color


func _owners() -> Array[StringName]:
	var result: Array[StringName] = []
	for town in realm.towns:
		result.append(town.owner)
	return result


# --- The view ---------------------------------------------------------------------------------

static func order_color(order: StringName) -> Color:
	match order:
		Realm.SIEGE:
			return ATTACK_COLOR
		Realm.HOME:
			return HOME_COLOR
		Realm.HOLD:
			return HOLD_COLOR
		Realm.INTERCEPT:
			return INTERCEPT_COLOR
	return MOVE_COLOR


## Map units → view: the scale that fits the whole map, × zoom.
func _fit_scale() -> float:
	var full := RealmMap.MAP_SIZE + PAD * 2.0
	return minf(size.x / full.x, size.y / full.y)


func _scale() -> float:
	return _fit_scale() * zoom


func _origin() -> Vector2:
	return size * 0.5 - center * _scale()


## For RealmMapFx, which draws in the same map units.
func map_scale() -> float:
	return _scale()


func map_origin() -> Vector2:
	return _origin()


## Shows `town` in the middle of the view (as far as the map's edges allow).
func focus_town(town: int) -> void:
	_focus = town
	if _framed or _return_left > 0.0:
		# The view goes there once the replay is over.
		_rest_center = RealmMap.position(town)
		return
	center = RealmMap.position(town)
	_clamp_center()
	queue_redraw()


## Zooms by `factor` keeping the map point under `view_position` in place.
func zoom_at(view_position: Vector2, factor: float) -> void:
	if _scale() <= 0.0:
		return
	_return_left = 0.0
	var point := (view_position - _origin()) / _scale()
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	center = point - (view_position - size * 0.5) / _scale()
	_clamp_center()
	queue_redraw()


func pan(view_relative: Vector2) -> void:
	if _scale() <= 0.0:
		return
	_return_left = 0.0
	center -= view_relative / _scale()
	_clamp_center()
	queue_redraw()


## The map (with its PAD) never leaves the view: a side smaller than the view stays centered.
func _clamp_center() -> void:
	if _scale() <= 0.0:
		return
	var half := size * 0.5 / _scale()
	for axis in 2:
		var low := -PAD[axis] + half[axis]
		var high := RealmMap.MAP_SIZE[axis] + PAD[axis] - half[axis]
		center[axis] = RealmMap.MAP_SIZE[axis] * 0.5 if low > high else clampf(center[axis], low, high)


func town_at(view_position: Vector2) -> int:
	if realm == null or _scale() <= 0.0:
		return -1
	var point := (view_position - _origin()) / _scale()
	var best := -1
	var best_distance := PICK_RADIUS
	for town in RealmMap.TOWN_COUNT:
		var distance := point.distance_to(RealmMap.position(town))
		if distance < best_distance:
			best = town
			best_distance = distance
	return best


## Where a town is drawn in the view (for tests and the tutorial).
func town_screen_position(town: int) -> Vector2:
	return _origin() + RealmMap.position(town) * _scale()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(event.position, WHEEL_ZOOM if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_ZOOM)
		accept_event()
		return
	if event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
		accept_event()
		return
	var press: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT) \
			or event is InputEventScreenTouch
	if is_replaying():
		if press and event.pressed:
			end_replay()
			accept_event()
		return
	if press and event.pressed:
		_pressing = true
		_dragging = false
		_press_position = event.position
		accept_event()
	elif press and _pressing:
		_pressing = false
		if not _dragging:
			var town := town_at(event.position)
			if town >= 0:
				town_clicked.emit(town)
		_dragging = false
		accept_event()
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _pressing:
		# Two fingers pinch; they do not drag.
		if Touch.fingers() < 2 and (_dragging or event.position.distance_to(_press_position) > DRAG_SLOP):
			_dragging = true
			pan(event.relative)
		accept_event()


func _draw() -> void:
	_draw_parchment()
	if realm == null or not realm.active:
		return
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _scale())
	_draw_scenery()
	if is_replaying() and not _flips.is_empty():
		_draw_captured_land()
	else:
		draw_texture_rect(_territory_texture(), Rect2(Vector2.ZERO, RealmMap.MAP_SIZE), false)
	for road in RealmMap.roads():
		_draw_road(RealmMap.position(road.x), RealmMap.position(road.y))
	# New orders wait until the replay is over.
	if not is_replaying():
		_draw_reach()
		_way_labels.clear()
		for force in realm.forces:
			_draw_order(force)
		if _previewing():
			_draw_way(realm.march_path(selected_force.town, march_goal), selected_force.town, march_goal, MOVE_COLOR.darkened(0.15), 7.0)
		for army in realm.armies:
			_draw_threat(army)
	for town in realm.towns:
		_draw_town(town)
	for town in realm.towns:
		_draw_forces(town.id)
		_draw_armies(town.id)
	# Names and numbers last, so army flags never hide a town's name.
	for town in realm.towns:
		_draw_town_labels(town)
	if not is_replaying():
		for army in realm.armies:
			if army.town < 0 and army.has_target():
				_badge(ThemeDB.fallback_font, Hordes.entry_point(army.target).lerp(RealmMap.position(army.target), 0.3) + Vector2(0, -14),
						"Man tộc ⚔ %d" % army.soldiers, ENEMY_ATTACK_COLOR)
		for label: Array in _way_labels:
			_badge(ThemeDB.fallback_font, label[0], label[1], label[2].darkened(0.35))
	if is_replaying():
		_draw_marches()
		_draw_capture_flags()
	draw_set_transform(Vector2.ZERO)


## The territory picture, rebuilt only when a town changes hands.
func _territory_texture() -> ImageTexture:
	var key := str(player_color) + ":" + ",".join(realm.towns.map(func(town: Realm.Town) -> String: return String(town.owner)))
	if _territory != null and key == _territory_key:
		return _territory
	_territory_key = key
	_territory = _land_texture(_owners(), false)
	return _territory


static func _nearest_towns(cells: Vector2i) -> PackedInt32Array:
	if not _nearest.is_empty():
		return _nearest
	var owner := PackedInt32Array()
	owner.resize(cells.x * cells.y)
	owner.fill(-1)
	var nearest := PackedFloat32Array()
	nearest.resize(cells.x * cells.y)
	nearest.fill(TERRITORY_REACH)
	# Each town only reaches the cells within TERRITORY_REACH (M19b: 45 towns on a bigger map).
	var reach := ceili(TERRITORY_REACH / TERRITORY_CELL)
	for town in RealmMap.TOWN_COUNT:
		var at := RealmMap.position(town)
		var cell := Vector2i(at / TERRITORY_CELL)
		for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach + 1, cells.y)):
			for x in range(maxi(cell.x - reach, 0), mini(cell.x + reach + 1, cells.x)):
				var distance := ((Vector2(x, y) + Vector2(0.5, 0.5)) * TERRITORY_CELL).distance_to(at)
				var index := y * cells.x + x
				if distance < nearest[index]:
					nearest[index] = distance
					owner[index] = town
	_nearest = owner
	return _nearest


## The land in the colors of `owners` (by town). During a replay the towns changing hands are left
## out, or with `only_flips` drawn alone.
func _land_texture(owners: Array[StringName], only_flips: bool) -> ImageTexture:
	var cells := Vector2i((RealmMap.MAP_SIZE / TERRITORY_CELL).ceil())
	var owner := _nearest_towns(cells)
	var image := Image.create(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for y in cells.y:
		for x in cells.x:
			var town := owner[y * cells.x + x]
			if town < 0:
				continue
			var color := _owner_color(owners[town])
			if _flips.has(town) != only_flips:
				image.set_pixel(x, y, Color(color, 0.0))
				continue
			var point := (Vector2(x, y) + Vector2(0.5, 0.5)) * TERRITORY_CELL
			var fade := clampf((TERRITORY_REACH - point.distance_to(RealmMap.position(town))) / TERRITORY_FADE, 0.0, 1.0)
			var border := false
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var other := Vector2i(x, y) + step
				if other.x < 0 or other.y < 0 or other.x >= cells.x or other.y >= cells.y:
					continue
				var next := owner[other.y * cells.x + other.x]
				if next >= 0 and owners[next] != owners[town]:
					border = true
					break
			image.set_pixel(x, y, Color(color.darkened(0.25), BORDER_ALPHA * fade) if border
					else Color(color, TERRITORY_ALPHA * fade))
	# Smoothed here: the view draws pixel art with nearest filtering.
	image.resize(cells.x * TERRITORY_SMOOTH, cells.y * TERRITORY_SMOOTH, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)


func _draw_scenery() -> void:
	var season := Seasons.of(turn)
	draw_rect(Rect2(-PAD * 8.0, RealmMap.MAP_SIZE + PAD * 16.0), GROUND_TINTS[season])
	for entry in RealmScenery.pieces():
		var art := RealmScenery.texture(entry.piece, season)
		if art != null:
			var drawn := art.get_size() * ART_SCALE
			draw_texture_rect(art, Rect2(entry.pos - Vector2(drawn.x * 0.5, drawn.y), drawn), false)


func _draw_parchment() -> void:
	var paper := GameArt.world(&"parchment")
	if paper == null:
		draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND_COLOR)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ART_SCALE)
	draw_texture_rect(paper, Rect2(Vector2.ZERO, size / ART_SCALE), true)
	draw_set_transform(Vector2.ZERO)


func _draw_road(from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var step := 12.0
	var at := 26.0
	while at + step < length - 26.0:
		draw_line(from + direction * at, from + direction * (at + step * 0.6), ROAD_COLOR, 4.0)
		at += step


## The army's order as a dashed line that crawls toward its goal and blinks: one road for a march
## or a siege, the whole way for the road home.
func _draw_order(force: Realm.Force) -> void:
	# The way being picked for this army takes the place of its order (_draw_preview).
	if not force.has_order() or force.order == Realm.HOLD or (force == selected_force and _previewing()):
		return
	if force.order == Realm.MARCH:
		_draw_way(realm.march_path(force.town, force.target), force.town, force.target, MOVE_COLOR, 6.0 if force == selected_force else 4.0)
		return
	var path: Array[int] = [force.town]
	if force.order == Realm.HOME:
		path.append_array(realm.route(force.town, Realm.HOME_CAPITAL))
	else:
		path.append(force.target)
	var color := order_color(force.order)
	color.a = 0.55 + 0.45 * absf(sin(_time * PI / ORDER_BLINK))
	var width := 6.0 if force == selected_force else 4.0
	for i in path.size() - 1:
		_dash(RealmMap.position(path[i]), RealmMap.position(path[i + 1]), color, width)
	var goal := RealmMap.position(path.back())
	draw_arc(goal, 30.0, 0.0, TAU, 32, color, 3.0)


## A march of several turns: crawling dashes from town to town, a dot at each night's rest, the turns it
## takes at the end; an enemy goal gets a red ring and a thin last stretch the army does not walk.
func _draw_way(path: Array[int], from: int, goal: int, color: Color, width: float) -> void:
	if path.is_empty():
		return
	var shown := Color(color, 0.55 + 0.45 * absf(sin(_time * PI / ORDER_BLINK)))
	var last := from
	for id in path:
		var road := RealmMap.position(id) - RealmMap.position(last)
		_dash(RealmMap.position(last), RealmMap.position(id), shown, width)
		_arrow(RealmMap.position(id), road.normalized(), shown, width / 5.0)
		draw_circle(RealmMap.position(id), 7.0, shown)
		last = id
	draw_arc(RealmMap.position(last), 30.0, 0.0, TAU, 32, shown, 3.0)
	if goal != last:
		_dash(RealmMap.position(last), RealmMap.position(goal), Color(ATTACK_COLOR, 0.45), 2.0)
		draw_arc(RealmMap.position(goal), 30.0, 0.0, TAU, 32, Color(ATTACK_COLOR, shown.a), 3.0)
	_way_labels.append([RealmMap.position(last) + Vector2(-34, -34), "%d lượt" % path.size(), color])


func _previewing() -> bool:
	return selected_force != null and march_goal >= 0 and march_goal != selected_force.town \
			and not RealmMap.are_neighbors(selected_force.town, march_goal)


## An attack an enemy army announced: a red dashed line with an arrowhead at the town. The horde's
## comes from outside the map, bigger.
func _draw_threat(army: NationArmy) -> void:
	if not army.has_target():
		return
	var color := VASSAL_ATTACK_COLOR if realm.is_ally(army) else ENEMY_ATTACK_COLOR
	color.a = 0.6 + 0.4 * absf(sin(_time * PI / ORDER_BLINK))
	var from := RealmMap.position(army.town) if army.town >= 0 else Hordes.entry_point(army.target)
	var to := RealmMap.position(army.target)
	_dash(from, to, color, 4.0 if army.town >= 0 else 7.0)
	_arrow(to, (to - from).normalized(), color, 1.0 if army.town >= 0 else 1.7)


## An arrowhead at the edge of the town at `to`.
func _arrow(to: Vector2, direction: Vector2, color: Color, big: float) -> void:
	var tip := to - direction * 22.0
	var side := direction.orthogonal() * 8.0 * big
	var back := direction * 14.0 * big
	draw_colored_polygon(PackedVector2Array([tip, tip - back + side, tip - back - side]), color)


## A dashed line crawling from `from` to `to`, kept clear of both towns.
func _dash(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var length := from.distance_to(to)
	if length <= 0.0:
		return
	var direction := (to - from) / length
	var period := ORDER_DASH + ORDER_GAP
	var at := fmod(_time * ORDER_SPEED, period) - period + 22.0
	while at < length - 22.0:
		var start := maxf(at, 22.0)
		var end := minf(at + ORDER_DASH, length - 22.0)
		if end > start:
			draw_line(from + direction * start, from + direction * end, color, width)
		at += period


## Rings around the towns the selected army can march to (green) or besiege (red).
func _draw_reach() -> void:
	if selected_force == null:
		return
	for id in RealmMap.neighbors(selected_force.town):
		if realm.events.road_cut(selected_force.town, id):
			continue
		var enemy := not realm.is_friendly(realm.towns[id])
		draw_circle(RealmMap.position(id), 40.0, Color(ATTACK_COLOR if enemy else MOVE_COLOR, 0.18))
		draw_arc(RealmMap.position(id), 40.0, 0.0, TAU, 40, ATTACK_COLOR if enemy else MOVE_COLOR, 3.0)


func _draw_town(town: Realm.Town) -> void:
	var center := RealmMap.position(town.id)
	var banner := _shown_color(town)
	if town.id == selected_town:
		draw_arc(center, 34.0, 0.0, TAU, 40, SELECTED_COLOR, 4.0)
	var look := _castle_look(town, banner)
	var fort: Texture2D = look[0]
	if fort != null:
		var art_scale: float = look[2]
		var draw_size := fort.get_size() * art_scale
		# The wall's foot stays FORT_FOOT art pixels below the town (the art is taller than it was).
		var rect := Rect2(center - Vector2(draw_size.x * 0.5, draw_size.y - WorldMapView.FORT_FOOT * ART_SCALE), draw_size)
		draw_texture_rect(fort, rect, false)
		var team: Texture2D = look[1]
		if team != null:
			draw_texture_rect(team, rect, false, banner)
	else:
		draw_circle(center, 18.0 if town.is_capital() else 13.0, banner)


## [picture, banner layer or null, scale]: towns keep the look of the nation that built them whoever holds
## them; the home region has plain forts around the player's own castle.
func _castle_look(town: Realm.Town, banner: Color) -> Array:
	var region := RealmMap.region_of(town.id)
	if town.id == Realm.HOME_CAPITAL:
		return [GameArt.castle(castle_level, banner), null, HOME_CASTLE_SCALE]
	var builder := realm.nation_in(region)
	if region != RealmMap.HOME_REGION and builder != null:
		var castle := GameArt.nation_castle(builder.id, town.is_capital())
		if castle != null:
			return [castle, GameArt.nation_castle(builder.id, town.is_capital(), "_team"), CASTLE_SCALE]
	return [GameArt.world(&"fort"), GameArt.world(&"fort_team"), ART_SCALE]


func _draw_town_labels(town: Realm.Town) -> void:
	var center := RealmMap.position(town.id)
	var banner := _shown_color(town)
	var font := ThemeDB.fallback_font
	var label := ("♛ " if town.is_capital() else "") + town.name
	var in_bloc := town.owner != Realm.PLAYER and realm.diplomacy.in_bloc(town.owner)
	_text(font, center + Vector2(0, 30), label, LABEL_FONT_SIZE, BLOC_LABEL_COLOR if in_bloc else UiPalette.TEXT)
	if town.owner != Realm.PLAYER:
		_badge(font, center + Vector2(0, 47), "⚔ %d" % realm.town_soldiers(town), banner)
		# A nation's pact with us under its capital (GDD §37); plain war and the bloc (red names) say nothing.
		if town.is_capital() and not Realm.is_outsider(town.owner) and realm.nations[town.owner].capital() == town.id \
				and (not in_bloc or realm.events.truce_with(town.owner)):
			var truce := realm.events.truce_with(town.owner)
			var status := "Đình chiến" if truce else realm.diplomacy.status_text(town.owner)
			if status != "Chiến tranh":
				var hostile := not truce and realm.diplomacy.at_war(Realm.PLAYER, town.owner)
				_text(font, center + Vector2(0, 66), status, SMALL_FONT_SIZE, UiPalette.WARNING if hostile else UiPalette.GOOD)
	else:
		var chance := realm.revolt_chance(town, turn)
		if chance > 0.0:
			_text(font, center + Vector2(0, 44), "Loạn %d%%" % roundi(chance * 100.0), SMALL_FONT_SIZE,
					UiPalette.WARNING if chance >= Realm.REVOLT_CHANCE else UiPalette.MUTED)


## A town's garrison: cream numbers on a dark pill in the owner's color, readable on any ground.
func _badge(font: Font, at: Vector2, text: String, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT_SIZE)
	var rect := Rect2(at - Vector2(text_size.x * 0.5 + 6, BADGE_FONT_SIZE + 1), Vector2(text_size.x + 12, BADGE_FONT_SIZE + 7))
	if _badge_box == null:
		_badge_box = StyleBoxFlat.new()
		_badge_box.set_corner_radius_all(7)
		_badge_box.set_border_width_all(1)
		_badge_box.border_color = Color(0.1, 0.06, 0.03, 0.9)
	_badge_box.bg_color = Color(color.darkened(0.45), 0.92)
	draw_style_box(_badge_box, rect)
	draw_string(font, at - Vector2(text_size.x * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_FONT_SIZE,
			Color(1.0, 0.96, 0.86))


func _text(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := at - Vector2(width * 0.5, 0.0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, LABEL_OUTLINE)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Our armies in the town: their numbered flags (each army's own color) side by side on a small
## light plate above the town to the right, so they stand out from the map; the selected army's flag
## glows, an army with an order has its flag outlined in the order's color.
func _draw_forces(town_id: int) -> void:
	var here := realm.forces_at(town_id).filter(func(force: Realm.Force) -> bool: return not _is_marching(force))
	if here.is_empty():
		return
	var rows := ceili(here.size() / float(FLAGS_PER_ROW))
	# One row stands over the town's right shoulder; more go down its right side, clear of the next town.
	var base := RealmMap.position(town_id) + (Vector2(20, -30) if rows == 1 else Vector2(26, 6 + rows * (ArmyFlag.POLE + 5)))
	if RealmMap.is_capital(town_id) and rows == 1:
		base += CAPITAL_ROOM * Vector2(1, -1)
	var plate := Rect2(base + Vector2(-6, -ArmyFlag.POLE - 8), Vector2(mini(here.size(), FLAGS_PER_ROW) * FLAG_STEP + 8, ArmyFlag.POLE + 12))
	plate = plate.grow_individual(0, (rows - 1) * (ArmyFlag.POLE + 5), 0, 0)
	if _plate == null:
		_plate = StyleBoxFlat.new()
		_plate.bg_color = Color(0.98, 0.95, 0.85, 0.92)
		_plate.border_color = Color(0.3, 0.2, 0.1)
		_plate.set_border_width_all(2)
		_plate.set_corner_radius_all(6)
		_plate.shadow_color = Color(0, 0, 0, 0.25)
		_plate.shadow_size = 3
	draw_style_box(_plate, plate)
	for i in here.size():
		var force: Realm.Force = here[i]
		var foot := base + Vector2(i % FLAGS_PER_ROW * FLAG_STEP, (i / FLAGS_PER_ROW - rows + 1) * (ArmyFlag.POLE + 5))
		if force == selected_force:
			var pulse := 0.35 + 0.3 * absf(sin(_time * PI / ORDER_BLINK))
			draw_rect(Rect2(foot + Vector2(-4, -ArmyFlag.POLE - 5), Vector2(FLAG_STEP, ArmyFlag.POLE + 7)),
					Color(SELECTED_COLOR, pulse))
		var border := order_color(force.order) if force.has_order() else ArmyFlag.OUTLINE
		ArmyFlag.draw_flag(self, foot, Realm.flag_color(force), force.flag + 1, 1.0, border,
				3.0 if force.has_order() else 1.5)


## One flag per enemy army in the town, above it to the left, in its nation's color, pointing left.
func _draw_armies(town_id: int) -> void:
	var here := realm.armies_at(town_id).filter(func(army: NationArmy) -> bool: return not _is_marching(army))
	var base := RealmMap.position(town_id) + Vector2(-18, -30) - (CAPITAL_ROOM if RealmMap.is_capital(town_id) else Vector2.ZERO)
	for i in here.size():
		_draw_pennant(base - Vector2(i * 14.0, 0.0), here[i])


func _draw_pennant(foot: Vector2, army: NationArmy) -> void:
	var top := foot - Vector2(0, 26)
	draw_line(foot, top, Color(0.25, 0.17, 0.1), 2.0)
	var cloth := PackedVector2Array([top, top + Vector2(-16, 5), top + Vector2(0, 11)])
	draw_colored_polygon(cloth, realm.nations[army.nation].color)
	var border := ENEMY_ATTACK_COLOR if army.has_target() else Color(0.2, 0.12, 0.08)
	draw_polyline(PackedVector2Array([top, top + Vector2(-16, 5), top + Vector2(0, 11), top]), border,
			3.0 if army.has_target() else 1.0)

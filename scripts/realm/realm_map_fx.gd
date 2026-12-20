class_name RealmMapFx
extends Control
## The life on the realm map (M22c, GDD §48c), drawn over RealmMapView: smoke over the towns in
## danger (thin: about to be attacked or likely to revolt; black with fire: a battle or a revolt
## there this turn), ox carts trading along the safe roads, and clouds drifting by. Carts keep away
## from towns next to an enemy, so the empty regions are the ones at war. Decoration only. With map
## effects off only still smoke is left.

enum Danger { NONE, THREAT, FIGHT }

## How often the dangers and safe roads are looked up again (seconds).
const REFRESH_TIME := 0.5
const ROADS_PER_CART := 3
const MAX_CARTS := 12
const CART_SPEED := 13.0
const CART_SCALE := 1.6
const CART_FPS := 3.0
## Carts are out of sight this close to a town; farther below it, where its name and numbers are.
const TOWN_EDGE := 30.0
const LABEL_EDGE := 58.0
const CLOUDS := 6
const CLOUD_SPEED := 7.0
const CLOUD_SCALE := 4.0
const CLOUD_ALPHA := 0.5
## Puffs per town by Danger, seconds a puff lives, how high it rises (map units).
const PUFFS: Array[int] = [0, 4, 8]
const PUFF_TIME := 2.6
const PUFF_RISE := 36.0
const SMOKE_COLORS: Array[Color] = [Color.WHITE, Color(0.62, 0.6, 0.58, 0.55), Color(0.2, 0.18, 0.17, 0.75)]


class Cart:
	extends RefCounted
	var from := 0
	var to := 0
	## Distance gone along the road.
	var gone := 0.0
	var color := Color.WHITE


var view: RealmMapView
var dangers: Dictionary[int, Danger] = {}
var carts: Array[Cart] = []
var _roads: Array[Vector2i] = []
var _refresh_left := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _init(p_view: RealmMapView) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## How much danger `town` is in on `turn`.
static func danger_of(realm: Realm, town: Realm.Town, turn: int) -> Danger:
	if realm.battles.get(town.id, -1) == turn:
		return Danger.FIGHT
	if not realm.armies_targeting(town.id).is_empty() or not realm.besiegers(town.id).is_empty() \
			or realm.revolt_chance(town, turn) >= Realm.REVOLT_CHANCE:
		return Danger.THREAT
	return Danger.NONE


## Roads carts use: no end in danger or next to an enemy.
static func safe_roads(realm: Realm, turn: int) -> Array[Vector2i]:
	var safe: Array[bool] = []
	for town in realm.towns:
		var quiet := danger_of(realm, town, turn) == Danger.NONE
		for id in RealmMap.neighbors(town.id):
			quiet = quiet and not realm.diplomacy.at_war(town.owner, realm.towns[id].owner)
		safe.append(quiet)
	var result: Array[Vector2i] = []
	for road in RealmMap.roads():
		if safe[road.x] and safe[road.y]:
			result.append(road)
	return result


func _process(delta: float) -> void:
	if view.realm == null or not view.realm.active or not is_visible_in_tree():
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH_TIME
		refresh()
	if GameSettings.map_effects():
		_time += delta
		_move_carts(delta)
	queue_redraw()


func refresh() -> void:
	var realm := view.realm
	dangers.clear()
	for town in realm.towns:
		dangers[town.id] = danger_of(realm, town, view.turn)
	_roads = safe_roads(realm, view.turn)
	carts.assign(carts.filter(func(cart: Cart) -> bool:
		return _roads.any(func(road: Vector2i) -> bool: return _is_on(cart, road))))
	var wanted := 0
	if GameSettings.map_effects():
		wanted = mini(MAX_CARTS, ceili(_roads.size() / float(ROADS_PER_CART)))
	while carts.size() > wanted:
		carts.pop_back()
	while carts.size() < wanted:
		var road := _free_road()
		var cart := Cart.new()
		cart.from = road.x if _rng.randf() < 0.5 else road.y
		cart.to = road.y if cart.from == road.x else road.x
		cart.gone = _rng.randf_range(0.2, 0.8) * RealmMap.position(cart.from).distance_to(RealmMap.position(cart.to))
		cart.color = realm.owner_color(realm.towns[cart.from], view.player_color)
		carts.append(cart)


## A random safe road, one without a cart while there is any.
func _free_road() -> Vector2i:
	var free := _roads.filter(func(road: Vector2i) -> bool:
		return not carts.any(func(cart: Cart) -> bool: return _is_on(cart, road)))
	return (_roads if free.is_empty() else free)[_rng.randi() % (_roads.size() if free.is_empty() else free.size())]


func _is_on(cart: Cart, road: Vector2i) -> bool:
	return road == Vector2i(mini(cart.from, cart.to), maxi(cart.from, cart.to))


func _move_carts(delta: float) -> void:
	for cart in carts:
		cart.gone += CART_SPEED * delta
		if cart.gone < RealmMap.position(cart.from).distance_to(RealmMap.position(cart.to)):
			continue
		# On to another safe road from here, or back when there is none.
		var next: Array[int] = []
		for road in _roads:
			if road.x == cart.to and road.y != cart.from:
				next.append(road.y)
			elif road.y == cart.to and road.x != cart.from:
				next.append(road.x)
		var here := cart.to
		cart.to = cart.from if next.is_empty() else next[_rng.randi() % next.size()]
		cart.from = here
		cart.gone = 0.0


func _draw() -> void:
	if view.realm == null or not view.realm.active or view.is_replaying():
		return
	draw_set_transform(view.map_origin(), 0.0, Vector2.ONE * view.map_scale())
	for cart in carts:
		_draw_cart(cart)
	for town in dangers:
		_draw_smoke(town, dangers[town])
	if GameSettings.map_effects():
		_draw_clouds()
	draw_set_transform(Vector2.ZERO)


func _draw_cart(cart: Cart) -> void:
	var sheet := GameArt.map_sprite(&"cart")
	if sheet == null:
		return
	var from := RealmMap.position(cart.from)
	var to := RealmMap.position(cart.to)
	var length := from.distance_to(to)
	var direction := (to - from) / length
	if cart.gone < (LABEL_EDGE if direction.y > 0.5 else TOWN_EDGE) \
			or length - cart.gone < (LABEL_EDGE if direction.y < -0.5 else TOWN_EDGE):
		return
	var frame := Vector2(sheet.get_width() * 0.5, sheet.get_height())
	var source := Rect2(Vector2(frame.x * (int(_time * CART_FPS) % 2), 0), frame)
	var foot := from + direction * cart.gone
	var drawn := frame * CART_SCALE
	var left := direction.x < 0.0
	# A negative width mirrors the picture in place.
	draw_texture_rect_region(sheet, Rect2(foot - Vector2(drawn.x * 0.5, drawn.y),
			Vector2(-drawn.x if left else drawn.x, drawn.y)), source)
	# A pennant of the nation it comes from, at the back of the cart.
	var pole := foot + Vector2(drawn.x * (0.4 if left else -0.4), -drawn.y * 0.6)
	draw_line(pole, pole - Vector2(0, 12), Color(0.25, 0.17, 0.1), 1.5)
	draw_rect(Rect2(pole - Vector2(0 if left else 8, 12), Vector2(8, 5)), cart.color)


func _draw_smoke(town: int, danger: Danger) -> void:
	if danger == Danger.NONE:
		return
	var at := RealmMap.position(town)
	var count := PUFFS[danger]
	for i in count:
		var age := fposmod(_time / PUFF_TIME + i / float(count) + town * 0.37, 1.0)
		var column := (i % 2) * 18.0 - 9.0 if danger == Danger.FIGHT else 4.0
		var puff := at + Vector2(column + sin(age * 5.0 + i) * 3.0 + age * 9.0, -16.0 - age * PUFF_RISE)
		var width := 4.0 + age * 9.0
		var color := SMOKE_COLORS[danger]
		color.a *= 1.0 - age
		draw_rect(Rect2(puff - Vector2.ONE * width * 0.5, Vector2.ONE * width), color)
	if danger != Danger.FIGHT:
		return
	var fire := GameArt.effect(&"fire")
	if fire == null:
		return
	var frame := Vector2(fire.get_width() * 0.5, fire.get_height())
	for side in 2:
		var source := Rect2(Vector2(frame.x * ((int(_time * 6.0) + side) % 2), 0), frame)
		draw_texture_rect_region(fire, Rect2(at + Vector2(-19.0 + side * 18.0, -22.0 + side * 7.0), frame * 1.6), source)


func _draw_clouds() -> void:
	var cloud := GameArt.battle(&"cloud")
	if cloud == null:
		return
	var drawn := cloud.get_size() * CLOUD_SCALE
	var span := RealmMap.MAP_SIZE.x + drawn.x * 2.0
	for i in CLOUDS:
		var x := fposmod(i * span * 0.37 + _time * CLOUD_SPEED * (1.0 + (i % 3) * 0.25), span) - drawn.x
		var at := Vector2(x, (i + 0.35) * RealmMap.MAP_SIZE.y / CLOUDS)
		draw_texture_rect(cloud, Rect2(at + Vector2(14, 30), drawn), false, Color(0, 0, 0, 0.1))
		draw_texture_rect(cloud, Rect2(at, drawn), false, Color(1, 1, 1, CLOUD_ALPHA))

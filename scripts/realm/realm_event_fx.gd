class_name RealmEventFx
extends Control
## Events of the realm on the map (M27e, GDD §53e), drawn over RealmMapView: the region of a disaster
## lit in its color with sun, rain or miasma over it until it is over, its flooded roads under
## water, a pulsing ring with a halved crown on the towns of a nation whose throne is contested, and
## the seal of the realm shining over its town with a mark for every turn its holder kept it.
## Decoration only; without map effects it stands still.

const COLORS: Dictionary[StringName, Color] = {RealmEvents.DROUGHT: Color(0.95, 0.5, 0.1), RealmEvents.FLOOD: Color(0.15, 0.45, 0.9),
		RealmEvents.PLAGUE: Color(0.42, 0.6, 0.15)}
const CRISIS_COLOR := Color(0.6, 0.2, 0.75)
const CROWN := Color(1.0, 0.82, 0.25)
const JADE := Color(0.25, 0.68, 0.48)
const SEAL_EDGE := Color(0.2, 0.12, 0.05)
const MARKS_A_ROW := 5
const REACH := 46.0
const DROPS := 70
const CRACKS := 16
const PUFFS := 5

var view: RealmMapView
var _time := 0.0
## Region -> its outline on the map.
static var _outlines: Dictionary[int, PackedVector2Array] = {}


func _init(p_view: RealmMapView) -> void:
	view = p_view
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if view.realm == null or not is_visible_in_tree():
		return
	if GameSettings.map_effects():
		_time += delta
	queue_redraw()


static func outline(region: int) -> PackedVector2Array:
	if not _outlines.has(region):
		var points := PackedVector2Array()
		for slot in RealmMap.TOWNS_PER_REGION:
			points.append(RealmMap.position(region * RealmMap.TOWNS_PER_REGION + slot))
		_outlines[region] = Geometry2D.offset_polygon(Geometry2D.convex_hull(points), REACH, Geometry2D.JOIN_ROUND)[0]
	return _outlines[region]


func _draw() -> void:
	if view.realm == null or not view.realm.active or view.is_replaying():
		return
	var events := view.realm.events
	if events.disasters.is_empty() and events.crisis == null and not events.seal.is_found():
		return
	draw_set_transform(view.map_origin(), 0.0, Vector2.ONE * view.map_scale())
	for disaster in events.disasters:
		_draw_disaster(disaster)
	if events.crisis != null:
		_draw_crisis(events.crisis.nation)
	if events.seal.is_found():
		_draw_seal(events.seal)
	draw_set_transform(Vector2.ZERO)


func _draw_disaster(disaster: RealmEvents.Disaster) -> void:
	var area := outline(disaster.region)
	var color := COLORS[disaster.kind]
	var beat := 0.5 + 0.5 * sin(_time * 2.4)
	draw_colored_polygon(area, Color(color, 0.16 + 0.06 * beat))
	var edge := area.duplicate()
	edge.append(area[0])
	draw_polyline(edge, Color(color, 0.55 + 0.4 * beat), 4.0)
	var luck := RandomNumberGenerator.new()
	luck.seed = 40 + disaster.region
	var bounds := Rect2(area[0], Vector2.ZERO)
	for point in area:
		bounds = bounds.expand(point)
	match disaster.kind:
		RealmEvents.FLOOD:
			_draw_water(disaster.region)
			for i in DROPS:
				var at := bounds.position + Vector2(luck.randf(), fposmod(luck.randf() + _time * 1.3, 1.0)) * bounds.size
				if Geometry2D.is_point_in_polygon(at, area):
					draw_line(at, at + Vector2(-3, 11), Color(0.55, 0.75, 1.0, 0.75), 2.0)
		RealmEvents.DROUGHT:
			for i in CRACKS:
				var at := bounds.position + Vector2(luck.randf(), luck.randf()) * bounds.size
				var points := PackedVector2Array([at])
				for step in 3:
					points.append(points[-1] + Vector2(luck.randf_range(6, 13), luck.randf_range(-9, 9)))
				if Geometry2D.is_point_in_polygon(at, area):
					draw_polyline(points, Color(0.4, 0.2, 0.05, 0.6), 2.0)
			var sun := Vector2(bounds.get_center().x, bounds.position.y + 16.0)
			for ray in 8:
				var way := Vector2.from_angle(ray * TAU / 8.0 + _time * 0.4)
				draw_line(sun + way * 15.0, sun + way * (21.0 + 3.0 * beat), Color(1.0, 0.65, 0.1), 4.0)
			draw_circle(sun, 12.0, Color(1.0, 0.55, 0.1))
			draw_circle(sun, 9.0, Color(1.0, 0.82, 0.25))
		RealmEvents.PLAGUE:
			for slot in RealmMap.TOWNS_PER_REGION:
				var town := RealmMap.position(disaster.region * RealmMap.TOWNS_PER_REGION + slot)
				for i in PUFFS:
					var age := fposmod(_time * 0.22 + i / float(PUFFS) + slot * 0.17, 1.0)
					var way := Vector2(sin(age * 6.0 + i * 2.1) * 22.0, 14.0 - age * 34.0)
					var side := 7.0 + age * 12.0
					draw_rect(Rect2(town + way - Vector2.ONE * side * 0.5, Vector2.ONE * side),
							Color(0.45, 0.68, 0.2, 0.55 * sin(age * PI)))


## The roads of a flooded region, and out of it, under water.
func _draw_water(region: int) -> void:
	for road in RealmMap.roads():
		if RealmMap.region_of(road.x) != region and RealmMap.region_of(road.y) != region:
			continue
		var from := RealmMap.position(road.x)
		var to := RealmMap.position(road.y)
		var way := (to - from).normalized()
		var side := way.orthogonal()
		var points := PackedVector2Array()
		var gone := 28.0
		while gone < from.distance_to(to) - 26.0:
			points.append(from + way * gone + side * sin(gone * 0.25 + _time * 3.0) * 3.0)
			gone += 5.0
		if points.size() < 2:
			continue
		draw_polyline(points, Color(0.16, 0.42, 0.85, 0.9), 9.0)
		draw_polyline(points, Color(0.62, 0.83, 1.0, 0.9), 2.5)


func _draw_crisis(nation_id: StringName) -> void:
	var realm := view.realm
	if not realm.nations.has(nation_id):
		return
	var beat := 0.5 + 0.5 * sin(_time * 2.4)
	var nation := realm.nations[nation_id]
	for town in realm.towns:
		var vassal := realm.vassal_of(town)
		if town.owner == nation_id or (vassal != null and vassal.id == nation_id):
			draw_arc(RealmMap.position(town.id), 37.0 + 3.0 * beat, 0.0, TAU, 40, Color(CRISIS_COLOR, 0.55 + 0.4 * beat), 4.0)
	# A crown breaking in two over the capital.
	var at := RealmMap.position(nation.capital()) - Vector2(0, 52)
	var gap := 3.0 + 2.0 * beat
	for half: float in [-1.0, 1.0]:
		var points := PackedVector2Array([Vector2(0, 9), Vector2(0, -8), Vector2(6, -1), Vector2(12, -9), Vector2(13, 9)])
		for i in points.size():
			points[i] = at + Vector2(points[i].x * half + gap * half, points[i].y)
		draw_colored_polygon(points, CROWN)
		points.append(points[0])
		draw_polyline(points, Color(0.35, 0.2, 0.05), 2.0)


## A jade seal with a gold knob in turning rays; under it HOLD marks, all gold for its master.
func _draw_seal(seal: RealmSeal) -> void:
	var town := RealmMap.position(seal.town)
	var beat := 0.5 + 0.5 * sin(_time * 2.4)
	draw_arc(town, 36.0 + 3.0 * beat, 0.0, TAU, 40, Color(CROWN, 0.6 + 0.4 * beat), 4.0)
	var at := town - Vector2(0, 66)
	for ray in 8:
		var way := Vector2.from_angle(ray * TAU / 8.0 + _time * 0.5)
		draw_line(at + way * 17.0, at + way * (25.0 + 5.0 * beat), Color(CROWN, 0.5 + 0.4 * beat), 3.0)
	draw_rect(Rect2(at + Vector2(-12, -3), Vector2(24, 15)), SEAL_EDGE)
	draw_rect(Rect2(at + Vector2(-10, -1), Vector2(20, 11)), JADE)
	draw_rect(Rect2(at + Vector2(-10, -1), Vector2(20, 3)), JADE.lightened(0.45))
	draw_rect(Rect2(at + Vector2(-10, 7), Vector2(20, 3)), Color(0.8, 0.12, 0.1))
	draw_rect(Rect2(at + Vector2(-7, -13), Vector2(14, 11)), SEAL_EDGE)
	draw_rect(Rect2(at + Vector2(-5, -11), Vector2(10, 8)), CROWN)
	for i in RealmSeal.HOLD:
		# Rows of MARKS_A_ROW.
		var mark := at + Vector2((i % MARKS_A_ROW - (MARKS_A_ROW - 1) * 0.5) * 9.0, 18.0 + i / MARKS_A_ROW * 9.0)
		draw_circle(mark, 4.0, SEAL_EDGE)
		draw_circle(mark, 2.8, CROWN if seal.won or i < seal.held else Color(0.55, 0.5, 0.42))

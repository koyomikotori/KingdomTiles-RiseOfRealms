class_name SiegeView
extends BattleView
## The first stage of a siege (GDD §58b, M31b), seen from our side: the town's wall across the screen with
## its gate in the middle, the defenders behind the battlements, our front row swinging a ram at the gate,
## the middle row on ladders, the rear shooting up, riders and the general waiting below. Also the scene
## before it (the gate shuts, or opens and lets the defenders out) and the rush through the open gate.
## Reads a SiegeSimulator (any BattleSimulator while only the opening scene plays) and never changes it.

enum Scene { INTRO, ASSAULT, RUSH }

## Real seconds.
const INTRO_TIME := 2.6
const RUSH_TIME := 3.0
const CHEER_TIME := 0.9
const WALK_SPEED := 190.0
const RUN_SPEED := 330.0
## Of the view's height: where the battlements start.
const WALL_TOP := 0.3
## Art pixels (tools/art/siege_art.py): battlements, the passage and one leaf of the door.
const CRENEL := 9.0
const PASSAGE := Vector2(32, 38)
const LEAF := Vector2(16, 38)
## Feet on the wall stand this many screen pixels under the battlements' top.
const WALKWAY := 18.0
## Out of sight behind the wall.
const BELOW := 110.0
const RAM_TIME := 1.15
const SLAM_AT := 1.15
## The wall is narrow: a squad on it, or meant for it, shows only a few men (GDD §58b).
const WALL_FIGURES := 2
const CLIMB_FIGURES := 2
## Where a place is narrower than this one climber stands for his whole squad.
const NARROW_PLACE := 170.0
const SALLY_FIGURES := 14
const BAR_SIZE := Vector2(120, 9)

var _scene := Scene.INTRO
var _scene_time := 0.0
## 0 = shut, 1 = wide open; smashed = the leaves are gone.
var _open := 0.0
var _smashed := false
var _slammed := false
var _ram_beat := 0.0
var _placed := false
## Attacking unit -> its place on the wall and which side of it (-1 left, 1 right).
var _stands: Dictionary[int, Vector2i] = {}
## Every ladder raised so far, by place and side.
var _ladders: Dictionary[Vector2i, bool] = {}


func setup(simulator: BattleSimulator, left_side: int) -> void:
	super(simulator, left_side)
	_open = 0.0 if simulator.record.siege.sally else 0.75


func siege() -> SiegeSimulator:
	return _simulator as SiegeSimulator


func begin() -> void:
	_scene = Scene.ASSAULT
	_scene_time = 0.0
	_open = 0.0


## The opening scene and the rush: real time, the battle itself stands still.
func play(delta: float) -> void:
	_scene_time += delta
	if _scene == Scene.INTRO:
		if _simulator.record.siege.sally:
			_open = clampf((_scene_time - 0.35) / 0.7, 0.0, 1.0)
		else:
			_open = 0.75 * (1.0 - clampf((_scene_time - 0.5) / (SLAM_AT - 0.5), 0.0, 1.0))
			if _scene_time >= SLAM_AT and not _slammed:
				_slammed = true
				shake(SHAKE_CANNON)
				Sfx.play(&"demolish", -4.0)
				for i in 8:
					_puff(Vector2(size.x * 0.5 + _rng.randf_range(-50, 50), _foot() - 4.0), Vector2(_rng.randf_range(-60, 60), -20), _rng.randf_range(5, 9))
	elif _scene == Scene.RUSH and not _smashed:
		_open = minf(1.0, _open + delta * 1.6)
	_animate(delta)


func update_view(battle_delta: float, new_events: Array[Dictionary]) -> void:
	for event in new_events:
		_shake_for(event)
		match event.type:
			&"gun_volley", &"arrow_volley":
				_spawn_shots(event)
			&"breached":
				_scene = Scene.RUSH
				_scene_time = 0.0
				_smashed = event.by == &"gate"
				shake(SHAKE_FALL)
				for i in (18 if _smashed else 0):
					_puff(Vector2(size.x * 0.5 + _rng.randf_range(-50, 50), _foot() - _rng.randf_range(0, 100)),
							Vector2(_rng.randf_range(-130, 130), _rng.randf_range(-60, 40)), _rng.randf_range(6, 12), TIMBER_DUST)
	_animate(battle_delta)


const TIMBER_DUST := Color(0.55, 0.4, 0.25)


func relayout() -> void:
	_placed = false
	queue_redraw()


func snap_to_end() -> void:
	_projectiles.clear()
	_dust.clear()
	queue_redraw()


func _layout() -> void:
	_laid_out = size.x > 0.0
	_placed = false


# --- Places ---------------------------------------------------------------------------------------

func _wall_top() -> float:
	return size.y * WALL_TOP


## Where the wall meets the ground.
func _foot() -> float:
	return _wall_top() + GameArt.siege(_simulator.record.siege.style, &"wall").get_size().y * BACKDROP_SCALE


func _ground_top() -> float:
	return _foot()


func _walk() -> float:
	return _wall_top() + WALKWAY


## The places on the wall run from left to right, the gatehouse between its two halves.
func slot_x(slot: int, count: int) -> float:
	var gate_half := GameArt.siege(_simulator.record.siege.style, &"gate").get_size().x * BACKDROP_SCALE * 0.5 + 4.0
	var left := ceili(count * 0.5)
	var width := size.x * 0.5 - gate_half - 12.0
	if slot < left:
		return 12.0 + width * (slot + 0.5) / left
	return size.x * 0.5 + gate_half + width * (slot - left + 0.5) / maxi(1, count - left)


func _slot_width(count: int) -> float:
	return (size.x * 0.5 - 150.0) / maxi(1, ceili(count * 0.5))


## Where every standing figure of every unit wants to be: view -> Array[Vector2]; an empty array = the
## unit is not to be seen.
func _targets() -> Dictionary:
	var result := {}
	var sim := siege()
	if _scene == Scene.INTRO and sim == null:
		return result
	for view: UnitView in _views[BattleRecord.DEFENDER]:
		var index: int = _views[BattleRecord.DEFENDER].find(view)
		var slot := sim.slot_of_defender(index)
		var spots: Array[Vector2] = []
		var count := _figures_wanted(view)
		if slot >= 0:
			# In the middle of their place, ours come up on both sides.
			var step := minf(30.0, _slot_width(sim.slots.size()) * 0.24 / maxi(1, count - 1))
			for k in count:
				spots.append(Vector2(slot_x(slot, sim.slots.size()) + (k - (count - 1) * 0.5) * step, _walk()))
		else:  # down the steps behind the battlements
			for figure in view.figures:
				spots.append(Vector2(figure.pos.x, _walk() + BELOW))
		result[view] = spots
	var gate_place := 0
	var shooters: Array[UnitView] = []
	var gunners: Array[UnitView] = []
	var waiting: Array[UnitView] = []
	var climbers := 0
	for i in _views[BattleRecord.ATTACKER].size():
		var view: UnitView = _views[BattleRecord.ATTACKER][i]
		var count := _figures_wanted(view)
		if view.unit.broken:
			var away: Array[Vector2] = []
			for figure in view.figures:
				away.append(Vector2(figure.pos.x + _facing_out(figure.pos.x) * 60.0, size.y + 80.0))
			result[view] = away
			continue
		match sim.role_of(i):
			SiegeSimulator.Role.GATE:
				var spots: Array[Vector2] = []
				for k in count:
					spots.append(_gate_spot(gate_place))
					gate_place += 1
				result[view] = spots
			SiegeSimulator.Role.CLIMB:
				result[view] = _climb_spots(sim, i, count, climbers)
				climbers += 1
			SiegeSimulator.Role.SHOOT:
				shooters.append(view)
			SiegeSimulator.Role.CANNON:
				gunners.append(view)
			_:
				waiting.append(view)
	_line_up(result, shooters, _foot() + (size.y - _foot()) * 0.56)
	_line_up(result, gunners, _foot() + (size.y - _foot()) * 0.76)
	_line_up(result, waiting, size.y - 16.0)
	return result


func _figures_wanted(view: UnitView) -> int:
	var sim := siege()
	var index: int = _views[view.battle_side].find(view)
	var most := 0
	if sim != null and view.battle_side == BattleRecord.DEFENDER:
		most = WALL_FIGURES
	elif sim != null and sim.role_of(index) == SiegeSimulator.Role.CLIMB:
		most = CLIMB_FIGURES
	if most == 0:
		return super(view)
	if view.battle_side == BattleRecord.ATTACKER and _slot_width(sim.slots.size()) < NARROW_PLACE:
		most = 1
	return ceili(float(view.unit.alive()) / maxi(1, view.unit.start_soldiers) * most)


## As many figures as the squad shows now: the formation may have given it other work.
func _recount(view: UnitView) -> void:
	var wanted := _figures_wanted(view)
	while view.figures.size() > wanted:
		view.figures.pop_back()
	while view.figures.size() < wanted:
		var figure := Figure.new()
		figure.phase = _rng.randf() * TAU
		view.figures.append(figure)


## Two files on both sides of the ram; before the charge they stand back.
func _gate_spot(place: int) -> Vector2:
	var side := -1.0 if place % 2 == 0 else 1.0
	var rank := (place / 2) % 4
	var file := place / 8
	var back := 0.0 if _charging_in() else 74.0
	return Vector2(size.x * 0.5 + side * (30.0 + file * 32.0), _foot() + 20.0 + rank * 21.0 + back)


func _charging_in() -> bool:
	return _simulator.time >= BattleSimulator.CONTACT_TIME - CHARGE_LEAD


func _climb_spots(sim: SiegeSimulator, i: int, count: int, order: int) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	var places := sim.slots.size()
	if not sim.post.has(i) or places == 0:
		# Under the wall, waiting for a ladder.
		var x := slot_x(order % maxi(1, places), maxi(1, places))
		var near := 34.0 if _charging_in() else 92.0
		for k in count:
			spots.append(Vector2(x + (k - (count - 1) * 0.5) * 24.0 + (order / maxi(1, places)) * 14.0, _foot() + near + (k % 2) * 12.0))
		return spots
	var side := _ladder_side(sim, i)
	var at := slot_x(sim.post[i], places)
	var climbed: float = sim.climbed[i]
	for k in count:
		if climbed >= 1.0:
			spots.append(Vector2(at + side * (_reach() + k * 24.0), _walk()))
		else:
			# One after the other up the ladder.
			var share := clampf(climbed * (1.0 + 0.16 * count) - 0.16 * k, 0.0, 1.0)
			spots.append(Vector2(at + side * _reach(), lerpf(_foot() + 12.0, _walk() + 3.0, share)))
	return spots


## From the middle of a place to the ladders on its sides.
func _reach() -> float:
	return clampf(_slot_width(siege().slots.size()) * 0.38, 28.0, 56.0)


## Which side of its place a squad climbs and fights on, chosen once when it gets the place: the left
## one unless another squad has it.
func _ladder_side(sim: SiegeSimulator, i: int) -> float:
	var slot := sim.post[i]
	if not _stands.has(i) or _stands[i].x != slot:
		var side := -1
		for other: int in _stands:
			if other != i and _stands[other] == Vector2i(slot, -1) and sim.post.get(other, -1) == slot \
					and _simulator.record.sides[BattleRecord.ATTACKER].units[other].is_active():
				side = 1
		_stands[i] = Vector2i(slot, side)
	if sim.climbed[i] < 1.0:
		_ladders[_stands[i]] = true
	return _stands[i].y


## Whole units side by side along a row, the middle left open for the ram's way.
func _line_up(result: Dictionary, views: Array[UnitView], y: float) -> void:
	for n in views.size():
		var count := _figures_wanted(views[n])
		var spots: Array[Vector2] = []
		var room := (size.x - 60.0) / views.size()
		var x := 30.0 + room * (n + 0.5)
		if views[n].unit.is_general_guard:
			x = size.x * 0.5
		var step := minf(28.0 if not views[n].unit.data.is_cavalry else 40.0, room * 0.9 / maxi(1, count))
		for k in count:
			spots.append(Vector2(x + (k - (count - 1) * 0.5) * step, y - (k % 2) * 13.0))
		result[views[n]] = spots


func _facing_out(x: float) -> float:
	return -1.0 if x < size.x * 0.5 else 1.0


# --- Animation ------------------------------------------------------------------------------------

func _animate(delta: float) -> void:
	if not _laid_out:
		_layout()
	_clock += delta
	if siege() != null:
		if _scene == Scene.RUSH:
			_rush(delta)
		else:
			_move_figures(delta)
	if _scene == Scene.ASSAULT and _ramming():
		var beat := _clock / RAM_TIME
		if floorf(beat) != floorf(_ram_beat) and delta > 0.0:
			Sfx.play(&"hammer", -3.0)
			for i in 3:
				_puff(Vector2(size.x * 0.5 + _rng.randf_range(-24, 24), _foot() - _rng.randf_range(10, 60)), Vector2(_rng.randf_range(-50, 50), -10), _rng.randf_range(3, 6), TIMBER_DUST)
		_ram_beat = beat
	for projectile in _projectiles:
		projectile.age += delta
	_projectiles = _projectiles.filter(func(p: Projectile) -> bool: return p.age < p.delay + p.duration)
	for effect in _effects:
		effect.age += delta
	_effects = _effects.filter(func(e: Effect) -> bool: return e.age < e.delay + EFFECT_TIME)
	for puff in _dust:
		puff.age += delta
		puff.pos += puff.velocity * delta
	_dust = _dust.filter(func(d: Dust) -> bool: return d.age < DUST_LIFE)
	queue_redraw()


func _ramming() -> bool:
	var sim := siege()
	if sim == null or sim.finished or sim.time < BattleSimulator.CONTACT_TIME:
		return false
	for i in _views[BattleRecord.ATTACKER].size():
		if sim.role_of(i) == SiegeSimulator.Role.GATE and _views[BattleRecord.ATTACKER][i].unit.is_active():
			return true
	return false


func _move_figures(delta: float) -> void:
	if not _placed:
		for side_views in _views:
			for view: UnitView in side_views:
				_recount(view)
	var targets := _targets()
	for view: UnitView in targets:
		var spots: Array[Vector2] = targets[view]
		var standing := view.figures.filter(func(f: Figure) -> bool: return f.state == Figure.State.STAND)
		if _placed:
			for k in maxi(0, standing.size() - _figures_wanted(view)):
				_knock_off(standing.pop_back(), view)
		for k in mini(standing.size(), spots.size()):
			var figure: Figure = standing[k]
			figure.slot = spots[k]
			if not _placed:
				# The defenders come up onto the wall while the gate shuts.
				var rising := _scene == Scene.INTRO and view.battle_side == BattleRecord.DEFENDER
				figure.pos = spots[k] + (Vector2(0, 120.0) if rising else Vector2.ZERO)
			var speed := RUN_SPEED if view.unit.broken or (_charging_in() and view.battle_side == BattleRecord.ATTACKER) else WALK_SPEED
			figure.pos = figure.pos.move_toward(figure.slot, (speed if delta > 0.0 else 0.0) * delta)
		_fly(view, delta)
	_placed = true


func _knock_off(figure: Figure, view: UnitView) -> void:
	figure.state = Figure.State.FLY
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	figure.velocity = Vector2(side * _rng.randf_range(60, 190), -_rng.randf_range(200, 330))
	figure.spin = side * _rng.randf_range(6, 12)
	if view.battle_side == BattleRecord.DEFENDER:
		figure.pos.y = minf(figure.pos.y, _walk())


func _fly(view: UnitView, delta: float) -> void:
	for figure in view.figures:
		if figure.state == Figure.State.FLY:
			figure.velocity.y += GRAVITY * delta
			figure.pos += figure.velocity * delta
			figure.rotation += figure.spin * delta
			if figure.pos.y > size.y + 40.0:
				figure.state = Figure.State.GONE


## The gate is open: a cheer, then everybody runs in; whoever is on the wall climbs down behind it.
func _rush(delta: float) -> void:
	for side_views in _views:
		for view: UnitView in side_views:
			_fly(view, delta)
	if _scene_time < CHEER_TIME:
		return
	var door := Vector2(size.x * 0.5, _foot() + 2.0)
	for view: UnitView in _views[BattleRecord.ATTACKER]:
		for figure in view.figures:
			if figure.state != Figure.State.STAND:
				continue
			if _is_up(figure):
				figure.pos.y += WALK_SPEED * delta
				if figure.pos.y > _walk() + BELOW:
					figure.state = Figure.State.GONE
				continue
			var goal := door if absf(figure.pos.x - door.x) < 60.0 else Vector2(door.x + signf(figure.pos.x - door.x) * 40.0, _foot() + 46.0)
			figure.pos = figure.pos.move_toward(goal, RUN_SPEED * 1.45 * delta)
			if figure.pos.distance_to(door) < 6.0:
				figure.state = Figure.State.GONE
	for view: UnitView in _views[BattleRecord.DEFENDER]:
		for figure in view.figures:
			if figure.state == Figure.State.STAND:
				figure.pos.y += WALK_SPEED * delta
				if figure.pos.y > _walk() + BELOW:
					figure.state = Figure.State.GONE


## Behind the battlements (drawn before the wall's face), not on a ladder.
func _is_up(figure: Figure) -> bool:
	return figure.pos.y <= _walk() + 1.0 or (_scene == Scene.RUSH and figure.slot.y <= _walk() + 1.0)


func _spawn_shots(event: Dictionary) -> void:
	var shooter: UnitView = _views[event.side][event.unit]
	shooter.last_volley = _clock
	var from := _figure_spots(shooter)
	var aims: Array[Vector2] = []
	for i: int in event.targets:
		aims.append_array(_figure_spots(_views[1 - int(event.side)][i]))
	if from.is_empty() or aims.is_empty():
		return
	for i in clampi(from.size() * 2, 3, 12):
		var start: Vector2 = from[i % from.size()] + Vector2(_rng.randf_range(-8, 8), -22.0)
		var land: Vector2 = aims[_rng.randi() % aims.size()] + Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-30, 4))
		if event.all_rows:
			if i % 2 == 0:
				var delay := _rng.randf_range(0.0, 0.3)
				# Half of the balls go for the gate.
				if i % 4 == 0:
					land = Vector2(size.x * 0.5 + _rng.randf_range(-40, 40), _foot() - _rng.randf_range(20, 100))
				_add_projectile(&"cannonball", start, land, delay, CANNONBALL_FLIGHT)
				var smoke := Effect.new()
				smoke.kind = &"smoke"
				smoke.pos = land + Vector2(0, 16)
				smoke.delay = delay + CANNONBALL_FLIGHT
				_effects.append(smoke)
				_puff(start, Vector2(0, -30), 9.0, GUN_SMOKE)
		elif event.type == &"gun_volley":
			_puff(start, (land - start).normalized() * 40.0, _rng.randf_range(4, 7), GUN_SMOKE)
			_add_projectile(&"bullet", start, land, _rng.randf_range(0.0, 0.15), 0.22)
		else:
			_add_projectile(&"arrow", start, land, _rng.randf_range(0.0, 0.3), 0.42)


func _figure_spots(view: UnitView) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for figure in view.figures:
		if figure.state == Figure.State.STAND:
			result.append(figure.pos)
	return result


# --- Drawing --------------------------------------------------------------------------------------

func _draw() -> void:
	if _simulator == null or not _laid_out:
		return
	var style: StringName = _simulator.record.siege.style
	_draw_sky_and_land(style)
	_draw_army(true)
	_draw_wall(style)
	_draw_ladders()
	_draw_gate(style)
	if _scene == Scene.INTRO and _simulator.record.siege.sally:
		_draw_sally()
	_draw_army(false)
	for projectile in _projectiles:
		_draw_projectile(projectile)
	for effect in _effects:
		_draw_effect(effect)
	for puff in _dust:
		draw_circle(puff.pos, puff.radius * (1.0 + puff.age * 1.5), Color(puff.color, 0.55 * (1.0 - puff.age / DUST_LIFE)))
	if _scene == Scene.ASSAULT:
		_draw_gate_health()
	_draw_weather()


func _draw_sky_and_land(style: StringName) -> void:
	var foot := _foot()
	var grey := GREY_SKY_SHARE if _simulator.record.weather in GREY_WEATHERS else 0.0
	for i in 6:
		draw_rect(Rect2(0, foot * i / 6.0, size.x, foot / 6.0 + 1.0), SKY_TOP_COLOR.lerp(SKY_HORIZON_COLOR, i / 5.0).lerp(GREY_SKY, grey))
	var cloud := GameArt.battle(&"cloud")
	for i in 3:
		_draw_scaled(cloud, Vector2(fposmod(i * size.x / 3.0 + _clock * CLOUD_SPEED * (1 + i * 0.3), size.x + 120.0) - 100.0,
				_wall_top() * (0.05 + i * 0.12)), BACKDROP_SCALE)
	_draw_street(style, _wall_top() + 60.0)
	# Hazy, so the men on the wall stand out.
	draw_rect(Rect2(0, 0, size.x, _wall_top() + 60.0), Color(SKY_HORIZON_COLOR, 0.45))
	var ground := GameArt.battle(&"ground")
	draw_set_transform(Vector2(0, foot - 6.0), 0.0, Vector2.ONE * GROUND_SCALE)
	draw_texture_rect(ground, Rect2(0, 0, size.x / GROUND_SCALE + 1, (size.y - foot) / GROUND_SCALE + 6), true)
	draw_set_transform(Vector2.ZERO)
	if _simulator.record.weather == BattleField.Weather.SNOW:
		draw_rect(Rect2(0, foot - 6.0, size.x, size.y - foot + 6.0), SNOW_GROUND)
	# The road to the gate.
	var floor_tile := GameArt.siege(style, &"floor")
	var width := PASSAGE.x * BACKDROP_SCALE + 20.0
	draw_set_transform(Vector2(size.x * 0.5 - width * 0.5, foot - 6.0), 0.0, Vector2.ONE * GROUND_SCALE)
	draw_texture_rect(floor_tile, Rect2(0, 0, width / GROUND_SCALE, (size.y - foot) / GROUND_SCALE + 6), true)
	draw_set_transform(Vector2.ZERO)


func _draw_wall(style: StringName) -> void:
	var wall := GameArt.siege(style, &"wall")
	draw_set_transform(Vector2(size.x * 0.5 - ceilf(size.x * 0.5 / (wall.get_size().x * BACKDROP_SCALE)) * wall.get_size().x * BACKDROP_SCALE, _wall_top()),
			0.0, Vector2.ONE * BACKDROP_SCALE)
	draw_texture_rect(wall, Rect2(0, 0, ceilf(size.x / (wall.get_size().x * BACKDROP_SCALE) + 1.0) * wall.get_size().x, wall.get_size().y), true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, _foot(), size.x, 7), Color(0, 0, 0, 0.18))
	# Whose each place on the wall is: a banner over it.
	var sim := siege()
	if sim == null:
		return
	for slot in sim.slots.size():
		var x := slot_x(slot, sim.slots.size())
		var ours := sim.taken[slot]
		if not ours and sim.slots[slot] < 0:
			continue
		var top := Vector2(x, _wall_top() - 66.0)
		draw_line(Vector2(x, _wall_top() - 34.0), top, Color(0.25, 0.17, 0.1), 3.0)
		_draw_pennant(top, 1.0, _simulator.record.sides[BattleRecord.ATTACKER if ours else BattleRecord.DEFENDER].color,
				sin(_clock * 4.0 + x) * 2.5, false)


func _draw_ladders() -> void:
	var sim := siege()
	if sim == null or _scene == Scene.INTRO:
		return
	var ladder := GameArt.siege_tool(&"ladder")
	var extent := ladder.get_size() * BACKDROP_SCALE
	# Once raised a ladder stays where it is, whatever becomes of its squad.
	for at: Vector2i in _ladders:
		var x := slot_x(at.x, sim.slots.size()) + at.y * _reach()
		draw_texture_rect(ladder, Rect2(Vector2(x - extent.x * 0.5, _foot() + 12.0 - extent.y), extent), false)


func _draw_gate(style: StringName) -> void:
	var gate := GameArt.siege(style, &"gate")
	var extent := gate.get_size() * BACKDROP_SCALE
	var foot := _foot()
	draw_texture_rect(gate, Rect2(Vector2(size.x * 0.5 - extent.x * 0.5, foot - extent.y), extent), false)
	if _smashed:
		return
	var door := GameArt.siege(style, &"door")
	var stage := 0
	if siege() != null and _scene != Scene.INTRO:
		stage = clampi(int((1.0 - siege().gate_share()) * 3.0), 0, 2)
	var leaf := LEAF * BACKDROP_SCALE
	var width := leaf.x * (1.0 - _open * 0.86)
	var jolt := 0.0
	if _scene == Scene.ASSAULT and _ramming() and fposmod(_clock / RAM_TIME, 1.0) < 0.12:
		jolt = 2.0
	var region := Rect2(Vector2(stage * LEAF.x, 0), LEAF)
	var top := foot - leaf.y - jolt
	draw_texture_rect_region(door, Rect2(size.x * 0.5 - leaf.x, top, width, leaf.y), region)
	# The right leaf is the left one mirrored.
	draw_set_transform(Vector2(size.x * 0.5 + leaf.x, top), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(door, Rect2(0, 0, width, leaf.y), region)
	draw_set_transform(Vector2.ZERO)


func _draw_gate_health() -> void:
	var at := Vector2(size.x * 0.5 - BAR_SIZE.x * 0.5, _foot() - LEAF.y * BACKDROP_SCALE - 24.0)
	draw_rect(Rect2(at - Vector2(2, 2), BAR_SIZE + Vector2(4, 4)), Color(0.13, 0.09, 0.06, 0.9))
	var share := siege().gate_share()
	draw_rect(Rect2(at, Vector2(BAR_SIZE.x * share, BAR_SIZE.y)), Color(0.9, 0.3, 0.2).lerp(Color(0.95, 0.75, 0.3), share))


## Defenders streaming out of the open gate.
func _draw_sally() -> void:
	var side := _simulator.record.sides[BattleRecord.DEFENDER]
	if side.units.is_empty():
		return
	var tints := GameArt.unit_tints(side.color)
	for i in range(SALLY_FIGURES - 1, -1, -1):
		var out := _scene_time - 0.95 - i * 0.1
		if out < 0.0:
			continue
		var lane := (float((i * 5) % 7) - 3.0) / 3.0
		var at := Vector2(size.x * 0.5 + lane * minf(1.0, out * 1.4) * 170.0, _foot() + 4.0 + out * 150.0)
		var unit := side.units[i % side.units.size()]
		var sprite := unit.data.get_sprite_id()
		_draw_sprite(sprite, at, 0.0, 1.0 if lane >= 0.0 else -1.0, &"walk", _frame(&"walk", i * 0.7, sprite), 0.0, tints)


## Everyone behind the battlements (`up`), or everyone in front of the wall, the ones farther down later.
func _draw_army(up: bool) -> void:
	var sim := siege()
	if sim == null:
		return
	var figures: Array = []
	for s in 2:
		for i in _views[s].size():
			var view: UnitView = _views[s][i]
			for figure in view.figures:
				var behind: bool = s == BattleRecord.DEFENDER or (figure.state == Figure.State.STAND and _is_up(figure) and not view.unit.broken)
				if figure.state == Figure.State.FLY:
					behind = false
				if figure.state != Figure.State.GONE and behind == up:
					figures.append([figure, view, i])
	if not up:
		figures.sort_custom(func(a: Array, b: Array) -> bool: return a[0].pos.y < b[0].pos.y)
	var ram_drawn := up or not _ramming()
	for entry in figures:
		if not ram_drawn and entry[0].pos.y > _foot() + 50.0:
			ram_drawn = true
			_draw_ram()
		_draw_figure(sim, entry[0], entry[1], entry[2])
	if not ram_drawn:
		_draw_ram()


func _draw_ram() -> void:
	var ram := GameArt.siege_tool(&"ram")
	var extent := ram.get_size() * BACKDROP_SCALE * 0.8
	# Slowly back, fast forward.
	var beat := fposmod(_clock / RAM_TIME, 1.0)
	var back := beat / 0.8 if beat < 0.8 else (1.0 - beat) / 0.2
	draw_texture_rect(ram, Rect2(Vector2(size.x * 0.5 - extent.x * 0.5, _foot() - 22.0 + back * 26.0), extent), false)


func _draw_figure(sim: SiegeSimulator, figure: Figure, view: UnitView, index: int) -> void:
	var side := _simulator.record.sides[view.battle_side]
	var leader := view.unit.is_general_guard and view.figures[0] == figure
	var sprite := GameArt.officer_sprite(GENERAL_KIND, side.general_look, side.general_weapon, side.general_stars) if leader \
			else view.unit.data.get_sprite_id()
	var tints := GameArt.unit_tints(_clothes_color(view), side.general_look if leader else null)
	if figure.state == Figure.State.FLY:
		_draw_sprite(sprite, figure.pos, figure.rotation, 1.0, &"fall", 0, 0.25, tints)
		return
	var moving := figure.pos.distance_to(figure.slot) > 2.0
	var facing := 1.0 if figure.pos.x < size.x * 0.5 else -1.0
	var state := &"walk" if moving else &"stand"
	var frame := -1
	var foot := figure.pos
	if view.battle_side == BattleRecord.DEFENDER:
		var slot := sim.slot_of_defender(index)
		facing = -facing
		if slot >= 0 and sim._assigned(slot) > 0 and not sim._fighters_at(slot).is_empty():
			facing = -1.0 if figure.pos.x < slot_x(slot, sim.slots.size()) else 1.0
			state = &"attack"
	elif view.unit.broken:
		facing = _facing_out(figure.pos.x)
		state = &"walk"
	else:
		var role := sim.role_of(index)
		if sim.post.has(index):
			var x := slot_x(sim.post[index], sim.slots.size())
			if sim.climbed[index] < 1.0:
				state = &"walk"
				facing = -_ladder_side(sim, index)
			else:
				facing = 1.0 if figure.pos.x < x else -1.0
				if not moving and sim.slots[sim.post[index]] >= 0:
					state = &"attack"
		elif role == SiegeSimulator.Role.GATE and _ramming() and not moving:
			state = &"walk"
			foot.y += 5.0 * sin(_clock / RAM_TIME * TAU)
	if _clock - view.last_volley < SHOT_POSE_TIME and _clock >= view.last_volley:
		state = &"attack"
		frame = 1 + mini(2, int((_clock - view.last_volley) / SHOT_POSE_TIME * 3.0))
	if _scene == Scene.RUSH and view.battle_side == BattleRecord.ATTACKER:
		state = &"cheer" if _scene_time < CHEER_TIME else &"charge"
	elif sim.finished and sim.record.winner == view.battle_side:
		state = &"cheer"
	if frame < 0:
		frame = _frame(state, figure.phase, sprite)
	if not _is_up(figure) and figure.pos.y > _foot():
		SoldierFx.draw_shadow(self, foot, SPRITE_SCALE * GameArt.figure_size(sprite).x * 0.8)
	if leader:
		GameArt.draw_aura(self, sprite, foot, SPRITE_SCALE, side.general_stars, _clock)
	_draw_sprite(sprite, foot, 0.0, facing, state, frame, 0.35 if view.unit.broken else 0.0, tints)
	if state == &"attack" and frame >= 0 and _is_up(figure) and _clock - view.last_volley >= SHOT_POSE_TIME:
		SoldierFx.draw_blow(self, SoldierFx.blow_of(view.unit.data), foot, facing, SPRITE_SCALE, _clock * STATE_FPS[&"attack"] + figure.phase,
				SoldierFx.reach_of(view.unit.data))

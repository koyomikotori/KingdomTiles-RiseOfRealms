class_name ExpeditionView
extends Control
## Replays one expedition stage side-on (GDD §15 M14i, after Dungeon Village): the team marches
## left to right, one figure per unit in columns of LANES abreast (the general alone up front, then
## cavalry, melee, ranged, the advisor behind); each ambush comes in from the right, the two lines clash, and a unit that breaks or dies
## (from the BattleRecord's events and snapshots) is thrown off the screen. Battles follow each other
## without a break. Presentation only: the battles were already fought (Expedition.run_stage).

signal finished
## The challenger stands before the team (setup_standoff).
signal met

const SPRITE_SCALE := 3.0
## Room each figure takes in the line: foot soldiers, riders, the mounted general.
const SLOT_GAP := 58.0
const RIDER_GAP := 78.0
const GENERAL_GAP := 100.0
## Units abreast in a column, the depth between them, how far each nearer lane steps back (an
## echelon, so the back lanes show), and which lane each one of a column takes (the middle first).
const LANES := 3
const LANE_GAP := 46.0
const LANE_STAGGER := 14.0
const LANE_FILL: Array[int] = [1, 0, 2]
## Space between the two front figures while fighting, and before the clash.
const CLASH_GAP := 34.0
const MARCH_GAP := 140.0
const MARCH_TIME := 1.8
const APPROACH_TIME := 1.2
const MIN_FIGHT_TIME := 2.5
const MAX_FIGHT_TIME := 6.0
## Battle seconds per replay second while fighting.
const FIGHT_PACE := 6.0
const AFTER_TIME := 0.9
## After a duel, long enough to read who won.
const DUEL_AFTER_TIME := 2.0
const END_TIME := 1.6
## How far (pixels) the line gives way to the stronger side.
const MAX_PUSH := 70.0
const FLY_TIME := 1.3
const FLY_SPEED := Vector2(320, -560)
const GRAVITY := 1100.0
const SPIN := 9.0
const MARCH_SPEED := 160.0
const ANIM_FPS := 6.0
const CLASH_INTERVAL := 0.3
const BAR_SIZE := Vector2(34, 4)
const BAR_BACK := Color(0, 0, 0, 0.45)
const BAR_TEAM := Color(0.45, 0.85, 0.45)
const BAR_ENEMY := Color(0.95, 0.45, 0.35)
## Inside a dungeon (M23c).
const DUNGEON_SCALE := 3.0
const TORCH_STEP := 340.0
const TORCH_FRAMES := 4
const CAVE_DARK := Color("14111b")
const DEEP_SHADE := Color(0.62, 0.55, 0.72)
const TORCH_LIGHT := Color("f2a040")
const EMBER_LIGHT := Color("e0452a")
const BANNER_COLOR := Color(1.0, 0.88, 0.45)
## A duel's fight phase: both riders sway together and lunge in and out (replay seconds).
const DUEL_SWAY := 90.0
const DUEL_SWAY_SPEED := 1.2
const DUEL_GAP_MID := 2.6
const DUEL_GAP_SWING := 1.2
const DUEL_LUNGE_SPEED := 3.0

## One phase of the replay ("standoff" is held until the challenge is answered): {"kind": &"march" | &"standoff" | &"approach" | &"fight" | &"after" | &"end",
## "battle": int, "start": float, "length": float}.
var _phases: Array[Dictionary] = []
var _battles: Array[BattleRecord] = []
var _clock := 0.0
## How far the line has been pushed toward the enemy (< 0: toward us).
var _push := 0.0
var _speed := 1.0
var _scroll := 0.0
var _done := false
## Seconds since the standoff began: everyone keeps breathing.
var _idle := 0.0
var _next_clash := 0.0
## When each unit of each battle leaves the fight, in battle seconds: _out[b][side][i] (INF = never).
var _out: Array = []
## A dungeon floor (M23c): other banners.
var dungeon := false
## How far down that floor is: 0 the first … 1 the last (darker, then an ember glow).
var depth := 0.0
var _stage_text := ""
var _scroll_news: DecreeScroll
## No sounds and no banners (the main menu's backdrop, MenuBackdrop).
var quiet := false


func setup(battles: Array[BattleRecord], stage_text: String) -> void:
	_battles = battles
	_stage_text = stage_text
	var at := 0.0
	for b in battles.size():
		var record := battles[b]
		for kind: StringName in [&"march", &"approach", &"fight", &"after"]:
			var length := MARCH_TIME if kind == &"march" else APPROACH_TIME if kind == &"approach" else AFTER_TIME
			if kind == &"after" and is_duel(record):
				length = DUEL_AFTER_TIME
			if kind == &"fight":
				length = clampf(record.duration / FIGHT_PACE, MIN_FIGHT_TIME, MAX_FIGHT_TIME)
			_phases.append({"kind": kind, "battle": b, "start": at, "length": length})
			at += length
		_out.append(_out_times(record))
	_phases.append({"kind": &"end", "battle": battles.size() - 1, "start": at, "length": END_TIME})
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A general bars the way (Expedition.standoff): the team marches, the challenger rides in, `met` is
## emitted and both wait. Nobody fights.
func setup_standoff(record: BattleRecord, stage_text: String) -> void:
	setup([record], stage_text)
	_phases = _phases.slice(0, 2)
	_phases.append({"kind": &"standoff", "battle": 0, "start": MARCH_TIME + APPROACH_TIME, "length": 0.01})


func set_speed(speed: float) -> void:
	_speed = speed


func skip() -> void:
	_clock = total_time()


func total_time() -> float:
	return _phases.back().start + _phases.back().length if not _phases.is_empty() else 0.0


func _process(delta: float) -> void:
	if _phases.is_empty():
		return
	var before := _clock
	_clock = minf(total_time(), _clock + delta * _speed)
	var phase := _phase_at(_clock)
	if phase.kind == &"march" or (phase.kind == &"approach"):
		_scroll += delta * _speed * MARCH_SPEED * (1.0 if phase.kind == &"march" else 0.4)
	if phase.kind == &"fight" and not quiet:
		if _phase_at(before).kind != &"fight":
			Sfx.play(&"charge")
		if _clock >= _next_clash:
			_next_clash = _clock + CLASH_INTERVAL
			Sfx.play([&"clash_1", &"clash_2", &"clash_3"].pick_random(), -8.0)
	if phase.kind == &"end" and _phase_at(before).kind != &"end" and not quiet:
		var won: bool = _battles.back().winner == BattleRecord.ATTACKER
		Sfx.play(&"complete" if won else &"error")
		_show_scroll(_stage_text, ("SẠCH BÓNG CƯỚP" if dungeon else "VƯỢT ẢI") if won else "THẤT BẠI",
				&"success" if won else &"failure", 0.0)
	if phase.kind == &"after" and _phase_at(before).kind != &"after" and is_duel(_battles[phase.battle]) and not quiet:
		var duel := _battles[phase.battle]
		_show_scroll("Đấu tay đôi", duel_word(duel), &"success" if duel.winner == BattleRecord.ATTACKER else &"failure",
				(DUEL_AFTER_TIME - DecreeScroll.SEAL_AT - DecreeScroll.ROLL_TIME) / _speed)
	_update_push(phase, delta * _speed)
	queue_redraw()
	if phase.kind == &"standoff":
		_idle += delta
	if _clock >= total_time() and not _done:
		_done = true
		if phase.kind == &"standoff":
			met.emit()
			return
		finished.emit()


## Takes the place of the one still open.
func _show_scroll(title: String, word: String, seal: StringName, hold: float) -> void:
	if is_instance_valid(_scroll_news):
		_scroll_news.queue_free()
	_scroll_news = DecreeScroll.new()
	_scroll_news.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scroll_news)
	_scroll_news.setup(title, word, seal, hold)


## The side with more of its soldiers left pushes the other back while they fight (BattleView does the same).
func _update_push(phase: Dictionary, delta: float) -> void:
	if phase.kind == &"march" or phase.kind == &"approach":
		_push = 0.0
	elif phase.kind == &"fight" and not is_duel(_battles[phase.battle]):
		var record := _battles[phase.battle]
		var time := _battle_time(phase.battle, _clock)
		var left: Array[float] = [0.0, 0.0]
		for side in 2:
			for i in record.sides[side].units.size():
				left[side] += _soldiers_at(record, side, i, time)
		var edge := (left[BattleRecord.ATTACKER] - left[BattleRecord.DEFENDER]) / maxf(1.0, left[0] + left[1])
		_push = move_toward(_push, clampf(edge * 1.6, -1.0, 1.0) * MAX_PUSH, SoldierFx.push_speed(_clock) * delta)


func _phase_at(time: float) -> Dictionary:
	for phase in _phases:
		if time < phase.start + phase.length:
			return phase
	return _phases.back()


## Battle seconds shown at replay time `time` within battle `b` (0 before its fight, its whole
## length after).
func _battle_time(b: int, time: float) -> float:
	for phase in _phases:
		if phase.battle != b or phase.kind != &"fight":
			continue
		var t := clampf((time - phase.start) / phase.length, 0.0, 1.0)
		return t * _battles[b].duration
	return 0.0


func _out_times(record: BattleRecord) -> Array:
	var result := []
	for s in 2:
		var times := []
		times.resize(record.sides[s].units.size())
		times.fill(INF)
		result.append(times)
	for event in record.events:
		if event.type == &"broken" and event.unit >= 0 and event.unit < result[event.side].size():
			result[event.side][event.unit] = minf(result[event.side][event.unit], event.time)
	for snapshot in record.snapshots:
		for s in 2:
			var soldiers: Array = snapshot.soldiers[s]
			for i in soldiers.size():
				if soldiers[i] <= 0:
					result[s][i] = minf(result[s][i], snapshot.time)
	# The beaten side's last units run at the very end.
	var loser := record.loser()
	for i in result[loser].size():
		result[loser][i] = minf(result[loser][i], record.duration)
	return result


func _soldiers_at(record: BattleRecord, side: int, unit: int, time: float) -> float:
	var alive: float = record.sides[side].units[unit].start_soldiers
	for snapshot in record.snapshots:
		if snapshot.time > time:
			break
		var soldiers: Array = snapshot.soldiers[side]
		if unit < soldiers.size():
			alive = soldiers[unit]
	return alive


# --- Drawing ------------------------------------------------------------------------------

func _draw() -> void:
	if _phases.is_empty():
		return
	var phase := _phase_at(_clock)
	var b: int = phase.battle
	var record := _battles[b]
	var battle_time := _battle_time(b, _clock)
	_draw_backdrop(record)
	var ground := size.y * 0.78
	var front := size.x * 0.5 + _push
	# The team's slots, front first.
	var team := record.sides[BattleRecord.ATTACKER]
	var formation := _formation(team)
	var gap := CLASH_GAP if phase.kind == &"fight" or phase.kind == &"after" else MARCH_GAP
	if phase.kind == &"fight" and is_duel(record):
		# The two generals ride back and forth, closing in to strike and pulling apart (M16e).
		front += sin(_clock * DUEL_SWAY_SPEED) * DUEL_SWAY
		gap = CLASH_GAP * (DUEL_GAP_MID + DUEL_GAP_SWING * sin(_clock * DUEL_LUNGE_SPEED))
	if team.advisor_name != "":
		_draw_officer(&"advisor", team, Vector2(front - gap - formation.length - SLOT_GAP * 0.5, ground), 1.0, &"stand")
	for spot: Array in formation.spots:
		_draw_unit(record, BattleRecord.ATTACKER, spot[0], Vector2(front - gap - spot[1].x, ground + spot[1].y), 1.0,
				phase, battle_time)
	# The ambush: walking in from the right during the approach.
	if phase.kind != &"march":
		var enter := 1.0
		if phase.kind == &"approach":
			enter = clampf((_clock - phase.start) / phase.length, 0.0, 1.0)
		var enemy_front := front + gap + (1.0 - enter) * size.x * 0.6
		for spot: Array in _formation(record.sides[BattleRecord.DEFENDER]).spots:
			_draw_unit(record, BattleRecord.DEFENDER, spot[0], Vector2(enemy_front + spot[1].x, ground + spot[1].y), -1.0,
					phase, battle_time)
	WeatherDraw.draw(self, Rect2(Vector2.ZERO, size), record.weather, _clock, battle_time, size.y * 0.55, -1.0)
	if not quiet:
		_draw_banner(phase)


## A duel of two generals (Expedition, M16e): one guard unit a side.
static func is_duel(record: BattleRecord) -> bool:
	for side in record.sides:
		if side.units.size() != 1 or not side.units[0].is_general_guard:
			return false
	return true


## Who won the duel, in capitals.
static func duel_word(record: BattleRecord) -> String:
	return "%s THẮNG" % record.sides[record.winner].general_name.to_upper()


func _slot_width(unit: BattleSide.Unit) -> float:
	if unit.is_general_guard:
		return GENERAL_GAP
	return RIDER_GAP if unit.data.is_cavalry else SLOT_GAP


## Where each unit of `side` stands: {"spots": [[unit index, Vector2(distance behind the front, depth)]]
## sorted back lane first (the drawing order), "length": the line's length}. The general stands
## alone up front; the rest, in marching order, in columns of LANES abreast.
func _formation(side: BattleSide) -> Dictionary:
	var order := _team_order(side)
	var spots: Array = []
	var x := 0.0
	var start := 0
	while start < order.size():
		var count := 1 if side.units[order[start]].is_general_guard else mini(LANES, order.size() - start)
		var width := 0.0
		for k in count:
			width = maxf(width, _slot_width(side.units[order[start + k]]))
		for k in count:
			var lane: int = LANE_FILL[k] - 1
			spots.append([order[start + k], Vector2(x + width * 0.5 + lane * LANE_STAGGER, lane * LANE_GAP)])
		x += width + (LANE_STAGGER if count > 1 else 0.0)
		start += count
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)
	return {"spots": spots, "length": x}


## Unit indexes in marching order: the general's guard and cavalry, then melee, then ranged.
func _team_order(side: BattleSide) -> Array[int]:
	var order: Array[int] = []
	for i in side.units.size():
		order.append(i)
	var rank := func(unit: BattleSide.Unit) -> int:
		if unit.is_general_guard:
			return 0
		if unit.data.is_cavalry:
			return 1
		return 3 if unit.data.is_ranged() else 2
	order.sort_custom(func(a: int, b: int) -> bool: return rank.call(side.units[a]) < rank.call(side.units[b]))
	return order


func _draw_unit(record: BattleRecord, side: int, i: int, foot: Vector2, facing: float, phase: Dictionary,
		battle_time: float) -> void:
	var unit := record.sides[side].units[i]
	var out: float = _out[phase.battle][side][i]
	var state: StringName = &"walk" if phase.kind in [&"march", &"approach"] else &"stand"
	if phase.kind == &"fight":
		state = &"attack"
	elif phase.kind in [&"after", &"end"]:
		state = &"cheer" if record.winner == side else &"stand"
	var rotation := 0.0
	if battle_time >= out and phase.kind in [&"fight", &"after", &"end"]:
		# Thrown off the screen: up and away, spinning, gone after FLY_TIME.
		var flown := (_clock - _replay_time(phase.battle, out))
		if flown > FLY_TIME:
			return
		var away := -facing
		foot += Vector2(away * FLY_SPEED.x * flown, FLY_SPEED.y * flown + 0.5 * GRAVITY * flown * flown)
		rotation = away * SPIN * flown
		state = &"fall"
	var beat := (_clock + _idle) * ANIM_FPS + i * 0.37
	var frame := GameArt.anim_frame(unit.data.get_sprite_id(), beat)
	if state != &"fall":
		SoldierFx.draw_shadow(self, foot, SPRITE_SCALE * 15.0 * (2.0 if unit.is_general_guard else 1.0))
	var color := record.sides[side].color
	if unit.is_general_guard:
		_draw_officer(&"general", record.sides[side], foot, facing, state, rotation)
	else:
		var at := foot + Vector2(facing * SoldierFx.step(beat) * SPRITE_SCALE if state == &"attack" else 0.0, 0.0)
		GameArt.draw_unit(self, unit.data.get_sprite_id(), at, rotation, Vector2(facing * SPRITE_SCALE, SPRITE_SCALE),
				state, frame, GameArt.unit_tints(color))
		if state == &"attack":
			SoldierFx.draw_blow(self, SoldierFx.blow_of(unit.data), at, facing, SPRITE_SCALE, beat,
					SoldierFx.reach_of(unit.data))
	if state != &"fall":
		var share := _soldiers_at(record, side, i, battle_time) / maxf(1.0, unit.start_soldiers)
		var bar := Rect2(foot + Vector2(-BAR_SIZE.x * 0.5, 6), BAR_SIZE)
		draw_rect(bar, BAR_BACK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), bar.size.y)),
				BAR_TEAM if side == BattleRecord.ATTACKER else BAR_ENEMY)


## Replay time at which battle `b` reaches `battle_time` seconds.
func _replay_time(b: int, battle_time: float) -> float:
	for phase in _phases:
		if phase.battle == b and phase.kind == &"fight":
			return phase.start + phase.length * clampf(battle_time / maxf(0.01, _battles[b].duration), 0.0, 1.0)
	return 0.0


func _draw_officer(kind: StringName, side: BattleSide, foot: Vector2, facing: float, state: StringName,
		rotation: float = 0.0) -> void:
	var look := side.general_look if kind == &"general" else side.advisor_look
	var stars := side.general_stars if kind == &"general" else side.advisor_stars
	var sprite := GameArt.officer_sprite(kind, look, side.general_weapon if kind == &"general" else &"", stars)
	var frame := GameArt.anim_frame(sprite, _clock * ANIM_FPS)
	var glowing := state != &"fall"
	if glowing:
		GameArt.draw_aura(self, sprite, foot, SPRITE_SCALE, stars, _clock)
	GameArt.draw_unit(self, sprite, foot, rotation, Vector2(facing * SPRITE_SCALE, SPRITE_SCALE), state, frame,
			GameArt.unit_tints(side.color, look))
	if glowing:
		GameArt.draw_aura_sparks(self, sprite, foot, SPRITE_SCALE, stars, _clock)


func _draw_backdrop(record: BattleRecord) -> void:
	if dungeon:
		_draw_dungeon()
		return
	var horizon := size.y * 0.55
	var bands := 6
	var grey := BattleView.GREY_SKY_SHARE if record.weather in [BattleField.Weather.RAIN, BattleField.Weather.FOG,
			BattleField.Weather.SNOW] else 0.0
	for i in bands:
		var color := BattleView.SKY_TOP_COLOR.lerp(BattleView.SKY_HORIZON_COLOR, float(i) / (bands - 1)).lerp(
				BattleView.GREY_SKY, grey)
		draw_rect(Rect2(0, horizon * i / bands, size.x, horizon / bands + 1), color)
	var cloud := GameArt.battle(&"cloud")
	if cloud != null:
		for i in 3:
			var x := fposmod(i * size.x / 3.0 - _scroll * 0.1 + _clock * 4.0, size.x + 160.0) - 120.0
			_draw_scaled(cloud, Vector2(x, horizon * (0.12 + i * 0.13)), BattleView.BACKDROP_SCALE)
	var mountains := GameArt.battle(&"mountains")
	if mountains != null:
		var scale := BattleView.BACKDROP_SCALE
		var width := mountains.get_size().x * scale
		var shift := fposmod(_scroll * 0.25, width)
		draw_set_transform(Vector2(-shift, horizon - mountains.get_size().y * scale), 0.0, Vector2.ONE * scale)
		draw_texture_rect(mountains, Rect2(0, 0, (size.x + width) / scale + 1, mountains.get_size().y), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var forest := record.terrain == BattleField.Terrain.FOREST
	var ground := GameArt.battle(&"ground_forest" if forest else &"ground")
	if ground != null:
		var scale := BattleView.GROUND_SCALE
		var width := ground.get_size().x * scale
		var shift := fposmod(_scroll, width)
		draw_set_transform(Vector2(-shift, horizon), 0.0, Vector2.ONE * scale)
		draw_texture_rect(ground, Rect2(0, 0, (size.x + width) / scale + 1, (size.y - horizon) / scale + 1), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_rect(Rect2(0, horizon, size.x, size.y - horizon), BattleView.GROUND_COLOR)
	# M21b: the stage's ground and weather.
	if record.terrain == BattleField.Terrain.HILL:
		draw_rect(Rect2(0, horizon, size.x, size.y - horizon), BattleView.HILL_TINT)
	if record.weather == BattleField.Weather.SNOW:
		draw_rect(Rect2(0, horizon, size.x, size.y - horizon), BattleView.SNOW_GROUND)
	if forest:
		_draw_tree_line(horizon)


## The inside of a dungeon (M23c): stone wall, torches with their light, pillars, hanging rocks.
func _draw_dungeon() -> void:
	var horizon := size.y * 0.55
	var shade := Color.WHITE.lerp(DEEP_SHADE, depth)
	draw_rect(Rect2(Vector2.ZERO, size), CAVE_DARK)
	var wall := GameArt.battle(&"dungeon_wall")
	var ground := GameArt.battle(&"dungeon_ground")
	var ceiling := GameArt.battle(&"dungeon_ceiling")
	var pillar := GameArt.battle(&"dungeon_pillar")
	var torch := GameArt.battle(&"dungeon_torch")
	if wall == null or ground == null or ceiling == null or pillar == null or torch == null:
		return
	_tile_row(wall, Rect2(0, 0, size.x, horizon), 0.6, shade)
	_tile_row(ground, Rect2(0, horizon, size.x, size.y - horizon), 1.0, shade)
	draw_rect(Rect2(0, horizon, size.x, 5), CAVE_DARK)
	# Wall and torches move together, slower than the ground.
	var shift := fposmod(_scroll * 0.6, TORCH_STEP)
	var first := floori(_scroll * 0.6 / TORCH_STEP)
	var flame := Vector2(torch.get_size().x / TORCH_FRAMES, torch.get_size().y)
	for i in ceili(size.x / TORCH_STEP) + 2:
		var x := i * TORCH_STEP - shift
		var at := Vector2(x, horizon * 0.52)
		var flicker := 1.0 + 0.06 * sin(_clock * 9.0 + (first + i) * 2.0)
		for ring in 7:
			draw_circle(at, (40.0 + ring * 24.0) * flicker, Color(EMBER_LIGHT if depth >= 1.0 else TORCH_LIGHT, 0.045))
		var frame := posmod(int(_clock * 8.0) + first + i, TORCH_FRAMES)
		draw_texture_rect_region(torch, Rect2(at - flame * Vector2(0.5, 0.4) * DUNGEON_SCALE, flame * DUNGEON_SCALE),
				Rect2(Vector2(frame * flame.x, 0), flame))
		var post := Vector2(pillar.get_size().x * DUNGEON_SCALE, horizon + 14.0)
		draw_texture_rect(pillar, Rect2(Vector2(x + TORCH_STEP * 0.5 - post.x * 0.5, 0), post), false, shade)
	_tile_row(ceiling, Rect2(0, 0, size.x, ceiling.get_size().y * DUNGEON_SCALE), 0.8, shade)
	if depth >= 1.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(EMBER_LIGHT, 0.08 + 0.02 * sin(_clock * 2.0)))


## `texture` repeated over `area`, scrolling at `pace` of the march.
func _tile_row(texture: Texture2D, area: Rect2, pace: float, tint: Color) -> void:
	var shift := fposmod(_scroll * pace, texture.get_size().x * DUNGEON_SCALE)
	draw_set_transform(area.position - Vector2(shift, 0), 0.0, Vector2.ONE * DUNGEON_SCALE)
	draw_texture_rect(texture, Rect2(0, 0, (area.size.x + shift) / DUNGEON_SCALE, area.size.y / DUNGEON_SCALE), true, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Trees along the horizon, scrolling with the march (forest stages).
func _draw_tree_line(horizon: float) -> void:
	var pine := GameArt.battle(&"pine")
	var broadleaf := GameArt.battle(&"broadleaf")
	if pine == null or broadleaf == null:
		return
	var step := BattleView.TREE_STEP
	var shift := fposmod(_scroll * 0.5, step * 3.0)
	var first := floori(_scroll * 0.5 / (step * 3.0)) * 3
	for i in ceili(size.x / step) + 4:
		var index := first + i
		var tree := pine if (index * 7) % 3 != 0 else broadleaf
		var scale := BattleView.BACKDROP_SCALE * (0.9 + float(posmod(index * 13, 5)) * 0.06)
		var tree_size := tree.get_size() * scale
		_draw_scaled(tree, Vector2(i * step - shift - tree_size.x * 0.5, horizon - tree_size.y + 18 + posmod(index, 2) * 6), scale)


func _draw_scaled(texture: Texture2D, at: Vector2, scale: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * scale)
	draw_texture(texture, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## "Trận 2/3" while fighting; the stage's name at the start and its result at the end.
func _draw_banner(phase: Dictionary) -> void:
	var font := get_theme_default_font()
	var text := ""
	if phase.battle == 0 and phase.kind == &"march":
		text = _stage_text
	elif phase.kind == &"approach":
		var record := _battles[phase.battle]
		var boss := record.sides[BattleRecord.DEFENDER].general_name
		var duels := 1 if is_duel(_battles[0]) else 0
		if is_duel(record):
			text = "Tướng nổi loạn %s thách đấu!" % boss
		elif boss != "":
			text = ("Thủ lĩnh %s!" if dungeon else "Tướng nổi loạn %s!") % boss
		else:
			text = ("Đợt %d/%d" if dungeon else "Phục kích! (%d/%d)") % [phase.battle + 1 - duels, _battles.size() - duels]
	if text.is_empty():
		return
	var font_size := 40
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
	var at := Vector2((size.x - width) * 0.5, size.y * 0.22)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, Color(0.2, 0.1, 0.05))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, BANNER_COLOR)

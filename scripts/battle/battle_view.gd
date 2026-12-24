class_name BattleView
extends Control
## Draws a battle as it happens (GDD §7.5): back-row units in the side zones, melee units in the
## middle field, the charge at contact, gun and arrow volleys, figures knocked away as soldiers
## fall and broken units fleeing, the winners cheering. Pixel art from GameArt (GDD §13, M12b):
## animated sprite sheets with the clothes tinted in each side's color, a sky / mountains / field
## backdrop with the kingdom's walls (defending) or the enemy camp (attacking), stratagem effects.
## Read-only: it looks at the BattleSide units the simulator updates and never changes them.

## One figure on the field stands for this many soldiers (was 4: big late-game armies lagged;
## a full 20-man squad is now 3 figures).
const SOLDIERS_PER_FIGURE := 7
## A unit never shows more figures than this: the bigger squads of big AI armies (Wars.add_squads)
## let each figure stand for more soldiers instead.
const MAX_FIGURES := 10
## Width share of each side zone (18% of the screen out of the 80% this control covers).
const SIDE_ZONE_SHARE := 18.0 / 80.0
## Sprites (16×16, the bodyguard 24×20) are drawn ×3; spacing is in screen pixels.
const SPRITE_SCALE := 3.0
const FIGURE_SPACING := Vector2(30, 34)
const FIGURES_PER_ROW := 5
## Pixels per battle-second when units walk or charge.
const MOVE_SPEED := 200.0
## M20c: riders sent round the enemy go faster, along the bottom of the field.
const FLANK_SPEED := 420.0
const FLANK_LANE_SPEED := 160.0
## Melee units start running this many battle-seconds before contact.
const CHARGE_LEAD := 1.2
## Distance between the clash line and each unit's front figure.
const CLASH_GAP := 22.0
## Two generals fighting each other keep this far apart, so their horses do not overlap.
const GUARD_DUEL_GAP := 92.0
## Before the charge, the front row stands this much further forward than the row behind it.
const FRONT_ROW_LEAD := 110.0
## Before the charge nobody stands closer to the middle of the field than this, so the armies (and
## the generals ahead of them) face each other across open ground.
const HOME_GAP := 80.0
## How far each further rank stands behind the one in front.
const RANK_GAP := 110.0
const GRAVITY := 900.0
## A soldier knocked off the field leaves a puff of dust every so many pixels.
const TRAIL_STEP := 34.0
## Arrows left standing in the ground (GDD §51d).
const STUCK_TIME := 4.0
const MAX_STUCK := 60
## The winning line pushes the other back this far at most; the seconds that count as momentum.
const MAX_PUSH := 120.0
const MOMENTUM_TIME := 4.0
const PUSH_DUST_EVERY := 9.0
const TRAIL_COLOR := Color(1.0, 0.98, 0.9)
const GUN_SMOKE := Color(0.86, 0.86, 0.83)
## Charges (M21a, GDD §47a): dust kicked up while running in (DUST_EVERY battle-seconds per unit,
## cavalry also leave wind streaks), a shock ring and a burst of dust where the charge lands, a
## floating "Xung kích! −N" (or "Bị chặn!" against charge-resistant units), and the figures that
## fall to it thrown KNOCKBACK times further for KNOCKBACK_TIME.
const DUST_EVERY := 0.12
const DUST_LIFE := 0.7
const DUST_COLOR := Color(0.78, 0.68, 0.5)
const STREAK_COLOR := Color(1.0, 1.0, 1.0, 0.55)
const RING_LIFE := 0.45
const RING_RADIUS := 46.0
const BURST_PUFFS := 7
const FLOAT_LIFE := 1.3
const FLOAT_RISE := 40.0
const FLOAT_SIZE := 18
const CHARGE_TEXT_COLOR := Color(1.0, 0.86, 0.3)
const BLOCKED_TEXT_COLOR := Color(0.78, 0.86, 1.0)
const KNOCKBACK := 1.9
const KNOCKBACK_TIME := 0.8
## Pixels per battle-second when a figure steps forward to fill a gap in its unit.
const STEP_UP_SPEED := 60.0
## Pixels per battle-second when a unit shifts lanes to close a gap left by a fallen unit.
const LANE_SPEED := 70.0
## Screen-left side, screen-right side.
const SIDE_COLORS: Array[Color] = [Color(0.4, 0.6, 1.0), Color(0.95, 0.4, 0.35)]
## How far ahead of the front row the commander's guard stands.
const GENERAL_LEAD := 45.0
## The commander rides freely: lanes per battle-second while switching to an enemy's lane, and
## how close (in lanes' height) an enemy must be to count as straight ahead.
const GUARD_LANE_SPEED := 180.0
const GUARD_AHEAD_RANGE := 50.0
## The strategist stands behind their army and raises the fan this long after a stratagem.
const ADVISOR_CAST_TIME := 1.4
## How far units lent by another clan lean toward that clan's banner color.
const ALLY_COLOR_WEIGHT := 0.55
const SKY_TOP_COLOR := Color(0.45, 0.68, 0.9)
const SKY_HORIZON_COLOR := Color(0.82, 0.91, 0.97)
const GROUND_COLOR := Color(0.47, 0.76, 0.35)
## M21b terrain and weather (BattleField). Grey skies for rain, fog and snow; snow lies on the field.
const GREY_SKY := Color(0.62, 0.66, 0.7)
const GREY_SKY_SHARE := 0.6
## The weathers under a grey sky.
const GREY_WEATHERS: Array[int] = [BattleField.Weather.RAIN, BattleField.Weather.FOG, BattleField.Weather.SNOW]
const SNOW_GROUND := Color(0.95, 0.97, 1.0, 0.68)
## Forest: a line of trees along the horizon (TREE_STEP apart) and a few at the bottom edge.
const TREE_STEP := 54.0
const FRONT_TREES := 5
## Hill: the defender's half rises (lighter), with a ridge on the horizon behind them.
const HILL_TINT := Color(0.85, 1.0, 0.6, 0.22)
const HILL_RIDGE := Color(0.5, 0.72, 0.36)
const HILL_RIDGE_HEIGHT := 70.0
const HILL_SLOPE := 120.0
const RIDGE_PIXEL := 6.0
const ZONE_LINE_COLOR := Color(1, 1, 1, 0.12)
const BULLET_COLOR := Color(1.0, 0.9, 0.5)
const ARROW_COLOR := Color(0.85, 0.75, 0.55)
const CANNONBALL_COLOR := Color(0.18, 0.17, 0.17)
## Artillery balls fly this long (battle-seconds), this high above the straight line.
const CANNONBALL_FLIGHT := 0.7
const CANNONBALL_ARC := 90.0
## Backdrop pieces are pixel art drawn ×3 (mountains, clouds, town, camp) and ×2 (field).
const BACKDROP_SCALE := 3.0
const GROUND_SCALE := 2.0
const CLOUD_SPEED := 6.0
## Animation speed per sprite state, in frames per second.
const STATE_FPS: Dictionary[StringName, float] = {&"stand": 2.0, &"walk": 7.0, &"attack": 4.0, &"fall": 1.0,
		&"cheer": 3.0, &"charge": 9.0}
## Archers keep drawing their bows this long after a volley.
const SHOT_POSE_TIME := 0.8
const EFFECT_TIME := 1.6
const EFFECT_SCALE := 3.0
## Officer sprite kinds (GameArt.officer_sprite picks the variant from the officer's look): the
## commander rides at the head of the bodyguard, the strategist stands behind the army.
## A duel (M16e, Generals.duel_side): the two generals alone, riding back and forth together
## (DUEL_SWAY px each way, up and down by DUEL_LANE_SWAY) while closing in and pulling apart
## (half the gap swings between (DUEL_GAP_MID ± DUEL_GAP_SWING) × CLASH_GAP); they strike when
## close (DUEL_STRIKE_GAP). Speeds in radians per battle second.
const DUEL_SWAY := 160.0
const DUEL_SWAY_SPEED := 0.5
const DUEL_LANE_SWAY := 60.0
const DUEL_LANE_SPEED := 0.7
const DUEL_GAP_MID := 4.2
const DUEL_GAP_SWING := 2.1
const DUEL_LUNGE_SPEED := 1.6
const DUEL_STRIKE_GAP := 2.8
const DUEL_MOVE_SPEED := 320.0
## M22c (GDD §48c). Screen shake: pixels for a cannon, a cavalry charge and a fallen general, dying
## down over SHAKE_TIME real seconds.
const SHAKE_CANNON := 5.0
const SHAKE_CHARGE := 4.0
const SHAKE_FALL := 8.0
const SHAKE_TIME := 0.35
## Flags dropped by broken units fall over in this long, and stay on the ground.
const FLAG_FALL_TIME := 0.5
const FLAG_HEIGHT := 18.0
const ELITE_GOLD := Color(1.0, 0.82, 0.25)
const GENERAL_KIND: StringName = &"general"
const ADVISOR_KIND: StringName = &"advisor"


class Figure:
	extends RefCounted
	enum State { STAND, FLY, FLEE, GONE }
	## Current place in the unit's block, moving toward `slot`.
	var offset: Vector2
	## Place the figure is walking to (figures step forward as the ones in front fall).
	var slot: Vector2
	var state := State.STAND
	## Absolute position while flying or fleeing.
	var pos: Vector2
	var velocity: Vector2
	var rotation := 0.0
	var spin := 0.0
	var phase: float
	## Pixels flown since the last puff of the trail.
	var trail := 0.0


class UnitView:
	extends RefCounted
	var unit: BattleSide.Unit
	var battle_side: int
	## 0 = drawn on the left, 1 = on the right.
	var screen_side: int
	var lane_y := 0.0
	## Lane the unit is moving to; changes when units in the same group break or are wiped out.
	var lane_target := 0.0
	var pos := Vector2.ZERO
	var figures: Array[Figure] = []
	## Battle time of the unit's last gun or arrow volley (for the shooting pose).
	var last_volley := -100.0
	## The commander's bodyguard only: the enemy unit it rides at (null before the charge).
	var guard_target: UnitView
	## Charges (M21a): battle time of the next dust puff while running in, and until when figures
	## falling from this unit are thrown further (hit by a charge).
	var next_dust := 0.0
	var knocked_until := -1.0


## A short-lived stratagem effect (fire, smoke, sparkle) over a unit.
class Effect:
	extends RefCounted
	var kind: StringName
	var pos: Vector2
	var age := 0.0
	var delay := 0.0


## A puff of dust or a wind streak (M21a): drawn as a fading circle or line.
class Dust:
	extends RefCounted
	var pos: Vector2
	var velocity: Vector2
	var radius := 4.0
	var age := 0.0
	var streak := false
	var color := DUST_COLOR


## A charge's shock ring, or a floating text over the field (M21a).
class Burst:
	extends RefCounted
	var pos: Vector2
	var radius := RING_RADIUS
	var age := 0.0
	var text := ""
	var color := Color.WHITE


class Projectile:
	extends RefCounted
	var kind: StringName  # &"bullet", &"arrow", &"cannonball" (lobbed, M13)
	var from: Vector2
	var to: Vector2
	## Battle-seconds before it appears, then how long it flies.
	var delay := 0.0
	var duration := 0.3
	var age := 0.0
	## Stays in the ground where it comes down.
	var sticks := false


var _simulator: BattleSimulator
var _left_side := BattleRecord.DEFENDER
var _views: Array = [[], []]  # per battle side: Array[UnitView]
var _projectiles: Array[Projectile] = []
var _effects: Array[Effect] = []
var _dust: Array[Dust] = []
var _rings: Array[Burst] = []
var _texts: Array[Burst] = []
## Flags lying on the field: {"pos", "color", "facing", "age"} (M22c).
var _fallen_flags: Array[Dictionary] = []
## {"pos", "angle", "age"}
var _stuck: Array[Dictionary] = []
## How far the line has been pushed from the middle of the field (pixels, > 0 to the right).
var line_shift := 0.0
## Ground gained since the last puff of dust.
var _pushed := 0.0
## Per screen side: (battle time, soldiers left) over the last MOMENTUM_TIME seconds.
var _recent: Array[Array] = [[], []]
var _shake := 0.0
var _shake_left := 0.0
## The battle is over and the losers have been sent running.
var _ended := false
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
## Lanes depend on this control's size, which is only known once it is laid out.
var _laid_out := false
## Per battle side: battle time of the advisor's last stratagem (for the casting pose).
var _advisor_cast: Array[float] = [-100.0, -100.0]


## `left_side` is the battle side (BattleRecord.ATTACKER / DEFENDER) drawn on the left.
func setup(simulator: BattleSimulator, left_side: int) -> void:
	_simulator = simulator
	_left_side = left_side
	_rng.seed = 1
	# The field and mountains are tiled textures.
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for s in 2:
		var side := simulator.record.sides[s]
		for unit in side.units:
			var view := UnitView.new()
			view.unit = unit
			view.battle_side = s
			view.screen_side = 0 if s == left_side else 1
			for k in (1 if _is_duelist(unit) else ceili(float(unit.start_soldiers) / per_figure(unit))):
				var figure := Figure.new()
				figure.offset = _figure_offset(k, view.screen_side)
				figure.slot = figure.offset
				figure.phase = _rng.randf() * TAU
				view.figures.append(figure)
			_views[s].append(view)
	resized.connect(_layout)


## Advances animations by `battle_delta` battle-seconds (0 while paused) and spawns effects for
## the simulator events that just happened.
func update_view(battle_delta: float, new_events: Array[Dictionary]) -> void:
	if not _laid_out:
		_layout()
	_clock += battle_delta
	_update_line(battle_delta)
	for event in new_events:
		_spawn_effects(event)
		_shake_for(event)
	if _simulator.finished and not _ended:
		_ended = true
		_rout_losers()
	for flag in _fallen_flags:
		flag.age += battle_delta
	for s in 2:
		for view: UnitView in _views[s]:
			if view.unit.is_general_guard:
				_update_guard_target(view)
	for s in 2:
		_assign_lanes()
		for view: UnitView in _views[s]:
			_move_unit(view, battle_delta)
			_update_figures(view, battle_delta)
	for projectile in _projectiles:
		projectile.age += battle_delta
		if projectile.sticks and projectile.age >= projectile.delay + projectile.duration and _stuck.size() < MAX_STUCK:
			_stuck.append({"pos": projectile.to, "angle": (projectile.to - projectile.from).angle(), "age": 0.0})
	for arrow in _stuck:
		arrow.age += battle_delta
	_stuck = _stuck.filter(func(a: Dictionary) -> bool: return a.age < STUCK_TIME)
	_projectiles = _projectiles.filter(func(p: Projectile) -> bool: return p.age < p.delay + p.duration)
	for effect in _effects:
		effect.age += battle_delta
	_effects = _effects.filter(func(e: Effect) -> bool: return e.age < e.delay + EFFECT_TIME)
	_update_charges(battle_delta)
	queue_redraw()


## After a skip: jump every unit to its final place and drop pending effects.
func snap_to_end() -> void:
	_projectiles.clear()
	_stuck.clear()
	_dust.clear()
	_rings.clear()
	_texts.clear()
	for s in 2:
		for view: UnitView in _views[s]:
			view.pos.x = _target_x(view)
			view.lane_y = view.lane_target
			view.pos.y = view.lane_y
			var standing := view.figures.filter(func(f: Figure) -> bool: return f.state == Figure.State.STAND)
			var fallen := maxi(0, standing.size() - _figures_wanted(view))
			for i in standing.size():
				var figure: Figure = standing[i]
				if i < fallen:
					figure.state = Figure.State.GONE
				else:
					figure.slot = _figure_offset(i - fallen, view.screen_side)
					figure.offset = figure.slot
			if view.unit.broken:
				for figure in view.figures:
					if figure.state == Figure.State.STAND:
						figure.state = Figure.State.GONE
	queue_redraw()


# --- Shake, flags and the end (M22c) --------------------------------------------------------

func _shake_for(event: Dictionary) -> void:
	match event.type:
		&"gun_volley":
			if event.get("all_rows", false):
				shake(SHAKE_CANNON)
		&"charge":
			var unit: BattleSide.Unit = _simulator.record.sides[event.side].units[event.unit]
			if unit.data.is_cavalry or unit.is_flanking():
				shake(SHAKE_CHARGE)
		&"general_fallen":
			shake(SHAKE_FALL)


func shake(amount: float) -> void:
	if GameSettings.screen_shake():
		_shake = maxf(_shake if _shake_left > 0.0 else 0.0, amount)
		_shake_left = SHAKE_TIME


## How far the view is shaken right now; the battle screen moves the view by it.
func shake_offset(real_delta: float) -> Vector2:
	_shake_left = maxf(0.0, _shake_left - real_delta)
	if _shake_left <= 0.0:
		return Vector2.ZERO
	var strength := _shake * _shake_left / SHAKE_TIME
	return Vector2(sin(_shake_left * 95.0), cos(_shake_left * 75.0)) * strength


## Whoever of the losing side still stands (a retreat, the time running out) drops everything too.
func _rout_losers() -> void:
	for view: UnitView in _views[1 - _simulator.record.winner]:
		_flee(view)


## Every figure still standing runs for its own edge, the unit's flag left behind.
func _flee(view: UnitView) -> void:
	var back := -_facing(view.screen_side)
	var dropped := false
	for figure in view.figures:
		if figure.state != Figure.State.STAND:
			continue
		figure.state = Figure.State.FLEE
		figure.pos = view.pos + figure.offset
		figure.velocity = Vector2(back * _rng.randf_range(160, 220), 0)
		if not dropped and not _is_duelist(view.unit):
			dropped = true
			_fallen_flags.append({"pos": figure.pos, "color": _clothes_color(view), "facing": -back, "age": 0.0})


func _draw_fallen_flags() -> void:
	for flag in _fallen_flags:
		var t := minf(1.0, flag.age / FLAG_FALL_TIME)
		draw_set_transform(flag.pos, float(flag.facing) * PI * 0.47 * t * t, Vector2.ONE)
		draw_line(Vector2.ZERO, Vector2(0, -46), Color(0.25, 0.17, 0.1), 3.0)
		_draw_pennant(Vector2(0, -46), float(flag.facing), flag.color, 0.0, false)
	draw_set_transform(Vector2.ZERO)


## A flag flying from `top` of its pole, waving by `wave` pixels; with a gold border for elites.
func _draw_pennant(top: Vector2, facing: float, color: Color, wave: float, elite: bool) -> void:
	var length := (26.0 if elite else 20.0) * facing
	var flag := PackedVector2Array([top, top + Vector2(length * 0.5, wave), top + Vector2(length, -wave),
			top + Vector2(length * (0.72 if elite else 1.0), 7.0 - wave * 0.5), top + Vector2(length, 14.0 - wave),
			top + Vector2(length * 0.5, 14.0 + wave), top + Vector2(0, 14.0)])
	draw_colored_polygon(flag, color)
	flag.append(flag[0])
	draw_polyline(flag, ELITE_GOLD if elite else Color(0.17, 0.11, 0.07), 2.5 if elite else 1.0)
	if elite:
		draw_circle(top + Vector2(0, -2), 3.0, ELITE_GOLD)


## The unit's own flag: gold-bordered for elite squads all battle long, and raised by every unit of
## the winners at the end.
func _draw_unit_flag(view: UnitView, facing: float, cheering: bool) -> void:
	var elite := is_elite(view.unit)
	if not (elite or cheering) or view.unit.is_general_guard or _is_duelist(view.unit):
		return
	for figure in view.figures:
		if figure.state != Figure.State.STAND:
			continue
		var foot := view.pos + figure.offset
		var raise := absf(sin(_clock * 6.0 + figure.phase)) * 8.0 if cheering else 0.0
		var top := Vector2(foot.x - 3.0 * SPRITE_SCALE * facing, foot.y - 18.0 * SPRITE_SCALE - FLAG_HEIGHT - raise)
		draw_line(Vector2(top.x, foot.y - 8.0 * SPRITE_SCALE - raise), top, Color(0.25, 0.17, 0.1), 2.5)
		_draw_pennant(top, facing, _clothes_color(view), sin(_clock * (7.0 if cheering else 4.0) + figure.phase) * 2.5, elite)
		return


static func is_elite(unit: BattleSide.Unit) -> bool:
	return unit.level >= Experience.ELITE_LEVEL


# --- Layout -------------------------------------------------------------------------------

func _zone_width() -> float:
	return size.x * SIDE_ZONE_SHARE


func _ground_top() -> float:
	return size.y * 0.32


func _is_in_side_zone(unit: BattleSide.Unit) -> bool:
	return unit.shown_row() == UnitData.Row.BACK and not unit.is_flanking()


## The player rearranged the rows before the battle (M20c): everyone jumps to the new place.
func relayout() -> void:
	_layout()
	queue_redraw()


## Places every unit at its lane and current target. Runs again when the control is resized.
func _layout() -> void:
	if size.x <= 0.0:
		return
	_laid_out = true
	_assign_lanes()
	for s in 2:
		for view: UnitView in _views[s]:
			view.lane_y = view.lane_target
			view.pos = Vector2(_target_x(view), view.lane_y)


## Spreads each group (side zone / each field row) evenly over the ground band. Only units still
## fighting count, so the survivors close up when a unit breaks or is wiped out.
func _assign_lanes() -> void:
	var top := _ground_top() + 50.0
	var bottom := size.y - 30.0
	for s in 2:
		var groups := {}
		for view: UnitView in _views[s]:
			if not view.unit.is_active():
				continue
			if _is_duelist(view.unit):
				view.lane_target = (top + bottom) * 0.5 + (sin(_clock * DUEL_LANE_SPEED) * DUEL_LANE_SWAY if _duelling() else 0.0)
				continue
			# The commander's guard leads from the middle, then rides into its target's lane.
			if view.unit.is_general_guard:
				view.lane_target = view.guard_target.lane_y if view.guard_target != null else (top + bottom) * 0.5
				continue
			# Riders gone round: along the bottom, then among the enemy's rear (M20c).
			if view.unit.is_flanking():
				if _simulator.time < view.unit.flank_at:
					view.lane_target = bottom
					continue
			var key := -2 if view.unit.is_flanking() else (-1 if _is_in_side_zone(view.unit) else view.unit.shown_row())
			if not groups.has(key):
				groups[key] = []
			groups[key].append(view)
		for key in groups:
			var members: Array = groups[key]
			for i in members.size():
				members[i].lane_target = top + (i + 0.5) * (bottom - top) / members.size()


func _home_x(view: UnitView) -> float:
	var zone := _zone_width()
	var x: float
	# Duelists wait at the back (M16g), facing each other across the field, then ride in.
	if _is_in_side_zone(view.unit) or _is_duelist(view.unit):
		x = zone * 0.5 + FIGURE_SPACING.x * (FIGURES_PER_ROW - 1) * 0.5
	else:
		# The general's place is fixed first, HOME_GAP from the middle; the rows stand behind it.
		var front := minf(zone + FIGURES_PER_ROW * FIGURE_SPACING.x + FRONT_ROW_LEAD, size.x * 0.5 - HOME_GAP - GENERAL_LEAD)
		x = front if view.unit.shown_row() == UnitData.Row.FRONT else front - FRONT_ROW_LEAD
		if view.unit.is_general_guard:
			x = front + GENERAL_LEAD
	return x if view.screen_side == 0 else size.x - x


## Where the unit wants to stand right now: home before the charge, the clash line once melee
## starts (units behind the front line queue up behind it).
func _target_x(view: UnitView) -> float:
	if _simulator.time < BattleSimulator.CONTACT_TIME - CHARGE_LEAD:
		return _home_x(view)
	if _is_duelist(view.unit):
		var center := size.x * 0.5 + (sin(_clock * DUEL_SWAY_SPEED) * DUEL_SWAY if _duelling() else 0.0)
		return center - _facing(view.screen_side) * (_duel_gap() if _duelling() else CLASH_GAP)
	if view.unit.is_general_guard and view.guard_target != null:
		if view.guard_target.guard_target == view:
			return _middle() - _facing(view.screen_side) * GUARD_DUEL_GAP * 0.5
		var at := view.guard_target.pos.x - _facing(view.screen_side) * CLASH_GAP * 2.0
		# Still running in: wait for the enemy at the middle instead of riding into their army.
		if _simulator.time < BattleSimulator.CONTACT_TIME:
			at = minf(at, size.x * 0.5 - CLASH_GAP) if view.screen_side == 0 else maxf(at, size.x * 0.5 + CLASH_GAP)
		return at
	if view.unit.is_flanking():
		# Behind the enemy's rear, facing back at it.
		var rear_x := zone_x_of(1 - view.screen_side)
		return rear_x + _facing(view.screen_side) * CLASH_GAP * 3.0
	var side := _simulator.record.sides[view.battle_side]
	var rank := maxi(0, view.unit.shown_row() - maxi(0, side.front_row()))
	if view.unit.data.is_ranged() and rank > 0 and not view.unit.data.fights_in_melee_later():
		return _home_x(view)
	var offset := CLASH_GAP + rank * RANK_GAP
	if view.unit.is_general_guard:
		offset = maxf(0.0, offset - GENERAL_LEAD * 0.5)
	return _middle() - offset * _facing(view.screen_side)


## Where the two lines meet: the middle of the field, moved toward whoever is losing.
func _middle() -> float:
	return size.x * 0.5 + line_shift


## The melee pushes the weaker line back (GDD §51d, looks only): who has more fight left in the front row
## and who has lost fewer soldiers in the last MOMENTUM_TIME seconds, from -1 (the right side) to 1.
func advantage() -> float:
	var strength: Array[float] = [0.0, 0.0]
	var lost: Array[float] = [0.0, 0.0]
	for s in 2:
		var side := _simulator.record.sides[s]
		var front := side.front_row()
		var screen_side := 0 if s == _left_side else 1
		var alive := 0
		for unit in side.units:
			alive += unit.alive() if unit.is_active() else 0
			if unit.is_active() and not unit.is_flanking() and unit.row == front:
				strength[screen_side] += unit.alive() * clampf(unit.morale / maxf(1.0, unit.start_morale), 0.25, 1.25)
		_recent[screen_side].append(Vector2(_simulator.time, alive))
		while _recent[screen_side].size() > 1 and _simulator.time - _recent[screen_side][0].x > MOMENTUM_TIME:
			_recent[screen_side].pop_front()
		lost[screen_side] = maxf(0.0, _recent[screen_side][0].y - alive)
	var standing := (strength[0] - strength[1]) / maxf(1.0, strength[0] + strength[1])
	var momentum := (lost[1] - lost[0]) / maxf(6.0, lost[0] + lost[1])
	return clampf(standing * 1.2 + momentum * 0.5, -1.0, 1.0)


func _update_line(delta: float) -> void:
	if delta <= 0.0 or not _simulator.is_melee_started() or _simulator.finished:
		return
	var before := line_shift
	line_shift = move_toward(line_shift, advantage() * MAX_PUSH, SoldierFx.push_speed(_clock) * delta)
	_pushed += absf(line_shift - before)
	if _pushed < PUSH_DUST_EVERY:
		return
	_pushed = 0.0
	# The heels of the side giving ground plough up dust.
	var losing := 1 if line_shift > before else 0
	for view: UnitView in _views[_left_side if losing == 0 else 1 - _left_side]:
		if view.unit.is_active() and absf(view.pos.x - _middle()) < CLASH_GAP * 2.0:
			var back := -_facing(losing)
			_puff(view.pos + Vector2(back * _rng.randf_range(0, 60), _rng.randf_range(-16, 18)), Vector2(back * 26.0, -10.0),
					_rng.randf_range(3, 6))


## Where the side zone (the back row) of `screen_side` stands.
func zone_x_of(screen_side: int) -> float:
	var x := _zone_width() * 0.5 + FIGURE_SPACING.x * (FIGURES_PER_ROW - 1) * 0.5
	return x if screen_side == 0 else size.x - x


static func _is_duelist(unit: BattleSide.Unit) -> bool:
	return unit.data.unit_id == Generals.DUELIST_ID


## The duel is on: past the charge and not over.
func _duelling() -> bool:
	return _simulator.time >= BattleSimulator.CONTACT_TIME - CHARGE_LEAD and not _simulator.finished


## Half the distance between the two duelists right now.
func _duel_gap() -> float:
	return CLASH_GAP * (DUEL_GAP_MID + DUEL_GAP_SWING * sin(_clock * DUEL_LUNGE_SPEED))


## Left side faces right (+1), right side faces left (-1).
func _facing(screen_side: int) -> float:
	return 1.0 if screen_side == 0 else -1.0


## The unit's position is its front figure; the rest of the block stands behind it.
func _figure_offset(index: int, screen_side: int) -> Vector2:
	var column := index % FIGURES_PER_ROW
	var row := index / FIGURES_PER_ROW
	var back := -(column * FIGURE_SPACING.x + (row % 2) * FIGURE_SPACING.x * 0.5)
	return Vector2(back * _facing(screen_side), (row - 0.5) * FIGURE_SPACING.y)


# --- Animation ----------------------------------------------------------------------------

func _move_unit(view: UnitView, delta: float) -> void:
	var speed := DUEL_MOVE_SPEED if _is_duelist(view.unit) else (FLANK_SPEED if view.unit.is_flanking() else MOVE_SPEED)
	view.pos.x = move_toward(view.pos.x, _target_x(view), speed * delta)
	var lane_speed := GUARD_LANE_SPEED if view.unit.is_general_guard else (FLANK_LANE_SPEED if view.unit.is_flanking() else LANE_SPEED)
	view.lane_y = move_toward(view.lane_y, view.lane_target, lane_speed * delta)
	view.pos.y = view.lane_y


## The commander rides at the enemy straight ahead in its lane; with nobody there, at the enemy in
## the nearest other lane (side zones included). The target is kept until it breaks or dies.
func _update_guard_target(view: UnitView) -> void:
	if not view.unit.is_active() or _simulator.time < BattleSimulator.CONTACT_TIME - CHARGE_LEAD:
		view.guard_target = null
		return
	if view.guard_target != null and view.guard_target.unit.is_active():
		return
	view.guard_target = null
	var best_score := INF
	for enemy: UnitView in _views[1 - view.battle_side]:
		if not enemy.unit.is_active():
			continue
		var lane_gap := absf(enemy.lane_y - view.lane_y)
		var distance := absf(enemy.pos.x - view.pos.x)
		# Straight ahead wins; otherwise the closest lane, then the closest unit.
		var score := distance if lane_gap < GUARD_AHEAD_RANGE else 100000.0 + lane_gap * 10.0 + distance
		if score < best_score:
			best_score = score
			view.guard_target = enemy


func _figures_wanted(view: UnitView) -> int:
	if _is_duelist(view.unit):
		return 1 if view.unit.alive() > 0 else 0
	return ceili(float(view.unit.alive()) / per_figure(view.unit))


## Soldiers one figure of `unit` stands for: SOLDIERS_PER_FIGURE, more for a squad past MAX_FIGURES.
static func per_figure(unit: BattleSide.Unit) -> float:
	return maxf(SOLDIERS_PER_FIGURE, float(unit.start_soldiers) / MAX_FIGURES)


func _update_figures(view: UnitView, delta: float) -> void:
	var standing := view.figures.filter(func(f: Figure) -> bool: return f.state == Figure.State.STAND)
	var back := -_facing(view.screen_side)
	# Fallen soldiers: the front figures are knocked backwards out of the formation...
	var fallen := maxi(0, standing.size() - _figures_wanted(view))
	for i in fallen:
		var figure: Figure = standing[i]
		figure.state = Figure.State.FLY
		figure.pos = view.pos + figure.offset
		# Off the field, never lying on it: a crowded battle stays readable (the user's choice).
		figure.velocity = Vector2(back * _rng.randf_range(120, 220), -_rng.randf_range(220, 360))
		if _simulator.time < view.knocked_until:  # thrown by a charge (M21a)
			figure.velocity *= Vector2(KNOCKBACK, sqrt(KNOCKBACK))
		figure.spin = back * _rng.randf_range(6, 12)
		for side: float in [-1.0, 1.0]:
			_puff(figure.pos + Vector2(side * 8.0, -3.0), Vector2(side * 30.0, -14.0), _rng.randf_range(4, 6))
	# ...and the ones behind step forward into their places.
	for i in range(fallen, standing.size()):
		standing[i].slot = _figure_offset(i - fallen, view.screen_side)
	# Broken unit: everyone left runs for their own edge.
	if view.unit.broken:
		_flee(view)
	for figure in view.figures:
		match figure.state:
			Figure.State.STAND:
				figure.offset = figure.offset.move_toward(figure.slot, STEP_UP_SPEED * delta)
			Figure.State.FLY:
				figure.velocity.y += GRAVITY * delta
				figure.pos += figure.velocity * delta
				figure.rotation += figure.spin * delta
				figure.trail += figure.velocity.length() * delta
				if figure.trail >= TRAIL_STEP:
					figure.trail = 0.0
					_puff(figure.pos + Vector2(0, -20), Vector2.ZERO, _rng.randf_range(2, 4), TRAIL_COLOR)
				if figure.pos.y > size.y + 40 or figure.pos.x < -40 or figure.pos.x > size.x + 40:
					figure.state = Figure.State.GONE
			Figure.State.FLEE:
				figure.pos += figure.velocity * delta
				if figure.pos.x < -40 or figure.pos.x > size.x + 40:
					figure.state = Figure.State.GONE


func _spawn_effects(event: Dictionary) -> void:
	if event.type == &"stratagem":
		_spawn_stratagem(event)
		return
	if event.type == &"charge":
		_spawn_charge(event)
		return
	if event.type != &"gun_volley" and event.type != &"arrow_volley":
		return
	var shooter: UnitView = _views[event.side][event.unit]
	shooter.last_volley = _simulator.time
	var enemy_side := 1 - int(event.side)
	var targets: Array = []
	var front := _simulator.record.sides[enemy_side].front_row()
	for view: UnitView in _views[enemy_side]:
		if view.unit.is_active() and (event.type == &"arrow_volley" or event.get("all_rows", false) or int(view.unit.row) == front):
			targets.append(view)
	if targets.is_empty():
		return
	var count := clampi(_figures_wanted(shooter) * 2, 4, 16)
	for i in count:
		var target: UnitView = targets[_rng.randi() % targets.size()]
		var land := target.pos + Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-20, 20))
		var start := shooter.pos + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-15, 5))
		if event.get("all_rows", false):
			# Artillery: a few heavy balls lobbed over the lines, smoke where they land.
			if i % 3 == 0:
				var delay := _rng.randf_range(0.0, 0.3)
				_add_projectile(&"cannonball", start, land, delay, CANNONBALL_FLIGHT)
				var smoke := Effect.new()
				smoke.kind = &"smoke"
				smoke.pos = land
				smoke.delay = delay + CANNONBALL_FLIGHT
				_effects.append(smoke)
		elif event.type == &"gun_volley":
			_puff(start + Vector2(_facing(shooter.screen_side) * 44.0, -20.0), Vector2(_facing(shooter.screen_side) * 34.0, -16.0),
					_rng.randf_range(4, 7), GUN_SMOKE)
			_add_projectile(&"bullet", start, land, _rng.randf_range(0.0, 0.15), 0.22)
		else:
			# Up and out of the frame, then down onto the target from above.
			var apex := Vector2(start.x + _facing(shooter.screen_side) * _rng.randf_range(60, 140), -30)
			var delay := _rng.randf_range(0.0, 0.25)
			_add_projectile(&"arrow", start, apex, delay, 0.45)
			_add_projectile(&"arrow", Vector2(land.x - _facing(shooter.screen_side) * 60, -30), land, delay + 0.75, 0.4)
			_projectiles.back().sticks = i % 2 == 0


## Fire, smoke or sparkles over the stratagem's targets; arrow rain falls on the enemy.
func _spawn_stratagem(event: Dictionary) -> void:
	var side := _simulator.record.sides[event.side]
	var stratagem: StratagemData = null
	for candidate in side.stratagems:
		if candidate.stratagem_id == event.stratagem:
			stratagem = candidate
	if stratagem == null:
		return
	_advisor_cast[int(event.side)] = _simulator.time
	var target_side := 1 - int(event.side) if stratagem.targets_enemy() else int(event.side)
	var targets: Array[UnitView] = []
	for view: UnitView in _views[target_side]:
		if view.unit.is_active():
			targets.append(view)
	if stratagem.target == StratagemData.Target.ENEMY_LARGEST and not targets.is_empty():
		targets.sort_custom(func(a: UnitView, b: UnitView) -> bool: return a.unit.alive() > b.unit.alive())
		targets = [targets[0]]
	elif stratagem.target == StratagemData.Target.ENEMY_RANGED:
		targets = targets.filter(func(v: UnitView) -> bool: return v.unit.data.is_ranged())
	elif stratagem.target == StratagemData.Target.ENEMY_REAR:
		var rear := _simulator.record.sides[target_side].rear_row()
		targets = targets.filter(func(v: UnitView) -> bool: return v.unit.row == rear)
	elif stratagem.target == StratagemData.Target.OWN_FRONT:
		var front := _simulator.record.sides[target_side].front_row()
		targets = targets.filter(func(v: UnitView) -> bool: return v.unit.row == front)
	for view in targets:
		for i in 4:
			var spot := view.pos + Vector2(-_facing(view.screen_side) * _rng.randf_range(0, 80), _rng.randf_range(-30, 10))
			if stratagem.effect == &"arrows":
				_add_projectile(&"arrow", Vector2(spot.x - 60, -30), spot, _rng.randf_range(0.0, 0.5), 0.45)
			else:
				var effect := Effect.new()
				effect.kind = stratagem.effect
				effect.pos = spot
				effect.delay = _rng.randf_range(0.0, 0.4)
				_effects.append(effect)


# --- Charges (M21a) ----------------------------------------------------------------------------

## Where a charge lands: the ring, the dust burst, the floating text; the enemy units it hit throw
## their fallen figures further for a moment.
func _spawn_charge(event: Dictionary) -> void:
	var charger: UnitView = _views[event.side][event.unit]
	var facing := _facing(charger.screen_side)
	var spot := charger.pos + Vector2(facing * CLASH_GAP, -18.0)
	# Riders (and riders going round) make the big entrance; foot soldiers only kick up dust and a
	# small ring, so the moment the lines meet is not a wall of text.
	var big := charger.unit.data.is_cavalry or charger.unit.is_flanking()
	var ring := Burst.new()
	ring.pos = spot
	ring.radius = RING_RADIUS if big else RING_RADIUS * 0.5
	_rings.append(ring)
	for i in (BURST_PUFFS if big else 2):
		var puff := Dust.new()
		puff.pos = spot + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(0, 16))
		puff.velocity = Vector2(_rng.randf_range(-70, 70), -_rng.randf_range(20, 70))
		puff.radius = _rng.randf_range(5, 9)
		_dust.append(puff)
	var killed := int(event.get("killed", 0))
	if big or event.get("blocked", false):
		_charge_text(spot + Vector2(0, -40), killed, event.get("blocked", false))
	# The units it struck: the enemy's rear row for riders that went round, else its front row.
	var enemy_side := 1 - int(event.side)
	var enemy := _simulator.record.sides[enemy_side]
	var row := enemy.rear_row() if charger.unit.is_flanking() else enemy.front_row()
	for view: UnitView in _views[enemy_side]:
		if view.unit.is_active() and view.unit.row == row:
			view.knocked_until = _simulator.time + KNOCKBACK_TIME


func _charge_text(at: Vector2, killed: int, blocked: bool) -> void:
	var text := Burst.new()
	text.pos = at
	if blocked:
		text.text = "Bị chặn!" + (" −%d" % killed if killed > 0 else "")
		text.color = BLOCKED_TEXT_COLOR
	else:
		text.text = "Xung kích!" + (" −%d" % killed if killed > 0 else "")
		text.color = CHARGE_TEXT_COLOR
	_texts.append(text)


## Dust while units run in (and wind streaks behind riders), then everything ages and fades.
func _update_charges(delta: float) -> void:
	if delta > 0.0 and _simulator.time >= BattleSimulator.CONTACT_TIME - CHARGE_LEAD:
		for s in 2:
			for view: UnitView in _views[s]:
				if _is_charging(view) and _simulator.time >= view.next_dust:
					view.next_dust = _simulator.time + DUST_EVERY
					_kick_dust(view)
	for list in [_dust, _rings, _texts]:
		for item in list:
			item.age += delta
	for puff in _dust:
		puff.pos += puff.velocity * delta
	_dust = _dust.filter(func(d: Dust) -> bool: return d.age < DUST_LIFE)
	_rings = _rings.filter(func(r: Burst) -> bool: return r.age < RING_LIFE)
	_texts = _texts.filter(func(t: Burst) -> bool: return t.age < FLOAT_LIFE)


## Running forward at the other side once the lines close (the charge pose, _draw_unit).
func _is_charging(view: UnitView) -> bool:
	if not view.unit.is_active() or _is_duelist(view.unit):
		return false
	var target := _target_x(view)
	return absf(view.pos.x - target) >= 1.0 and (target - view.pos.x) * _facing(view.screen_side) > 0.0


func _puff(at: Vector2, velocity: Vector2, radius: float, color: Color = DUST_COLOR) -> void:
	var puff := Dust.new()
	puff.pos = at
	puff.velocity = velocity
	puff.radius = radius
	puff.color = color
	_dust.append(puff)


func _kick_dust(view: UnitView) -> void:
	var back := -_facing(view.screen_side)
	var standing := view.figures.filter(func(f: Figure) -> bool: return f.state == Figure.State.STAND)
	if standing.is_empty():
		return
	var figure: Figure = standing[_rng.randi() % standing.size()]
	var puff := Dust.new()
	puff.pos = view.pos + figure.offset + Vector2(back * 10.0, -2.0)
	puff.velocity = Vector2(back * _rng.randf_range(20, 50), -_rng.randf_range(10, 30))
	puff.radius = _rng.randf_range(3, 6)
	_dust.append(puff)
	if view.unit.data.is_cavalry:
		var streak := Dust.new()
		streak.streak = true
		streak.pos = view.pos + figure.offset + Vector2(back * 24.0, -36.0 + _rng.randf_range(-8, 8))
		streak.velocity = Vector2(back * 60.0, 0.0)
		_dust.append(streak)


func _draw_charges() -> void:
	for puff in _dust:
		var fade := 1.0 - puff.age / DUST_LIFE
		if puff.streak:
			var color := STREAK_COLOR
			color.a *= fade
			var length := 26.0 * fade
			draw_line(puff.pos, puff.pos + Vector2(signf(puff.velocity.x) * length, 0), color, 2.0)
		else:
			var color := puff.color
			color.a = 0.55 * fade
			draw_circle(puff.pos, puff.radius * (1.0 + puff.age * 1.5), color)
	for ring in _rings:
		var t := ring.age / RING_LIFE
		draw_arc(ring.pos, ring.radius * (0.3 + t), 0.0, TAU, 32, Color(1.0, 0.95, 0.8, 0.8 * (1.0 - t)), 3.0)
	var font := get_theme_default_font()
	for text in _texts:
		var t := text.age / FLOAT_LIFE
		var color := text.color
		color.a = clampf((1.0 - t) * 2.0, 0.0, 1.0)
		var width := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE).x
		var at := text.pos + Vector2(-width * 0.5, -FLOAT_RISE * t)
		draw_string_outline(font, at, text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE, 4,
				Color(0.15, 0.1, 0.05, color.a))
		draw_string(font, at, text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOAT_SIZE, color)


func _add_projectile(kind: StringName, from: Vector2, to: Vector2, delay: float, duration: float) -> void:
	var projectile := Projectile.new()
	projectile.kind = kind
	projectile.from = from
	projectile.to = to
	projectile.delay = delay
	projectile.duration = duration
	_projectiles.append(projectile)


# --- Drawing ------------------------------------------------------------------------------

func _draw() -> void:
	_draw_backdrop()
	var zone := _zone_width()
	for x in [zone, size.x - zone]:
		draw_line(Vector2(x, _ground_top()), Vector2(x, size.y), ZONE_LINE_COLOR, 2.0)
	if _simulator == null:
		return
	_draw_fallen_flags()
	_draw_on_the_ground()
	for s in 2:
		_draw_advisor(s)
	for s in 2:
		for view: UnitView in _views[s]:
			_draw_unit(view)
	for projectile in _projectiles:
		_draw_projectile(projectile)
	for effect in _effects:
		_draw_effect(effect)
	_draw_charges()
	if _simulator.record.terrain == BattleField.Terrain.FOREST:
		_draw_front_trees()
	_draw_weather()


## Sky, drifting clouds, far mountains and the field; the kingdom's walls behind the player when
## defending, the enemy's camp (in its colors) when attacking.
func _draw_backdrop() -> void:
	var horizon := _ground_top()
	var bands := 6
	var weather := _simulator.record.weather if _simulator != null else BattleField.Weather.SUNNY
	var terrain := _simulator.record.terrain if _simulator != null else BattleField.Terrain.PLAIN
	var before := _simulator.record.weather_before if _simulator != null else weather
	var turned := _weather_turned()
	var grey := GREY_SKY_SHARE * lerpf(float(before in GREY_WEATHERS), float(weather in GREY_WEATHERS), turned)
	for i in bands:
		var color := SKY_TOP_COLOR.lerp(SKY_HORIZON_COLOR, float(i) / (bands - 1)).lerp(GREY_SKY, grey)
		draw_rect(Rect2(0, horizon * i / bands, size.x, horizon / bands + 1), color)
	var cloud := GameArt.battle(&"cloud")
	if cloud != null:
		for i in 3:
			var x := fposmod(i * size.x / 3.0 + _clock * CLOUD_SPEED * (1 + i * 0.3), size.x + 120.0) - 100.0
			_draw_scaled(cloud, Vector2(x, horizon * (0.12 + i * 0.13)), BACKDROP_SCALE)
	var mountains := GameArt.battle(&"mountains")
	if mountains != null:
		var height := mountains.get_size().y * BACKDROP_SCALE
		draw_set_transform(Vector2(0, horizon - height), 0.0, Vector2.ONE * BACKDROP_SCALE)
		draw_texture_rect(mountains, Rect2(0, 0, size.x / BACKDROP_SCALE + 1, mountains.get_size().y), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if terrain == BattleField.Terrain.HILL:
		_draw_ridge(horizon)
	var ground := GameArt.battle(&"ground_forest" if terrain == BattleField.Terrain.FOREST else &"ground")
	if ground != null:
		draw_set_transform(Vector2(0, horizon), 0.0, Vector2.ONE * GROUND_SCALE)
		draw_texture_rect(ground, Rect2(0, 0, size.x / GROUND_SCALE + 1, (size.y - horizon) / GROUND_SCALE + 1), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_rect(Rect2(0, horizon, size.x, size.y - horizon), GROUND_COLOR)
	if terrain == BattleField.Terrain.HILL:
		_draw_slope(horizon)
	var snow := lerpf(float(before == BattleField.Weather.SNOW), float(weather == BattleField.Weather.SNOW), turned)
	if snow > 0.0:
		draw_rect(Rect2(0, horizon, size.x, size.y - horizon), Color(SNOW_GROUND, SNOW_GROUND.a * snow))
	if terrain == BattleField.Terrain.FOREST:
		_draw_tree_line(horizon)
	var defending := _left_side == BattleRecord.DEFENDER
	var piece := GameArt.battle(&"town" if defending else &"camp")
	if piece == null:
		return
	var piece_size := piece.get_size() * BACKDROP_SCALE
	var x := 8.0 if defending else size.x - piece_size.x - 8.0
	var at := Vector2(x, horizon - piece_size.y + 10)
	_draw_scaled(piece, at, BACKDROP_SCALE)
	if not defending:
		var team := GameArt.battle(&"camp_team")
		if team != null:
			_draw_scaled(team, at, BACKDROP_SCALE, _simulator.record.sides[1 - _left_side].color)


# --- Terrain and weather (M21b) -----------------------------------------------------------

## The screen side the defender stands on (0 left, 1 right).
func _defender_screen_side() -> int:
	return 0 if _left_side == BattleRecord.DEFENDER else 1


## A green ridge on the horizon behind the defender, in steps of RIDGE_PIXEL like the pixel art
## (snow-covered in snow).
func _draw_ridge(horizon: float) -> void:
	var left := _defender_screen_side() == 0
	var snow := _simulator.record.weather == BattleField.Weather.SNOW
	var fill := HILL_RIDGE.lerp(Color.WHITE, 0.6) if snow else HILL_RIDGE
	var rim := fill.lightened(0.2)
	var start := 0.0 if left else size.x * 0.4
	var width := size.x * 0.6
	var columns := ceili(width / RIDGE_PIXEL)
	for i in columns:
		var t := (i + 0.5) / columns
		var rise := sin(t * PI) * (1.0 - 0.2 * sin(t * 11.0))
		var height := snappedf(HILL_RIDGE_HEIGHT * rise, RIDGE_PIXEL)
		if height <= 0.0:
			continue
		var x := start + i * RIDGE_PIXEL
		draw_rect(Rect2(x, horizon - height, RIDGE_PIXEL, height), fill)
		draw_rect(Rect2(x, horizon - height, RIDGE_PIXEL, RIDGE_PIXEL), rim)


## The defender's half of the field lighter, fading in over HILL_SLOPE from the middle.
func _draw_slope(horizon: float) -> void:
	var middle := size.x * 0.5
	var left := _defender_screen_side() == 0
	var top := horizon
	var bottom := size.y
	var solid := Rect2(0, top, middle - HILL_SLOPE * 0.5, bottom - top) if left \
			else Rect2(middle + HILL_SLOPE * 0.5, top, size.x - middle - HILL_SLOPE * 0.5, bottom - top)
	draw_rect(solid, HILL_TINT)
	var steps := 8
	for i in steps:
		var share := float(i + 1) / (steps + 1)
		var width := HILL_SLOPE / steps
		var x := middle - HILL_SLOPE * 0.5 + i * width
		var color := HILL_TINT
		color.a *= (1.0 - share) if left else share
		draw_rect(Rect2(x, top, width + 1, bottom - top), color)


## Trees along the horizon (behind everyone), seeded so they stay put.
func _draw_tree_line(horizon: float) -> void:
	var pine := GameArt.battle(&"pine")
	var broadleaf := GameArt.battle(&"broadleaf")
	if pine == null or broadleaf == null:
		return
	var count := ceili(size.x / TREE_STEP) + 1
	var piece := GameArt.battle(&"town")
	var keep_clear := (piece.get_size().x * BACKDROP_SCALE + 8.0) if piece != null else 0.0
	var defending := _left_side == BattleRecord.DEFENDER
	for i in count:
		var tree_x := i * TREE_STEP
		if (defending and tree_x < keep_clear) or (not defending and tree_x > size.x - keep_clear):
			continue
		var tree := pine if (i * 7) % 3 != 0 else broadleaf
		var jitter := float((i * 37) % 17) - 8.0
		var scale := BACKDROP_SCALE * (0.9 + float((i * 13) % 5) * 0.06)
		var tree_size := tree.get_size() * scale
		_draw_scaled(tree, Vector2(tree_x + jitter - tree_size.x * 0.5, horizon - tree_size.y + 18 + (i % 2) * 6), scale)


## A few trees standing at the bottom edge, in front of the soldiers.
func _draw_front_trees() -> void:
	var pine := GameArt.battle(&"pine")
	if pine == null:
		return
	var scale := BACKDROP_SCALE * 1.2
	var tree_size := pine.get_size() * scale
	for i in FRONT_TREES:
		var x := size.x * (float(i) + 0.5) / FRONT_TREES + float((i * 53) % 41) - 20.0
		_draw_scaled(pine, Vector2(x - tree_size.x * 0.5, size.y - tree_size.y * 0.45), scale)


## Rain, snow, wind streaks and fog over everything, moving with battle time.
func _draw_weather() -> void:
	var away := 1.0 if _defender_screen_side() == 0 else -1.0
	var record := _simulator.record
	var area := Rect2(Vector2.ZERO, size)
	var turned := _weather_turned()
	if turned < 1.0:
		WeatherDraw.draw(self, area, record.weather_before, _clock, _simulator.time, _ground_top(), away, 1.0 - turned)
	WeatherDraw.draw(self, area, record.weather, _clock, _simulator.time - record.weather_since, _ground_top(), away, turned)


## How far the sky has gone from the weather before to the one now (M27c): 1 once it is there.
func _weather_turned() -> float:
	if _simulator == null or _simulator.record.weather == _simulator.record.weather_before:
		return 1.0
	return clampf((_simulator.time - _simulator.record.weather_since) / BattleField.CHANGE_FADE, 0.0, 1.0)


func _draw_scaled(texture: Texture2D, at: Vector2, scale: float, tint: Color = Color.WHITE) -> void:
	draw_texture_rect(texture, Rect2(at, texture.get_size() * scale), false, tint)


## Under everyone's feet: arrows standing in the ground.
func _draw_on_the_ground() -> void:
	var texture := GameArt.effect(&"arrow")
	for arrow in _stuck:
		draw_set_transform(arrow.pos, arrow.angle, Vector2.ONE * SPRITE_SCALE * 0.8)
		draw_texture(texture, -texture.get_size() * Vector2(0.8, 0.5), Color(1, 1, 1, clampf(STUCK_TIME - arrow.age, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)


func _draw_unit(view: UnitView) -> void:
	var facing := _facing(view.screen_side)
	var fighting := _simulator.is_melee_started() and absf(view.pos.x - _target_x(view)) < 1.0 \
			and not _is_in_side_zone(view.unit) and absf(view.lane_y - view.lane_target) < 2.0
	var running := absf(view.pos.x - _target_x(view)) >= 1.0
	# M21a: running forward once the lines close (or riding round) is a charge, drawn leaning in.
	var charging := running and _simulator.time >= BattleSimulator.CONTACT_TIME - CHARGE_LEAD and _is_charging(view)
	if _is_duelist(view.unit) and _duelling():
		# Riding all the time; striking whenever the two are close.
		fighting = _duel_gap() < CLASH_GAP * DUEL_STRIKE_GAP
		running = not fighting
	var shooting := _simulator.time - view.last_volley < SHOT_POSE_TIME
	var cheering := _simulator.finished and _simulator.record.winner == view.battle_side and view.unit.is_active()
	# The commander rides at the head of the bodyguard on their own horse, until they fall.
	var leader: Figure = null
	if view.unit.is_general_guard and not _simulator.record.sides[view.battle_side].general_fallen:
		for figure in view.figures:
			if figure.state == Figure.State.STAND:
				leader = figure
				break
	var base_id := view.unit.data.get_sprite_id()
	var side := _simulator.record.sides[view.battle_side]
	var leader_id := GameArt.officer_sprite(GENERAL_KIND, side.general_look, side.general_weapon, side.general_stars)
	var tints := GameArt.unit_tints(_clothes_color(view))
	var leader_tints := GameArt.unit_tints(_clothes_color(view), side.general_look)
	var blow := SoldierFx.blow_of(view.unit.data)
	for figure in view.figures:
		if figure.state == Figure.State.STAND or figure.state == Figure.State.FLEE:
			var at := view.pos + figure.offset if figure.state == Figure.State.STAND else figure.pos
			SoldierFx.draw_shadow(self, at, SPRITE_SCALE * GameArt.figure_size(leader_id if figure == leader else base_id).x * 0.8)
	for figure in view.figures:
		var sprite_id := leader_id if figure == leader else base_id
		var figure_tints := leader_tints if figure == leader else tints
		match figure.state:
			Figure.State.STAND:
				var state := &"stand"
				if cheering:
					state = &"cheer"
				elif charging:
					state = &"charge"
				elif running:
					state = &"walk"
				elif fighting or shooting:
					state = &"attack"
				var frame := _frame(state, figure.phase, sprite_id)
				var foot := view.pos + figure.offset
				if figure == leader:
					GameArt.draw_aura(self, sprite_id, foot, SPRITE_SCALE, side.general_stars, _clock)
				elif shooting and not fighting and not running and not cheering:
					# Full draw, the loose, then back at rest (attack frames 1–3, M21a).
					frame = 1 + mini(2, int((_simulator.time - view.last_volley) / SHOT_POSE_TIME * 3.0))
				var striking := fighting and state == &"attack" and not shooting
				var beat := _clock * STATE_FPS[&"attack"] + figure.phase
				if striking and figure != leader:
					foot.x += facing * SoldierFx.step(beat) * SPRITE_SCALE
				_draw_sprite(sprite_id, foot, 0.0, facing, state, frame, 0.0, figure_tints)
				# Only the front files reach the enemy.
				if striking and absf(figure.offset.x) < FIGURE_SPACING.x * 1.2:
					if figure == leader:
						SoldierFx.draw_blow(self, SoldierFx.Blow.SLASH, foot + Vector2(facing * 24.0, -36.0), facing,
								SPRITE_SCALE * 1.5, beat)
					else:
						SoldierFx.draw_blow(self, blow, foot, facing, SPRITE_SCALE, beat, SoldierFx.reach_of(view.unit.data))
				if figure == leader:
					GameArt.draw_aura_sparks(self, sprite_id, foot, SPRITE_SCALE, side.general_stars, _clock)
			Figure.State.FLY:
				_draw_sprite(sprite_id, figure.pos, figure.rotation, facing, &"fall", 0, 0.25, figure_tints)
			Figure.State.FLEE:
				_draw_sprite(sprite_id, figure.pos, 0.0, -facing, &"walk", _frame(&"walk", figure.phase, sprite_id), 0.35,
						figure_tints)
	_draw_unit_flag(view, facing, cheering)
	if view.unit.ally != null and not cheering:
		_draw_banner(view, facing, view.unit.ally.color)


## The side's strategist (Advisors.assist) stands behind its army: fan raised while casting,
## cheering with the winners.
func _draw_advisor(battle_side: int) -> void:
	var side := _simulator.record.sides[battle_side]
	if side.advisor_name.is_empty():
		return
	var screen_side := 0 if battle_side == _left_side else 1
	var x := _zone_width() * 0.22
	var foot := Vector2(x if screen_side == 0 else size.x - x, _ground_top() + 46.0)
	var state := &"stand"
	if _simulator.finished and _simulator.record.winner == battle_side:
		state = &"cheer"
	elif _simulator.time - _advisor_cast[battle_side] < ADVISOR_CAST_TIME:
		state = &"attack"
	var sprite_id := GameArt.officer_sprite(ADVISOR_KIND, side.advisor_look, &"", side.advisor_stars)
	GameArt.draw_aura(self, sprite_id, foot, SPRITE_SCALE, side.advisor_stars, _clock)
	_draw_sprite(sprite_id, foot, 0.0, _facing(screen_side), state, _frame(state, 0.0, sprite_id), 0.0,
			GameArt.unit_tints(side.color, side.advisor_look))
	GameArt.draw_aura_sparks(self, sprite_id, foot, SPRITE_SCALE, side.advisor_stars, _clock)


## The frame of `sprite_id` to show now (officers have more frames over the same loop time).
func _frame(state: StringName, phase: float, sprite_id: StringName) -> int:
	return GameArt.anim_frame(sprite_id, _clock * STATE_FPS.get(state, 2.0) + phase)


## Clothes color: the side's color, or the lending clan's for allied units.
func _clothes_color(view: UnitView) -> Color:
	if view.unit.ally != null:
		return view.unit.ally.color
	return _simulator.record.sides[view.battle_side].color


## One figure standing on `foot` (the sprite's bottom middle), facing right when facing > 0, its
## layers tinted with `tints` (GameArt.unit_tints).
func _draw_sprite(sprite_id: StringName, foot: Vector2, rotation: float, facing: float, state: StringName,
		frame: int, darken: float, tints: Dictionary) -> void:
	GameArt.draw_unit(self, sprite_id, foot, rotation, Vector2(facing * SPRITE_SCALE, SPRITE_SCALE), state, frame,
			tints, darken)


## A pennant on a pole above the unit's first standing figure, in the lending clan's color.
func _draw_banner(view: UnitView, facing: float, color: Color) -> void:
	for figure in view.figures:
		if figure.state != Figure.State.STAND:
			continue
		var foot := view.pos + figure.offset
		var top := foot.y - 20.0 * SPRITE_SCALE - 18.0
		var pole_x := foot.x - 3.0 * SPRITE_SCALE * facing
		draw_line(Vector2(pole_x, foot.y - 15.0 * SPRITE_SCALE), Vector2(pole_x, top), Color(0.25, 0.17, 0.1), 2.0)
		var flag := PackedVector2Array([Vector2(pole_x, top), Vector2(pole_x + 16.0 * facing, top + 5.0),
				Vector2(pole_x, top + 10.0)])
		draw_colored_polygon(flag, color)
		flag.append(flag[0])
		draw_polyline(flag, Color(0.17, 0.11, 0.07), 1.0)
		return


## Side color, tinted toward the lending clan's banner color for allied units (soldier bars on
## the battle screen's info columns).
static func unit_color(unit: BattleSide.Unit, screen_side: int) -> Color:
	var color := SIDE_COLORS[screen_side]
	return color.lerp(unit.ally.color, ALLY_COLOR_WEIGHT) if unit.ally != null else color


func _draw_projectile(projectile: Projectile) -> void:
	var t := (projectile.age - projectile.delay) / projectile.duration
	if t < 0.0 or t > 1.0:
		return
	var direction := (projectile.to - projectile.from).normalized()
	var pos := projectile.from.lerp(projectile.to, t)
	if projectile.kind == &"bullet":
		if t < 0.35:  # the muzzle's flash
			draw_circle(projectile.from + direction * 44.0 + Vector2(0, -20), 6.0 * (1.0 - t * 2.0), BULLET_COLOR)
		draw_line(pos, pos - direction * 26.0, Color(BULLET_COLOR, 0.4), 3.0)
		draw_line(pos, pos - direction * 14.0, BULLET_COLOR, 2.0)
		return
	if projectile.kind == &"cannonball":
		pos.y -= sin(t * PI) * CANNONBALL_ARC
		draw_circle(pos, 4.0, CANNONBALL_COLOR)
		draw_circle(pos - Vector2(1.2, 1.2), 1.5, CANNONBALL_COLOR.lightened(0.4))
		return
	var arrow := GameArt.effect(&"arrow")
	if arrow == null:
		draw_line(pos, pos - direction * 10.0, ARROW_COLOR, 1.2)
		return
	draw_line(pos - direction * 44.0, pos - direction * 20.0, Color(1, 1, 1, 0.16), 2.0)
	draw_line(pos - direction * 30.0, pos - direction * 18.0, Color(1, 1, 1, 0.3), 2.0)
	draw_set_transform(pos, direction.angle(), Vector2.ONE * SPRITE_SCALE)
	draw_texture(arrow, -arrow.get_size() * Vector2(1.0, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Two-frame effect strip, fading out at the end.
func _draw_effect(effect: Effect) -> void:
	var time := effect.age - effect.delay
	if time < 0.0:
		return
	var strip := GameArt.effect(effect.kind)
	if strip == null:
		return
	var frame_size := Vector2(strip.get_size().x / 2.0, strip.get_size().y)
	var region := Rect2(Vector2(int(time * 6.0) % 2 * frame_size.x, 0), frame_size)
	var alpha := clampf((EFFECT_TIME - time) / 0.4, 0.0, 1.0)
	var rise := -time * 10.0 if effect.kind != &"fire" else 0.0
	var draw_size := frame_size * EFFECT_SCALE
	draw_texture_rect_region(strip, Rect2(effect.pos + Vector2(-draw_size.x * 0.5, -draw_size.y + rise), draw_size),
			region, Color(1, 1, 1, alpha))

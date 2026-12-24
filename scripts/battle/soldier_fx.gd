class_name SoldierFx
extends RefCounted
## Small effects that give fighting soldiers weight (GDD §51d): a shadow under the feet, a step into every
## blow, the trail of the weapon and a spark where it lands. Drawn by BattleView and ExpeditionView;
## looks only. A `beat` counts like GameArt.anim_frame's, so the effects keep time with the drawings.

enum Blow { NONE, SLASH, THRUST }

const SHADOW := Color(0.08, 0.12, 0.05, 0.26)
const TRAIL := Color(1.0, 0.98, 0.88)
const SPARK := Color(1.0, 0.85, 0.35)
const THRUST_TYPES: Array[int] = [UnitData.Type.SPEAR, UnitData.Type.CAVALRY]
const SLASH_TYPES: Array[int] = [UnitData.Type.SWORD, UnitData.Type.SHIELD, UnitData.Type.MONK]
## The weapon falls between these attack frames (0 wind-up, 1 swing, 2 the blow, 3 follow-through).
const BLOW_START := 1.5
const BLOW_END := 3.0
## How far (art pixels) a soldier has stepped in at the start of each attack frame, looping: only a small
## lean, the lines themselves move by who is winning (BattleView.line_shift).
const STEPS: Array[float] = [0.0, 0.0, 1.0, 1.0, 0.0]
## The winning line heaves forward in surges: pixels a second at rest and in a surge, surges a second.
const PUSH_SPEED := Vector2(5.0, 42.0)
const SURGES := 0.55
const ARC_POINTS := 9


static func blow_of(unit: UnitData) -> Blow:
	if int(unit.unit_type) in THRUST_TYPES:
		return Blow.THRUST
	return Blow.SLASH if int(unit.unit_type) in SLASH_TYPES else Blow.NONE


## How much further out (art pixels) than a foot soldier's this unit's weapon ends: a rider's lance.
static func reach_of(unit: UnitData) -> float:
	return 8.0 if unit.is_cavalry else 0.0


## The attack frame now, with its fraction (0 to 4).
static func attack_time(beat: float) -> float:
	return fposmod(beat * GameArt.UNIT_FRAMES / GameArt.BEAT_FRAMES, GameArt.UNIT_FRAMES)


## The step into the blow in art pixels, forward > 0.
static func step(beat: float) -> float:
	var time := attack_time(beat)
	return lerpf(STEPS[int(time)], STEPS[int(time) + 1], time - int(time))


## How fast the winning line gains ground at `time` seconds.
static func push_speed(time: float) -> float:
	return lerpf(PUSH_SPEED.x, PUSH_SPEED.y, maxf(0.0, sin(time * TAU * SURGES)))


static func draw_shadow(canvas: CanvasItem, foot: Vector2, width: float, alpha: float = 1.0) -> void:
	canvas.draw_set_transform(foot + Vector2(0, -1), 0.0, Vector2(1.0, 0.3))
	canvas.draw_circle(Vector2.ZERO, width * 0.5, Color(SHADOW, SHADOW.a * alpha))
	canvas.draw_set_transform(Vector2.ZERO)


## The weapon's trail and the spark of the hit, for a soldier drawn `art_scale` × the art on `foot`;
## `reach`: art pixels further out for riders.
static func draw_blow(canvas: CanvasItem, blow: Blow, foot: Vector2, facing: float, art_scale: float, beat: float,
		reach: float = 0.0) -> void:
	var time := attack_time(beat)
	if blow == Blow.NONE or time < BLOW_START or time > BLOW_END:
		return
	var share := (time - BLOW_START) / (BLOW_END - BLOW_START)
	var fade := 1.0 - share * share
	canvas.draw_set_transform(foot + Vector2(facing * (3.0 + reach), -8.0) * art_scale, 0.0, Vector2(facing, 1.0) * art_scale)
	if blow == Blow.SLASH:
		# A crescent from over the head down to the front, its tail closing up behind the blade.
		var head := lerpf(-1.5, 0.75, ease(minf(1.0, share * 2.0), 0.5))
		var tail := lerpf(-1.5, 0.45, share * share * share)
		var edge := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in ARC_POINTS + 1:
			var part := i / float(ARC_POINTS)
			var way := Vector2.from_angle(lerpf(tail, head, part))
			edge.append(way * 12.5)
			inner.append(way * (12.5 - 4.0 * sin(part * PI * 0.62 + 0.02)))
		inner.reverse()
		if head - tail > 0.15:
			canvas.draw_colored_polygon(edge + inner, Color(TRAIL, 0.85 * fade))
	else:
		for i in 3:
			var length := (11.0 - absf(i - 1.0) * 4.0) * fade
			var tip := 15.0 + 3.0 * minf(1.0, share * 3.0) - absf(i - 1.0) * 2.0
			canvas.draw_rect(Rect2(tip - length, i * 1.8 - 1.0, length, 0.8), Color(TRAIL, 0.7 * fade))
	if share > 0.3 and share < 0.8:
		var burst := (share - 0.3) / 0.5
		var at := Vector2(14.5, 1.0)
		for i in 4:
			var way := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
			canvas.draw_line(at + way * (1.0 + burst * 2.0), at + way * (2.5 + burst * 3.0), Color(SPARK, 1.0 - burst), 1.0)
		canvas.draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), Color(1, 1, 1, 1.0 - burst))
	canvas.draw_set_transform(Vector2.ZERO)

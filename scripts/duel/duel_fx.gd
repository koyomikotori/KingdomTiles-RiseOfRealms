class_name DuelFx
extends RefCounted
## What flies about in a duel (DuelStage, GDD §57): sparks, dust, thrown rocks, cracks in the ground and
## the shapes of the weapons' arts. Each effect lives `life` seconds at a spot of the stage; drawn in
## square pixels at the stage's scale.

const GRAVITY := 1500.0
const PIXEL := 5.0
const ROCKS: Array[Color] = [Color(0.45, 0.36, 0.27), Color(0.33, 0.26, 0.2), Color(0.58, 0.48, 0.36)]
const DUST := Color(0.82, 0.73, 0.56)
const CRACK := Color(0.13, 0.09, 0.07)
const GLOW := Color(1.0, 0.62, 0.2)
const WHITE := Color(1.0, 1.0, 0.94)

class Effect:
	var kind: StringName
	## Where on the stage (y: up is negative, 0 = the ground), and the way it goes (±1).
	var at: Vector2
	var dir := 1.0
	var life := 0.5
	var age := 0.0
	var size := 1.0
	var color := WHITE
	var speed := Vector2.ZERO
	var salt := 0


static func make(kind: StringName, at: Vector2, life: float, dir: float = 1.0, size: float = 1.0, color: Color = WHITE) -> Effect:
	var effect := Effect.new()
	effect.kind = kind
	effect.at = at
	effect.life = life
	effect.dir = dir
	effect.size = size
	effect.color = color
	effect.salt = randi() % 1000
	return effect


## A burst of `count` flying bits: sparks, dust or rocks.
static func burst(kind: StringName, at: Vector2, count: int, dir: float, power: float, color: Color = WHITE) -> Array[Effect]:
	var result: Array[Effect] = []
	for i in count:
		var bit := make(kind, at, randf_range(0.35, 0.8), dir, randf_range(0.6, 1.5), color)
		var way := randf_range(-PI * 0.95, -PI * 0.05)
		bit.speed = Vector2.from_angle(way) * randf_range(0.35, 1.0) * power + Vector2(dir * power * 0.25, 0)
		if kind == &"rock":
			bit.life = randf_range(0.8, 1.3)
			bit.size = randf_range(1.0, 3.4)
			bit.color = ROCKS[i % ROCKS.size()]
		elif kind == &"dust":
			bit.at.x += randf_range(-40.0, 40.0)
			bit.speed = Vector2(randf_range(-1.0, 1.0) * power, -randf_range(0.1, 0.5) * power)
			bit.size = randf_range(1.5, 4.0)
			bit.color = DUST
		result.append(bit)
	return result


static func advance(effect: Effect, delta: float) -> void:
	effect.age += delta
	match effect.kind:
		&"spark", &"rock":
			effect.speed.y += GRAVITY * delta
			effect.at += effect.speed * delta
			if effect.at.y > 0.0:
				effect.at.y = 0.0
				effect.speed = Vector2(effect.speed.x * 0.4, -effect.speed.y * 0.35)
		&"dust":
			effect.at += effect.speed * delta
			effect.speed *= 1.0 - minf(1.0, delta * 3.0)
		&"wave":
			effect.at.x += effect.speed.x * delta


## What lies on the ground is drawn under the fighters.
static func is_low(effect: Effect) -> bool:
	return effect.kind in [&"crack", &"fissure"]


## `foot`: the effect's spot on the canvas; `s`: canvas pixels per stage pixel.
static func draw(canvas: CanvasItem, effect: Effect, foot: Vector2, s: float) -> void:
	var share := clampf(effect.age / effect.life, 0.0, 1.0)
	var fade := 1.0 - share
	match effect.kind:
		&"spark":
			_square(canvas, foot, PIXEL * effect.size * (0.5 + fade * 0.7) * s, Color(effect.color, minf(1.0, fade * 2.0)))
		&"rock":
			_square(canvas, foot, (PIXEL * effect.size + 4.0) * s, Color(CRACK, minf(1.0, fade * 4.0)))
			_square(canvas, foot, PIXEL * effect.size * s, Color(effect.color, minf(1.0, fade * 4.0)))
		&"dust":
			_square(canvas, foot, PIXEL * effect.size * (1.0 + share * 1.6) * s, Color(effect.color, fade * 0.55))
		&"star":
			_star(canvas, foot, effect.size * 58.0 * s * (0.5 + share * 0.7), Color(effect.color, fade))
		&"crack":
			_crack(canvas, effect, foot, s, minf(1.0, share * 9.0), minf(1.0, fade * 3.0))
		&"fissure":
			_fissure(canvas, effect, foot, s, minf(1.0, effect.age / 0.34), minf(1.0, fade * 3.0))
		&"ring":
			for band: Array in [[1.0, 9.0], [0.78, 5.0]]:
				canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.34))
				canvas.draw_arc(Vector2.ZERO, maxf(1.0, effect.size * 330.0 * ease(share, 0.4) * float(band[0])) * s, 0.0, TAU, 40,
						Color(effect.color, fade), float(band[1]) * s)
			canvas.draw_set_transform(Vector2.ZERO)
		&"wave":
			_wave(canvas, effect, foot, s, minf(1.0, fade * 4.0))
		&"slash":
			_slash(canvas, effect, foot, s, share)
		&"cone":
			for i in 9:
				var y := (i - 4) * 15.0
				var length := (330.0 - absf(y) * 2.6) * (0.7 + 0.3 * sin(effect.age * 40.0 + i * 1.7))
				var tip := Vector2(-absf(y) * 0.9 * effect.dir, y)
				canvas.draw_line(foot + tip * s, foot + (tip - Vector2(length * effect.dir, 0)) * s,
						Color(WHITE if i % 2 == 0 else effect.color, 0.75 * minf(1.0, fade * 3.0)), (8.0 - absf(i - 4.0)) * s)
		&"whirl":
			for i in 11:
				var up := i / 10.0
				var turn := effect.age * (17.0 - i * 0.5) + i * 0.9
				var wide := (46.0 + up * 120.0) * minf(1.0, share * 5.0) * effect.size
				canvas.draw_set_transform(foot + Vector2(sin(effect.age * 6.0 + up * 4.0) * 12.0, -up * 300.0) * s, 0.0, Vector2(1.0, 0.28))
				canvas.draw_arc(Vector2.ZERO, wide * s, turn, turn + PI * 1.25, 18,
						Color(WHITE if i % 3 == 0 else effect.color, 0.7 * minf(1.0, fade * 3.0)), (12.0 - up * 5.0) * s)
			canvas.draw_set_transform(Vector2.ZERO)


static func _square(canvas: CanvasItem, at: Vector2, side: float, color: Color) -> void:
	canvas.draw_rect(Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), color)


static func _star(canvas: CanvasItem, at: Vector2, reach: float, color: Color) -> void:
	for i in 8:
		var way := Vector2.from_angle(i * TAU / 8.0 + 0.2)
		var long := reach * (1.0 if i % 2 == 0 else 0.55)
		var side := way.orthogonal() * reach * 0.09
		canvas.draw_colored_polygon(PackedVector2Array([at + way * long, at + side, at - side]), color)


## Jagged cracks spreading from a blow on the ground, glowing at first.
static func _crack(canvas: CanvasItem, effect: Effect, foot: Vector2, s: float, grown: float, alpha: float) -> void:
	var heat := maxf(0.0, 1.0 - effect.age * 1.8)
	for pass_index in 2:
		for arm in 9:
			var way := (arm + 0.5) * TAU / 9.0 + _hash(effect.salt, arm) * 0.4
			var at := foot
			var links := 6
			for i in links:
				if i >= links * grown:
					break
				var bend := way + (_hash(effect.salt + arm, i) - 0.5) * 1.3
				var step := Vector2(cos(bend), sin(bend) * 0.36) * effect.size * (26.0 + _hash(i, arm) * 24.0) * s
				var width := (links - i) * 2.2 * s * effect.size
				canvas.draw_line(at, at + step, Color(GLOW, heat * alpha) if pass_index == 0 else Color(CRACK, alpha),
						width + 7.0 * s if pass_index == 0 else width)
				at += step


## The furrow an energy blade tears open from the swordsman to the target.
static func _fissure(canvas: CanvasItem, effect: Effect, foot: Vector2, s: float, grown: float, alpha: float) -> void:
	var heat := maxf(0.0, 1.0 - effect.age * 1.4)
	var step := 16.0
	var count := int(effect.size / step * grown)
	for pass_index in 2:
		var at := foot
		for i in count:
			var next := foot + Vector2((i + 1) * step * effect.dir, (_hash(effect.salt, i) - 0.5) * 20.0) * s
			canvas.draw_line(at, next, Color(GLOW, heat * alpha) if pass_index == 0 else Color(CRACK, alpha),
					(18.0 if pass_index == 0 else 8.0 + _hash(i, 5) * 5.0) * s)
			at = next


## A tall crescent of light running over the ground.
static func _wave(canvas: CanvasItem, effect: Effect, foot: Vector2, s: float, alpha: float) -> void:
	for layer: Array in [[1.18, Color(effect.color, 0.45 * alpha)], [1.0, Color(effect.color.lightened(0.45), alpha)], [0.72, Color(WHITE, alpha)]]:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var tall: float = 215.0 * effect.size * float(layer[0])
		for i in 13:
			var turn := lerpf(-PI * 0.5, PI * 0.5, i / 12.0)
			outer.append(foot + Vector2(cos(turn) * tall * 0.42 * effect.dir, sin(turn) * tall * 0.5 - 100.0) * s)
			inner.append(foot + Vector2(cos(turn) * tall * 0.17 * effect.dir, sin(turn) * tall * 0.5 - 100.0) * s)
		inner.reverse()
		canvas.draw_colored_polygon(outer + inner.slice(1, 12), layer[1])


## One thin cut across the target, drawn out fast, then gone.
static func _slash(canvas: CanvasItem, effect: Effect, foot: Vector2, s: float, share: float) -> void:
	var way := Vector2.from_angle(effect.salt * 0.61)
	var reach := 175.0 * effect.size * minf(1.0, share * 5.0)
	var thick := 11.0 * (1.0 - share) * s
	var side := way.orthogonal() * thick
	var from := foot - way * reach * s
	var to := foot + way * reach * s
	canvas.draw_colored_polygon(PackedVector2Array([from, foot + side, to, foot - side]), Color(effect.color, 1.0 - share * 0.4))
	canvas.draw_line(from, to, WHITE, maxf(1.0, thick * 0.4))


static func _hash(a: int, b: int) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

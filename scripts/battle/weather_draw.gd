class_name WeatherDraw
extends RefCounted
## M21b: rain, snow, wind and fog drawn over a battlefield (BattleView, ExpeditionView). Particles
## sit at fixed hashed spots moved by the clock, so nothing is stored.

## Particles per 1000×600 of field, and their speeds (px per second of the clock).
const RAIN_DROPS := 140
const RAIN_SPEED := Vector2(-160, 900)
const RAIN_COLOR := Color(0.72, 0.82, 0.95, 0.55)
const SNOW_FLAKES := 110
const SNOW_SPEED := Vector2(-20, 60)
const WIND_STREAKS := 26
const WIND_SPEED := 900.0
const LEAF_COLOR := Color(0.62, 0.78, 0.3)
const FOG_COLOR := Color(0.9, 0.92, 0.94)
const FOG_ALPHA := 0.5
const FOG_LIFT := 4.0
const FOG_HAZE := 0.08
const FOG_STRIPS := 40


## Draws `weather` (BattleField.Weather) over `area` of `canvas`. `battle_time` (since this weather
## came) lifts the fog; `ground_top` is where the fog starts; `away` (±1) is the way the wind blows.
## `strength` (0–1) thins it while the weather turns (M27c).
static func draw(canvas: CanvasItem, area: Rect2, weather: int, clock: float, battle_time: float, ground_top: float,
		away: float, strength: float = 1.0) -> void:
	if strength <= 0.0:
		return
	var size := area.size
	var count_scale := size.x * size.y / 600000.0 * strength
	canvas.draw_set_transform(area.position, 0.0, Vector2.ONE)
	match weather:
		BattleField.Weather.RAIN:
			for i in roundi(RAIN_DROPS * count_scale):
				var at := _drift(size, clock, i, RAIN_SPEED * (0.85 + _unit_hash(i, 3) * 0.3))
				canvas.draw_line(at, at + RAIN_SPEED.normalized() * 14.0, RAIN_COLOR, 1.5)
		BattleField.Weather.SNOW:
			for i in roundi(SNOW_FLAKES * count_scale):
				var at := _drift(size, clock, i, SNOW_SPEED * (0.7 + _unit_hash(i, 3) * 0.6))
				at.x += sin(clock * 1.5 + i) * 6.0
				canvas.draw_circle(at, 1.5 + _unit_hash(i, 5) * 1.5, Color(1, 1, 1, 0.85))
		BattleField.Weather.WIND:
			for i in roundi(WIND_STREAKS * count_scale):
				var at := _drift(size, clock, i, Vector2(WIND_SPEED * away * (0.7 + _unit_hash(i, 3) * 0.6), 0))
				if i % 3 == 0:
					canvas.draw_rect(Rect2(at, Vector2(4, 3)), LEAF_COLOR)
				else:
					canvas.draw_line(at, at - Vector2(40.0 * away, 0), Color(1, 1, 1, 0.45), 2.0)
		BattleField.Weather.FOG:
			var left := BattleField.FOG_TIME - battle_time
			var alpha := (FOG_HAZE + (FOG_ALPHA - FOG_HAZE) * clampf(left / FOG_LIFT, 0.0, 1.0)) * strength
			# Thin strips whose thickness waves slowly: a soft gradient (whole pixels, no overlaps).
			var top := floorf(ground_top - 60.0)
			var height := (size.y - top) / FOG_STRIPS
			for i in FOG_STRIPS:
				var y0 := floorf(top + i * height)
				var y1 := floorf(top + (i + 1) * height)
				var color := FOG_COLOR
				color.a = alpha * (0.55 + 0.45 * sin(i * 0.45 + clock * 0.25))
				canvas.draw_rect(Rect2(0, y0, size.x, y1 - y0), color)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Where particle `i` is now: a fixed spot per particle moved by `velocity` × battle time, wrapping.
static func _drift(size: Vector2, clock: float, i: int, velocity: Vector2) -> Vector2:
	var start := Vector2(_unit_hash(i, 1) * size.x, _unit_hash(i, 2) * size.y)
	var at := start + velocity * clock
	return Vector2(fposmod(at.x, size.x + 40.0) - 20.0, fposmod(at.y, size.y + 40.0) - 20.0)


static func _unit_hash(i: int, salt: int) -> float:
	return float(absi(hash(i * 7919 + salt * 104729)) % 10000) / 10000.0



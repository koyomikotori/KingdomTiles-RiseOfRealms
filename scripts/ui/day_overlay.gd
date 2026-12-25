class_name DayOverlay
extends Control
## M27g (GDD §53g): the light of the day over the kingdom map, below the panels: the map's colours are multiplied
## by the hour's tint, and from dusk on the homes light their lamps. `set_phase` eases to a time of
## day; the night between two turns is driven by NightScene (`fall`, `rise`, `glimmer`).

signal darkened(amount: float)

## By DayCycle.Phase. Kept light by day, so the terrains stay easy to tell apart.
const TINTS: Array[Color] = [Color(0.94, 0.95, 0.99), Color.WHITE, Color(1.0, 0.92, 0.76), Color(1.0, 0.77, 0.64),
		Color(0.3, 0.36, 0.64)]
const LAMPS: Array[float] = [0.0, 0.0, 0.0, 0.6, 1.0]
const EASE_TIME := 1.4
const LAMP_COLOR := Color(1.0, 0.68, 0.28)
const LAMP_CORE := Color(1.0, 0.9, 0.6)
const SUN_COLOR := Color(1.0, 0.8, 0.4, 0.4)
## Width of the edge between night and day while the sun sweeps over the map (share of the width).
const EDGE := 0.35
const SHADER := """shader_type canvas_item;
render_mode blend_mul;
uniform vec3 before = vec3(1.0);
uniform vec3 after = vec3(1.0);
uniform float share = 1.0;
uniform float edge = 0.0;
void fragment() {
	float k = edge > 0.0 ? smoothstep(0.0, 1.0, (share * (1.0 + edge) - UV.x) / edge) : share;
	COLOR = vec4(mix(before, after, k), 1.0);
}"""

static var _glow: GradientTexture2D

## Lights in the map's own coordinates (DayCycle.board_lamps), and Transform2D from there to this control.
var lamps: Array[Vector3] = []
var to_screen: Callable
var phase := -1
var _shade := ColorRect.new()
var _light := Control.new()
var _before := Color.WHITE
var _after := Color.WHITE
var _lamps_before := 0.0
var _lamps_after := 0.0
var _share := 1.0
var _edge := 0.0
## Eases by itself (set_phase), or is driven from outside.
var _easing := false
## The night has its own light on now, so even the phase shown before it must be set anew (M30h).
var _driven := false
var _time := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var multiply := ShaderMaterial.new()
	multiply.shader = Shader.new()
	multiply.shader.code = SHADER
	_shade.material = multiply
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	for layer: Control in [_shade, _light]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_light.draw.connect(_draw_light)


## A soft round light, for lamps and torches.
static func glow_texture() -> Texture2D:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.gradient = Gradient.new()
		_glow.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_glow.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
	return _glow


## The time of day (DayCycle.Phase), at once when nothing was shown yet.
func set_phase(new_phase: int, animate: bool = true) -> void:
	if new_phase == phase and not _driven:
		return
	_driven = false
	_before = _tint_now()
	_lamps_before = _lamps_now()
	_easing = animate and phase >= 0
	phase = new_phase
	_after = _tint(phase)
	_lamps_after = LAMPS[phase]
	_edge = 0.0
	_share = 0.0 if _easing else 1.0
	_apply()


## Night coming over the time of day it is, 0..1.
func fall(share: float) -> void:
	_drive(_tint(maxi(phase, 0)), LAMPS[maxi(phase, 0)], DayCycle.Phase.NIGHT, share, 0.0)


## The sun sweeping from the left: 0 is night, 1 a new morning.
func rise(share: float) -> void:
	_drive(_tint(DayCycle.Phase.NIGHT), 1.0, DayCycle.Phase.MORNING, share, EDGE)


## The first grey light everywhere, for enemies seen coming at dawn.
func glimmer(share: float) -> void:
	_drive(_tint(DayCycle.Phase.NIGHT), 1.0, DayCycle.Phase.DUSK, share, 0.0)


## How dark it is, 0 (day) .. 1 (night); at dawn, where the sun has not come yet counts too.
func darkness() -> float:
	return clampf((_lamps_now() - LAMPS[DayCycle.Phase.DUSK]) / (1.0 - LAMPS[DayCycle.Phase.DUSK]), 0.0, 1.0)


func _drive(from: Color, from_lamps: float, to_phase: int, share: float, edge: float) -> void:
	_easing = false
	_driven = true
	_before = from
	_lamps_before = from_lamps
	_after = _tint(to_phase)
	_lamps_after = LAMPS[to_phase]
	_share = clampf(share, 0.0, 1.0)
	_edge = edge
	_apply()


func _tint(of_phase: int) -> Color:
	return TINTS[of_phase]


func _tint_now() -> Color:
	return _before.lerp(_after, _share)


func _lamps_now() -> float:
	return lerpf(_lamps_before, _lamps_after, _share)


func _apply() -> void:
	var shader: ShaderMaterial = _shade.material
	shader.set_shader_parameter(&"before", Vector3(_before.r, _before.g, _before.b))
	shader.set_shader_parameter(&"after", Vector3(_after.r, _after.g, _after.b))
	shader.set_shader_parameter(&"share", _share)
	shader.set_shader_parameter(&"edge", _edge)
	# Nothing to pay for at noon.
	_shade.visible = not (_tint_now().is_equal_approx(Color.WHITE) and _share >= 1.0)
	_light.queue_redraw()
	darkened.emit(darkness())


func _process(delta: float) -> void:
	_time += delta
	if _easing:
		_share = minf(1.0, _share + delta / EASE_TIME)
		_easing = _share < 1.0
		_apply()
	elif _lamps_now() > 0.0 and is_visible_in_tree():
		# The map moves under the lamps, and they flicker.
		_light.queue_redraw()


func _draw_light() -> void:
	if _edge > 0.0 and _share < 1.0:
		_draw_sunrise()
	if not to_screen.is_valid() or maxf(_lamps_before, _lamps_after) <= 0.0:
		return
	var map: Transform2D = to_screen.call()
	var zoom := map.get_scale().x
	var view := Rect2(Vector2.ZERO, size)
	for i in lamps.size():
		var at := map * Vector2(lamps[i].x, lamps[i].y)
		var radius := lamps[i].z * zoom
		if not view.grow(radius).has_point(at):
			continue
		var share := _share
		if _edge > 0.0:
			share = clampf((_share * (1.0 + _edge) - at.x / maxf(size.x, 1.0)) / _edge, 0.0, 1.0)
		var power := lerpf(_lamps_before, _lamps_after, share) * (0.93 + 0.07 * sin(_time * 5.0 + i * 1.7))
		if power <= 0.01:
			continue
		_light.draw_texture_rect(glow_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false,
				Color(LAMP_COLOR, 0.62 * power))
		# Two lanterns by the door.
		var dot := maxf(2.0, 3.0 * zoom)
		for side: float in [-1.0, 1.0]:
			_light.draw_rect(Rect2((at + Vector2(side * radius * 0.2 - dot * 0.5, 0)).round(), Vector2(dot, dot * 1.4)),
					Color(LAMP_CORE, minf(1.0, power * 1.3)))


## A band of sunlight on the edge between night and day.
func _draw_sunrise() -> void:
	var front := (_share * (1.0 + _edge) - _edge * 0.5) * size.x
	var half := _edge * 0.6 * size.x
	var color := Color(SUN_COLOR, SUN_COLOR.a * sin(_share * PI))
	var none := Color(color, 0.0)
	for side: float in [-1.0, 1.0]:
		var outer := front + side * half
		_light.draw_polygon(PackedVector2Array([Vector2(front, 0), Vector2(outer, 0), Vector2(outer, size.y), Vector2(front, size.y)]),
				PackedColorArray([color, none, none, color]))

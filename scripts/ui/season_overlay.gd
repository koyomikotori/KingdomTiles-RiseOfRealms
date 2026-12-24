class_name SeasonOverlay
extends Control
## M20b (GDD §45b): the look of the season over the map, below the side panels. A faint wash of
## colour all season (TINTS) and, with map effects on, a few things drifting down (petals, snow).
## When the season turns (show_season with `animate`), a flash of the new colour, more of them for
## a moment and the season's name with its icon in the middle of the screen.

const TINTS: Array[Color] = [
	Color(1.0, 0.8, 0.9, 0.1),     # Xuân: anh đào, light
	Color(1.0, 0.85, 0.4, 0.1),    # Hạ: hoa phượng, sunny
	Color(1.0, 0.55, 0.15, 0.12),  # Thu: dã quỳ, orange
	Color(0.8, 0.88, 1.0, 0.08),   # Đông: snow, a soft cold tint
]
## What drifts down each season: colours picked at random.
const BITS: Array[Array] = [
	[Color(1.0, 0.78, 0.86), Color(1.0, 0.9, 0.94), Color(0.96, 0.62, 0.75)],
	[Color(0.93, 0.22, 0.16), Color(1.0, 0.4, 0.2), Color(0.85, 0.12, 0.12)],
	[Color(1.0, 0.78, 0.1), Color(0.98, 0.6, 0.12), Color(0.85, 0.42, 0.1)],
	[Color(1, 1, 1), Color(0.9, 0.96, 1.0), Color(0.8, 0.9, 1.0)],
]
const ICONS: Array[StringName] = [&"season_spring", &"season_summer", &"season_autumn", &"season_winter"]
const CALM_COUNT := 40
const BURST_COUNT := 130
const BURST_TIME := 3.5
const BANNER_TIME := 2.6
## Summer: a warm glow from the top right corner (radius in screen heights).
const SUN_COLOR := Color(1.0, 0.92, 0.6, 0.16)

var season := -1
var _bits: Array[Dictionary] = []
var _burst_left := 0.0
var _flash := 0.0
## The bits of a season just shown start all over the screen, not only at the top.
var _fresh := true
var _rng := RandomNumberGenerator.new()
var _banner: VBoxContainer
var _banner_icon: TextureRect
var _banner_label: Label
var _tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)
	_banner_icon = TextureRect.new()
	_banner_icon.custom_minimum_size = Vector2(96, 96)
	_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner.add_child(_banner_icon)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 44)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.05))
	_banner_label.add_theme_constant_override("outline_size", 10)
	_banner.add_child(_banner_label)


## Shows `new_season` (Seasons.Season); `animate` plays the change (not when a game is loaded), with
## the season's name unless the night already told it (`banner`, NightScene).
func show_season(new_season: int, animate: bool, banner: bool = true) -> void:
	if new_season == season:
		return
	season = new_season
	# Last season's petals go; the new season's fill the screen at once.
	_bits.clear()
	_fresh = true
	if animate:
		_flash = 1.0
		_burst_left = BURST_TIME
	if animate and banner:
		_banner_icon.texture = GameArt.icon(ICONS[season])
		_banner_label.text = "Mùa " + Seasons.NAMES[season]
		_banner_label.add_theme_color_override("font_color", (BITS[season][0] as Color).lightened(0.3))
		if _tween != null:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_banner, "modulate:a", 1.0, 0.5)
		_tween.tween_interval(BANNER_TIME - 1.1)
		_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)
	queue_redraw()


func _process(delta: float) -> void:
	if season < 0:
		return
	_flash = maxf(0.0, _flash - delta * 0.8)
	_burst_left = maxf(0.0, _burst_left - delta)
	var effects := GameSettings.map_effects()
	var wanted := 0
	if effects:
		wanted = BURST_COUNT if _burst_left > 0.0 else CALM_COUNT
	while _bits.size() < wanted:
		_bits.append(_new_bit(_bits.size() >= CALM_COUNT or _flash > 0.0 or _bits.is_empty() or _fresh))
	_fresh = false
	var area := size
	for i in range(_bits.size() - 1, -1, -1):
		var bit := _bits[i]
		bit.time += delta
		bit.pos += bit.velocity * delta + Vector2(sin(bit.time * bit.sway_speed) * bit.sway * delta, 0)
		bit.angle += bit.spin * delta
		if bit.pos.y > area.y + 20 or bit.pos.x < -40 or bit.pos.x > area.x + 40:
			# Calm ones come round again from the top; the extra ones of a burst go.
			if i >= wanted:
				_bits.remove_at(i)
			else:
				_bits[i] = _new_bit(false)
	queue_redraw()


func _new_bit(anywhere: bool) -> Dictionary:
	var winter := season == Seasons.Season.WINTER
	var area := size if size != Vector2.ZERO else Vector2(1280, 720)
	var y := _rng.randf_range(-20.0, area.y) if anywhere else _rng.randf_range(-40.0, -10.0)
	return {
		"pos": Vector2(_rng.randf_range(-20.0, area.x + 20.0), y),
		"velocity": Vector2(_rng.randf_range(-30.0, 10.0) if not winter else _rng.randf_range(-12.0, 12.0),
				_rng.randf_range(40.0, 90.0) if not winter else _rng.randf_range(30.0, 70.0)),
		"sway": _rng.randf_range(10.0, 40.0), "sway_speed": _rng.randf_range(1.0, 2.5),
		"angle": _rng.randf_range(0.0, TAU), "spin": _rng.randf_range(-3.0, 3.0),
		"size": _rng.randf_range(6.0, 11.0) if not winter else _rng.randf_range(3.0, 6.5),
		"color": BITS[season][_rng.randi_range(0, BITS[season].size() - 1)],
		"time": _rng.randf_range(0.0, 10.0),
	}


func _draw() -> void:
	if season < 0:
		return
	var tint := TINTS[season]
	draw_rect(Rect2(Vector2.ZERO, size), tint)
	if _flash > 0.0:
		var flash: Color = BITS[season][0].lightened(0.5)
		flash.a = (0.12 if season == Seasons.Season.WINTER else 0.3) * _flash * _flash
		draw_rect(Rect2(Vector2.ZERO, size), flash)
	if season == Seasons.Season.SUMMER:
		# Sunlight from the top right corner: rings fading out.
		for ring in 6:
			var color := SUN_COLOR
			color.a = SUN_COLOR.a * (1.0 - ring / 6.0) * 0.5
			draw_circle(Vector2(size.x, 0), size.y * (0.25 + ring * 0.12), color)
	for bit in _bits:
		_draw_bit(bit)


func _draw_bit(bit: Dictionary) -> void:
	var s: float = bit.size
	var color: Color = bit.color
	color.a = 0.85
	if season == Seasons.Season.WINTER:
		color.a = 0.7
		draw_circle(bit.pos, s * 0.5, color)
		return
	# A petal: a small rotated diamond, longer than wide.
	var along := Vector2.from_angle(bit.angle)
	var across := along.orthogonal()
	var points := PackedVector2Array([bit.pos + along * s, bit.pos + across * s * 0.45,
			bit.pos - along * s * 0.7, bit.pos - across * s * 0.45])
	draw_colored_polygon(points, color)

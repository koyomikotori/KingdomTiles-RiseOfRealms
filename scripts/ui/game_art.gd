class_name GameArt
extends RefCounted
## The generated pixel art (GDD §13, tools/art/generate.py): looks textures up by id, so drawing
## code never builds paths. Missing art returns null and callers fall back to flat colors.

const TILE_DIR := "res://assets/tiles/"
const BUILDING_DIR := "res://assets/buildings/"
const ICON_DIR := "res://assets/icons/"
const UNIT_DIR := "res://assets/units/"
const BATTLE_DIR := "res://assets/battle/"
const EFFECT_DIR := "res://assets/effects/"
const PORTRAIT_DIR := "res://assets/portraits/"
const SEASON_FILES: Array[String] = ["spring", "summer", "autumn", "winter"]
const WORLD_DIR := "res://assets/world/"
const ITEM_DIR := "res://assets/items/"
const MAP_DIR := "res://assets/map/"
## Hand-drawn portraits that replace the generated one: <officer name>.png.
const CUSTOM_PORTRAIT_DIR := "res://assets/portraits/custom/"
## Hand-drawn / AI portraits (96×96, transparent, no frame) shared out to officers by group:
## general_m_01.png, advisor_f_02.png… (docs/portrait_ai_guide.md).
const PORTRAIT_POOL_DIR := "res://assets/portraits/pool/"
## Sprite sheet layers (tools/art/battle_art.py LAYER_SUFFIXES): base in full color, then grays
## tinted with the side's color, the officer's hair color and accent color.
const LAYERS: Array[String] = ["", "_team", "_hair", "_accent"]
## Rows of every soldier sprite sheet, top to bottom (tools/art/battle_art.py UNIT_STATES, M21a):
## the charge row comes last; officer sheets stop before it (OFFICER_ROWS) and show a charge as a
## walk. Soldier sheets have UNIT_FRAMES columns: 4 drawn attack frames, the other states 2
## drawings shown twice.
const UNIT_STATES: Array[StringName] = [&"stand", &"walk", &"attack", &"fall", &"cheer", &"charge"]
const UNIT_FRAMES := 4
## The generals' sheets (general_art.GENERAL_STATES): "guard" and "last" are for duels (M30e); the last
## row is the horse without its rider, or on foot the beaten general on one knee.
const GENERAL_STATES: Array[StringName] = [&"stand", &"walk", &"attack", &"fall", &"cheer", &"guard", &"last"]
const OFFICER_ROWS := 5
## Officer sheets (general_… / advisor_…_t<tier>, M16g) have this many frames per state.
const OFFICER_FRAMES := 4
## Empty art pixels in every frame around the drawing (x: each side, y: above), so weapons are never
## cut off (tools/art/pixel.py RoomyCanvas; SOLDIER_ROOM, ADVISOR_ROOM, MOUNTED_ROOM, FOOT_ROOM there).
const SOLDIER_ROOM := Vector2(6, 6)
const ADVISOR_ROOM := Vector2(4, 5)
const MOUNTED_ROOM := Vector2(10, 13)
const FOOT_ROOM := Vector2(12, 10)
## A beat (anim_frame) = one of the 2 drawings a state had before M21a: callers count beats.
const BEAT_FRAMES := 2
## Officers' looks by stars: 1–2★, 3–4★, 5–6★ (tools/art/battle_art.py OFFICER_TIERS).
const OFFICER_TIER_SUFFIXES: Array[String] = ["_t1", "_t2", "_t3"]
## The aura under officers from this many stars (M16g): a soft glow at 5★, gold with rising
## sparks at 6★.
const AURA_MIN_STARS := 5
## Board art is shown ×2: 24×24 tiles fill a cell (BoardView.TILE_SIZE), 16×16 buildings stand in
## its middle (M13c).
const ART_SCALE := 2
## Frames in every building's idle loop ("<id>_anim.png", tools/art/generate.py ANIM_FRAMES).
const BUILDING_ANIM_FRAMES := 4

## Keeps every texture alive: canvas draw commands only hold the texture's RID, so a texture
## loaded inside _draw() and dropped right after would render white.
static var _cache: Dictionary[String, Texture2D] = {}
static var _pool_cache: Dictionary[String, PackedStringArray] = {}


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Lets the textures go (the headless test runner calls it before quitting).
static func clear_cache() -> void:
	_cache.clear()
	_pool_cache.clear()
	_tinted_cache.clear()


## Tile for a terrain id; &"" (no terrain) is the wild land outside the kingdom.
static func terrain(terrain_id: StringName) -> Texture2D:
	return _load(TILE_DIR + ("wild" if terrain_id == &"" else String(terrain_id)) + ".png")


## The mountain tile at `coord`: one of three peaks, always the same one there, so a range does not
## repeat itself (M30f). Any other terrain: terrain().
const MOUNTAIN_TILES: Array[StringName] = [&"mountain", &"mountain_2", &"mountain_3"]


static func terrain_at(terrain_id: StringName, coord: Vector2i) -> Texture2D:
	if terrain_id != &"mountain":
		return terrain(terrain_id)
	return terrain(MOUNTAIN_TILES[posmod(coord.x + coord.y * 2 + hash(coord) % 2, MOUNTAIN_TILES.size())])


static func key_marker() -> Texture2D:
	return _load(TILE_DIR + "key.png")


## Gold frame drawn over a key cell (above any building on it).
static func key_frame() -> Texture2D:
	return _load(TILE_DIR + "key_frame.png")


## The castle changes with the castle level (1–6).
## With `team` (alpha > 0), the roofs and banners are in that color (the kingdom's, M14h).
static func castle(level: int, team := Color(0, 0, 0, 0)) -> Texture2D:
	return team_tinted(_load(BUILDING_DIR + "castle_%d.png" % clampi(level, 1, 6)), team)


## The painted castle of the "Thông tin" tab (GDD §58a), by level and season (Seasons.Season), in the kingdom's color.
static func castle_scene(level: int, season: int, team := Color(0, 0, 0, 0)) -> Texture2D:
	return team_tinted(_load("res://assets/castles/level_%d_%s.png" % [clampi(level, 1, 6), SEASON_FILES[season]]), team)


## A nation's own castle on the realm map (GDD §58a): `layer` "" the walls, "_team" the banner in grays.
static func nation_castle(nation: StringName, capital: bool, layer: String = "") -> Texture2D:
	return world(StringName("castle_%s_%s%s" % [nation, "capital" if capital else "town", layer]))


## A piece of the siege pictures (M31b): &"wall", &"gate", &"door", &"city", &"floor" of whoever built the
## town (a nation id, anything else = the kingdom's own style).
static func siege(style: StringName, piece: StringName) -> Texture2D:
	var path := "res://assets/siege/%s_%s.png"
	return _load(path % [style if ResourceLoader.exists(path % [style, piece]) else &"home", piece])


## &"ladder", &"ram".
static func siege_tool(piece: StringName) -> Texture2D:
	return _load("res://assets/siege/%s.png" % piece)


static func building(building_id: StringName) -> Texture2D:
	return _load(BUILDING_DIR + String(building_id) + ".png")


## The building's idle loop (BUILDING_ANIM_FRAMES frames side by side), or null (M13c).
static func building_anim(building_id: StringName) -> Texture2D:
	return _load(BUILDING_DIR + String(building_id) + "_anim.png")


static func castle_anim(level: int, team := Color(0, 0, 0, 0)) -> Texture2D:
	return team_tinted(_load(BUILDING_DIR + "castle_%d_anim.png" % clampi(level, 1, 6)), team)


## The castle's blue roof shades and red banner shades (tools/art/pixel.py "roof*" / "red*"),
## dark to light, swapped for shades of the kingdom's color by team_tinted.
const ROOF_SHADES: Array[Color] = [Color("2a4166"), Color("3e5c8a"), Color("5d7fb0")]
const BANNER_SHADES: Array[Color] = [Color("8e2a1e"), Color("c8412e"), Color("e8664c")]
static var _tinted_cache: Dictionary = {}


## `texture` with its roof and banner pixels in shades of `team`; unchanged without a team or
## for the default color.
static func team_tinted(texture: Texture2D, team: Color) -> Texture2D:
	if texture == null or team.a <= 0.0 or team.to_html(false) == KingdomState.PLAYER_COLOR.to_html(false):
		return texture
	var key := "%s|%s" % [texture.resource_path, team.to_html(false)]
	if not _tinted_cache.has(key):
		var swap := {}
		var shades: Array[Color] = [team.darkened(0.35), team, team.lightened(0.25)]
		for i in 3:
			swap[ROOF_SHADES[i].to_rgba32()] = shades[i]
			swap[BANNER_SHADES[i].to_rgba32()] = shades[i].lightened(0.15)
		var image := texture.get_image()
		image.decompress()
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				var opaque := Color(pixel.r, pixel.g, pixel.b, 1.0).to_rgba32()
				if pixel.a > 0.0 and swap.has(opaque):
					var shade: Color = swap[opaque]
					image.set_pixel(x, y, Color(shade.r, shade.g, shade.b, pixel.a))
		_tinted_cache[key] = ImageTexture.create_from_image(image)
	return _tinted_cache[key]


## A map walker strip (tools/art/map_art.py): &"villager_a", &"soldier" (+ "_team"), &"horse",
## &"cart", &"deer", &"bird", &"carry_food"…
static func map_sprite(sprite_id: StringName, layer: String = "") -> Texture2D:
	return _load(MAP_DIR + String(sprite_id) + layer + ".png")


static func level_badge(level: int) -> Texture2D:
	return _load(BUILDING_DIR + "level_%d.png" % level)


## Construction art (GDD §8, M12d): "foundation" (a new building's cells), "scaffold" (laid over
## every cell under construction).
static func construction(part: String) -> Texture2D:
	return _load(BUILDING_DIR + part + ".png")


## An item's 16×16 icon (Item.icon_id(): a type such as &"dao", or a legendary's id, M12e).
static func item_icon(icon_id: StringName) -> Texture2D:
	return _load(ITEM_DIR + String(icon_id) + ".png")


## The 24×24 frame of an item slot by rarity (Item.Rarity), -1 for an empty slot.
static func item_frame(rarity: int) -> Texture2D:
	return _load(ITEM_DIR + ("frame_empty" if rarity < 0 else "frame_%d" % rarity) + ".png")


## Plate with the turns a construction still needs (1–7).
static func turns_badge(turns: int) -> Texture2D:
	return _load(BUILDING_DIR + "turns_%d.png" % clampi(turns, 1, 12))


## The brushed characters over the end of a duel (tools/art/duel_art.py).
static func duel(piece: StringName) -> Texture2D:
	return _load("res://assets/duel/%s.png" % piece)


## The scene of a national policy (120×54) and of a technique (60×30), tools/art/policy_art.py, tech_art.py.
static func policy(id: StringName) -> Texture2D:
	return _load("res://assets/policies/%s.png" % id)


static func tech(id: StringName) -> Texture2D:
	return _load("res://assets/techs/%s.png" % id)


## Resource icon (24×24 on screen).
static func icon(resource_id: StringName) -> Texture2D:
	return _load(ICON_DIR + String(resource_id) + ".png")


# --- Battle (M12b) ------------------------------------------------------------------------

## One layer of a unit's sprite sheet (LAYERS): "" in full color, "_team" the clothes in grays.
## Unknown sprites fall back to the swordsman; missing officer layers are null.
static func unit_sheet(sprite_id: StringName, layer: String = "") -> Texture2D:
	var texture := _load(UNIT_DIR + String(sprite_id) + layer + ".png")
	if texture == null and not ResourceLoader.exists(UNIT_DIR + String(sprite_id) + ".png"):
		texture = _load(UNIT_DIR + "swordsman" + layer + ".png")
	return texture


## The battle sprite of a general (&"general") or an advisor (&"advisor") with this look.
## `weapon_type`: the general's worn weapon (Item.WEAPON_TYPES, M12e); &"" is a plain sword.
## `stars` picks the look of their tier (officer_tier, M16g).
static func officer_sprite(kind: StringName, look: OfficerLook, weapon_type: StringName = &"",
		stars: int = 1) -> StringName:
	var id := "%s_%s" % [kind, "f" if look != null and look.is_female() else "m"]
	id += "_" + String(weapon_type) if weapon_type != &"" else ""
	return StringName(id + OFFICER_TIER_SUFFIXES[officer_tier(stars) - 1])


## 1 (1–2★), 2 (3–4★) or 3 (5–6★).
static func officer_tier(stars: int) -> int:
	return clampi((stars + 1) / 2, 1, 3)


## A general on foot (M16h, for the duel mini game): general_foot_<m|f>[_<weapon>]_t<tier>.
static func foot_sprite(look: OfficerLook, weapon_type: StringName = &"", stars: int = 1) -> StringName:
	return StringName(String(officer_sprite(&"general", look, weapon_type, stars)).replace("general_", "general_foot_"))


## Frames per state in this sprite's sheet.
static func frames_of(sprite_id: StringName) -> int:
	return OFFICER_FRAMES if is_officer_sheet(sprite_id) else UNIT_FRAMES


## Rows in this sprite's sheet: officers have no charge row.
static func rows_of(sprite_id: StringName) -> int:
	if not is_officer_sheet(sprite_id):
		return UNIT_STATES.size()
	return GENERAL_STATES.size() if String(sprite_id).begins_with("general_") else OFFICER_ROWS


static func is_officer_sheet(sprite_id: StringName) -> bool:
	var id := String(sprite_id)
	return id.right(3) in OFFICER_TIER_SUFFIXES or id.begins_with("npc_")


## The empty art pixels around the drawing in this sprite's frames (x: each side, y: above).
static func room_of(sprite_id: StringName) -> Vector2:
	var id := String(sprite_id)
	if not is_officer_sheet(sprite_id):
		return SOLDIER_ROOM
	if id.begins_with("advisor_"):
		return ADVISOR_ROOM
	return FOOT_ROOM if id.begins_with("general_foot_") or id.begins_with("npc_") else MOUNTED_ROOM


## The size of the figure itself in art pixels, without the empty room of its frame.
static func figure_size(sprite_id: StringName) -> Vector2:
	var sheet := unit_sheet(sprite_id)
	if sheet == null:
		return Vector2(16, 16)
	var room := room_of(sprite_id)
	return sheet.get_size() / Vector2(frames_of(sprite_id), rows_of(sprite_id)) - Vector2(room.x * 2.0, room.y)


## This soldier standing, for icons in lists: the figure without its frame's empty room (null
## without a sheet). A little of the room stays for the tip of a tall weapon.
static func unit_icon(sprite_id: StringName) -> Texture2D:
	var sheet := unit_sheet(sprite_id)
	if sheet == null:
		return null
	var room := room_of(sprite_id)
	var frame := unit_frame(sheet, &"stand", 0, frames_of(sprite_id), rows_of(sprite_id))
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(frame.position + Vector2(room.x - 2.0, room.y - 4.0), figure_size(sprite_id) + Vector2(4, 4))
	return atlas


## The frame to show `beat` beats into a loop, a beat being one soldier frame (callers count
## seconds × their frames per second): officers step through their extra frames in the same time.
static func anim_frame(sprite_id: StringName, beat: float) -> int:
	var frames := frames_of(sprite_id)
	return int(beat * frames / BEAT_FRAMES) % frames


## The 5–6★ aura (M16g) under an officer whose sprite stands on `foot`, `art_scale` × the art and
## `sprite_id` sized: a soft pulsing glow at 5★, a gold one at 6★. Draw it before the sprite and
## draw_aura_sparks after. `time` in seconds.
static func draw_aura(canvas: CanvasItem, sprite_id: StringName, foot: Vector2, art_scale: float, stars: int,
		time: float) -> void:
	if stars < AURA_MIN_STARS:
		return
	var gold := stars >= 6
	var pulse := 0.5 + 0.5 * sin(time * 3.0)
	var color := Color(1.0, 0.82, 0.25) if gold else Color(0.7, 0.88, 1.0)
	var radius := _aura_width(sprite_id) * 0.5 * art_scale
	canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.32))
	for ring in 3:
		var alpha := (0.3 + 0.15 * pulse) * (1.0 - ring * 0.3)
		canvas.draw_circle(Vector2.ZERO, radius * (0.6 + ring * 0.25), Color(color, alpha))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The 6★ aura's gold sparks rising around the officer, drawn over their sprite (draw_aura).
static func draw_aura_sparks(canvas: CanvasItem, sprite_id: StringName, foot: Vector2, art_scale: float,
		stars: int, time: float) -> void:
	if stars < 6:
		return
	var width := _aura_width(sprite_id)
	for i in 8:
		var rise := fmod(time * 0.5 + i / 8.0, 1.0)
		var x := sin(i * 2.4 + time * 0.7) * width * 0.45 * art_scale
		var spark := foot + Vector2(x, -rise * width * 0.9 * art_scale)
		var side := art_scale * (1.5 if i % 2 == 0 else 1.0)
		var fade := 1.0 - rise * rise
		canvas.draw_rect(Rect2(spark - Vector2.ONE * side * 0.5, Vector2.ONE * side), Color(0.85, 0.55, 0.1, fade))
		canvas.draw_rect(Rect2(spark - Vector2.ONE * side * 0.25, Vector2.ONE * side * 0.5),
				Color(1.0, 1.0, 0.75, fade))


## The width of a frame of this sprite in art pixels (16 when it cannot be loaded).
static func _aura_width(sprite_id: StringName) -> float:
	return figure_size(sprite_id).x


## Tints for draw_unit: the side's color, plus the officer's hair and accent colors.
static func unit_tints(clothes: Color, look: OfficerLook = null) -> Dictionary:
	var tints := {"_team": clothes}
	if look != null:
		tints["_hair"] = look.hair_tint()
		tints["_accent"] = look.accent_color()
	return tints


## Draws one frame of a unit sprite with its foot (bottom middle) at `foot`; `scale.x` < 0 mirrors.
## `tints` maps a layer suffix to its color (unit_tints); untinted gray layers are skipped.
static func draw_unit(canvas: CanvasItem, sprite_id: StringName, foot: Vector2, rotation: float, scale: Vector2,
		state: StringName, frame: int, tints: Dictionary, darken: float = 0.0,
		alpha: float = 1.0) -> void:
	var base := unit_sheet(sprite_id)
	if base == null:
		return
	var region := unit_frame(base, state, frame, frames_of(sprite_id), rows_of(sprite_id))
	var rect := Rect2(Vector2(-region.size.x * 0.5, -region.size.y), region.size)
	canvas.draw_set_transform(foot, rotation, scale)
	canvas.draw_texture_rect_region(base, rect, region, Color(Color.WHITE.darkened(darken), alpha))
	for layer in LAYERS:
		if layer == "" or not tints.has(layer):
			continue
		var sheet := unit_sheet(sprite_id, layer)
		if sheet != null:
			canvas.draw_texture_rect_region(sheet, rect, region, Color((tints[layer] as Color).darkened(darken), alpha))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The region of `sheet` (with `frames` frames per state and `rows` states) holding `frame` of
## `state`; a state past the sheet's rows (an officer's charge) shows the walk.
static func unit_frame(sheet: Texture2D, state: StringName, frame: int, frames: int = UNIT_FRAMES,
		rows: int = UNIT_STATES.size()) -> Rect2:
	var size := sheet.get_size() / Vector2(frames, rows)
	var row := UNIT_STATES.find(state)
	if rows == GENERAL_STATES.size():
		row = GENERAL_STATES.find(state if state != &"charge" else &"walk")
	if row < 0 or row >= rows:
		row = 1 if row >= rows else 0
	return Rect2(Vector2(frame % frames, row) * size, size)


## Ruler.PRESETS[`preset`] on the throne from the front (tools/art/throne_art.py): 2 frames, eyes
## open and closed; `layer` "_team" is the robe in grays.
static func throne(preset: int, layer: String = "") -> Texture2D:
	return _load(UNIT_DIR + "ruler_throne_%d%s.png" % [preset, layer])


## Battlefield pieces: &"mountains", &"cloud", &"ground", &"town", &"camp" (+ &"camp_team").
static func battle(piece: StringName) -> Texture2D:
	return _load(BATTLE_DIR + String(piece) + ".png")


## Effect strips (2 frames side by side): &"fire", &"smoke", &"sparkle"; &"arrow" is one image.
static func effect(effect_id: StringName) -> Texture2D:
	return _load(EFFECT_DIR + String(effect_id) + ".png")


# --- Portraits (M12c) ---------------------------------------------------------------------

## A portrait part (tools/art/portrait_art.py), or null.
static func portrait_part(part: String) -> Texture2D:
	return _load(PORTRAIT_DIR + part + ".png")


## A hand-drawn portrait for this officer, if one was dropped into CUSTOM_PORTRAIT_DIR.
static func custom_portrait(officer_name: String) -> Texture2D:
	return _load(CUSTOM_PORTRAIT_DIR + officer_name + ".png")


## The ruler's drawn portrait (assets/portraits/ruler/ruler_<preset>.png, M16h), or null.
static func ruler_portrait(preset: int) -> Texture2D:
	return _load(PORTRAIT_DIR + "ruler/ruler_%d.png" % preset)


## A non-officer character's portrait (96×96 with its background, e.g. the black market's
## merchant): a hand-drawn CUSTOM_PORTRAIT_DIR/<id>.png wins over the generated npc/<id>.png.
static func npc_portrait(npc_id: StringName) -> Texture2D:
	var custom := _load(CUSTOM_PORTRAIT_DIR + String(npc_id) + ".png")
	return custom if custom != null else _load(PORTRAIT_DIR + "npc/" + String(npc_id) + ".png")


## "general_m", "advisor_f"…: which pool portraits fit this officer.
static func portrait_group(officer: Officer) -> String:
	return "%s_%s" % ["advisor" if officer is Advisor else "general", "f" if officer.look.is_female() else "m"]


## The pool portraits of a group, sorted (ResourceLoader.list_directory also works in exports).
static func portrait_pool(group: String) -> PackedStringArray:
	if not _pool_cache.has(group):
		var names := PackedStringArray()
		if DirAccess.dir_exists_absolute(PORTRAIT_POOL_DIR):
			for file in ResourceLoader.list_directory(PORTRAIT_POOL_DIR):
				if file.begins_with(group + "_") and file.get_extension().to_lower() == "png":
					names.append(file)
		names.sort()
		_pool_cache[group] = names
	return _pool_cache[group]


## One of `names`, always the same for the same officer name; "" when the pool is empty.
static func pick_portrait(names: PackedStringArray, officer_name: String) -> String:
	return names[posmod(hash(officer_name), names.size())] if not names.is_empty() else ""


static func pool_portrait(file: String) -> Texture2D:
	return _load(PORTRAIT_POOL_DIR + file) if file != "" else null


## The officer's pool portrait: the one they were given (OfficerLook.portrait) while it is still
## in the pool, otherwise one picked from their name; null when the pool has none for them.
static func officer_pool_portrait(officer: Officer) -> Texture2D:
	var names := portrait_pool(portrait_group(officer))
	var file := officer.look.portrait if names.has(officer.look.portrait) else pick_portrait(names, officer.name)
	return pool_portrait(file)


## Gives a new officer their pool portrait for good (saved in their look).
static func assign_portrait(officer: Officer) -> void:
	officer.look.portrait = pick_portrait(portrait_pool(portrait_group(officer)), officer.name)


# --- World map (M12c) ---------------------------------------------------------------------

## World map pieces: &"parchment", &"mountain", &"trees", &"fort" (+ &"fort_team"),
## &"icon_war", &"icon_alliance", &"icon_pact".
static func world(piece: StringName) -> Texture2D:
	return _load(WORLD_DIR + String(piece) + ".png")

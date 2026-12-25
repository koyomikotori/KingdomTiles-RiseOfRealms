class_name RealmScenery
extends RefCounted
## The land between the realm map's towns (M22c, GDD §48c): trees and hills in the open spots away
## from towns, labels and roads, always in the same places, and their look by season: blossoms in
## spring, orange leaves in autumn, snow on top in winter. Drawing only.

const SEED := 7
const TRIES := 1400
## Room kept around towns (their name and numbers are below them), roads and other pieces.
const TOWN_ROOM := 62.0
const ROAD_ROOM := 24.0
const PIECE_ROOM := 40.0
const PIECES: Array[StringName] = [&"trees", &"trees", &"pines", &"pines", &"hills", &"mountain"]
const BLOSSOM := Color(1.0, 0.72, 0.82)
const SNOW := Color(0.96, 0.98, 1.0)
## How many pixels of snow lie on top of each column in winter.
const SNOW_DEPTH := 3

static var _pieces: Array[Dictionary] = []
static var _textures: Dictionary[String, Texture2D] = {}


## [{"piece", "pos"}] from the top of the map down; `pos` is the foot's middle (map units).
static func pieces() -> Array[Dictionary]:
	if not _pieces.is_empty():
		return _pieces
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in TRIES:
		var at := Vector2(rng.randf_range(10.0, RealmMap.MAP_SIZE.x - 10.0), rng.randf_range(20.0, RealmMap.MAP_SIZE.y))
		var piece := PIECES[rng.randi() % PIECES.size()]
		if _is_open(at):
			if piece == &"mountain" and _pieces.size() % 2 == 1:
				piece = &"mountain_2"
			_pieces.append({"piece": piece, "pos": at})
	_pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.y < b.pos.y)
	return _pieces


static func _is_open(at: Vector2) -> bool:
	for town in RealmMap.TOWN_COUNT:
		if at.distance_to(RealmMap.position(town) + Vector2(0, 12)) < TOWN_ROOM:
			return false
	for road in RealmMap.roads():
		var nearest := Geometry2D.get_closest_point_to_segment(at, RealmMap.position(road.x), RealmMap.position(road.y))
		if nearest.distance_to(at) < ROAD_ROOM:
			return false
	for other in _pieces:
		if other.pos.distance_to(at) < PIECE_ROOM:
			return false
	return true


## The piece as it looks in `season` (Seasons.Season); null without art.
static func texture(piece: StringName, season: int) -> Texture2D:
	var key := "%s:%d" % [piece, season]
	if not _textures.has(key):
		_textures[key] = _recolored(GameArt.world(piece), season)
	return _textures[key]


static func _recolored(art: Texture2D, season: int) -> Texture2D:
	if art == null or season == Seasons.Season.SUMMER:
		return art
	var image := art.get_image()
	if image == null or image.is_empty():
		return art
	# A copy: without a renderer (tests) get_image gives the texture's own picture.
	image = image.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	for x in image.get_width():
		var depth := 0
		for y in image.get_height():
			var color := image.get_pixel(x, y)
			if color.a < 0.5:
				continue
			depth += 1
			var spot := absi(hash(Vector2i(x / 2, y / 2))) % 100
			var leaf := color.g > color.r * 1.05 and color.g > color.b * 1.1 and color.v > 0.2
			match season:
				Seasons.Season.SPRING:
					if leaf and spot < 30 and color.v > 0.35:
						color = BLOSSOM.darkened(0.0 if spot < 15 else 0.12)
				Seasons.Season.AUTUMN:
					if leaf:
						color = Color.from_hsv(0.05 + spot * 0.0008, 0.8, minf(1.0, color.v * 1.45))
				Seasons.Season.WINTER:
					# The first pixel is the outline.
					if depth > 1 and depth <= 1 + SNOW_DEPTH:
						color = SNOW.darkened(0.0 if spot < 70 else 0.1)
					elif leaf:
						color = color.lerp(Color(0.62, 0.7, 0.72), 0.45)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)

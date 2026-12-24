class_name Sfx
extends RefCounted
## Sounds and music by id (GDD §13, M14a). Static calls usable anywhere; they go to the
## SoundPlayer autoload and do nothing without it (headless tests). Generated files live in
## assets/audio/sfx/ and assets/audio/music/ (tools/audio/sound_gen.py); a file of the same name in
## assets/audio/custom/ (.ogg, .wav or .mp3) replaces the generated one.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const AMBIENCE_DIR := "res://assets/audio/ambience/"
const CUSTOM_DIR := "res://assets/audio/custom/"
const CUSTOM_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]

## Every effect the game plays (each has a generated file).
const EFFECTS: Array[StringName] = [&"click", &"open", &"error", &"place_land", &"build", &"complete", &"upgrade",
		&"recruit", &"demolish", &"end_turn", &"coins", &"event", &"forge", &"level_up", &"bird_1", &"bird_2",
		&"hammer", &"battle_start", &"bow", &"crossbow", &"gun", &"cannon", &"charge", &"clash_1", &"clash_2",
		&"clash_3", &"horn", &"general_fallen", &"stratagem",
		&"firework_up", &"firework", &"collect", &"reveal", &"star", &"rank_up", &"near_forge", &"near_mill",
		&"near_market", &"near_temple", &"near_horse", &"near_mine", &"near_water", &"match_1", &"match_2", &"match_3", &"match_4",
		&"match_5", &"match_6", &"rooster", &"cricket", &"find_event", &"find_treasure", &"find_dungeon"]
## Looping music, and the short pieces played once (`sting`).
const MUSIC: Array[StringName] = [&"menu", &"kingdom", &"kingdom_spring", &"kingdom_autumn", &"kingdom_winter",
		&"battle", &"battle_tense", &"expedition"]
const STINGS: Array[StringName] = [&"victory", &"defeat"]
## What `music(&"kingdom")` plays by Seasons.Season (M22d): the same tune, "kingdom" itself in summer.
const KINGDOM_BY_SEASON: Array[StringName] = [&"kingdom_spring", &"kingdom", &"kingdom_autumn", &"kingdom_winter"]

## The kingdom's season, set by the kingdom scene.
static var season := Seasons.Season.SUMMER


## Plays effect `id` (`volume_db` relative, pitch varied a little so repeats sound alive).
static func play(id: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.05, bus: StringName = &"SFX") -> void:
	var player := _player()
	if player != null:
		player.play_effect(id, volume_db, pitch_jitter, bus)


## Fades over to looping music `id` (nothing if it is already playing).
static func music(id: StringName) -> void:
	var player := _player()
	if player != null:
		player.play_music(kingdom_music(season) if id == &"kingdom" else id)


## The kingdom's piece for a season. The player's own kingdom file plays all year, unless they also
## gave one for the season.
static func kingdom_music(in_season: int) -> StringName:
	var id := KINGDOM_BY_SEASON[in_season]
	return &"kingdom" if _custom_path(&"kingdom") != "" and _custom_path(id) == "" else id


## Fades over to the looping background sound `id` of the map ("" = silence).
static func ambience(id: StringName, volume_db: float = 0.0) -> void:
	var player := _player()
	if player != null:
		player.play_ambience(id, volume_db)


## Stops the music and plays the short piece `id` once.
static func sting(id: StringName) -> void:
	var player := _player()
	if player != null:
		player.play_sting(id)


## The stream for `id` in `folder` (SFX_DIR, MUSIC_DIR or AMBIENCE_DIR), the player's own file first; null when missing.
static func load_stream(folder: String, id: StringName) -> AudioStream:
	var custom := _custom_path(id)
	if custom != "":
		return load(custom)
	var generated := "%s%s.wav" % [folder, id]
	return load(generated) if ResourceLoader.exists(generated) else null


static func _custom_path(id: StringName) -> String:
	for extension in CUSTOM_EXTENSIONS:
		var custom := "%s%s.%s" % [CUSTOM_DIR, id, extension]
		if ResourceLoader.exists(custom):
			return custom
	return ""


static func _player() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"SoundPlayer") if tree != null and tree.root != null else null

class_name ClanLeaders
extends RefCounted
## Clan leaders (GDD §52b, M26b): every clan has a named leader with a portrait from the officer
## pool, made the first time they are needed and saved. They never fight. They say one line by
## their clan's personality on a war, a peace offer, a pact, an alliance and when annexed; once
## annexed they may ask to serve the kingdom (aggressive clans' leaders as generals, the others as
## advisors), more likely the better the relation was when the war began.

const LINES_PATH := "res://data/counsel/leaders.json"
const PERSONALITY_KEYS: Array[String] = ["peaceful", "aggressive", "merchant", "isolated"]
## Chance to ask to serve: JOIN_BASE + relation at the start of the war × JOIN_PER_RELATION.
const JOIN_BASE := 0.30
const JOIN_PER_RELATION := 0.005
const JOIN_MIN := 0.05
const JOIN_MAX := 0.8
## Their stars by the clan's tier at its full strength: weak, medium (one of the two), strong.
const STARS_WEAK := 2
const STARS_MEDIUM: Array[int] = [3, 4]
const STARS_STRONG := 5

## clan id -> the leader (a General for aggressive clans, otherwise an Advisor; only name, look
## and stars matter until they join).
var leaders: Dictionary[StringName, Officer] = {}
var rng := RandomNumberGenerator.new()

static var _lines: Dictionary = {}
static var _line_rng := RandomNumberGenerator.new()


func leader_of(state: KingdomState, clan_id: StringName) -> Officer:
	if not leaders.has(clan_id):
		var aggressive := state.diplomacy.clans[clan_id].data.personality == ClanData.Personality.AGGRESSIVE
		var leader: Officer = General.new() if aggressive else Advisor.new()
		leader.look = OfficerLook.random(rng)
		leader.name = Officer.random_name(rng, leader.look.is_female(),
				Generals.GIVEN_NAMES if aggressive else Advisors.ADVISOR_NAMES)
		GameArt.assign_portrait(leader)
		leaders[clan_id] = leader
	var result := leaders[clan_id]
	result.stars = join_stars(state, clan_id)
	return result


func is_general(clan_id: StringName) -> bool:
	return leaders.get(clan_id) is General


static func role_name(leader: Officer) -> String:
	return "tướng" if leader is General else "mưu sĩ"


## "Tộc trưởng Lăng Văn Hùng".
func title_of(state: KingdomState, clan_id: StringName) -> String:
	return "Tộc trưởng %s" % leader_of(state, clan_id).name


## Their stars when joining: by the tier of the clan's full strength (an annexed clan is weak).
func join_stars(state: KingdomState, clan_id: StringName) -> int:
	var strength := state.wars.max_strength_at(clan_id, state.turn) / maxf(0.01, state.wars.enemy_scale)
	if strength >= Wars.STRONG_FROM:
		return STARS_STRONG
	if strength >= Wars.MEDIUM_FROM:
		return STARS_MEDIUM[absi(hash(String(clan_id))) % STARS_MEDIUM.size()]
	return STARS_WEAK


static func join_chance(relation: int) -> float:
	return clampf(JOIN_BASE + relation * JOIN_PER_RELATION, JOIN_MIN, JOIN_MAX)


## Rolled once when the clan is annexed: whether the leader asks to serve.
func roll_join(state: KingdomState, clan_id: StringName) -> bool:
	return rng.randf() < join_chance(state.wars.fronts[clan_id].war_relation)


## The leader joins as a general or an advisor; false when there is no room.
func accept(state: KingdomState, clan_id: StringName) -> bool:
	var leader := leader_of(state, clan_id)
	var officer: Officer = state.generals.generate(leader.stars) if leader is General \
			else state.advisors.generate(leader.stars)
	officer.name = leader.name
	officer.look = leader.look
	if not state.generals.has_room_for(officer):
		return false
	if officer is General:
		state.generals.add(officer as General)
	else:
		state.advisors.add(officer as Advisor)
	state.note_deed(&"officer_joined")
	return true


## One line of `topic` from the leader of `clan_id`, by its personality ({kingdom}, {clan} filled).
func line(state: KingdomState, clan_id: StringName, topic: StringName) -> String:
	var data := state.diplomacy.clans[clan_id].data
	return line_for(topic, data.personality, {"clan": data.display_name, "kingdom": kingdom_label(state.kingdom_name)})


## How a leader names the player's kingdom: its own name, or "quý quốc" for the default one.
static func kingdom_label(kingdom_name: String) -> String:
	var name := kingdom_name.strip_edges()
	return "quý quốc" if name.is_empty() or name == KingdomState.DEFAULT_KINGDOM_NAME else name


static func line_for(topic: StringName, personality: int, context: Dictionary = {}) -> String:
	var options: Array = lines().get(String(topic), {}).get(PERSONALITY_KEYS[personality], [])
	if options.is_empty():
		return ""
	return String(options[_line_rng.randi_range(0, options.size() - 1)]).format(context)


static func lines() -> Dictionary:
	if _lines.is_empty():
		_lines = Counsel._load(LINES_PATH)
	return _lines


func to_save() -> Dictionary:
	var result := {}
	for clan_id in leaders:
		var leader := leaders[clan_id]
		result[String(clan_id)] = {"kind": "general" if leader is General else "advisor", "name": leader.name,
				"look": leader.look.to_save()}
	return result


func load_save(data: Dictionary) -> void:
	leaders.clear()
	for key: String in data:
		var entry: Dictionary = data[key]
		var leader: Officer = General.new() if entry.get("kind", "") == "general" else Advisor.new()
		leader.name = String(entry.get("name", ""))
		leader.look = OfficerLook.from_save(entry.get("look", {}))
		leaders[StringName(key)] = leader

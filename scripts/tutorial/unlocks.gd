class_name Unlocks
extends RefCounted
## Gradual opening of the game for new players (GDD §49d, M23d): each part of PARTS opens on its
## turn, or earlier once the kingdom has done something that calls for it (`_early`). Until then its
## buttons are hidden and its events do not happen. Pure, owned and saved by KingdomState; off (all
## open) unless the new game asked for it, and in older saves.
##
## MOMENTS are not locked: they have their own start in the game and only get the counselor's line
## the first time they show up.

signal opened(part: StringName)

const OFFICERS := &"officers"
const EVENTS := &"events"
const DIPLOMACY := &"diplomacy"
const PEOPLE := &"people"
const GAMES := &"games"
const POLICIES := &"policies"
const EDICTS := &"edicts"
const FINDS := &"finds"

## The turn each part opens at the latest.
const PARTS: Dictionary[StringName, int] = {
	OFFICERS: 3, EVENTS: 4, DIPLOMACY: 5, PEOPLE: 6, GAMES: 7, POLICIES: 8,
}
const MOMENTS: Array[StringName] = [EDICTS, FINDS]
## Parts that open without a word: the event window speaks for itself.
const SILENT: Array[StringName] = [EVENTS]
const TITLES: Dictionary[StringName, String] = {
	OFFICERS: "Chiêu hiền", DIPLOMACY: "Ngoại giao", PEOPLE: "Dân số và lòng dân",
	GAMES: "Tỉ thí và Đấu trí", POLICIES: "Quốc sách", EDICTS: "Chiếu chỉ", FINDS: "Chuyện trên bản đồ",
}
const OFFICERS_SQUADS := 4
const DIPLOMACY_SQUADS := 5
const EARLY_CASTLE := 2
const GAMES_OFFICERS := 3
const HOUSE_ID := &"house"

## False: everything is open and nobody introduces anything.
var active := false
## Parts opened and moments met so far.
var seen: Array[StringName] = []
## Waiting for the counselor's line, oldest first.
var waiting: Array[StringName] = []


func start() -> void:
	active = true
	seen.clear()
	waiting.clear()


func is_open(part: StringName) -> bool:
	return not active or seen.has(part)


## Every part is open (moments do not count).
func all_open() -> bool:
	return PARTS.keys().all(is_open)


## "Mở hết": the whole game at once, no introductions.
func open_all() -> void:
	if not active:
		return
	active = false
	waiting.clear()
	for part in PARTS:
		if not seen.has(part):
			seen.append(part)
			opened.emit(part)


## Opens what is due and notes the moments that just showed up.
func update(state: KingdomState) -> void:
	if not active:
		return
	for part in PARTS:
		if not seen.has(part) and (state.turn >= PARTS[part] or _early(part, state)):
			_open(part)
	for moment in MOMENTS:
		if not seen.has(moment) and _is_here(moment, state):
			_open(moment)


func _open(part: StringName) -> void:
	seen.append(part)
	if not SILENT.has(part):
		waiting.append(part)
	opened.emit(part)


static func _early(part: StringName, state: KingdomState) -> bool:
	match part:
		OFFICERS:
			return state.army.count_squads() >= OFFICERS_SQUADS
		EVENTS:
			return state.castle_level >= EARLY_CASTLE
		DIPLOMACY:
			return state.army.count_squads() >= DIPLOMACY_SQUADS or state.castle_level >= EARLY_CASTLE
		PEOPLE:
			return state.board.count_buildings(HOUSE_ID) > 0 or state.population.turns_to_uprising(state) > 0
		GAMES:
			return _officers(state) >= GAMES_OFFICERS
		POLICIES:
			return state.renown.rank() > 0
	return false


static func _is_here(moment: StringName, state: KingdomState) -> bool:
	match moment:
		EDICTS:
			return state.edicts.is_running()
		FINDS:
			return not state.finds.marks.is_empty()
	return false


static func _officers(state: KingdomState) -> int:
	return state.generals.generals.size() + state.advisors.advisors.size()


## What the counselor should introduce now, or &"".
func current() -> StringName:
	return waiting[0] if active and not waiting.is_empty() else &""


## The player read the line, or already went to the place it is about.
func introduced(part: StringName) -> void:
	waiting.erase(part)


## Whether an event may be rolled: events open first, then those about clans and officers' wishes
## with their own part.
func allows_event(event: EventData) -> bool:
	if not is_open(EVENTS):
		return false
	if event.needs_clan and not is_open(DIPLOMACY):
		return false
	if event.officer_request != &"" and not is_open(GAMES):
		return false
	return true


## Whether an edict may ask for this deed (Edicts, "measure").
func allows_deed(measure: String) -> bool:
	match measure:
		"officer_joined":
			return is_open(OFFICERS)
		"spars_won", "memories_won":
			return is_open(GAMES)
		"trade", "gift", "agreement", "alliance":
			return is_open(DIPLOMACY)
	return true


func to_save() -> Dictionary:
	return {"active": active, "seen": seen.map(func(part: StringName) -> String: return String(part)),
			"waiting": waiting.map(func(part: StringName) -> String: return String(part))}


## Saves from before M23d ({}): everything is open.
func load_save(data: Dictionary) -> void:
	active = bool(data.get("active", false))
	seen.clear()
	waiting.clear()
	for part in data.get("seen", []):
		seen.append(StringName(part))
	for part in data.get("waiting", []):
		waiting.append(StringName(part))

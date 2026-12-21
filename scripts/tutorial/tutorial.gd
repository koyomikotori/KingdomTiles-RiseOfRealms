class_name Tutorial
extends RefCounted
## The first-game tutorial (GDD §29, M18a; cut to the first turn or two in M23d, the rest of the
## game is introduced as it opens: Unlocks): the counselor leads the player through STEPS one at a
## time. Pure progress logic, owned and saved by KingdomState; TutorialOverlay shows it.
##
## A step ends in one of three ways (`need`):
## - NEXT: the player reads it and presses "Tiếp".
## - EVENT: the kingdom scene reports something the player did (`notify`), e.g. &"piece_placed".
## - STATE: the game state moved past the value it had when the step began (`update`), e.g. one
##   more farm or a later turn. Counting from the step's start means work done earlier never
##   skips a step by itself.
## Nothing is blocked: other buttons keep working; the step just waits. "Bỏ qua" ends it any time.

signal ended(skipped: bool)

enum Need { NEXT, EVENT, STATE }

const OFF := -1
## {id, need, event (EVENT) / check (STATE), target}: `target` names what the overlay points at
## (TutorialOverlay asks the kingdom scene for it); &"" points at nothing.
const STEPS: Array[Dictionary] = [
	{"id": &"welcome", "need": Need.NEXT, "target": &""},
	{"id": &"place_piece", "need": Need.EVENT, "event": &"piece_placed", "target": &"hand"},
	{"id": &"build_farm", "need": Need.STATE, "check": &"farms", "target": &"farm_entry"},
	{"id": &"end_turn", "need": Need.STATE, "check": &"turn", "target": &"end_turn"},
	{"id": &"recruit", "need": Need.STATE, "check": &"squads", "target": &"recruit_button"},
	{"id": &"goal", "need": Need.NEXT, "target": &""},
]

## Index into STEPS, or OFF (never started, finished or skipped).
var step := OFF
## The STATE step's value when it began (measure).
var baseline := 0


func start(state: KingdomState) -> void:
	step = 0
	_enter(state)


func is_active() -> bool:
	return step >= 0 and step < STEPS.size()


func current() -> Dictionary:
	return STEPS[step] if is_active() else {}


func current_id() -> StringName:
	return current().get("id", &"")


## The player pressed "Tiếp" on a NEXT step.
func next(state: KingdomState) -> bool:
	if not is_active() or current().need != Need.NEXT:
		return false
	_advance(state)
	return true


## The kingdom scene reports what the player did; true when it ended the step.
func notify(event: StringName, state: KingdomState) -> bool:
	if not is_active() or current().need != Need.EVENT or current().event != event:
		return false
	_advance(state)
	return true


## Checks a STATE step; true when it ended the step.
func update(state: KingdomState) -> bool:
	if not is_active() or current().need != Need.STATE or measure(current().check, state) <= baseline:
		return false
	_advance(state)
	return true


func skip() -> void:
	if not is_active():
		return
	step = OFF
	ended.emit(true)


## What a STATE step counts.
static func measure(check: StringName, state: KingdomState) -> int:
	match check:
		&"farms":
			return state.board.count_buildings(&"farm", true)
		&"turn":
			return state.turn
		&"squads":
			return state.army.count_squads()
	return 0


func _advance(state: KingdomState) -> void:
	step += 1
	if step >= STEPS.size():
		step = OFF
		ended.emit(false)
		return
	_enter(state)


func _enter(state: KingdomState) -> void:
	baseline = measure(current().get("check", &""), state) if current().need == Need.STATE else 0


func to_save() -> Dictionary:
	return {"step": step, "baseline": baseline}


## Older saves have no tutorial: it stays off.
func load_save(data: Dictionary) -> void:
	step = int(data.get("step", OFF))
	if step >= STEPS.size():
		step = OFF
	baseline = int(data.get("baseline", 0))

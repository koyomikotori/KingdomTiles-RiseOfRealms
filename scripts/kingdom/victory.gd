class_name Victory
extends RefCounted
## Win and loss conditions (GDD §9b, campaign rules §15): uniting the land (every clan annexed or
## allied), then in the realm phase the crowning (GDD §40, M18f-c: no independent nation left),
## and the fall of the castle or of the realm's capital. Owned by KingdomState; takes the state as
## an argument instead of holding it, so there is no reference cycle.

enum Path { CONQUEST, EMPEROR }

const NO_PATH := -1
const PATH_NAMES: Array[String] = ["Thống nhất thiên hạ", "Lên ngôi Hoàng đế"]
const PATH_DESCRIPTIONS: Array[String] = ["Mọi gia tộc trên bản đồ đều đã bị thôn tính hoặc là đồng minh.",
		"Không còn nước độc lập nào: mọi nước đã bị diệt hoặc quy phục."]
## Warn when this little land is left outside the castle.
const DANGER_CELLS := 6

## The path already won (the player kept playing), or NO_PATH. Uniting the clans only: the
## crowning is `emperor`.
var won_path := NO_PATH
## Crowned emperor (GDD §40): the game is over.
var emperor := false
## The castle (or the realm's capital) fell: the game is over.
var lost := false


## {"united": clans annexed or allied, "total": clans on the map}.
func progress(state: KingdomState) -> Dictionary:
	return {"united": state.diplomacy.count_united(), "total": state.diplomacy.clans.size()}


func is_achieved(state: KingdomState) -> bool:
	var counts := progress(state)
	return counts.total > 0 and counts.united >= counts.total


## The realm phase is on and every nation is destroyed or has submitted (GDD §40).
static func can_crown(state: KingdomState) -> bool:
	return state.realm.active and RealmWar.live_nations(state.realm).is_empty()


## Whether the game has ended (crowned or lost): nothing more to play.
func is_over() -> bool:
	return emperor or lost


## End of every turn: check().
func end_turn(state: KingdomState) -> int:
	return check(state)


## The path won right now, or NO_PATH. Each victory is reported once: after uniting the clans the
## player keeps playing; the crowning ends the game.
func check(state: KingdomState) -> int:
	if lost or emperor:
		return NO_PATH
	if can_crown(state):
		emperor = true
		return Path.EMPEROR
	if won_path != NO_PATH:
		return NO_PATH
	if is_achieved(state):
		won_path = Path.CONQUEST
		return won_path
	return NO_PATH


## Little land is left around the castle: one more lost invasion may end the game.
func castle_in_danger(state: KingdomState) -> bool:
	return state.board.count_land_outside_castle() <= DANGER_CELLS


func to_save() -> Dictionary:
	return {"won_path": won_path, "lost": lost, "emperor": emperor}


func load_save(data: Dictionary) -> void:
	won_path = int(data.won_path)
	lost = bool(data.lost)
	emperor = bool(data.get("emperor", false))

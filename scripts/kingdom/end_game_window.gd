class_name EndGameWindow
extends ModalWindow
## Victory or defeat screen (GDD §9b) with the game's statistics. After uniting the clans the
## player may keep playing; the crowning (GDD §40, Victory.Path.EMPEROR) ends the game like a
## defeat: only the main menu is left (loading too, after a defeat). It cannot be closed with Esc.

## "Chinh phạt thiên hạ" was chosen: the kingdom scene starts the realm phase (M18f).
signal realm_requested

const VICTORY_COLOR := Color(0.62, 0.42, 0.08)
const DEFEAT_COLOR := UiPalette.WARNING

var _state: KingdomState
var _system: SaveSystem
var _host: Node


## `path` is the Victory.Path won, or Victory.NO_PATH for a defeat. `host` is where the load
## window opens.
func open(state: KingdomState, path: int, system: SaveSystem, host: Node) -> void:
	_state = state
	_system = system
	_host = host
	var won := path != Victory.NO_PATH
	var crowned := path == Victory.Path.EMPEROR
	Sfx.sting(&"victory" if won else &"defeat")
	var title := "Chiến thắng: %s!" % Victory.PATH_NAMES[path] if won else "Thành chính thất thủ!"
	if crowned:
		title = "Lên ngôi Hoàng đế!"
	elif not won and state.realm.active and state.realm.towns[Realm.HOME_CAPITAL].owner != Realm.PLAYER:
		title = "Kinh đô thất thủ!"
	var body := build_frame(title, VICTORY_COLOR if won else DEFEAT_COLOR, 0.42, false)
	var story := _label(_story(path), 16)
	body.add_child(story)
	var topic := &"emperor" if crowned else (&"victory" if won else &"defeat")
	var counsel := Counsel.lines(topic, state.counselor, Counsel.context(state))
	if not counsel.is_empty():
		var box := CounselBox.new()
		box.setup(counsel, get_viewport_rect().size.x * 0.42 - 60.0)
		body.add_child(box)
	if won and Difficulty.unlocks_legendary(state.difficulty):
		var opened := not GameSettings.legendary_unlocked()
		GameSettings.unlock_legendary()
		if opened:
			var unlocked := _label("Đã mở độ khó Huyền thoại cho ván sau!", 16)
			unlocked.add_theme_color_override("font_color", VICTORY_COLOR)
			body.add_child(unlocked)
	if crowned:
		for text in _unlock_notes():
			var note := _label(text, 15)
			note.add_theme_color_override("font_color", VICTORY_COLOR)
			body.add_child(note)
	body.add_child(HSeparator.new())
	body.add_child(_label(_statistics(), 15))
	if crowned:
		body.add_child(_label(_realm_statistics(), 15))
	add_action("Xem thống kê", _open_stats)
	if won and state.can_start_realm():
		var realm_note := _label("Năm quốc gia lớn vẫn đứng ngoài kia. Chinh phạt thiên hạ để mở giai đoạn Phân Chia Thiên Hạ, hoặc chơi tiếp như cũ (mở sau bằng nút Thiên hạ).", 15)
		realm_note.add_theme_color_override("font_color", VICTORY_COLOR)
		body.add_child(realm_note)
		add_action("Chinh phạt thiên hạ", func() -> void:
			realm_requested.emit()
			close())
	if crowned:
		pass  # The game is over.
	elif won:
		add_action("Chơi tiếp", close)
	else:
		add_action("Tải game", _open_load)
	add_action("Về menu chính", func() -> void: GameLaunch.to_menu(get_tree()))


func _story(path: int) -> String:
	match path:
		Victory.Path.CONQUEST:
			return "Mọi gia tộc đã quy phục hoặc kết minh dưới cờ của bạn. Thiên hạ giờ là một."
		Victory.Path.EMPEROR:
			return "Không còn nước nào dám đứng ngoài. Các vua chư hầu cúi đầu: %s trị vì thiên hạ, %s thành đế quốc." % [
					emperor_title(_state.ruler), Counsel.kingdom_label(_state.kingdom_name)]
	if _state.realm.active and _state.realm.towns[Realm.HOME_CAPITAL].owner != Realm.PLAYER:
		return "Quân địch phá vỡ thành đài, kinh đô thất thủ. Mộng thiên hạ của bạn tan thành mây khói."
	return "Quân địch tràn vào thành chính. Vương quốc của bạn đã sụp đổ."


## "Hoàng đế Minh", or just "Hoàng đế" for a ruler keeping the default name (GDD §40).
static func emperor_title(ruler: Ruler) -> String:
	if ruler == null or ruler.name == Ruler.DEFAULT_NAME:
		return "Hoàng đế"
	return "Hoàng đế " + ruler.full_name()


func _statistics() -> String:
	var annexed := 0
	var allies := 0
	for clan in _state.diplomacy.clans.values():
		annexed += 1 if clan.annexed else 0
		allies += 1 if clan.is_allied() else 0
	return "\n".join([
		"Độ khó: %s" % Difficulty.NAMES[_state.difficulty],
		"Số lượt: %d" % _state.turn,
		"Lãnh thổ: %d ô" % _state.board.count_owned_cells(),
		"Quân: %d lính (%d đơn vị)" % [_state.army.count_soldiers(), _state.army.count_squads()],
		"Trận đánh: thắng %d, thua %d" % [_state.stats.battles_won, _state.stats.battles_lost],
		"Gia tộc: %d sáp nhập, %d đồng minh" % [annexed, allies],
	])


## The realm phase at the crowning: towns held, nations destroyed, vassals.
func _realm_statistics() -> String:
	var realm := _state.realm
	var destroyed := 0
	for nation: Realm.Nation in realm.nations.values():
		destroyed += 1 if nation.destroyed and not Realm.is_outsider(nation.id) else 0
	return "
".join([
		"Trấn đang giữ: %d" % realm.count_owned(Realm.PLAYER),
		"Nước đã diệt: %d · chư hầu: %d" % [destroyed, realm.vassals().size()],
	])


## What the crowning unlocked for later games (the "Thiên tử" achievements' rewards).
func _unlock_notes() -> Array[String]:
	var notes: Array[String] = ["Mở khóa cho ván sau: màu quân Hoàng kim, chân dung chúa công Hoàng đế."]
	if _state.difficulty == Difficulty.Level.LEGENDARY:
		notes.append("Danh hiệu mới: Thiên Cổ Nhất Đế.")
	return notes


## The full statistics (StatsWindow, GDD §41) over this window.
func _open_stats() -> void:
	var window := StatsWindow.new()
	_host.add_child(window)
	window.open(_state)


func _open_load() -> void:
	var window := SaveSlotWindow.new()
	_host.add_child(window)
	window.open(SaveSlotWindow.Mode.LOAD, _system)
	window.load_requested.connect(func(slot: String) -> void:
		var error := GameLaunch.load_game(get_tree(), _system, slot)
		if error != "":
			window.show_error(error))

extends Node2D
## Kingdom screen: turns input into KingdomState actions and keeps the board view and UI in sync.

const NO_SELECTION := -1
const NO_BUILDING: StringName = &""
const NO_MOVE := Vector2i(-1, -1)
## Above the windows (the UI layer), below the touch tooltip (layer 120).
const TUTORIAL_LAYER := 60
## The "Đạt thành tựu!" notes (M18b), above the tutorial.
const ACHIEVEMENT_LAYER := 70
## Fanfare: over the windows and the tutorial, under the achievement notes.
const FANFARE_LAYER := 65
const END_TURN_TEXT := "Kết thúc lượt (Enter)"
## The hold slot and the next turn's pieces under the hand (M20a, GDD §45a): smaller tiles.
const HOLD_CELL := 14
const UPCOMING_CELL := 12
const HOLD_EMPTY_TEXT := "Trống"
const HOLD_TOOLTIP := "Ô Giữ: chọn một mảnh rồi bấm vào đây (phím H) để giữ nó sang lượt sau (mảnh trên tay đổi ra tài nguyên khi hết lượt).\nBấm khi không chọn mảnh nào để lấy mảnh đang giữ ra dùng."
const TOUCH_TEXT_WIDTH := 300.0
const TOUCH_BUTTON_SIZE := Vector2(110, 48)
## A newly opened button (M23d).
const BLINKS := 8
const BLINK_TIME := 0.3
const BLINK_COLOR := Color(1.9, 1.7, 0.9)
## Short titles: four tabs of equal width share the 340 px side panel (_build_tab_buttons).
const TAB_TITLES: Array[String] = ["Đất", "Xây dựng", "Quân đội", "Tướng sĩ"]

@export var board_size := 12
## 0 = random seed each run. Set a number to replay the same pieces while testing.
@export var piece_seed := 0
## Writes the autosave slot at the start of every turn (GDD §10.1). Previews turn it off so they
## never overwrite the player's saves.
@export var autosave := true

var _achievement_toast: AchievementToast
var state: KingdomState
var _terrains: Dictionary[StringName, TerrainData] = {}
var _shapes: Dictionary[StringName, PieceShapeData] = {}
var _buildings: Dictionary[StringName, BuildingData] = {}
var _resource_types: Array[ResourceTypeData] = []
var _resource_labels: Dictionary[StringName, RollingLabel] = {}
## The "(+3)" next to each amount, green when it grows, red when it shrinks.
## Gap between the parts of the top bar and its letter size, roomiest first (_fit_top_bar).
const TOP_BAR_FITS: Array[Vector2i] = [Vector2i(24, 16), Vector2i(14, 16), Vector2i(8, 16), Vector2i(8, 14), Vector2i(6, 12), Vector2i(4, 10)]
var _top_bar_fit := 0
var _fitting_top_bar := false
var _change_labels: Dictionary[StringName, Label] = {}
const CHANGE_UP := RollingLabel.UP
const CHANGE_DOWN := RollingLabel.DOWN
const CHANGE_NONE := Color(0.88, 0.8, 0.66)
## Hand index of the selected piece, or NO_SELECTION.
var _selected := NO_SELECTION
var _hold_box: HBoxContainer
var _hold_slot: VBoxContainer
var _upcoming_row: HBoxContainer
## Building chosen in the build tab, or NO_BUILDING. Never set together with _selected.
var _selected_building := NO_BUILDING
## Origin of the building being moved (picked in its BuildingWindow), or NO_MOVE.
var _moving_from := NO_MOVE
## A clicked empty cell whose information stays in the cell info panel.
var _info_cell := BoardView.OFF_BOARD
## Touch mode (M15a): the cell the player tapped for the selected piece / building, and whether it
## can go there. The confirm bar places it.
var _touch_cell := BoardView.OFF_BOARD
var _touch_valid := false
var _touch_bar: PanelContainer
var _touch_text: Label
var _touch_ok: Button
## What the pieces still in hand turn into at the end of the turn (M23b).
var _leftover_view: RequirementView
## The cell info panel shows only its first line.
## The resource breakdown opened by clicking a resource (it stays open, unlike the tooltip).
var _resource_popup: PanelContainer
var _resource_popup_text: Label
var _resource_popup_id: StringName = &""
## Open post-battle report; blocks kingdom input while shown.
var _battle_report: BattleReport
## M26b: {clan, joins} of a clan just annexed, shown after its battle report.
var _leader_offer: Dictionary = {}
## Battle being played; the battle screen swallows input itself.
var _battle_screen: BattleScreen
## Open world map; it swallows input itself.
var _world_map: WorldMapScreen
## The realm map (M18f) and the top-bar button that opens it.
var _realm_screen: RealmScreen
## The realm as the player last saw it, for the map's replay (M22c); null after loading.
var _realm_seen: RealmSnapshot
## The open "Chưa xong việc" window (EndTurnReminderWindow, M18g), if any.
var _reminder: EndTurnReminderWindow
var _realm_button: Button
var _save_system := SaveSystem.new()
## Victory reached while a battle was still to be shown; the end screen waits for its report.
var _pending_victory := Victory.NO_PATH

@onready var board_view: BoardView = $BoardView
## Walkers on the map (M13c), a child of the board view.
var _map_life: MapLifeView
## Fireworks, floating yields and dropping land (M22a), also a child of the board view.
var _map_fx: MapFxView
@onready var camera: CameraController = $Camera
@onready var cell_info_label: Label = %CellInfo
@onready var side_panel: Control = %SidePanel
@onready var top_bar: Control = %TopBar
@onready var resource_bar: Container = %ResourceBar
@onready var turn_label: Label = %TurnLabel
var _season_overlay: SeasonOverlay
## M27g: the light of the day over the map, and the night between two turns while it plays.
var _day: DayOverlay
var _festival_view: FestivalView
var _night: NightScene
## M22d: the map's sounds, and the big moments (a 5–6★ officer, a new rank).
var _ambience: MapAmbience
var _fanfare: Fanfare
## The turn whose council's kings have walked in.
var _council_seen := -1
## The turn and kind of the realm event the messenger already told (M27e).
var _event_told := ""
## The great victory the battle just finished won (M27c): {"title", "line"}, {} for none.
var _triumph := {}
var _season_icon: TextureRect
## The people and lòng dân in the top bar (M21g); opens PeopleWindow.
var _people_button: Button
## Reserve soldiers / cap on the top bar (GDD §50b); opens the army tab.
var _reserve_button: Button
@onready var tabs: TabContainer = %Tabs
@onready var piece_list: Container = %PieceList
@onready var build_panel: BuildPanel = %BuildPanel
@onready var army_panel: ArmyPanel = %ArmyPanel
## Built in code (_build_officers_tab).
var officers_panel: OfficersPanel
@onready var placement_status: Label = %PlacementStatus
@onready var end_turn_button: Button = %EndTurnButton
@onready var diplomacy_button: Button = %DiplomacyButton
@onready var game_menu_button: Button = %GameMenuButton
## The notice column on the left (M14b), built in code.
var _notices: NoticePanel
## The last end_turn() report, for the notice column (empty after loading a game).
var _last_report: Dictionary = {}
## The result of this turn's raid or invasion (ImportantNews), and whether the important report
## still has to be shown this turn (M14g).
var _turn_battle: Dictionary = {}
var _news_pending := false
## A new game opens with the counselors' welcome (M16i).
var _intro_pending := false
## The expedition's stages fought so far (KingdomState._advance_expedition), for their replays
## (M14i): each stage plays by itself at the start of the next turn, before its battle, and
## the expedition window can replay any of them while the expedition is out.
var _expedition_stages: Array[Dictionary] = []
## The marks on the map (MapFindsView) and the last turn their cues sounded (_ring_marks).
var _finds_view: MapFindsView
var _marks_rung_turn := 0
const MARK_CUE_GAP := 0.6
var _stage_replay_pending := false
var _economy_refresh_queued := false
## The side panel's four tab buttons (_build_tab_buttons), for the tutorial's pointer.
var _tab_buttons: Array[Button] = []
## The building _show_building went to last.
var _shown_building := Vector2i(-1, -1)
var _key_hints: Array[KeyHint] = []


func _ready() -> void:
	var toast_layer := CanvasLayer.new()
	toast_layer.layer = ACHIEVEMENT_LAYER
	add_child(toast_layer)
	_achievement_toast = AchievementToast.new()
	toast_layer.add_child(_achievement_toast)
	var fanfare_layer := CanvasLayer.new()
	fanfare_layer.layer = FANFARE_LAYER
	add_child(fanfare_layer)
	_fanfare = Fanfare.new()
	fanfare_layer.add_child(_fanfare)
	_terrains = TerrainLibrary.load_all()
	_shapes = PieceShapeLibrary.load_all()
	_buildings = BuildingData.load_all()
	_resource_types = ResourceTypeData.load_all()
	var units := UnitData.load_all()
	_build_resource_labels()
	_build_officers_tab()
	_build_tab_buttons()
	_build_resource_popup()
	var info_panel: Control = cell_info_label.get_parent().get_parent()
	# Shown only while a cell is pointed at or picked (M30f); the mouse goes through to the map under it.
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.visible = false
	_notices = NoticePanel.new()
	$UI.add_child(_notices)
	$UI.move_child(_notices, 0)
	# M20b: the season's look over the map, under every panel.
	_season_overlay = SeasonOverlay.new()
	$UI.add_child(_season_overlay)
	$UI.move_child(_season_overlay, 0)
	_day = DayOverlay.new()
	$UI.add_child(_day)
	$UI.move_child(_day, 0)
	_season_icon = TextureRect.new()
	_season_icon.custom_minimum_size = Vector2(24, 24)
	_season_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_season_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_season_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	turn_label.get_parent().add_child(_season_icon)
	turn_label.get_parent().move_child(_season_icon, turn_label.get_index() + 1)
	_build_people_button()
	_notices.setup(top_bar.get_combined_minimum_size().y, info_panel, $UI)
	_notices.item_pressed.connect(_on_notice_pressed)

	# A game picked in the main menu, or a new one.
	var game := GameLaunch.take_pending_game()
	var board := BoardData.from_save(game.board) if not game.is_empty() else BoardData.create_starting_board(board_size, 2, 1, randi() | 1)
	board_view.setup(board, _terrains, _buildings)
	board_view.cell_hovered.connect(_on_cell_hovered)
	board_view.cell_tapped.connect(_on_cell_clicked)
	board_view.pan_dragged.connect(camera.pan)
	board_view.ghost_dragged.connect(func(step: Vector2i) -> void:
		if _touch_cell != BoardView.OFF_BOARD:
			_touch_cell = (_touch_cell + step).clamp(Vector2i.ZERO, Vector2i(state.board.width - 1, state.board.height - 1))
			_update_ghost())
	_build_touch_bar()
	_apply_touch_texts()
	TouchInput.mode_changed.connect(func(_on: bool) -> void:
		_apply_touch_texts()
		_touch_cell = BoardView.OFF_BOARD
		_on_cell_hovered(board_view.get_hovered_cell()))
	_focus_camera()

	var seed_value := piece_seed if piece_seed != 0 else randi()
	var hand := PieceHand.new(PieceGenerator.new(_shapes, _terrains, seed_value))
	state = KingdomState.new(board, hand, _terrains, _buildings, units, seed_value)
	if not game.is_empty():
		state.load_save(game)
	else:
		state.setup_new_game(GameLaunch.take_new_game_settings())
		_intro_pending = true
	KingdomState.shown_color = state.player_color
	board_view.team_color = state.player_color
	state.hand.changed.connect(_rebuild_piece_cards)
	state.hand.changed.connect(_update_daylight)
	state.stockpile.changed.connect(_queue_economy_refresh)
	state.jobs.changed.connect(_queue_economy_refresh)
	state.army.changed.connect(_queue_economy_refresh)
	state.diplomacy.changed.connect(_queue_economy_refresh)
	state.board.resized.connect(func(_shift: Vector2i) -> void:
		board_view.redraw_all()
		_focus_camera())
	state.turn_started.connect(_on_turn_started)
	state.edicts.changed.connect(_queue_economy_refresh)
	state.prison.changed.connect(_queue_economy_refresh)
	state.hostages.changed.connect(_queue_economy_refresh)
	state.edicts.completed.connect(func(edict: Dictionary) -> void:
		_achievement_toast.show_note(&"renown", "Hoàn thành chiếu chỉ", String(Edicts.find(edict.id).title),
				"Danh vọng +%d" % int(edict.renown)))
	state.renown.promoted.connect(func(rank: int) -> void:
		_fanfare.rank_reached(Renown.RANK_NAMES[rank], "Ô Quốc sách: %d" % Policies.SLOTS[rank]))
	state.policies.enacted.connect(func(id: StringName) -> void:
		_fanfare.decree("Ban hành quốc sách", String(Policies.LIST[id].name).to_upper(), GameArt.policy(id)))
	state.policies.advanced.connect(func(id: StringName, stage: int) -> void:
		if stage == Policies.LAST_STAGE:
			_fanfare.decree("Quốc sách đạt bậc %s" % Policies.STAGE_NAMES[stage], String(Policies.LIST[id].name).to_upper(),
					GameArt.policy(id))
		else:
			_achievement_toast.show_note(&"scroll", "Quốc sách lên bậc %s" % Policies.STAGE_NAMES[stage], Policies.LIST[id].name,
					"\n".join(Policies.gain_lines(id, stage))))
	state.wars.war_declared.connect(func(clan_id: StringName) -> void:
		_fanfare.decree("Chiếu chỉ: %s" % state.diplomacy.clans[clan_id].data.display_name, "TUYÊN CHIẾN"))
	state.wars.peace_made.connect(func(clan_id: StringName) -> void:
		_fanfare.decree("Chiếu chỉ: %s" % state.diplomacy.clans[clan_id].data.display_name, "NGHỊ HÒA"))
	state.decreed.connect(_fanfare.decree)
	state.generals.joined.connect(_fanfare.officer_joined)
	state.advisors.joined.connect(_fanfare.officer_joined)
	state.population.changed.connect(_queue_economy_refresh)
	state.research.finished.connect(func(id: StringName) -> void:
		_achievement_toast.show_note(&"scroll", "Nghiên cứu xong", Research.LIST[id].name, Research.LIST[id].text))
	state.wish_fulfilled.connect(func(officer: Officer) -> void:
		_achievement_toast.show_note(&"renown", "Toại nguyện", officer.name, "Trung thành luôn 100"))
	_festival_view = FestivalView.new()
	board_view.add_child(_festival_view)
	_map_life = MapLifeView.new()
	board_view.add_child(_map_life)
	_map_life.setup(state)
	# Everyone goes home at night.
	_day.darkened.connect(func(amount: float) -> void: _map_life.modulate.a = 1.0 - amount)
	_day.to_screen = board_view.get_global_transform_with_canvas
	var light_lamps := func() -> void:
		_day.lamps = DayCycle.board_lamps(state.board)
		_festival_view.set_board(state.board)
		_festival_view.festival = Festivals.on(state.turn)
	state.board.cell_changed.connect(func(_coord: Vector2i) -> void: light_lamps.call_deferred())
	state.board.resized.connect(func(_shift: Vector2i) -> void: light_lamps.call())
	state.turn_started.connect(func(_turn: int) -> void: light_lamps.call())
	light_lamps.call()
	_ambience = MapAmbience.new()
	add_child(_ambience)
	_ambience.setup(state, board_view)
	_map_fx = MapFxView.new()
	board_view.add_child(_map_fx)
	_map_fx.setup(state, board_view)
	_finds_view = MapFindsView.new()
	board_view.add_child(_finds_view)
	_finds_view.setup(state)
	var uprising_view := UprisingView.new()
	board_view.add_child(uprising_view)
	uprising_view.setup(state)
	state.unlocks.opened.connect(_on_part_opened)
	_apply_settings()
	GameSettings.notifier.changed.connect(_apply_settings)
	Sfx.season = Seasons.of(state.turn)
	Sfx.music(&"kingdom")

	build_panel.setup(_buildings, _resource_types)
	build_panel.build_window_requested.connect(_open_build_window)
	build_panel.building_requested.connect(_show_building)
	state.castle_changed.connect(_queue_economy_refresh)
	state.generals.changed.connect(_queue_economy_refresh)
	state.advisors.changed.connect(_queue_economy_refresh)
	army_panel.setup(units, _resource_types)
	army_panel.recruit_window_requested.connect(_open_recruit_window)
	army_panel.corps_window_requested.connect(_open_corps_window)
	army_panel.disband_requested.connect(_on_disband_requested)
	army_panel.trait_requested.connect(_open_traits)
	tabs.tab_changed.connect(func(_tab: int) -> void: _clear_selection())
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	diplomacy_button.pressed.connect(_open_world_map)
	# "Thiên hạ" (M18f): shown once the land is united.
	_realm_button = Button.new()
	_realm_button.text = "Thiên hạ"
	_realm_button.focus_mode = Control.FOCUS_NONE
	_realm_button.tooltip_text = "Phân Chia Thiên Hạ: bản đồ các quốc gia, đạo quân, trấn."
	diplomacy_button.add_sibling(_realm_button)
	_realm_button.pressed.connect(_open_realm)
	_key_hints.append(KeyHint.add(diplomacy_button, "N"))
	_key_hints.append(KeyHint.add(_realm_button, "T"))
	for i in _tab_buttons.size():
		_key_hints.append(KeyHint.add(_tab_buttons[i], "QWER"[i]))
	_apply_touch_texts()
	_apply_unlocks()
	game_menu_button.pressed.connect(_open_game_menu)
	if game.is_empty():
		state.give_starting_resources()
		state.give_starting_army()
		state.start()
		_autosave()
		# The counselors' welcome (M16i).
		_continue_turn_start.call_deferred()
	else:
		state.resume()
		_continue_turn_start.call_deferred()
	_on_cell_hovered(BoardView.OFF_BOARD)
	if state.tutorial.is_active():
		# The tutorial's welcome replaces the counselors' intro window.
		_intro_pending = false
		_start_tutorial()
	if state.unlocks.active:
		_start_unlock_overlay()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if _battle_report != null:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_battle_report.close()
			get_viewport().set_input_as_handled()
		return
	# Testing cheat, never in a build given to players: every resource up to KingdomState.CHEAT_RESOURCES.
	if event.keycode == KEY_M and event.ctrl_pressed and event.shift_pressed and OS.has_feature("editor"):
		state.cheat_fill_resources()
		placement_status.text = "Cheat: mọi tài nguyên lên %d." % KingdomState.CHEAT_RESOURCES
		get_viewport().set_input_as_handled()
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	match event.keycode:
		KEY_Q, KEY_W, KEY_E, KEY_R:
			_open_tab([KEY_Q, KEY_W, KEY_E, KEY_R].find(event.keycode))
		KEY_N:
			_press(diplomacy_button)
		KEY_T:
			_press(_realm_button)
		KEY_C:
			camera.glide_to(_building_center(_castle_origin()))
			board_view.spotlight(_castle_origin())
		KEY_G:
			board_view.show_coords = not board_view.show_coords
		KEY_ESCAPE:
			if _info_cell != BoardView.OFF_BOARD and not _has_selection():
				_set_info_cell(BoardView.OFF_BOARD)
			else:
				_clear_selection()
		KEY_1, KEY_2, KEY_3:
			tabs.current_tab = 0
			_toggle_selection(event.keycode - KEY_1)
		KEY_H:
			tabs.current_tab = 0
			_on_hold_pressed()
		KEY_ENTER, KEY_KP_ENTER:
			_on_end_turn_pressed()


func _open_tab(index: int) -> void:
	if _tab_buttons[index].visible:
		tabs.current_tab = index


## A shortcut does what a click on its button does, when that button can be clicked.
func _press(button: Button) -> void:
	if button.is_visible_in_tree() and not button.disabled and _night == null and _reminder == null:
		get_viewport().set_input_as_handled()
		button.pressed.emit()


func _building_center(origin: Vector2i) -> Vector2:
	var cells := state.board.get_building_cells(origin)
	var middle := Vector2.ZERO
	for cell in cells:
		middle += board_view.cell_to_local(cell.coord) + Vector2.ONE * BoardView.TILE_SIZE * 0.5
	return board_view.to_global(middle / maxi(1, cells.size()))


## A row of the build tab (M30d): the view goes to a building of that type, each tap to the next one.
func _show_building(building_id: StringName) -> void:
	var origins: Array[Vector2i] = []
	for cell in state.board.get_all_cells():
		if cell.building_id == building_id and cell.coord == cell.building_origin:
			origins.append(cell.coord)
	if origins.is_empty():
		return
	var origin := origins[(origins.find(_shown_building) + 1) % origins.size()]
	_shown_building = origin
	Sfx.play(&"click")
	camera.glide_to(_building_center(origin))
	board_view.spotlight(origin)


## Labels that name keys or the mouse, in their touch wording while playing by finger (M15b).
func _apply_touch_texts() -> void:
	end_turn_button.text = Touch.keys(END_TURN_TEXT)
	for hint in _key_hints:
		hint.visible = not Touch.active


## The cell info panel: the hovered cell, else the clicked one; collapsed to its first line when
## the player clicked the panel.
func _on_cell_hovered(coord: Vector2i) -> void:
	var shown := coord if coord != BoardView.OFF_BOARD else _info_cell
	var info_panel: Control = cell_info_label.get_parent().get_parent()
	info_panel.visible = shown != BoardView.OFF_BOARD and state.board.is_in_bounds(shown)
	if info_panel.visible:
		cell_info_label.text = _describe_cell(state.board.get_cell(shown))
	_update_ghost()


## A click on the board (a press and release without dragging the map): places the selected
## piece, building or moved building there; otherwise a building opens its window and any other
## cell keeps its information in the cell info panel.
func _on_cell_clicked(coord: Vector2i) -> void:
	_hide_resource_popup()
	# Touch mode: a tap only puts the preview there; the confirm bar places it (M15a). A tap on the
	# preview itself leaves it where it is.
	if Touch.active and _has_selection():
		if _touch_cell == BoardView.OFF_BOARD or not board_view.ghost_covers(coord):
			_touch_cell = coord
			_update_ghost()
		return
	if _moving_from != NO_MOVE:
		_move_building_to(coord)
	elif _selected != NO_SELECTION:
		_place_selected_piece(coord)
	elif _selected_building != NO_BUILDING:
		_build_selected(coord)
	elif state.board.get_cell(coord).occupied:
		_open_expedition()
	elif state.finds.mark_at(coord) != null:
		_open_find(state.finds.mark_at(coord))
	elif state.board.get_cell(coord).has_building():
		_open_building(state.board.get_cell(coord).building_origin)
	else:
		# The same cell again: done reading.
		_set_info_cell(BoardView.OFF_BOARD if coord == _info_cell else coord)


func _has_selection() -> bool:
	return _moving_from != NO_MOVE or _selected != NO_SELECTION or _selected_building != NO_BUILDING


func _set_info_cell(coord: Vector2i) -> void:
	_info_cell = coord
	board_view.selected_cell = coord
	_on_cell_hovered(board_view.get_hovered_cell())


## The small panel under the top bar with one resource's income breakdown.
func _build_resource_popup() -> void:
	_resource_popup = PanelContainer.new()
	_resource_popup.visible = false
	_resource_popup.position = Vector2(16, top_bar.get_combined_minimum_size().y + 6)
	_resource_popup.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_hide_resource_popup())
	$UI.add_child(_resource_popup)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	_resource_popup.add_child(margin)
	_resource_popup_text = Label.new()
	_resource_popup_text.add_theme_font_size_override("font_size", 14)
	margin.add_child(_resource_popup_text)


## Tapping a resource opens its breakdown; tapping it again (or the panel, or the map) closes it.
func _toggle_resource_popup(resource_id: StringName) -> void:
	if _resource_popup.visible and _resource_popup_id == resource_id:
		_hide_resource_popup()
		return
	_resource_popup_id = resource_id
	_resource_popup_text.text = _resource_labels[resource_id].tooltip_text
	_resource_popup.reset_size()
	_resource_popup.visible = true


func _hide_resource_popup() -> void:
	_resource_popup.visible = false
	_resource_popup_id = &""


## Tapping a building opens its window: information, upgrade, move, demolish.
func _open_building(origin: Vector2i, start_tab: String = "") -> BuildingWindow:
	_clear_selection()
	var window := BuildingWindow.new()
	$UI.add_child(window)
	window.open(state, origin, start_tab)
	if state.board.get_cell(origin).building_id == BoardData.CASTLE_ID:
		window.tab_shown.connect(func(title: String) -> void:
			if title == "Chiêu hiền":
				state.unlocks.introduced(Unlocks.OFFICERS)
			elif title == BuildingWindow.POLICY_TAB:
				state.unlocks.introduced(Unlocks.POLICIES))
	window.move_requested.connect(func(from: Vector2i) -> void:
		_moving_from = from
		placement_status.text = "Chọn ô mới cho %s. Esc: hủy." % _moving_name())
	window.demolished.connect(func(what: String, refund: Dictionary) -> void:
		var amounts: Dictionary[StringName, int] = {}
		amounts.assign(refund)
		var back := UiFormat.amounts(amounts, _resource_types)
		placement_status.text = "%s.%s" % [what, " Hoàn lại %s." % back if not back.is_empty() else ""]
		_refresh_economy())
	window.construction_started.connect(func(text: String) -> void:
		placement_status.text = text
		_refresh_economy())
	return window


func _moving_building() -> BuildingData:
	return _buildings[state.board.get_cell(_moving_from).building_id]


func _moving_name() -> String:
	return _moving_building().name_at(state.board.get_building_level(_moving_from),
			state.board.get_building_path(_moving_from))


func _move_building_to(coord: Vector2i) -> void:
	var building := _moving_building()
	var building_name := _moving_name()
	var result := state.move_building(_moving_from, coord - _building_anchor(building))
	if result != BuildRules.Result.OK:
		placement_status.text = BuildRules.describe(result)
		Sfx.play(&"error")
		return
	Sfx.play(&"place_land")
	_moving_from = NO_MOVE
	board_view.hide_ghost()
	placement_status.text = "Đã di chuyển %s." % building_name
	_refresh_economy()


func _place_selected_piece(coord: Vector2i) -> void:
	var piece := state.hand.pieces[_selected]
	var landing := piece.get_board_coords(coord - piece.get_anchor())
	var reward := state.land_reward(piece, coord - piece.get_anchor())
	var result := state.place_piece(_selected, coord - piece.get_anchor())
	if result != PlacementRules.Result.OK:
		placement_status.text = PlacementRules.describe(result)
		Sfx.play(&"error")
		return
	Sfx.play(&"place_land")
	_map_fx.drop_land(landing)
	_map_fx.show_match(reward)
	_select(NO_SELECTION)
	_refresh_economy()
	placement_status.text = "Đã đặt mảnh đất." if reward.amounts.is_empty() \
			else "Đã đặt mảnh đất, nhận %s." % UiFormat.amounts(reward.amounts, _resource_types, true)
	_tutorial_event(&"piece_placed")
	_on_cell_hovered(coord)
	_show_uncovered(state.finds.uncover(landing, state.castle_level))


## With the mouse the confirmation window asks first (GDD §34); on touch the Xây bar already did.
func _build_selected(coord: Vector2i) -> void:
	var building := _buildings[_selected_building]
	var origin := coord - _building_anchor(building)
	var check := state.check_build(_selected_building, origin)
	if check != BuildRules.Result.OK:
		placement_status.text = BuildRules.describe(check)
		Sfx.play(&"error")
		return
	if Touch.active:
		_build_now(building, origin, coord)
		return
	ConfirmWindow.ask($UI, "Xây dựng", "Xây %s ở đây?" % building.display_name, func(view: RequirementView) -> void:
		view.costs(state.building_cost(building), state.stockpile, "Chi phí:")
		view.line(&"time", "Xong sau %d lượt" % state.build_turns(building))
		view.amounts("Phí duy trì mỗi lượt:", building.upkeep_at(1)),
		"Xây", _build_now.bind(building, origin, coord))


func _build_now(building: BuildingData, origin: Vector2i, coord: Vector2i) -> void:
	var result := state.build(building.building_id, origin)
	if result != BuildRules.Result.OK:
		placement_status.text = BuildRules.describe(result)
		Sfx.play(&"error")
		return
	Sfx.play(&"build")
	_toggle_building(NO_BUILDING)
	_refresh_economy()
	placement_status.text = "Đã đặt nền móng %s, xây xong sau %d lượt." % [building.display_name, state.build_turns(building)]
	_on_cell_hovered(coord)


## The build shop in the middle of the screen (GDD §8, M12d); choosing a building enters build mode.
func _open_build_window() -> void:
	_clear_selection()
	var window := BuildWindow.new()
	$UI.add_child(window)
	window.open(state)
	window.building_chosen.connect(func(building_id: StringName) -> void:
		tabs.current_tab = 1
		_toggle_building(building_id))


func _open_recruit_window() -> void:
	_clear_selection()
	var window := RecruitWindow.new()
	$UI.add_child(window)
	window.open(state)


func _open_corps_window() -> void:
	_clear_selection()
	var window := CorpsWindow.new()
	$UI.add_child(window)
	window.open(state)


## M27b: a squad's veteran trait paths.
func _open_traits(squad: Army.Squad) -> void:
	var window := TraitWindow.new()
	$UI.add_child(window)
	window.open(state, squad)


func _on_disband_requested(squad: Army.Squad) -> void:
	var unit: UnitData = state.units[squad.unit_id]
	ConfirmWindow.ask($UI, "Giải tán đơn vị", "Giải tán %s (%d lính, %s)?" % [unit.display_name, squad.soldiers,
			Experience.SQUAD_LEVEL_NAMES[squad.level()]], func(view: RequirementView) -> void:
				view.amounts("Bớt phí nuôi mỗi lượt:", unit.upkeep)
				view.requirement("Không thể hoàn tác: lính và kinh nghiệm mất hẳn", false),
			"Giải tán", func() -> void:
				var soldiers := squad.soldiers
				state.disband(squad)
				placement_status.text = "Đã giải tán đơn vị %s (%d lính)." % [unit.display_name, soldiers], true)


## "Kết thúc lượt": first the reminder of unfinished business (M18g) unless it is off, the tutorial
## runs or there is nothing to say; then the turn ends.
func _on_end_turn_pressed() -> void:
	if _reminder != null or _night != null:
		return
	if GameSettings.end_turn_reminder() and not state.tutorial.is_active() and not state.victory.is_over():
		var items := EndTurnReminder.items(state)
		if not items.is_empty():
			_clear_selection()
			_reminder = EndTurnReminderWindow.new()
			$UI.add_child(_reminder)
			_reminder.open(items)
			_reminder.closed.connect(func() -> void: _reminder = null)
			_reminder.end_turn_confirmed.connect(_end_turn_now)
			_reminder.jump_requested.connect(_jump_to_reminder)
			return
	_end_turn_now()


## A notice title clicked (M18g): the building, window or tab it is about.
func _on_notice_pressed(section_id: StringName, item_id: StringName) -> void:
	if _has_selection():
		_clear_selection()
	if section_id in [&"diplomacy", &"clan_wars"]:
		_open_world_map()
		return
	if section_id == &"realm":
		_open_realm_screen()
		return
	match item_id:
		&"constructing":
			var origins := state.board.get_construction_origins()
			_open_building(origins[0] if not origins.is_empty() else _castle_origin())
		&"completed":
			for entry: Dictionary in _last_report.get("completed", []):
				_open_building(entry.get("origin", _castle_origin()))
				return
			tabs.current_tab = 1
		&"forge":
			if state.forge_origin() != KingdomState.NO_FORGE:
				_open_building(state.forge_origin(), BuildingWindow.FORGE_TAB)
		&"idle", &"upkeep":
			tabs.current_tab = 1
		&"uprising":
			_open_expedition()
		&"prison":
			_open_building(_castle_origin(), BuildingWindow.PRISON_TAB)
		&"dungeon":
			for mark in state.finds.marks:
				if mark.kind == MapFinds.DUNGEON:
					_open_find(mark)
					return
		&"anger":
			_open_people()
		&"candidates":
			_open_building(_castle_origin(), "Chiêu hiền")
		&"wounded", &"healed":
			tabs.current_tab = 3
		_:
			tabs.current_tab = 2


func _castle_origin() -> Vector2i:
	for cell in state.board.get_all_cells():
		if cell.building_id == BoardData.CASTLE_ID and cell.coord == cell.building_origin:
			return cell.coord
	return Vector2i.ZERO


## A reminder row's "Xem": the place where that business is handled.
func _jump_to_reminder(item: Dictionary) -> void:
	match item.key:
		EndTurnReminder.PIECES:
			tabs.current_tab = 0
		EndTurnReminder.BUILDERS:
			_open_build_window()
		EndTurnReminder.POINTS:
			_open_officer(item.officer)
		EndTurnReminder.RECRUIT:
			_open_recruit_window()
		EndTurnReminder.POLICIES:
			_open_building(_castle_origin(), BuildingWindow.POLICY_TAB)
		EndTurnReminder.RESEARCH:
			for cell in state.board.get_all_cells():
				if cell.building_id == Research.ACADEMY_ID and not cell.is_idle():
					_open_building(cell.building_origin, BuildingWindow.RESEARCH_TAB)
					break
		EndTurnReminder.ARMIES:
			_open_realm_screen()
		EndTurnReminder.JOBS:
			_open_corps_window()
		EndTurnReminder.HOSTAGES:
			_open_building(_castle_origin(), BuildingWindow.PRISON_TAB)
		EndTurnReminder.TRAITS:
			_open_traits(item.squad)


## The turn ends: at midnight of a short night (NightScene, M27g), or at once when that is off.
func _end_turn_now() -> void:
	if _night != null:
		return
	_clear_selection()
	Sfx.play(&"end_turn")
	if not NightScene.wanted():
		_advance_turn().call()
		return
	var begin: Array[Callable] = []
	_fanfare.waiting = true
	_night = NightScene.new()
	$UI.add_child(_night)
	_night.dawned.connect(func() -> void:
		_season_overlay.show_season(Seasons.of(state.turn), true, false))
	_night.finished.connect(func() -> void:
		_night = null
		_day.set_phase(DayCycle.phase_of(state.hand.count_fresh(), state.hand.hand_size), false)
		_fanfare.waiting = false
		begin[0].call())
	_night.start(_day, _map_area(), func() -> Dictionary:
		begin.append(_advance_turn())
		_fit_night.call_deferred()
		return _night_news(), Festivals.on(state.turn))


## The new turn's news can open the notice column: the night's title moves over.
func _fit_night() -> void:
	if _night != null:
		_night.area = _map_area()


## The part of the screen where the map shows: between the notices and the side panel.
func _map_area() -> Rect2:
	var left := _notices.get_global_rect().end.x
	var top := top_bar.size.y
	return Rect2(left, top, side_panel.global_position.x - left, get_viewport_rect().size.y - top)


## What the night tells at midnight (NightScene): the new turn, and where an enemy comes from.
func _night_news() -> Dictionary:
	var season := Seasons.of(state.turn)
	var news := {"title": "Lượt %d" % state.turn, "line": "Mùa " + Seasons.NAMES[season],
			"icon": GameArt.icon(SeasonOverlay.ICONS[season])}
	if _last_report.has("pending_invasion"):
		news["alarm"] = state.diplomacy.direction_to(_last_report.pending_invasion.clan_id)
	elif _last_report.has("pending_raid"):
		news["alarm"] = ClanData.Direction.NORTH + state.turn % 4
	return news


## The time of day follows the pieces in hand; the night has its own light.
func _update_daylight() -> void:
	if _night == null:
		_day.set_phase(DayCycle.phase_of(state.hand.count_fresh(), state.hand.hand_size))


## Ends the turn; returns what starts the new one (its battles, scenes and reports).
func _advance_turn() -> Callable:
	# What the buildings made is counted before the turn changes them (levels, season).
	var gains := MapFx.building_gains(state)
	if state.realm.active and _realm_seen == null:
		_realm_seen = RealmSnapshot.new(state.realm)
	var report := state.end_turn()
	# What gets a cutscene is not announced on the map a second time (M28c).
	var scenes: Array[WorksScene] = []
	var quiet: Array = report.completed
	if GameSettings.cutscenes():
		scenes = WorksScene.of_report(state, report.completed)
		quiet = report.completed.filter(func(entry: Dictionary) -> bool:
			return not WorksScene.is_castle(entry) and not WorksScene.is_wonder(state.board, entry))
	_map_fx.prepare(quiet, gains)
	if not quiet.is_empty():
		Sfx.play(&"complete")
	_last_report = report
	_turn_battle = {}
	_news_pending = true
	_stage_replay_pending = not report.expedition.is_empty()
	if _stage_replay_pending:
		_keep_stage(report.expedition)
	_refresh_notices()
	_pending_victory = report.victory
	# The turn's news lives in the notice column (Notices: "Thiên hạ" for the realm); the line under
	# the pieces stays for placing land, so it never pushes the pieces out of sight.
	placement_status.text = ""
	# With a battle at the start of the turn, the autosave, the events and the end screen wait until it is over.
	# So it does for a challenge on the expedition's way, until it is answered.
	var calm: bool = not report.has("pending_invasion") and not report.has("pending_raid")
	if calm and not report.challenge:
		_autosave()
	# The expedition stage was fought during the night (its squads are already home): its replay
	# plays first, then the battle that came at dawn, then the rest of the turn's start.
	var begin := func() -> void:
		if report.has("pending_invasion"):
			_play_invasion(report.pending_invasion.clan_id, report.pending_invasion.simulator)
		elif report.has("pending_raid"):
			_play_raid(report.pending_raid)
		else:
			_continue_turn_start()
	if report.challenge:
		return _play_works.bind(scenes, _ask_challenge.bind(state.expedition, func(accept: bool) -> void:
			var stage := state.answer_challenge(accept)
			report["expedition"] = stage
			_keep_stage(stage)
			_refresh_notices()
			if calm:
				_autosave()
			_play_expedition(_expedition_stages.size() - 1, begin)))
	if _stage_replay_pending:
		_stage_replay_pending = false
		return _play_works.bind(scenes, _play_expedition.bind(_expedition_stages.size() - 1, begin))
	return _play_works.bind(scenes, begin)


func _keep_stage(stage: Dictionary) -> void:
	if stage.stage == 0:
		_expedition_stages.clear()
	_expedition_stages.append(stage)


## A general bars the way of `trip` (an expedition or a dungeon trip): the march, the DuelWindow,
## then `answered` with the player's answer (GDD §21).
func _ask_challenge(trip: Expedition, answered: Callable) -> void:
	_clear_selection()
	ScreenFade.cut()
	var screen := ExpeditionScreen.new()
	$UI.add_child(screen)
	screen.open_challenge(state, trip)
	_ambience.active = false
	screen.challenge_answered.connect(func(accept: bool) -> void:
		if not accept:
			answered.call(false)
			return
		_play_duel(trip.duel(state, state.rng), &"bandit_thug", trip is Dungeon, func(record: BattleRecord) -> void:
			trip.fought = record
			answered.call(true)))


## Two generals alone on the duel screen (M30e), then `on_finished` with the record.
func _play_duel(duel: Duel, foe_crowd: StringName, dungeon: bool, on_finished: Callable) -> void:
	ScreenFade.cut()
	var screen := DuelScreen.new()
	$UI.add_child(screen)
	screen.start(duel, foe_crowd, dungeon)
	_ambience.active = false
	screen.finished.connect(func(record: BattleRecord) -> void:
		ScreenFade.cut()
		_ambience.active = true
		Sfx.music(&"kingdom")
		on_finished.call(record))


## The castle's and the wonders' scenes one after the other (M28c, GDD §54e), then `after`.
func _play_works(scenes: Array[WorksScene], after: Callable) -> void:
	if scenes.is_empty():
		after.call()
		return
	var scene: WorksScene = scenes.pop_front()
	# A new rank's banner comes first when both happen at once.
	scene.hold = _fanfare.is_playing
	Cutscene.play($UI, scene, _play_works.bind(scenes, after))


## Plays a battle on the battle screen, then calls `on_finished` with its record.
func _play_battle(simulator: BattleSimulator, player_side: int, title: String, on_finished: Callable,
		can_retreat: bool = true, decisions: bool = false) -> void:
	ScreenFade.cut()
	_battle_screen = BattleScreen.new()
	$UI.add_child(_battle_screen)
	_battle_screen.start(simulator, player_side, title, decisions)
	if not can_retreat:
		_battle_screen.hide_retreat()
	Sfx.music(&"battle")
	_ambience.active = false
	_battle_screen.finished.connect(func(record: BattleRecord) -> void:
		ScreenFade.cut()
		_battle_screen = null
		_ambience.active = true
		Sfx.music(&"kingdom")
		_triumph = {}
		on_finished.call(record)
		if _triumph.is_empty() and Triumph.against_odds(record, player_side):
			_triumph = {"title": "Lấy ít thắng nhiều", "line": Triumph.odds_line(record, player_side)}
		if not _triumph.is_empty():
			_fanfare.triumph(_triumph.title, _triumph.line, record.sides[player_side]))


## A big battle (clan wars, invasions, the realm): the player answers mid-battle decisions (M25c).
func _play_big_battle(simulator: BattleSimulator, player_side: int, title: String, on_finished: Callable,
		can_retreat: bool = true) -> void:
	_play_battle(simulator, player_side, title, on_finished, can_retreat, true)


## Shows the raid on the battle screen, then applies its outcome and opens the report.
func _play_raid(simulator: BattleSimulator) -> void:
	_play_battle(simulator, BattleRecord.DEFENDER, "Quân cướp tấn công vương quốc!", func(record: BattleRecord) -> void:
		var result := state.finish_raid(record)
		_turn_battle = result
		_autosave()
		var lines := _enemy_officer_lines(result, "Thủ lĩnh đạo tặc")
		lines.append_array(_ally_lines(result))
		_show_battle_report(result, lines)
		_battle_report.add_counsel(_battle_counsel(result, &"raid_won", &"raid_lost")))


func _play_invasion(clan_id: StringName, simulator: BattleSimulator) -> void:
	var title := "%s xâm lược vương quốc!" % _clan_name(clan_id)
	_play_big_battle(simulator, BattleRecord.DEFENDER, title, func(record: BattleRecord) -> void:
		var result := state.finish_invasion(clan_id, record)
		_turn_battle = result
		# A lost game is not autosaved: Continue goes back to the turn before.
		if not result.castle_fallen:
			_autosave()
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append("Quân %s mất %d lính." % [_clan_name(clan_id), result.enemy_lost])
		lines.append_array(_enemy_officer_lines(result))
		lines.append_array(_ally_lines(result))
		if not result.lost_cells.is_empty():
			lines.append("Mất %d ô đất %s." % [result.lost_cells.size(),
					ClanData.DIRECTION_NAMES[state.diplomacy.direction_to(clan_id)].to_lower()])
		var plundered := UiFormat.amounts(result.resources_lost, _resource_types)
		if not plundered.is_empty():
			lines.append("Bị cướp phá: %s." % plundered)
		var title_text := "Đẩy lui quân xâm lược!" if result.won else "Thất thủ trước quân xâm lược!"
		if result.castle_fallen:
			title_text = "Thành chính thất thủ!"
			lines.append("Không còn ô đất nào ngoài thành: quân %s chiếm thành chính." % _clan_name(clan_id))
		report.show_battle(title_text,
				result.won, "%s tấn công đầu lượt." % _clan_name(clan_id), record, BattleRecord.DEFENDER, lines)
		if not result.castle_fallen:
			report.add_counsel(_battle_counsel(result, &"invasion_won", &"invasion_lost", {"clan": _clan_name(clan_id)}))
		_battle_report = report
		report.closed.connect(_on_battle_report_closed))


## The player attacks a clan (from the world map): whole army against theirs.
func _attack_clan(clan_id: StringName, party: Array = []) -> void:
	var simulator := state.start_attack(clan_id, party)
	if simulator == null:
		return
	if _world_map != null:
		_world_map.close()
	var title := "Tấn công %s!" % _clan_name(clan_id)
	_play_big_battle(simulator, BattleRecord.ATTACKER, title, func(record: BattleRecord) -> void:
		_show_attack_report(clan_id, state.finish_attack(clan_id, record)))


## The report of an attack on a clan (from the world map, or the surprise attack event).
func _show_attack_report(clan_id: StringName, result: Dictionary) -> void:
	var record: BattleRecord = result.record
	_pending_victory = state.victory.check(state)
	var report := BattleReport.new()
	$UI.add_child(report)
	var lines := report.army_loss_lines(result, state.units)
	lines.append("Quân %s mất %d lính, còn %d." % [_clan_name(clan_id), result.enemy_lost,
			state.wars.fronts[clan_id].strength])
	lines.append_array(_enemy_officer_lines(result))
	lines.append_array(_ally_lines(result))
	var loot := UiFormat.amounts(result.loot, _resource_types)
	if not loot.is_empty():
		lines.append("Chiến lợi phẩm: %s." % loot)
	var compensation := UiFormat.amounts(result.compensation, _resource_types)
	if not compensation.is_empty():
		lines.append("Bồi thường chiến phí: %s." % compensation)
	if result.annexed:
		lines.append(_annex_line(clan_id, result.get("expansions", [])))
	# M19b: a war fought for an ally: the land is the ally's.
	var taken_by: StringName = result.get("absorbed_by", &"")
	if taken_by != &"":
		lines.append("%s đầu hàng, đất về tay đồng minh %s (mạnh thêm 10%% mỗi vùng). Ta lấy chiến lợi phẩm." % [
				_clan_name(clan_id), _clan_name(taken_by)])
	var title_text := "Chiến thắng!" if result.won else "Thất bại!"
	if result.annexed:
		title_text = "%s đã bị sáp nhập!" % _clan_name(clan_id)
		_triumph = {"title": "Thôn tính %s" % _clan_name(clan_id), "line": "Đất đai của họ nay thuộc về %s" % state.kingdom_name}
	elif taken_by != &"":
		title_text = "%s thôn tính %s!" % [_clan_name(taken_by), _clan_name(clan_id)]
	report.show_battle(title_text, result.won, "Vương quốc tấn công %s." % _clan_name(clan_id), record,
			BattleRecord.ATTACKER, lines)
	var context := {"clan": _clan_name(clan_id)}
	report.add_counsel(_counsel(&"annexed", context) if result.annexed
			else _battle_counsel(result, &"attack_won", &"attack_lost", context))
	_battle_report = report
	_leader_offer = result.get("leader", {})
	report.closed.connect(_on_battle_report_closed)


## The battle an event answer led to (M16e, EventBattles): played on the battle screen, then
## applied, autosaved and reported; the turn's start goes on after the report.
func _play_event_battle() -> void:
	var battle := state.events.pending_battle
	state.events.pending_battle = {}
	var duel: Duel = EventBattles.start_duel(state, battle, state.rng) if EventBattles.is_duel(battle) else null
	var simulator := EventBattles.start(state, battle, state.rng) if not EventBattles.is_duel(battle) else null
	if simulator == null and duel == null:
		placement_status.text = "Trận đánh không thể diễn ra nữa."
		_autosave()
		_continue_turn_start()
		return
	var side := EventBattles.player_side(battle.kind)
	var after := func(record: BattleRecord) -> void:
		var result := EventBattles.finish(state, battle, record)
		_turn_battle = result
		_refresh_notices()
		_autosave()
		if battle.kind == EventBattles.SURPRISE:
			_show_attack_report(battle.clan_id, result)
			return
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append_array(result.lines)
		lines.append_array(_ally_lines(result))
		report.show_battle("Chiến thắng!" if result.won else "Thất bại!", result.won,
				EventBattles.title(state, battle), record, side, lines)
		if duel != null:
			report.add_counsel(_counsel(&"duel_won" if result.won else &"duel_lost",
					{"general": result.get("general", {}).get("name", "")}))
		else:
			report.add_counsel(_battle_counsel(result, &"battle_won", &"battle_lost"))
		_battle_report = report
		report.closed.connect(_on_battle_report_closed)
	if duel != null:
		_play_duel(duel, &"bandit_thug" if battle.kind == EventBattles.BANDIT_DUEL else &"swordsman", false, after)
	else:
		_play_battle(simulator, side, EventBattles.title(state, battle), after)


## Report lines for the soldiers other clans lent to this battle (Alliances.apply_battle) and for
## the commander (Generals.after_battle).
func _ally_lines(result: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var general: Dictionary = result.get("general", {})
	var loot: Dictionary = result.get("item", {})
	if not loot.is_empty():
		var item: Item = loot.item
		var refund: Dictionary[StringName, int] = loot.refund
		lines.append("Chiến lợi phẩm: %s (%s)%s." % [item.display_name, item.rarity_text(),
				", kho đầy nên đã phân rã lấy %s" % UiFormat.amounts(refund, _resource_types) if not refund.is_empty()
				else " — xem ở tab Trang bị của tướng sĩ"])
	var rank: String = general.get("title", "Tổng tướng")
	match general.get("fate", &"none"):
		&"dead":
			lines.append("%s %s đã tử trận, mất luôn trang bị đang đeo!" % [rank, general.name])
		&"wounded":
			lines.append("%s %s ngã ngựa, bị thương, nghỉ %d lượt." % [rank, general.name, general.get("turns", Generals.WOUND_TURNS)])
	for deputy: Dictionary in result.get("deputies", []):
		match deputy.get("fate", &"none"):
			&"dead":
				lines.append("Phó tướng %s đã tử trận, mất luôn trang bị đang đeo!" % deputy.name)
			&"wounded":
				lines.append("Phó tướng %s ngã ngựa, bị thương, nghỉ %d lượt." % [deputy.name, deputy.get("turns", Generals.WOUND_TURNS)])
	var advisor: Dictionary = result.get("advisor", {})
	if advisor.get("fate", &"none") == &"wounded":
		lines.append("Mưu sĩ %s bị thương khi rút chạy, nghỉ %d lượt." % [advisor.name, Advisors.WOUND_TURNS])
	for clan_id: StringName in result.allies:
		var entry: Dictionary = result.allies[clan_id]
		lines.append("Đồng minh %s gửi %d lính, mất %d (quan hệ %+d)." % [_clan_name(clan_id), entry.sent,
				entry.lost, entry.relation])
	for clan_id: StringName in result.helpers:
		var entry: Dictionary = result.helpers[clan_id]
		lines.append("%s gửi %d lính sang giúp đối phương, mất %d." % [_clan_name(clan_id), entry.sent, entry.lost])
	lines.append_array(honor_lines(result))
	return lines


## M27b: corps honors won or lost in the battle (BattleOutcome.apply_to_army's "honors").
static func honor_lines(result: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var honors: Dictionary = result.get("honors", {})
	for raised: Dictionary in honors.get("raised", []):
		lines.append("Bộ của %s được phong danh hiệu %s (bậc %d)!" % [raised.general.name, raised.title, raised.level])
	for general: General in honors.get("lost", []):
		lines.append("Bộ của %s bị đánh tan, mất danh hiệu." % general.name)
	return lines


## Report lines for the clan's general and advisor (ClanOfficers.after_battle, M14h).
func _enemy_officer_lines(result: Dictionary, rank: String = "Tướng địch") -> Array[String]:
	var lines: Array[String] = []
	var officers: Dictionary = result.get("enemy_officers", {})
	var general: Dictionary = officers.get("general", {})
	match general.get("fate", &"none"):
		&"captured":
			lines.append("%s %s bị bắt sống, giải về ngục!" % [rank, general.name])
		&"dead":
			lines.append("%s %s đã tử trận!" % [rank, general.name])
		&"wounded":
			lines.append("%s %s ngã ngựa, bị thương %d lượt." % [rank, general.name, Generals.WOUND_TURNS])
	var advisor: Dictionary = officers.get("advisor", {})
	match advisor.get("fate", &"none"):
		&"captured":
			lines.append("Mưu sĩ địch %s bị bắt sống, giải về ngục!" % advisor.name)
		&"wounded":
			lines.append("Mưu sĩ địch %s bị thương %d lượt." % [advisor.name, Advisors.WOUND_TURNS])
	return lines


func _clan_name(clan_id: StringName) -> String:
	return state.diplomacy.clans[clan_id].data.display_name


## Fits the whole board in the free screen area (again after the board grows).
func _focus_camera() -> void:
	# Container sizes are only sorted next frame, so use the top bar's minimum height.
	camera.focus_on(board_view.get_board_rect(), side_panel.size.x, top_bar.get_combined_minimum_size().y,
			_notices.custom_minimum_size.x if _notices != null else 0.0)


## The report line for an annexation and the land it added (Wars.annex: every second one, 8 times at most).
func _annex_line(clan_id: StringName, sides: Array) -> String:
	var united := "%s đầu hàng và sáp nhập vào vương quốc! Đã thống nhất %d/%d vùng." % [_clan_name(clan_id),
			state.diplomacy.count_united(), state.diplomacy.clans.size()]
	if sides.is_empty():
		var needed := state.wars.annexations_to_expand()
		if needed > 0:
			return united + " Sáp nhập thêm %d gia tộc nữa để mở rộng bản đồ." % needed
		return united + " Bản đồ vương quốc đã rộng hết cỡ."
	# A clan holding several squares can grow the board on several sides at once (M19a).
	var side_names := {Vector2i.UP: "phía trên", Vector2i.RIGHT: "bên phải", Vector2i.DOWN: "phía dưới",
			Vector2i.LEFT: "bên trái"}
	var parts: Array[String] = []
	for side: Vector2i in sides:
		parts.append("%d %s %s" % [Wars.ANNEX_EXPANSION, "cột" if side.x != 0 else "hàng", side_names[side]])
	return united + " Bản đồ mở rộng thêm %s đất hoang." % ", ".join(parts)


## Rebuilds the notice column from the state and the last turn's report.
func _refresh_notices() -> void:
	if _notices != null and state != null:
		_notices.keep_open = state.tutorial != null and state.tutorial.is_active()
		_notices.show_edict(state.edicts, state.turn)
		_notices.show_notices(Notices.build(state, _last_report), state.turn)


func _amount_text(resource_id: StringName, amount: int) -> String:
	var amounts: Dictionary[StringName, int] = {resource_id: amount}
	return UiFormat.amounts(amounts, _resource_types)


## The uprising zone was tapped (GDD §15 M14i): send an expedition, or follow the one on its way.
func _open_expedition() -> void:
	_clear_selection()
	var window := ExpeditionWindow.new()
	$UI.add_child(window)
	window.open(state, _expedition_stages.size() if state.expedition != null else 0)
	window.replay_requested.connect(func(index: int) -> void: _play_expedition(index, func() -> void: pass))
	window.closed.connect(_refresh_economy)


## Something lay in the wild land just claimed (M23c): treasures open at once, then the first event;
## a dungeon, or a second event, waits on the map.
func _show_uncovered(found: Array[MapFinds.Mark]) -> void:
	if found.is_empty():
		return
	Sfx.play(&"reveal")
	var event: MapFinds.Mark = null
	for mark in found:
		if mark.kind == MapFinds.TREASURE:
			_open_find(mark)
		elif mark.kind == MapFinds.DUNGEON:
			placement_status.text = "Phát hiện một hầm ngục!"
		elif event == null:
			event = mark
	_ring_marks(found.filter(func(mark: MapFinds.Mark) -> bool: return mark != event and state.finds.marks.has(mark)))
	if event != null:
		_open_find(event)
	_refresh_notices()


## The cue of each kind among `marks`, one after the other, and rings around the marks (GDD §49c).
func _ring_marks(marks: Array[MapFinds.Mark]) -> void:
	var cues: Array[StringName] = []
	for mark in marks:
		var cue := StringName("find_%s" % mark.kind)
		if not cues.has(cue):
			cues.append(cue)
	if cues.is_empty():
		return
	var tween := create_tween()
	for cue in cues:
		tween.tween_interval(MARK_CUE_GAP)
		tween.tween_callback(Sfx.play.bind(cue))
	_finds_view.ring()


## A mark on the map was tapped (GDD §49c): the treasure, the event or the dungeon behind it.
func _open_find(mark: MapFinds.Mark) -> void:
	_clear_selection()
	state.unlocks.introduced(Unlocks.FINDS)
	match mark.kind:
		MapFinds.TREASURE:
			var found := state.take_treasure(mark)
			Sfx.play(&"coins")
			if found.item != null:
				_achievement_toast.show_note(&"check", "Kho báu", found.item.display_name, found.item.rarity_text())
				placement_status.text = "Kho báu: %s." % found.item.display_name
			else:
				_map_fx.show_find(mark.coord, found.amounts)
				placement_status.text = "Kho báu: %s." % UiFormat.amounts(found.amounts, _resource_types, true)
			_refresh_economy()
			_refresh_notices()
		MapFinds.EVENT:
			state.open_find_event(mark)
			Sfx.play(&"event")
			var event_window := EventWindow.new()
			$UI.add_child(event_window)
			event_window.open(state, state.rng)
			event_window.closed.connect(func() -> void:
				_refresh_economy()
				_refresh_notices()
				_autosave())
		MapFinds.DUNGEON:
			var window := DungeonWindow.new()
			$UI.add_child(window)
			window.open(state, mark)
			window.entered.connect(_play_dungeon_floor)


## One floor of the trip under way, replayed; then deeper or home.
func _play_dungeon_floor() -> void:
	if state.dungeon.roll_challenge(state, state.rng):
		_ask_challenge(state.dungeon, _fight_dungeon_floor)
	else:
		_fight_dungeon_floor(false)


func _fight_dungeon_floor(accept: bool) -> void:
	var report := state.run_dungeon_floor(accept)
	ScreenFade.cut()
	var screen := ExpeditionScreen.new()
	screen.counselor = state.counselor
	$UI.add_child(screen)
	screen.open(report, report.stages)
	_ambience.active = false
	var done := func() -> void:
		ScreenFade.cut()
		_ambience.active = true
		_refresh_economy()
		_refresh_notices()
		_autosave()
	screen.closed.connect(done)
	screen.dungeon_choice.connect(func(deeper: bool) -> void:
		if deeper:
			_play_dungeon_floor()
			return
		var rewards := state.leave_dungeon()
		var amounts: Dictionary[StringName, int] = {}
		amounts.assign(rewards.resources)
		placement_status.text = "Từ hầm ngục mang về: %s%s." % [UiFormat.amounts(amounts, _resource_types, true),
				", %d món trang bị" % rewards.items.size() if not rewards.items.is_empty() else ""]
		Sfx.play(&"coins")
		done.call())


## Replays the expedition's stage at `index` in _expedition_stages, then calls `after`.
func _play_expedition(index: int, after: Callable) -> void:
	if index < 0 or index >= _expedition_stages.size():
		after.call()
		return
	_clear_selection()
	var stage := _expedition_stages[index]
	ScreenFade.cut()
	var screen := ExpeditionScreen.new()
	screen.counselor = state.counselor
	$UI.add_child(screen)
	screen.open(stage, stage.stages)
	_ambience.active = false
	screen.closed.connect(func() -> void:
		ScreenFade.cut()
		_ambience.active = true
		_refresh_economy()
		after.call())


func _open_world_map() -> void:
	# The realm map takes the clans' map's place (M22c): every clan has joined or is gone.
	if state.realm.active:
		_open_realm_screen()
		return
	if _world_map != null:
		return
	_clear_selection()
	ScreenFade.cut()
	_ambience.in_sight = false
	_world_map = WorldMapScreen.new()
	$UI.add_child(_world_map)
	_world_map.open(state, _resource_types)
	_world_map.closed.connect(func() -> void:
		ScreenFade.cut()
		_ambience.in_sight = true
		_world_map = null)
	_world_map.attack_requested.connect(_attack_clan)
	state.unlocks.introduced(Unlocks.DIPLOMACY)


func _on_battle_report_closed() -> void:
	_battle_report = null
	if not _leader_offer.is_empty():
		_show_leader(_leader_offer)
		_leader_offer = {}
		return
	_continue_turn_start()


## M26b (GDD §52b): the annexed clan's leader says goodbye, or asks to serve.
func _show_leader(offer: Dictionary) -> void:
	var window := LeaderWindow.new()
	$UI.add_child(window)
	window.open(state, offer.clan, offer.joins)
	window.closed.connect(func() -> void:
		_refresh_economy()
		_autosave()
		_continue_turn_start())


## After the turn's battle: the important report (once a turn, when there is news), then answer
## the pending events one by one (autosaving after each, so a reload cannot reroll an answer),
## then the black market on its visit turns (closing it sends the merchant away), then the end
## screen if the game was won or lost.
func _continue_turn_start() -> void:
	if _intro_pending:
		_intro_pending = false
		var intro := CounselWindow.new()
		$UI.add_child(intro)
		intro.open("Khởi nghiệp", _counsel(&"game_start"))
		intro.closed.connect(_continue_turn_start)
		return
	# The capital fell (GDD §40) or the game is won for good: straight to the end screen.
	if state.victory.is_over():
		_show_end_game_if_any()
		return
	if not state.realm.pending_revolt.is_empty():
		_play_revolt()
		return
	var sieges := state.realm.due_siege_groups(state.turn)
	if not sieges.is_empty():
		_play_due_siege(sieges[0])
		return
	var intercepts := state.realm.due_intercept_groups(state.turn)
	if not intercepts.is_empty():
		_play_intercept(intercepts[0])
		return
	if not state.realm.pending_attacks.is_empty():
		_play_enemy_attack()
		return
	if state.realm.pending_submission != &"":
		_show_submission()
		return
	state.realm.council.drop_stale(state.realm)
	if not state.realm.council.petitions.is_empty() and not state.victory.lost:
		_show_council()
		return
	state.realm.events.drop_stale(state.realm)
	if not state.realm.events.pending.is_empty() and not state.victory.lost:
		_show_realm_event()
		return
	if not state.clan_wars.pending_call.is_empty() and not state.victory.lost:
		_show_call_to_arms()
		return
	if not state.hostages.offer.is_empty() and not state.victory.lost:
		_show_hostage_offer()
		return
	if _news_pending:
		_news_pending = false
		var news := ImportantNews.build(state, _last_report, _turn_battle)
		if not news.is_empty() and not state.victory.lost:
			_clear_selection()
			var report_window := ImportantReportWindow.new()
			$UI.add_child(report_window)
			report_window.open(news, _news_counsel(news))
			report_window.closed.connect(_continue_turn_start)
			return
	if state.festivals.pending != &"" and not state.victory.lost:
		_show_festival()
		return
	state.events.drop_stale(state)
	if state.events.current_event() == null:
		if state.black_market.open and not state.victory.lost:
			_clear_selection()
			Sfx.play(&"coins")
			var market := BlackMarketWindow.new()
			$UI.add_child(market)
			market.open(state)
			market.closed.connect(func() -> void:
				_autosave()
				_continue_turn_start())
			return
		_show_end_game_if_any()
		return
	_clear_selection()
	Sfx.play(&"event")
	var window := EventWindow.new()
	$UI.add_child(window)
	window.open(state, state.rng)
	window.closed.connect(func() -> void:
		_refresh_notices()
		if not state.events.pending_battle.is_empty():
			_play_event_battle()
			return
		if not state.events.pending_request.is_empty():
			_play_event_request()
			return
		_autosave()
		_continue_turn_start())


## Tết or Trung Thu (GDD §53h): how to hold it, the bout when that is picked, then the rest of the turn start.
func _show_festival() -> void:
	_clear_selection()
	Sfx.play(&"firework")
	var window := FestivalWindow.new()
	$UI.add_child(window)
	window.open(state)
	window.closed.connect(func() -> void:
		if window.bout != null and not window.bout.over:
			_play_spar(window.bout.general, 1.0, window.bout, _show_bout_result.bind(window.bout))
		elif window.bout != null:
			_show_bout_result(window.bout)
		else:
			_after_realm_event())


func _show_bout_result(bout: FestivalBout) -> void:
	var window := FestivalWindow.new()
	$UI.add_child(window)
	window.open_result(bout)
	window.closed.connect(_after_realm_event)


## A weak neighbor asking to submit (GDD §38): accept or refuse, then the rest of the turn start.
func _show_submission() -> void:
	var realm := state.realm
	if not realm.nations.has(realm.pending_submission) or realm.nations[realm.pending_submission].destroyed:
		realm.pending_submission = &""
		_continue_turn_start()
		return
	_clear_selection()
	Sfx.play(&"event")
	var nation: Realm.Nation = realm.nations[realm.pending_submission]
	var window := SubmissionWindow.new()
	$UI.add_child(window)
	window.open(state, _counsel(&"submission_offer", {"nation": nation.name}))
	window.closed.connect(func() -> void:
		_refresh_economy()
		_refresh_notices()
		_autosave()
		_continue_turn_start())


## The vassals' council (M27d, GDD §53d): their petitions, then the rest of the turn start.
func _show_council() -> void:
	_clear_selection()
	# The kings walk in once a council (M28c); it stays a show, so a loaded game shows it again.
	if _council_seen != state.turn:
		_council_seen = state.turn
		Cutscene.play($UI, HallScene.of_council(state, state.realm.council.petitions[0]), _show_council)
		return
	Sfx.play(&"event")
	var window := CouncilWindow.new()
	$UI.add_child(window)
	window.open(state)
	window.closed.connect(func() -> void:
		_refresh_economy()
		_refresh_notices()
		_autosave()
		_continue_turn_start())


## An event of the realm (M27e, GDD §53e): a messenger tells it, then its window; a tournament goes
## back and forth between the bracket and our matches.
func _show_realm_event() -> void:
	_clear_selection()
	var events := state.realm.events
	var kind := events.pending[0]
	var key := "%d %s" % [state.turn, kind]
	var under_way := kind == RealmEvents.TOURNAMENT and events.tournament.general != null
	if not kind in [RealmEvents.CROWNED, RealmEvents.FREED] and not under_way and _event_told != key:
		_event_told = key
		Cutscene.play($UI, HallScene.of_message(state, events.report(state.realm)), _show_realm_event)
		return
	Sfx.play(&"event")
	if kind == RealmEvents.TOURNAMENT:
		var bracket := TournamentWindow.new()
		$UI.add_child(bracket)
		bracket.open(state)
		bracket.closed.connect(func() -> void:
			if bracket.wants_fight:
				_play_tournament_match()
			else:
				_after_realm_event())
		return
	var window: RealmEventWindow = HordeWindow.new() if kind == RealmEvents.HORDE else RealmEventWindow.new()
	$UI.add_child(window)
	window.open(state)
	window.closed.connect(_after_realm_event)


func _after_realm_event() -> void:
	_refresh_economy()
	_refresh_notices()
	_autosave()
	_continue_turn_start()


func _play_tournament_match() -> void:
	var tournament := state.realm.events.tournament
	_play_spar(tournament.general, 1.0, tournament, _after_realm_event)


## M19b (GDD §43): an ally attacked over its alliance with us asks us to join its war.
func _show_call_to_arms() -> void:
	if state.realm.active or not state.clan_wars.call_holds(state):
		state.clan_wars.pending_call = {}
		_continue_turn_start()
		return
	_clear_selection()
	Sfx.play(&"event")
	var call := state.clan_wars.pending_call
	var window := CallToArmsWindow.new()
	$UI.add_child(window)
	window.open(state, _counsel(&"call_to_arms", {"clan": _clan_name(call.ally), "enemy": _clan_name(call.enemy)}))
	window.closed.connect(func() -> void:
		_refresh_economy()
		_refresh_notices()
		_autosave()
		_continue_turn_start())


## M27a (GDD §53a): a clan sends a hostage instead of the tribute it promised.
func _show_hostage_offer() -> void:
	if state.hostages.check_take_offer(state) == Hostages.Result.GONE:
		state.hostages.refuse_offer(state)
		_continue_turn_start()
		return
	_clear_selection()
	Sfx.play(&"event")
	var window := HostageOfferWindow.new()
	$UI.add_child(window)
	window.open(state)
	window.closed.connect(func() -> void:
		_refresh_economy()
		_refresh_notices()
		_autosave()
		_continue_turn_start())


## An officer's own request accepted in an event (M16k-b): their mini game with the XP bonus, then
## the next event.
func _play_event_request() -> void:
	var request := state.events.pending_request
	state.events.pending_request = {}
	var after := func() -> void:
		_autosave()
		_continue_turn_start()
	if request.kind == &"spar":
		_open_spar(request.officer, request.bonus, after)
	else:
		_open_memory(request.officer, request.bonus, after)


## Shows the defeat screen once the castle (or the realm's capital) has fallen, the crowning once
## no independent nation is left (GDD §40, checked here after the turn's battles; again on loading
## a crowned game), or the victory screen for a path just won.
func _show_end_game_if_any() -> void:
	var path := _pending_victory
	_pending_victory = Victory.NO_PATH
	if path == Victory.NO_PATH:
		path = state.victory.check(state)
	if state.victory.emperor and not state.victory.lost:
		path = Victory.Path.EMPEROR
	_check_achievements()
	if not state.victory.lost and path == Victory.NO_PATH:
		# Every battle, report and event of the turn start is done: the map is in sight again.
		_map_fx.play()
		# Whatever still waits on the map calls out once a turn.
		if _marks_rung_turn != state.turn:
			_marks_rung_turn = state.turn
			_ring_marks(state.finds.marks)
		return
	_clear_selection()
	var window := EndGameWindow.new()
	$UI.add_child(window)
	window.open(state, Victory.NO_PATH if state.victory.lost else path, _save_system, $UI)
	window.realm_requested.connect(_start_realm)
	_refresh_realm_button()


## The counselors' lines on `topic` (Counsel, M16i), with the kingdom's name in the context.
## The counselor's line for the worst news, or none when no news has a topic (a ternary with
## `[] as Array[Dictionary]` came out untyped and crashed ImportantReportWindow.open).
func _news_counsel(news: Array[Dictionary]) -> Array[Dictionary]:
	var worst := ImportantNews.counsel_topic(news)
	if worst[0] == &"":
		return []
	return _counsel(worst[0], worst[1])


func _counsel(topic: StringName, context: Dictionary = {}) -> Array[Dictionary]:
	return Counsel.lines(topic, state.counselor, Counsel.context(state, context))


## A battle's lines: the commander's death outweighs the result.
func _battle_counsel(result: Dictionary, won_topic: StringName, lost_topic: StringName,
		context: Dictionary = {}) -> Array[Dictionary]:
	var general: Dictionary = result.get("general", {})
	if general.get("fate", &"none") == &"dead":
		return _counsel(&"commander_fallen", {"general": general.name})
	return _counsel(won_topic if result.won else lost_topic, context)


## Saves into the autosave slot (start of a game and of every turn).
func _autosave() -> void:
	if not autosave:
		return
	var error := _save_system.save(state, SaveSystem.AUTO_SLOT)
	if error != OK:
		placement_status.text = "Không tự lưu được (lỗi %s)." % error_string(error)


func _open_game_menu() -> void:
	_clear_selection()
	var menu := GameMenuWindow.new()
	$UI.add_child(menu)
	menu.open(state, _save_system, $UI)


## Map effects on or off (GameSettings, M13c): building animations and the walkers.
func _apply_settings() -> void:
	board_view.animate = GameSettings.map_effects()
	_map_life.visible = GameSettings.map_effects()
	_map_fx.visible = GameSettings.map_effects()
	_day.visible = GameSettings.day_night()
	if not _day.visible:
		_map_life.modulate.a = 1.0


func _show_battle_report(raid: Dictionary, extra_lines: Array[String] = []) -> void:
	_battle_report = BattleReport.new()
	$UI.add_child(_battle_report)
	_battle_report.show_raid(raid, _resource_types, state.units, extra_lines)
	_battle_report.closed.connect(_on_battle_report_closed)


func _on_turn_started(turn: int) -> void:
	var season := Seasons.of(turn)
	turn_label.text = "Lượt %d · %s" % [turn, Seasons.NAMES[season]]
	turn_label.mouse_filter = Control.MOUSE_FILTER_STOP
	turn_label.tooltip_text = "%s\nCòn %d lượt nữa sang mùa %s." % [Seasons.DESCRIPTIONS[season],
			Seasons.turns_left(turn), Seasons.NAMES[(season + 1) % Seasons.NAMES.size()]]
	if Sfx.season != season:
		Sfx.season = season
		Sfx.music(&"kingdom")
	if _season_icon != null:
		_season_icon.texture = GameArt.icon(SeasonOverlay.ICONS[season])
		_season_icon.tooltip_text = turn_label.tooltip_text
	if _season_overlay != null and _night == null:
		# The change plays when a turn ends into a new season, not when a game opens.
		_season_overlay.show_season(season, _season_overlay.season >= 0)
	if _realm_button != null:
		_refresh_realm_button()
	# Each turn starts on the new land pieces, so they are never forgotten.
	tabs.current_tab = 0
	_refresh_economy()


func _clear_selection() -> void:
	if _moving_from != NO_MOVE:
		_moving_from = NO_MOVE
		placement_status.text = "Đã hủy di chuyển."
	_select(NO_SELECTION)
	if _selected_building != NO_BUILDING:
		_toggle_building(NO_BUILDING)


func _toggle_selection(index: int) -> void:
	_select(NO_SELECTION if index == _selected else index)


func _select(index: int) -> void:
	if index >= state.hand.pieces.size():
		return
	_selected = index
	if index != NO_SELECTION and _selected_building != NO_BUILDING:
		_selected_building = NO_BUILDING
	for i in piece_list.get_child_count():
		(piece_list.get_child(i) as PieceCard).set_pressed_no_signal(i == _selected)
	placement_status.text = "" if _selected == NO_SELECTION else "Bấm lên bản đồ để đặt. Esc: bỏ chọn."
	_update_ghost()


## Selecting the already-selected building (or NO_BUILDING) leaves build mode.
func _toggle_building(building_id: StringName) -> void:
	_selected_building = NO_BUILDING if building_id == _selected_building else building_id
	if _selected_building != NO_BUILDING and _selected != NO_SELECTION:
		_select(NO_SELECTION)
	placement_status.text = "" if _selected_building == NO_BUILDING \
			else "Bấm lên bản đồ để xây. Esc: bỏ chọn."
	_update_ghost()


## The hold slot: puts the selected piece in it (swapping with the held one), or, with nothing
## selected, brings the held piece back to the hand and selects it (M20a; once unlocked).
func _on_hold_pressed() -> void:
	if not state.hand.hold_unlocked:
		return
	if _selected != NO_SELECTION:
		var index := _selected
		_selected = NO_SELECTION
		state.hand.hold(index)
		placement_status.text = "Đã cất mảnh vào ô Giữ: nó còn đó sang lượt sau."
	elif state.hand.held != null:
		_select(state.hand.take_held())
	else:
		placement_status.text = "Chọn một mảnh trước rồi bấm ô Giữ."


func _ensure_hold_section() -> void:
	if _hold_box != null:
		return
	# One row: the hold slot on the left, the next turn's pieces on the right.
	var tab := $UI/SidePanel/Margin/VBox/Tabs/PiecesTab
	_leftover_view = RequirementView.new()
	tab.add_child(_leftover_view)
	_hold_box = HBoxContainer.new()
	_hold_box.add_theme_constant_override("separation", 10)
	tab.add_child(_hold_box)
	_hold_slot = VBoxContainer.new()
	_hold_slot.add_theme_constant_override("separation", 2)
	_hold_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hold_box.add_child(_hold_slot)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 2.2
	_hold_box.add_child(right)
	right.add_child(_small_label("Lượt sau:"))
	_upcoming_row = HBoxContainer.new()
	_upcoming_row.add_theme_constant_override("separation", 4)
	right.add_child(_upcoming_row)


func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	return label


func _rebuild_hold_section() -> void:
	_ensure_hold_section()
	for row in [_hold_slot, _upcoming_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	# Locked at first (M20a): hidden until the hold or the preview is unlocked.
	_hold_box.visible = state.hand.hold_unlocked or state.hand.preview_count > 0
	_hold_slot.visible = state.hand.hold_unlocked
	_upcoming_row.get_parent().visible = state.hand.preview_count > 0
	if not _hold_box.visible:
		return
	_hold_slot.add_child(_small_label(Touch.keys("Giữ (H):")))
	var slot: Button
	if state.hand.held != null:
		var card := PieceCard.new()
		card.setup(state.hand.held, _terrains, _shape_name(state.hand.held), HOLD_CELL)
		card.toggle_mode = false
		card.tooltip_text = HOLD_TOOLTIP + "\n" + card.tooltip_text
		slot = card
	else:
		slot = Button.new()
		slot.text = HOLD_EMPTY_TEXT
		slot.tooltip_text = HOLD_TOOLTIP
		slot.add_theme_font_size_override("font_size", 12)
		slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size.y = HOLD_CELL * 3 + PieceCard.CARD_PADDING
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.pressed.connect(_on_hold_pressed)
	_hold_slot.add_child(slot)
	for i in state.hand.upcoming.size():
		var piece := state.hand.upcoming[i]
		var card: Button
		if i < state.hand.preview_count:
			var piece_card := PieceCard.new()
			piece_card.setup(piece, _terrains, _shape_name(piece), UPCOMING_CELL)
			piece_card.toggle_mode = false
			piece_card.tooltip_text = "Lượt sau. " + piece_card.tooltip_text
			card = piece_card
		else:
			# Not seen yet: more of the next turn opens later.
			card = Button.new()
			card.text = "?"
			card.tooltip_text = "Chưa xem được mảnh này."
			card.custom_minimum_size.y = UPCOMING_CELL * 3 + PieceCard.CARD_PADDING
		card.disabled = true
		card.focus_mode = Control.FOCUS_NONE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_upcoming_row.add_child(card)


func _shape_name(piece: LandPiece) -> String:
	var shape := _shapes.get(piece.shape_id) as PieceShapeData
	return shape.display_name if shape != null else String(piece.shape_id)


func _rebuild_piece_cards() -> void:
	_rebuild_hold_section()
	_leftover_view.clear()
	# Only the resources the unplaced pieces turn into: the player learns the rest by playing.
	_leftover_view.leftovers(state.leftover_yield(), state.land_points, state.leftover_points())
	for child in piece_list.get_children():
		piece_list.remove_child(child)
		child.queue_free()
	for i in state.hand.pieces.size():
		var piece := state.hand.pieces[i]
		var card := PieceCard.new()
		var shape := _shapes.get(piece.shape_id) as PieceShapeData
		card.setup(piece, _terrains, shape.display_name if shape != null else String(piece.shape_id))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_toggle_selection.bind(i))
		piece_list.add_child(card)
	_select(_selected if _selected < state.hand.pieces.size() else NO_SELECTION)


## The ghost under the pointer, and what placing it there would do.
## The preview under the mouse, or at the tapped cell in touch mode (with the confirm bar).
func _update_ghost() -> void:
	board_view.holding = _has_selection()
	if not _has_selection():
		_touch_cell = BoardView.OFF_BOARD
	var coord := _touch_cell if Touch.active else board_view.get_hovered_cell()
	_touch_valid = _show_ghost(coord)
	if Touch.active and _has_selection() and coord == BoardView.OFF_BOARD:
		placement_status.text = "Chạm lên bản đồ để chọn chỗ, rồi bấm %s." % _touch_verb()
	_refresh_touch_bar()


## Shows the preview of the selection at `coord`; true when it may go there.
func _show_ghost(coord: Vector2i) -> bool:
	if coord == BoardView.OFF_BOARD or not _has_selection():
		board_view.hide_ghost()
		return false
	if _has_selection() and _info_cell != BoardView.OFF_BOARD:
		_set_info_cell(BoardView.OFF_BOARD)
	if _moving_from != NO_MOVE:
		var moving := _moving_building()
		var target := coord - _building_anchor(moving)
		var check := BuildRules.check_move(state.board, moving, _moving_from, target)
		board_view.show_building_ghost(moving, target, check == BuildRules.Result.OK,
				state.board.get_building_level(_moving_from))
		placement_status.text = "Di chuyển %s: %s Esc: hủy." % [_moving_name(),
				"bấm để đặt ở đây." if check == BuildRules.Result.OK else BuildRules.describe(check)]
		return check == BuildRules.Result.OK
	if _selected_building != NO_BUILDING:
		var building := _buildings[_selected_building]
		var origin := coord - _building_anchor(building)
		var result := BuildRules.check(state.board, state.stockpile, building, origin, state.castle_level,
				state.building_cost(building), state.has_free_builder())
		board_view.show_building_ghost(building, origin, result == BuildRules.Result.OK)
		placement_status.text = BuildRules.describe(result)
		return result == BuildRules.Result.OK
	var piece := state.hand.pieces[_selected]
	var piece_origin := coord - piece.get_anchor()
	var placement := PlacementRules.check(state.board, piece, piece_origin)
	var reward := state.land_reward(piece, piece_origin)
	board_view.show_ghost(piece, piece_origin, placement == PlacementRules.Result.OK, reward)
	if placement != PlacementRules.Result.OK:
		placement_status.text = PlacementRules.describe(placement)
		return false
	var delta := UiFormat.amounts(Economy.placement_delta(state.board, piece, piece_origin, _terrains, _buildings),
			_resource_types, true)
	# Land alone yields nothing (M14d); the how-to-play pages explain it, so no hint here (M16g).
	placement_status.text = "Có thể đặt."
	if not reward.amounts.is_empty():
		placement_status.text += " Nhận ngay: %s." % UiFormat.amounts(reward.amounts, _resource_types, true)
	if not delta.is_empty():
		placement_status.text += " Sản lượng mỗi lượt: %s." % delta
	return true


## Touch mode's confirm bar (M15a), at the bottom of the map: what the preview would do, and
## Đặt / Xây / Chuyển tới (locked while it cannot go there) and Hủy (drops the selection).
func _build_touch_bar() -> void:
	_touch_bar = PanelContainer.new()
	_touch_bar.visible = false
	_touch_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(_touch_bar)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	_touch_bar.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)
	_touch_text = Label.new()
	_touch_text.add_theme_font_size_override("font_size", 15)
	_touch_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_touch_text.custom_minimum_size = Vector2(TOUCH_TEXT_WIDTH, 0)
	_touch_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_touch_text)
	_touch_ok = Button.new()
	_touch_ok.custom_minimum_size = TOUCH_BUTTON_SIZE
	_touch_ok.pressed.connect(_touch_confirm)
	row.add_child(_touch_ok)
	var cancel := Button.new()
	cancel.text = "Hủy"
	cancel.custom_minimum_size = TOUCH_BUTTON_SIZE
	cancel.pressed.connect(_clear_selection)
	row.add_child(cancel)


func _touch_verb() -> String:
	if _moving_from != NO_MOVE:
		return "Chuyển tới"
	return "Xây" if _selected_building != NO_BUILDING else "Đặt"


func _refresh_touch_bar() -> void:
	if _touch_bar == null:
		return
	_touch_bar.visible = Touch.active and _has_selection() and _touch_cell != BoardView.OFF_BOARD
	if not _touch_bar.visible:
		return
	_touch_text.text = placement_status.text
	_touch_ok.text = _touch_verb()
	_touch_ok.disabled = not _touch_valid
	_touch_bar.reset_size()
	# Centered on the open map, between the notice column and the side panel.
	var view := get_viewport().get_visible_rect().size
	var left := 8.0
	var info_panel: Control = cell_info_label.get_parent().get_parent()
	for panel: Control in [_notices, info_panel]:
		if panel != null and panel.is_visible_in_tree():
			left = maxf(left, panel.get_global_rect().end.x + 8.0)
	var right := side_panel.get_global_rect().position.x - 8.0
	var size := _touch_bar.get_combined_minimum_size()
	_touch_bar.position = Vector2(maxf(left, (left + right - size.x) * 0.5), view.y - size.y - 16.0)


func _touch_confirm() -> void:
	if not _touch_valid or _touch_cell == BoardView.OFF_BOARD:
		return
	var coord := _touch_cell
	if _moving_from != NO_MOVE:
		_move_building_to(coord)
	elif _selected != NO_SELECTION:
		_place_selected_piece(coord)
	elif _selected_building != NO_BUILDING:
		_build_selected(coord)
	_update_ghost()


## The cell of a building that sits under the mouse cursor.
func _building_anchor(building: BuildingData) -> Vector2i:
	return (building.size - Vector2i.ONE) / 2


## Tab buttons of equal width above the tab pages (GDD §8, M12d), drawn like the theme's tabs.
func _build_tab_buttons() -> void:
	tabs.tabs_visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var parent := tabs.get_parent()
	parent.add_child(row)
	parent.move_child(row, tabs.get_index())
	var group := ButtonGroup.new()
	var buttons: Array[Button] = _tab_buttons
	for i in TAB_TITLES.size():
		var button := Button.new()
		button.text = TAB_TITLES[i]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		# The wooden buttons' text outline smudges the dark ink of the selected (paper) tab.
		button.add_theme_constant_override("outline_size", 0)
		var selected := tabs.get_theme_stylebox("tab_selected")
		var unselected := tabs.get_theme_stylebox("tab_unselected")
		for style in ["normal", "hover", "disabled"]:
			button.add_theme_stylebox_override(style, unselected)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected)
		button.add_theme_color_override("font_color", tabs.get_theme_color("font_unselected_color"))
		button.add_theme_color_override("font_hover_color", tabs.get_theme_color("font_hovered_color"))
		button.add_theme_color_override("font_pressed_color", tabs.get_theme_color("font_selected_color"))
		button.add_theme_color_override("font_hover_pressed_color", tabs.get_theme_color("font_selected_color"))
		button.pressed.connect(func() -> void: tabs.current_tab = i)
		row.add_child(button)
		buttons.append(button)
	var sync := func(tab: int) -> void:
		for i in buttons.size():
			buttons[i].set_pressed_no_signal(i == tab)
	tabs.tab_changed.connect(sync)
	sync.call(tabs.current_tab)


## The "Tướng sĩ" tab (GDD §13, M12c): built in code after the scene's three tabs.
func _build_officers_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "OfficersTab"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	officers_panel = OfficersPanel.new()
	officers_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	officers_panel.add_theme_constant_override("separation", 6)
	officers_panel.officer_selected.connect(_open_officer)
	scroll.add_child(officers_panel)


func _open_officer(officer: Officer) -> void:
	state.unlocks.introduced(Unlocks.GAMES)
	var window := OfficerWindow.new()
	$UI.add_child(window)
	window.open(state, officer)
	window.forge_requested.connect(_open_forge)
	window.spar_requested.connect(_open_spar)
	window.memory_requested.connect(_open_memory)


## The sparring mini game (M16j); the general's window opens again afterwards to show the XP.
func _open_spar(general: General, bonus: float = 1.0, after: Callable = Callable()) -> void:
	if state.check_spar(general) != Spar.Result.OK:
		if after.is_valid():
			after.call()
		return
	_play_spar(general, bonus, null, func() -> void:
		if after.is_valid():
			after.call()
			return
		_autosave()
		_open_officer(general))


## A spar or a match of `tournament` (or the festival's bout), with the battle music, then `after`.
func _play_spar(general: General, bonus: float, tournament: SparMatch, after: Callable) -> void:
	ScreenFade.cut()
	var screen := SparScreen.new()
	$UI.add_child(screen)
	screen.start(state, general, 0, bonus, &"", tournament)
	Sfx.music(&"battle")
	_ambience.active = false
	screen.finished.connect(func(_result: Dictionary) -> void:
		ScreenFade.cut()
		_ambience.active = true
		Sfx.music(&"kingdom")
		after.call())


## The memory card mini game (M16k); the advisor's window opens again afterwards to show the XP.
func _open_memory(advisor: Advisor, bonus: float = 1.0, after: Callable = Callable()) -> void:
	if state.check_memory(advisor) != MemoryMatch.Result.OK:
		if after.is_valid():
			after.call()
		return
	ScreenFade.cut()
	var screen := MemoryScreen.new()
	$UI.add_child(screen)
	screen.start(state, advisor, 0, bonus)
	_ambience.active = false
	screen.finished.connect(func(_result: Dictionary) -> void:
		ScreenFade.cut()
		_ambience.active = true
		if after.is_valid():
			after.call()
			return
		_autosave()
		_open_officer(advisor))


## The forge's Rèn tab over the officer window, set to `kind`'s `slot` (M14h).
func _open_forge(kind: StringName, slot: StringName) -> void:
	var origin := state.forge_origin()
	if origin == KingdomState.NO_FORGE:
		return
	var window := _open_building(origin, BuildingWindow.FORGE_TAB)
	window.preset_forge(kind, slot)


## One icon + amount per resource on the wooden top bar; the name is in the tooltip.
func _build_resource_labels() -> void:
	for type in _resource_types:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		resource_bar.add_child(row)
		var icon := TextureRect.new()
		icon.texture = GameArt.icon(type.resource_id)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var label := RollingLabel.new()
		label.theme_type_variation = &"WoodLabel"
		# Hovering shows where the per-turn change comes from (tooltip filled in _refresh_economy);
		# clicking opens the same text in a panel that stays open.
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var resource_id := type.resource_id
		row.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_toggle_resource_popup(resource_id))
		row.add_child(label)
		_resource_labels[type.resource_id] = label
		var change := Label.new()
		change.theme_type_variation = &"WoodLabel"
		change.add_theme_font_size_override("font_size", 15)
		change.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(change)
		_change_labels[type.resource_id] = change


## Resource bar (stock, net income per turn and its breakdown) and the army tab depend on stock,
## army, territory and trade agreements.
## Signals from the state (a battle's outcome changes every squad, each one a signal) ask for one
## refresh at the end of the frame instead of one each.
func _queue_economy_refresh() -> void:
	if not _economy_refresh_queued:
		_economy_refresh_queued = true
		_flush_economy_refresh.call_deferred()


func _flush_economy_refresh() -> void:
	_economy_refresh_queued = false
	_refresh_economy()


func _build_people_button() -> void:
	_people_button = Button.new()
	_people_button.flat = true
	_people_button.focus_mode = Control.FOCUS_NONE
	_people_button.icon = GameArt.icon(&"people")
	_people_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_people_button.add_theme_font_size_override("font_size", 14)
	_people_button.pressed.connect(_open_people)
	# People above the reserve, two lines like the resources, so the bar keeps its width (M24b).
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_people_button)
	turn_label.get_parent().add_child(column)
	turn_label.get_parent().move_child(column, _season_icon.get_index() + 1)
	_reserve_button = Button.new()
	_reserve_button.flat = true
	_reserve_button.focus_mode = Control.FOCUS_NONE
	_reserve_button.icon = GameArt.icon(&"reserve")
	_reserve_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_reserve_button.add_theme_font_size_override("font_size", 14)
	_reserve_button.pressed.connect(func() -> void: tabs.current_tab = 2)
	column.add_child(_reserve_button)
	for button: Button in [_people_button, _reserve_button]:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for part in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(part, StyleBoxEmpty.new())


## Picks the roomiest of TOP_BAR_FITS, from number `from` on, that keeps the whole top bar beside the
## side panel, whatever the numbers say.
func _fit_top_bar(from: int = _top_bar_fit) -> void:
	if _fitting_top_bar:
		return
	_fitting_top_bar = true
	var room := get_viewport_rect().size.x - side_panel.size.x
	for i in range(from, TOP_BAR_FITS.size()):
		_apply_top_bar_fit(i)
		if top_bar.get_combined_minimum_size().x <= room:
			break
	_fitting_top_bar = false


func _apply_top_bar_fit(index: int) -> void:
	_top_bar_fit = index
	var fit := TOP_BAR_FITS[index]
	turn_label.get_parent().add_theme_constant_override("separation", fit.x)
	resource_bar.add_theme_constant_override("h_separation", fit.x)
	turn_label.add_theme_font_size_override("font_size", fit.y)
	for button: Button in [_people_button, _reserve_button]:
		button.add_theme_font_size_override("font_size", mini(14, fit.y))
	for button: Button in [diplomacy_button, _realm_button, game_menu_button]:
		if button != null:
			button.add_theme_font_size_override("font_size", fit.y)
	var font := turn_label.get_theme_font("font")
	for id in _resource_labels:
		# Columns as wide as the usual numbers need, so they stand still while the numbers roll.
		_resource_labels[id].add_theme_font_size_override("font_size", fit.y)
		_resource_labels[id].custom_minimum_size.x = font.get_string_size("88,8k", HORIZONTAL_ALIGNMENT_LEFT, -1, fit.y).x
		_change_labels[id].add_theme_font_size_override("font_size", fit.y - 1)
		_change_labels[id].custom_minimum_size.x = font.get_string_size("(+888)", HORIZONTAL_ALIGNMENT_LEFT, -1, fit.y - 1).x


func _open_people() -> void:
	_clear_selection()
	state.unlocks.introduced(Unlocks.PEOPLE)
	var window := PeopleWindow.new()
	$UI.add_child(window)
	window.open(state)


func _refresh_people() -> void:
	var population := state.population
	_people_button.text = "%d/%d" % [population.people, Population.room(state)]
	_people_button.tooltip_text = "Dân số %d/%d (%+d mỗi lượt)\nLòng dân %d: %s" % [population.people,
			Population.room(state), population.growth(state), population.order, population.tier_name()]
	var color: Color = [CHANGE_DOWN, CHANGE_DOWN, UiPalette.ON_WOOD, CHANGE_UP][population.tier()]
	for part in ["font_color", "font_hover_color", "font_pressed_color"]:
		_people_button.add_theme_color_override(part, color)
	_reserve_button.visible = KingdomState.reserve_on
	_reserve_button.text = "%d/%d" % [state.reserve, state.reserve_cap()]
	_reserve_button.tooltip_text = "Quân dự bị %d/%d (+%d mỗi lượt)" % [state.reserve, state.reserve_cap(),
			mini(state.reserve_training(), state.reserve_cap() - state.reserve)]


func _refresh_economy() -> void:
	state.unlocks.update(state)
	_refresh_people()
	_refresh_notices()
	_check_achievements()
	var net := state.get_net_income()
	var breakdown := state.get_income_breakdown()
	for type in _resource_types:
		var label := _resource_labels[type.resource_id]
		var amount := state.stockpile.get_amount(type.resource_id)
		var change: int = net.get(type.resource_id, 0)
		label.roll_to(amount)
		var change_label := _change_labels[type.resource_id]
		change_label.text = "(%s)" % UiFormat.short_signed(change)
		change_label.add_theme_color_override("font_color",
				CHANGE_UP if change > 0 else (CHANGE_DOWN if change < 0 else CHANGE_NONE))
		var lines: Array[String] = ["%s: %d (%+d mỗi lượt)" % [type.display_name, amount, change]]
		for entry: Dictionary in breakdown.get(type.resource_id, []):
			lines.append("  %+d  %s" % [entry.amount, _income_source_text(entry)])
		if lines.size() == 1:
			lines.append("  Chưa có nguồn thu hay chi nào.")
		label.tooltip_text = "\n".join(lines)
		change_label.tooltip_text = label.tooltip_text
		if _resource_popup_id == type.resource_id:
			_resource_popup_text.text = label.tooltip_text
	_fit_top_bar(0)
	army_panel.refresh(state)
	build_panel.refresh(state)
	officers_panel.refresh(state)
	board_view.castle_level = state.castle_level
	board_view.castle_turns = state.castle_turns
	board_view.waiting = state.jobs.waiting(state)


func _income_source_text(entry: Dictionary) -> String:
	match entry.source:
		&"terrain":
			var terrain := _terrains[entry.id].display_name
			var keys := ", %d ô ◆" % entry.key_count if entry.key_count > 0 else ""
			return "%s (%d ô%s)" % [terrain, entry.count, keys]
		&"army":
			return "Nuôi quân (%d đơn vị)" % entry.count
		&"generals":
			return "Nuôi tướng (%d)" % entry.count
		&"advisors":
			return "Nuôi mưu sĩ (%d)" % entry.count
		&"admin_upkeep":
			return "Mưu sĩ Nội chính (giảm phí nuôi)"
		&"admin_yield":
			return "Mưu sĩ Nội chính (thêm sản lượng)"
		&"worn":
			return "Thiếu vật liệu tu bổ công trình"
		&"disaster":
			return "Thiên tai ở đất nhà"
		&"granary":
			return "Kho lương (giảm lương thực nuôi quân)"
		&"magistrate":
			return "Quan phủ (thêm sản lượng)"
		&"origin_yield":
			return "Xuất thân Mưu sĩ (thêm sản lượng)"
		&"origin_upkeep":
			return "Xuất thân Mưu sĩ (giảm lương thực nuôi quân)"
		&"research_yield":
			return "Kỹ thuật (sản lượng)"
		&"research_upkeep":
			return "Kỹ thuật (giảm lương thực nuôi quân)"
		&"rite_yield":
			return "Lễ cầu mùa (sản lượng)"
		&"wonder_yield":
			return "Kỳ quan (sản lượng)"
		&"people_yield":
			return "Dân số (sản lượng)"
		&"tax_yield":
			return "Thuế %s (sản lượng)" % Population.TAX_NAMES[state.population.tax].to_lower()
		&"order_yield":
			return "Lòng dân %s (sản lượng)" % state.population.tier_name().to_lower()
		&"policy_yield":
			return "Quốc sách (sản lượng)"
		&"policy_upkeep":
			return "Quốc sách (phí nuôi và duy trì)"
		&"production":
			return "%s ×%d (khai thác)" % [_buildings[entry.id].display_name, entry.count]
		&"building":
			return "%s ×%d (phí duy trì)" % [_buildings[entry.id].display_name, entry.count]
		&"agreement":
			return "Hợp đồng với %s" % state.diplomacy.clans[entry.id].data.display_name
		&"towns":
			return "Các trấn chiếm được (%d)" % entry.count
		&"vassals":
			return "Cống nạp của chư hầu (%d)" % entry.count
	return String(entry.source)


func _describe_cell(cell: CellData) -> String:
	var terrain := "Đất hoang"
	if cell.has_terrain():
		var data := board_view.get_terrain(cell.terrain_id)
		terrain = data.display_name if data != null else String(cell.terrain_id)
	if cell.is_key:
		terrain += " ◆ (ô quan trọng, x%d sản lượng)" % Economy.KEY_CELL_MULTIPLIER
	if cell.owned and Economy.REGION_NAMES.has(cell.terrain_id) and Economy.in_region(state.board, cell.coord, cell.terrain_id):
		terrain += "\nVùng %s: công trình khai thác ở đây +%d%% sản lượng" % [Economy.REGION_NAMES[cell.terrain_id],
				roundi(Economy.REGION_BONUS * 100)]
	var production := "Không"
	if cell.owned:
		var cell_amounts := Economy.cell_yield(_terrains.get(cell.terrain_id), cell.is_key)
		# A production building counts once, on its origin cell, with its fields.
		if cell.has_building() and cell.coord == cell.building_origin and _buildings.has(cell.building_id):
			Economy.add_into(cell_amounts, Economy.production(state.board, _buildings[cell.building_id], cell))
		var fields := UiFormat.amounts(Economy.cell_field_yield(state.board, _buildings, cell.coord), _resource_types, true)
		var amounts := UiFormat.amounts(cell_amounts, _resource_types, true)
		production = amounts if not amounts.is_empty() else "Không"
		if not fields.is_empty():
			production = "%s cho công trình bên cạnh" % fields if amounts.is_empty() else "%s; %s cho công trình bên cạnh" % [amounts, fields]
	var building := "Không"
	if cell.building_id == BoardData.CASTLE_ID:
		building = "Thành chính" + (" (đang nâng cấp, còn %d lượt)" % state.castle_turns if state.castle_turns > 0 else "")
	elif cell.has_building():
		var data: BuildingData = _buildings.get(cell.building_id)
		building = data.name_at(cell.building_level, cell.building_path) if data != null else String(cell.building_id)
		if cell.is_constructing():
			building += " (%s, còn %d lượt)" % ["đang nâng cấp" if cell.building_upgrading else "đang xây", cell.building_turns]
		elif cell.disabled_turns > 0:
			building += " (bỏ hoang vì chiến sự, còn %d lượt)" % cell.disabled_turns
	return "Ô (%d, %d)\nĐịa hình: %s\nSở hữu: %s\nSản lượng mỗi lượt: %s\nCông trình: %s" % [
		cell.coord.x, cell.coord.y, terrain, "Có" if cell.owned else "Không", production, building]


# --- Tutorial (M18a) ----------------------------------------------------------------------------

## Unlocks the achievements this game has reached (M18b) and shows them. Only a real game does it:
## previews turn `autosave` off, which also keeps them away from the player's achievements file.
func _check_achievements() -> void:
	if not autosave or state == null:
		return
	for entry in Achievements.check(state):
		if is_instance_valid(_achievement_toast):
			_achievement_toast.show_unlocked(entry)


func _start_tutorial() -> void:
	var layer := CanvasLayer.new()
	layer.layer = TUTORIAL_LAYER
	add_child(layer)
	var overlay := TutorialOverlay.new()
	overlay.target_rect = _tutorial_target
	overlay.is_busy = _tutorial_busy
	layer.add_child(overlay)
	overlay.setup(state)


# --- Gradual opening (Unlocks, M23d) ---

func _start_unlock_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = TUTORIAL_LAYER
	add_child(layer)
	var overlay := UnlockOverlay.new()
	overlay.target_rect = _tutorial_target
	overlay.is_busy = func() -> bool: return _tutorial_busy() or _tutorial_window_open() or _has_selection()
	overlay.shown.connect(_blink_new_button)
	layer.add_child(overlay)
	overlay.setup(state)


func _on_part_opened(_part: StringName) -> void:
	_apply_unlocks()
	# The next new game starts with everything open, unless the player asks for it again. Previews
	# (autosave off) leave the player's settings alone.
	if autosave and state.unlocks.all_open():
		GameSettings.set_gradual_unlock(false)
	_queue_economy_refresh()


## Hides the buttons of the parts that have not opened yet.
func _apply_unlocks() -> void:
	_refresh_realm_button()
	_people_button.visible = state.unlocks.is_open(Unlocks.PEOPLE)
	_people_button.get_parent().visible = _people_button.visible or KingdomState.reserve_on
	_tab_buttons[3].visible = state.unlocks.is_open(Unlocks.OFFICERS)


## The button `part` brought glows on and off for a few seconds.
func _blink_new_button(part: StringName) -> void:
	var button: Control = null
	match part:
		Unlocks.OFFICERS, Unlocks.GAMES:
			button = _tab_buttons[3]
		Unlocks.DIPLOMACY:
			button = diplomacy_button
		Unlocks.PEOPLE:
			button = _people_button
	if button == null:
		return
	var tween := button.create_tween().set_loops(BLINKS)
	tween.tween_property(button, "modulate", BLINK_COLOR, BLINK_TIME)
	tween.tween_property(button, "modulate", Color.WHITE, BLINK_TIME)


func _tutorial_event(event: StringName) -> void:
	state.tutorial.notify(event, state)


## Where the tutorial points for `id` (Tutorial.STEPS target), on screen; empty while a window
## covers the side panel or the thing is hidden. A button in a side tab that is not open points at
## the tab instead.
func _tutorial_target(id: StringName) -> Rect2:
	match id:
		&"farm_entry":
			# The farm in the build window; with the window shut, its button; while placing, nothing.
			for child in $UI.get_children():
				if child is BuildWindow and not child.is_queued_for_deletion():
					return _button_rect(child, "Nông trại")
			if _selected_building != NO_BUILDING:
				return Rect2()
			id = &"build_button"
	if _tutorial_window_open():
		return Rect2()
	var control: Control = null
	match id:
		&"hand":
			if _has_selection():
				return Rect2()
			control = piece_list if tabs.current_tab == 0 else _tab_buttons[0]
		&"build_button":
			control = build_panel.open_button if tabs.current_tab == 1 else _tab_buttons[1]
		&"recruit_button":
			control = army_panel.open_button if tabs.current_tab == 2 else _tab_buttons[2]
		&"end_turn":
			control = end_turn_button
		Unlocks.DIPLOMACY:
			control = diplomacy_button
		Unlocks.PEOPLE:
			control = _people_button
		Unlocks.GAMES:
			control = _tab_buttons[3]
		Unlocks.EDICTS:
			control = _notices.edict_card()
		Unlocks.OFFICERS, Unlocks.POLICIES:
			return _castle_screen_rect()
		Unlocks.FINDS:
			if not state.finds.marks.is_empty():
				return _cell_screen_rect(state.finds.marks[0].coord)
	if control == null or not control.is_visible_in_tree():
		return Rect2()
	return control.get_global_rect()


## The first visible button under `root` whose text starts with `prefix`.
func _button_rect(root: Node, prefix: String) -> Rect2:
	for node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree() and button.text.begins_with(prefix):
			return button.get_global_rect()
	return Rect2()


func _cell_screen_rect(coord: Vector2i) -> Rect2:
	return board_view.get_global_transform_with_canvas() \
			* Rect2(BoardView.cell_to_local(coord), Vector2.ONE * BoardView.TILE_SIZE)


func _castle_screen_rect() -> Rect2:
	var local := Rect2()
	for cell in state.board.get_all_cells():
		if cell.building_id == BoardData.CASTLE_ID:
			var tile := Rect2(BoardView.cell_to_local(cell.coord), Vector2.ONE * BoardView.TILE_SIZE)
			local = tile if not local.has_area() else local.merge(tile)
	return board_view.get_global_transform_with_canvas() * local if local.has_area() else Rect2()


## Any window or screen over the kingdom: the tutorial hides unless it is one of the windows its
## steps happen in.
func _tutorial_busy() -> bool:
	for child in $UI.get_children():
		if not (child is Control and (child as Control).visible) or child.is_queued_for_deletion():
			continue
		if child is BuildWindow or child is RecruitWindow or child is BuildingWindow or child is WorldMapScreen 				or child is OfficerWindow:
			continue
		if child is ModalWindow or child is BattleScreen or child is BattleReport or child is ExpeditionScreen 				or child is SparScreen or child is MemoryScreen:
			return true
	return false


func _tutorial_window_open() -> bool:
	for child in $UI.get_children():
		if (child is ModalWindow or child is WorldMapScreen) and (child as Control).visible and not child.is_queued_for_deletion():
			return true
	return false


# --- Realm phase (Phân Chia Thiên Hạ, GDD §33, M18f) ----------------------------------------

func _refresh_realm_button() -> void:
	_realm_button.visible = state.realm.active or state.can_start_realm()
	diplomacy_button.visible = not state.realm.active and state.unlocks.is_open(Unlocks.DIPLOMACY)


## The top-bar "Thiên hạ": the realm map, or the start of the phase after a victory where the
## player chose to keep playing.
func _open_realm() -> void:
	_clear_selection()
	if not state.realm.active:
		if state.can_start_realm():
			_start_realm()
		return
	_open_realm_screen()


## Starts the phase (from the victory screen or the top bar) and shows the big announcement.
func _start_realm() -> void:
	if not state.can_start_realm():
		return
	var joined: Array[String] = []
	for clan_id in state.start_realm():
		joined.append(_clan_name(clan_id))
	_refresh_realm_button()
	_refresh_notices()
	_autosave()
	var window := PartitionWindow.new()
	$UI.add_child(window)
	window.open(state, joined)
	window.proceed.connect(_open_realm_screen)


func _open_realm_screen(town: int = Realm.HOME_CAPITAL) -> void:
	if _realm_screen != null:
		return
	ScreenFade.cut()
	_ambience.in_sight = false
	_realm_screen = RealmScreen.new()
	$UI.add_child(_realm_screen)
	_realm_screen.open(state, _realm_seen)
	if town != Realm.HOME_CAPITAL:
		_realm_screen.select_town(town)
	_realm_screen.closed.connect(func() -> void:
		ScreenFade.cut()
		_ambience.in_sight = true
		_realm_screen = null
		_realm_seen = RealmSnapshot.new(state.realm))


## A siege ordered last turn (GDD §34, M18g), fought at the start of this one after the turn's
## raid or expedition by every army ordered against that town: the orders are spent either way,
## then the turn start goes on.
func _play_due_siege(armies: Array) -> void:
	var town_id: int = armies[0].target
	var group: Array = []
	for force: Realm.Force in armies:
		state.realm.cancel_order(force)
		if state.realm.check_siege(force, town_id) == Realm.Result.OK:
			group.append(force)
		else:
			placement_status.text = "Đạo quân %s không thể công thành %s nữa." % [force.general.name,
					state.realm.towns[town_id].name]
	if group.is_empty():
		_continue_turn_start()
		return
	_besiege(group, town_id, _continue_turn_start)


## The armies attack the town together: the battle, its report, then `after` (or the realm map).
func _besiege(group: Array, town_id: int, after: Callable = Callable()) -> void:
	var simulator := state.start_siege(group, town_id)
	if simulator == null:
		if after.is_valid():
			after.call()
		return
	if _realm_screen != null:
		_realm_screen.close()
	var town := state.realm.towns[town_id]
	var nation := state.realm.nations[town.owner]
	_play_big_battle(simulator, BattleRecord.ATTACKER, "Công thành %s!" % town.name, func(record: BattleRecord) -> void:
		var result := state.finish_siege(group, town_id, record)
		_autosave()
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append("%s mất %d lính, trấn còn %d." % [nation.name if Realm.is_outsider(nation.id) else "Quân " + nation.name,
				result.enemy_lost, town.garrison])
		lines.append_array(_realm_lines(result))
		var loot := UiFormat.amounts(result.loot, _resource_types)
		if not loot.is_empty():
			lines.append("Thu được khi chiếm trấn: %s." % loot)
		if result.destroyed != &"":
			_triumph = {"title": "Diệt %s" % nation.name, "line": "Kinh đô %s thất thủ" % town.name}
			lines.append("Kinh đô thất thủ: %s bị diệt! %d trấn còn lại về tay ta." % [nation.name, result.gained.size()])
			for id: int in result.holdouts:
				var holdout: Realm.Town = state.realm.towns[id]
				lines.append("Tàn quân %s giữ trấn %s thành phiến quân (%d lính): phải công thành mới lấy được." % [
						nation.name, holdout.name, holdout.garrison])
		if result.disbanded > 0:
			lines.append("%d đạo quân tan rã, những ai còn sống trở về kinh đô." % result.disbanded)
		var title_text := "Chiếm được %s!" % town.name if result.won else "Công thành thất bại!"
		var who := "Liên quân %d đạo" % result.armies if result.armies > 1 else "Đạo quân %s" % result.general.name
		report.show_battle(title_text, result.won, "%s công thành %s." % [who, town.name],
				record, BattleRecord.ATTACKER, lines)
		report.add_counsel(_battle_counsel(result, &"attack_won", &"attack_lost", {"clan": nation.name}))
		report.closed.connect(func() -> void:
			if after.is_valid():
				after.call()
			else:
				_open_realm_screen(town_id)))


## Our armies intercept an enemy army that announced an attack (GDD §35): the orders are spent
## either way, then the turn start goes on.
func _play_intercept(armies: Array) -> void:
	var army_id: int = armies[0].army
	var enemy := state.realm.army_by_id(army_id)
	var simulator := state.start_intercept(armies, army_id)
	if simulator == null:
		for force: Realm.Force in armies:
			state.realm.cancel_order(force)
		placement_status.text = "Không đánh chặn được: đạo quân địch đã đi nơi khác."
		_continue_turn_start()
		return
	if _realm_screen != null:
		_realm_screen.close()
	var nation := state.realm.nations[enemy.nation]
	var enemy_name := enemy.general.name
	_play_big_battle(simulator, BattleRecord.ATTACKER, "Đánh chặn %s!" % enemy_name, func(record: BattleRecord) -> void:
		var result := state.finish_intercept(armies, army_id, record)
		_autosave()
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append("Quân %s mất %d lính." % [nation.name, result.enemy_lost])
		lines.append_array(_realm_lines(result))
		if result.won:
			lines.append("Đạo quân %s tan rã, trận đánh của họ bị hủy." % enemy_name)
		if result.disbanded > 0:
			lines.append("%d đạo quân tan rã, những ai còn sống trở về kinh đô." % result.disbanded)
		var who := "Liên quân %d đạo" % result.armies if result.armies > 1 else "Đạo quân %s" % result.general.name
		report.show_battle("Đánh chặn thành công!" if result.won else "Đánh chặn thất bại!", result.won,
				"%s đánh chặn đạo quân %s (%s)." % [who, enemy_name, nation.name], record, BattleRecord.ATTACKER, lines)
		report.add_counsel(_battle_counsel(result, &"attack_won", &"attack_lost", {"clan": nation.name}))
		report.closed.connect(_continue_turn_start))


## A nation's armies attack a town of ours (Realm.pending_attacks, GDD §35): a defend-town battle.
func _play_enemy_attack() -> void:
	var entry: Dictionary = state.realm.pending_attacks[0]
	var group := state.realm.attack_armies(entry)
	var simulator := state.start_enemy_attack()
	if simulator == null:
		_continue_turn_start()
		return
	entry = state.realm.pending_attacks[0]
	group = state.realm.attack_armies(entry)
	if _realm_screen != null:
		_realm_screen.close()
	var town := state.realm.towns[entry.town]
	var nation_name := RealmWar.names_of(state.realm, group)
	_play_big_battle(simulator, BattleRecord.DEFENDER, "%s đánh trấn %s!" % [nation_name, town.name], func(record: BattleRecord) -> void:
		var result := state.finish_enemy_attack(record)
		_autosave()
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append("Quân %s mất %d lính." % [nation_name, result.enemy_lost])
		lines.append_array(_realm_lines(result))
		if result.lost_town:
			lines.append("Trấn %s về tay %s." % [town.name, state.realm.nations[result.nation].name])
			if result.retreated_to >= 0 and not state.realm.forces_at(result.retreated_to).is_empty():
				lines.append("Đạo quân lui về %s." % state.realm.towns[result.retreated_to].name)
		report.show_battle("Giữ vững %s!" % town.name if result.won else "Mất trấn %s!" % town.name, result.won,
				"%s kéo quân đánh trấn %s." % [nation_name, town.name], record, BattleRecord.DEFENDER, lines)
		report.add_counsel(_battle_counsel(result, &"invasion_won", &"invasion_lost", {"clan": nation_name}))
		report.closed.connect(_continue_turn_start))


## A captured town rises while an army holds it (end_turn's pending_revolt, M18g).
func _play_revolt() -> void:
	var town: Realm.Town = state.realm.towns[state.realm.pending_revolt.town]
	var simulator := state.start_revolt()
	_play_big_battle(simulator, BattleRecord.DEFENDER, "Trấn %s nổi loạn!" % town.name, func(record: BattleRecord) -> void:
		var result := state.finish_revolt(record)
		_autosave()
		var report := BattleReport.new()
		$UI.add_child(report)
		var lines := report.army_loss_lines(result, state.units)
		lines.append("Quân nổi loạn mất %d lính." % result.enemy_lost)
		lines.append_array(_realm_lines(result))
		if result.lost_town:
			lines.append("Trấn %s về tay %s." % [town.name, state.realm.owner_name(town, state.kingdom_name)])
			if result.retreated_to >= 0 and not state.realm.forces_at(result.retreated_to).is_empty():
				lines.append("Đạo quân lui về %s." % state.realm.towns[result.retreated_to].name)
		report.show_battle("Dẹp yên %s!" % town.name if result.won else "Mất trấn %s!" % town.name, result.won,
				"Dân trấn %s nổi dậy chống lại ta." % town.name, record, BattleRecord.DEFENDER, lines)
		report.add_counsel(_battle_counsel(result, &"invasion_won", &"invasion_lost", {"clan": Realm.REBEL_NAME}))
		report.closed.connect(_continue_turn_start))


## The army's general and any item won, for the realm's battle reports.
func _realm_lines(result: Dictionary) -> Array[String]:
	var general: Dictionary = result.get("general", {})
	general["title"] = "Tướng"
	var merged := result.duplicate()
	merged["general"] = general
	merged["allies"] = {}
	merged["helpers"] = {}
	var lines := _ally_lines(merged)
	if result.has("enemy_general"):
		lines.append_array(_enemy_officer_lines({"enemy_officers": {"general": result.enemy_general}}))
	var spoils: Dictionary = result.get("spoils", {})
	if not spoils.is_empty():
		lines.append("Chiến lợi phẩm từ Man tộc: %s." % UiFormat.amounts(spoils, _resource_types))
	lines.append_array(result.get("seal_news", []))
	return lines

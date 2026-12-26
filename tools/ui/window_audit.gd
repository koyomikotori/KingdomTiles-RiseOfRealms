extends SceneTree
## Opens every window of the game, presses each of its buttons (and turns its spin boxes and option
## lists) and reports any whose frame, action row or other buttons moved or changed size by it.
##
## Run: godot --headless --path . -s res://tools/ui/window_audit.gd -- <save.json> [part of a case's name] [k/n] [stock]
## `k/n` runs a part of the cases, so several can run at once.
## `stock`: how much of every resource the kingdom holds (3000); a huge one shows what big numbers break.
## Lines: "OVERFLOW case: text" (a label or button wider than its place), "MOVED case | button: what". Pressing changes only a copy of the game in memory.

const FRAMES := 5
const PRESSES := 45
const TOLERANCE := 1.5

var _save := {}
var _stock := 3000
var _terrains: Dictionary[StringName, TerrainData]
var _shapes: Dictionary
var _buildings: Dictionary[StringName, BuildingData]
var _units: Array[UnitData]
var _types: Array[ResourceTypeData]
var _host: Control
var _cases: Dictionary[String, Callable] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_save = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var only := args[1] if args.size() > 1 else ""
	var part := args[2].split("/") if args.size() > 2 else PackedStringArray(["1", "1"])
	if args.size() > 3:
		_stock = int(args[3])
	root.size = Vector2i(1280, 720)
	_terrains = TerrainLibrary.load_all()
	_shapes = PieceShapeLibrary.load_all()
	_buildings = BuildingData.load_all()
	_units = UnitData.load_all()
	_types = ResourceTypeData.load_all()
	# Nothing of the player's is written: settings, achievements and saves go to files of its own.
	GameSettings.use_file("user://window_audit.cfg")
	AchievementStore.use_file("user://window_audit_achievements.cfg")
	_host = Control.new()
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_host)
	_fill_cases()
	var index := 0
	for title in _cases:
		index += 1
		if (only != "" and not title.contains(only)) or index % int(part[1]) != int(part[0]) - 1:
			continue
		await _audit(title)
	quit()


func _state(realm: bool) -> KingdomState:
	var game: Dictionary = _save.game.duplicate(true)
	var state := KingdomState.new(BoardData.from_save(game.board), PieceHand.new(PieceGenerator.new(_shapes, _terrains, 1)),
			_terrains, _buildings, _units, 1)
	state.load_save(game)
	for type in _types:
		state.stockpile.add({type.resource_id: _stock} as Dictionary[StringName, int])
	state.unlocks.open_all()
	if state.prison.captives.is_empty():
		for stars in [3, 5]:
			state.prison.capture(state.generals.generate(stars), Prison.CLAN, state.diplomacy.clans.keys()[2], state.turn)
	if realm and not state.realm.active:
		for clan_id in state.diplomacy.clans:
			state.wars.fronts[clan_id].annexed = true
			state.diplomacy.clans[clan_id].annexed = true
		state.victory.check(state)
		state.start_realm()
		for general in state.generals.generals.slice(0, 2):
			var squads: Array[Army.Squad] = []
			squads.assign(state.army.corps_of(general))
			state.realm.form(state, general, squads)
	return state


## A clan still standing, at war or not.
func _clan(state: KingdomState, war: bool) -> StringName:
	var id: StringName = state.diplomacy.clans.keys()[3]
	state.wars.fronts[id].annexed = false
	state.diplomacy.clans[id].annexed = false
	if war:
		state.wars.fronts[id].at_war = true
		state.wars.fronts[id].strength = 80
	return id


func _show(window: Control, args: Array) -> Control:
	_host.add_child(window)
	window.callv("open", args)
	return window


func _fill_cases() -> void:
	# The menu and a new kingdom.
	_cases["new_game"] = func() -> Control: return _show(NewGameWindow.new(), [])
	_cases["ruler"] = func() -> Control: return _show(RulerWindow.new(), [0, "Chúa công", Color.BLUE])
	_cases["settings"] = func() -> Control: return _show(SettingsWindow.new(), [])
	_cases["how_to_play"] = func() -> Control: return _show(HowToPlayWindow.new(), [])
	_cases["about"] = func() -> Control: return _show(AboutWindow.new(), [])
	_cases["achievements"] = func() -> Control: return _show(AchievementWindow.new(), [])
	_cases["load"] = func() -> Control: return _show(SaveSlotWindow.new(), [SaveSlotWindow.Mode.LOAD, SaveSystem.new("user://window_audit")])
	_cases["save"] = func() -> Control: return _show(SaveSlotWindow.new(), [SaveSlotWindow.Mode.SAVE, SaveSystem.new("user://window_audit"), _state(false)])
	# The kingdom.
	var plain := {"corps": CorpsWindow, "recruit": RecruitWindow, "build": BuildWindow, "people": PeopleWindow, "stats": StatsWindow,
			"market": BlackMarketWindow, "forge_merge": ForgeMergeWindow}
	for title: String in plain:
		_cases[title] = func() -> Control:
			var state := _state(false)
			if title == "market":
				state.black_market.open_now(state) if state.black_market.has_method("open_now") else null
			return _show(plain[title].new(), [state])
	var seen: Array[StringName] = []
	var sample := _state(false)
	for cell in sample.board.get_all_cells():
		if cell.building_id == &"" or seen.has(cell.building_id) or cell.coord != cell.building_origin:
			continue
		seen.append(cell.building_id)
		var origin := cell.coord
		_cases["building_" + cell.building_id] = func() -> Control: return _show(BuildingWindow.new(), [_state(false), origin])
		if cell.building_id == BoardData.CASTLE_ID:
			for tab in ["Nâng cấp", "Chiêu hiền", BuildingWindow.POLICY_TAB, BuildingWindow.PRISON_TAB]:
				_cases["castle_" + tab] = func() -> Control: return _show(BuildingWindow.new(), [_state(false), origin, tab])
		if cell.building_id == Research.ACADEMY_ID:
			_cases["academy_research"] = func() -> Control: return _show(BuildingWindow.new(), [_state(false), origin, BuildingWindow.RESEARCH_TAB])
		if cell.building_id == &"forge":
			_cases["forge_tab"] = func() -> Control: return _show(BuildingWindow.new(), [_state(false), origin, BuildingWindow.FORGE_TAB])
	for i in 2:
		_cases["officer_general_%d" % i] = func() -> Control:
			var state := _state(false)
			return _show(OfficerWindow.new(), [state, state.generals.generals[i * 3]])
	_cases["officer_advisor"] = func() -> Control:
		var state := _state(false)
		return _show(OfficerWindow.new(), [state, state.advisors.advisors[0]])
	for id: StringName in [&"farming", &"works"]:
		_cases["policy_" + id] = func() -> Control: return _show(PolicyWindow.new(), [_state(false), id])
	_cases["expedition"] = func() -> Control:
		var state := _state(false)
		state.uprising.cells.assign([Vector2i(3, 3)])
		var window: Control = _show(ExpeditionWindow.new(), [state])
		(window.find_children("*", "TabContainer", true, false)[0] as TabContainer).current_tab = 1
		return window
	_cases["dungeon"] = func() -> Control:
		var mark := MapFinds.Mark.new()
		mark.kind = MapFinds.DUNGEON
		mark.turns_left = 4
		return _show(DungeonWindow.new(), [_state(false), mark])
	for festival: StringName in [Festivals.TET, Festivals.MOON]:
		_cases["festival_" + festival] = func() -> Control:
			var state := _state(false)
			state.festivals.pending = festival
			return _show(FestivalWindow.new(), [state])
	for event_id: StringName in EventData.load_all():
		_cases["event_" + event_id] = func() -> Control:
			var state := _state(false)
			var clan := _clan(state, false)
			var entry := {"event_id": event_id, "clan_id": clan}
			var event: EventData = state.events.events[event_id]
			if event.officer_request != &"":
				entry["officer"] = state.generals.generals[0].name
			if event.choices.any(func(choice: EventChoiceData) -> bool: return not choice.cost_share.is_empty()):
				entry["costs"] = state.events._fixed_costs(state, event)
			state.events.pending = [entry] as Array[Dictionary]
			return _show(EventWindow.new(), [state, state.rng])
	# Diplomacy.
	var dialogs := {"agreement": AgreementDialog, "alliance": AllianceDialog, "attack": AttackDialog, "declare_war": DeclareWarDialog,
			"gift": GiftDialog, "pact": PactDialog, "passage": PassageDialog, "peace": PeaceDialog, "trade": TradeDialog, "tribute": TributeDialog}
	for title: String in dialogs:
		_cases["clan_" + title] = func() -> Control:
			var state := _state(false)
			return _show(dialogs[title].new(), [state, _types, _clan(state, title in ["attack", "peace", "tribute"])])
	_cases["leader"] = func() -> Control:
		var state := _state(false)
		return _show(LeaderWindow.new(), [state, _clan(state, false), true])
	# The realm.
	_cases["army_dialog"] = func() -> Control: return _show(ArmyDialog.new(), [_state(true)])
	_cases["army_dialog_edit"] = func() -> Control:
		var state := _state(true)
		return _show(ArmyDialog.new(), [state, state.realm.forces[0]])
	_cases["army_detail"] = func() -> Control:
		var state := _state(true)
		return _show(ArmyDetailWindow.new(), [state, state.realm.forces[0]])
	for mode: int in EnvoyDialog.Mode.values():
		_cases["envoy_%d" % mode] = func() -> Control:
			var state := _state(true)
			return _show(EnvoyDialog.new(), [state, state.realm.nations.values()[0], mode])
	_cases["crown"] = func() -> Control:
		var state := _state(true)
		return _show(CrownDialog.new(), [state, state.realm.nations.values()[0]])
	_cases["discord"] = func() -> Control:
		var state := _state(true)
		return _show(DiscordDialog.new(), [state, state.realm.nations.values()[0]])
	_cases["tournament"] = func() -> Control:
		var state := _state(true)
		state.realm.events.tournament = Tournament.new()
		state.realm.events.tournament.gather(state.realm, state.realm.events.rng)
		return _show(TournamentWindow.new(), [state])
	_cases["disaster"] = func() -> Control:
		var state := _state(true)
		state.realm.events.strike_region(state.realm, RealmEvents.FLOOD, 0)
		return _show_event(state)
	_cases["succession"] = func() -> Control:
		var state := _state(true)
		state.realm.events.king_dies(state.realm, state, state.realm.nations.values()[1])
		return _show_event(state)
	_cases["horde"] = func() -> Control:
		var state := _state(true)
		state.realm.events.hordes.ride_in(state.realm, state, 3)
		return _show(HordeWindow.new(), [state])
	_cases["trait"] = func() -> Control:
		var state := _state(false)
		return _show(TraitWindow.new(), [state, state.army.squads[0]])
	_cases["game_menu"] = func() -> Control: return _show(GameMenuWindow.new(), [_state(false), SaveSystem.new("user://window_audit"), _host])
	_cases["call_to_arms"] = func() -> Control:
		var state := _state(false)
		var ids: Array = state.diplomacy.clans.keys()
		state.clan_wars.pending_call = {"ally": ids[3], "enemy": ids[4]}
		return _show(CallToArmsWindow.new(), [state])
	_cases["partition"] = func() -> Control: return _show(PartitionWindow.new(), [_state(true), ["Thanh Y Môn"] as Array[String]])
	_cases["submission"] = func() -> Control:
		var state := _state(true)
		state.realm.pending_submission = state.realm.nations.keys()[0]
		return _show(SubmissionWindow.new(), [state])
	for kind: StringName in VassalCouncil.KINDS:
		_cases["council_" + kind] = func() -> Control:
			var state := _state(true)
			var realm := state.realm
			var king := realm.nation_in(1)
			var second := realm.nation_in(3)
			for nation: Realm.Nation in [king, second]:
				realm.submit(state, nation)
			# Made by hand: make() needs a quarrel, a suspect or a war to be there.
			realm.council.petitions.append({"kind": kind, "nation": king.id, "officer": state.generals.generate(3),
					"other": realm.nation_in(5).id if kind == VassalCouncil.CAMPAIGN else second.id})
			realm.council.petitions.append(realm.council.make(realm, state, second, VassalCouncil.GIFT))
			return _show(CouncilWindow.new(), [state])


	_fill_notices()


## The windows that are only read and closed.
func _fill_notices() -> void:
	var ends := {"victory": Victory.Path.CONQUEST, "emperor": Victory.Path.EMPEROR, "defeat": Victory.NO_PATH}
	for title: String in ends:
		_cases["end_" + title] = func() -> Control:
			var state := _state(title == "emperor")
			state.victory.lost = title == "defeat"
			return _show(EndGameWindow.new(), [state, ends[title], SaveSystem.new("user://window_audit"), _host])
	_cases["reminder"] = func() -> Control:
		var items: Array[Dictionary] = EndTurnReminder.items(_state(false))
		return _show(EndTurnReminderWindow.new(), [items])
	_cases["reminder_long"] = func() -> Control:
		var items: Array[Dictionary] = []
		for i in 9:
			items.append({"text": "Tướng Nguyễn Thị Hoàng Phương còn 12 điểm chưa dùng, 1234567 lính dự bị"})
		return _show(EndTurnReminderWindow.new(), [items])
	for rows: int in [1, 8]:
		_cases["news_%d" % rows] = func() -> Control:
			var state := _state(false)
			var news: Array[Dictionary] = []
			for i in rows:
				news.append({"title": "Gia tộc bị thôn tính", "lines": ["Thương Hội Kim Hải đã thôn tính Điền Trang Thanh Lâm, giáp đất ta; quân họ nay mạnh 1234 lính." ]})
			return _show(ImportantReportWindow.new(), [news, Counsel.lines(&"news_war", state.counselor, Counsel.context(state))])
	_cases["confirm"] = func() -> Control:
		var state := _state(false)
		var cost: Dictionary[StringName, int] = {}
		for type in _types:
			cost[type.resource_id] = _stock
		return _show(ConfirmWindow.new(), ["Nâng cấp thành chính", "Nâng thành chính lên cấp 7?",
				func(view: RequirementView) -> void: view.costs(cost, state.stockpile, "Chi phí"), "Nâng cấp", false])
	_cases["counsel"] = func() -> Control:
		var state := _state(false)
		return _show(CounselWindow.new(), ["Khởi nghiệp", Counsel.lines(&"game_start", state.counselor, Counsel.context(state))])
	for deadly: bool in [true, false]:
		_cases["duel_%s" % deadly] = func() -> Control:
			var state := _state(false)
			return _show(DuelWindow.new(), [state.generals.generals[0], state.generals.generate(6), deadly])
	_cases["hostage"] = func() -> Control:
		var state := _state(false)
		var amounts: Dictionary[StringName, int] = {}
		for type in _types:
			amounts[type.resource_id] = _stock
		var clan := _clan(state, false)
		state.clan_officers.ensure(clan, state.wars, state.difficulty)
		state.hostages.offer = {"clan": clan, "amounts": amounts, "kind": &"general"}
		return _show(HostageOfferWindow.new(), [state])
	_cases["leader_refuses"] = func() -> Control:
		var state := _state(false)
		return _show(LeaderWindow.new(), [state, _clan(state, false), false])
	_cases["bout_won"] = func() -> Control: return _bout(true)
	_cases["bout_lost"] = func() -> Control: return _bout(false)
	_cases["crowned"] = func() -> Control:
		var state := _state(true)
		var nation: Realm.Nation = state.realm.nations.values()[1]
		var goods: Dictionary[StringName, int] = {&"food": _stock, &"wood": _stock, &"stone": _stock}
		state.realm.events.crowned = {"nation": nation.id, "winner": RealmEvents.PRINCE, "king": state.generals.generate(5), "backed": RealmEvents.PRINCE,
				"right": true, "vassal": false, "goods": goods}
		state.realm.events.pending.append(RealmEvents.CROWNED)
		return _show_event(state)
	for won_it: bool in [false, true]:
		_cases["seal_%s" % won_it] = func() -> Control:
			var state := _state(true)
			state.realm.events.seal.town = 7
			state.realm.events.seal.holder = state.realm.nations.keys()[1]
			state.realm.events.seal.won = won_it
			state.realm.events.pending.append(RealmEvents.SEAL_WON if won_it else RealmEvents.SEAL)
			return _show_event(state)
	_cases["freed"] = func() -> Control:
		var state := _state(true)
		state.realm.events.hordes.taken_from[7] = state.realm.nations.keys()[1]
		state.realm.events.hordes.note_freed(state.realm, 7)
		return _show_event(state)


func _bout(won: bool) -> Control:
	var state := _state(false)
	var bout := FestivalBout.new(state.generals.generals[0], 5)
	bout.over = true
	bout.won = won
	if won:
		bout.prize = {"item": state.equipment.create_random(Item.Rarity.EPIC)}
	var window := FestivalWindow.new()
	_host.add_child(window)
	window.open_result(bout)
	return window


func _show_event(state: KingdomState) -> Control:
	if state.realm.events.pending.is_empty():
		return null
	return _show(RealmEventWindow.new(), [state])


# --- Measuring ----------------------------------------------------------------------------

func _wait() -> void:
	for i in FRAMES:
		await process_frame


## Opened, and past its opening move.
func _open(title: String, tab: int = 0) -> ModalWindow:
	var window: ModalWindow = await _cases[title].call()
	if window == null:
		return null
	await create_timer(WindowPop.TIME + 0.05).timeout
	await _wait()
	if tab > 0:
		_tabs(window).current_tab = tab
		await _wait()
	return window


func _tabs(window: ModalWindow) -> TabContainer:
	var found := window.find_children("*", "TabContainer", true, false)
	return found[0] if not found.is_empty() else null


func _things(window: ModalWindow) -> Array[Control]:
	var result: Array[Control] = []
	for kind in ["BaseButton", "SpinBox"]:
		for control: Control in window.find_children("*", kind, true, false):
			if control.is_visible_in_tree():
				result.append(control)
	return result


func _measure(window: ModalWindow) -> Dictionary:
	var panel := window._frame_panel
	var rects: Array[Rect2] = []
	var names: Array[String] = []
	for control in _things(window):
		rects.append(control.get_global_rect())
		names.append(_name(control))
	return {"acts": window._actions.size.y > 1.0, "names": names, "panel": Rect2(panel.position, panel.size), "actions": window._actions.get_global_rect().position.y, "rects": rects,
			"scale": panel.scale.x}


func _name(control: Control) -> String:
	var text := (control as Button).text if control is Button else control.get_class()
	if text == "":
		for label: Label in control.find_children("*", "Label", true, false):
			text += label.text + " "
	return "%s “%s”" % [control.get_class(), text.strip_edges().replace("\\n", " ").left(40)]


func _audit(title: String) -> void:
	var window := await _open(title)
	var tabs := _tabs(window) if window != null else null
	var count := tabs.get_tab_count() if tabs != null and not title.contains("_tab") and not title.begins_with("castle_") else 1
	if window != null:
		window.queue_free()
		await process_frame
	for tab in count:
		await _audit_tab(title, tab)


func _audit_tab(title: String, tab: int) -> void:
	var window := await _open(title, tab)
	if window == null:
		print("SKIP %s" % title)
		return
	var opened_as := title
	if tab > 0:
		title += "#%d" % tab
	var first := _measure(window)
	print("CASE %s %s scale=%.2f" % [title, first.panel, first.scale])
	if window._frame_scroll.get_v_scroll_bar().visible and window._frame_body.size.y > window._frame_scroll.size.y + 1.0:
		print("SCROLLS %s: %s in %s" % [title, window._frame_body.size.y, window._frame_scroll.size.y])
	_check_overflow(title, window, window._frame_panel)
	var index := 0
	var presses := 0
	while presses < PRESSES:
		if not is_instance_valid(window) or window.is_queued_for_deletion():
			window = await _open(opened_as, tab)
		var things := _things(window)
		if index >= things.size():
			break
		var thing := things[index]
		index += 1
		if thing is Button and (thing.disabled or thing.get_parent() == window._actions and thing == window._close_button):
			continue
		presses += 1
		var before := _measure(window)
		var called := _name(thing)
		if thing is SpinBox:
			(thing as SpinBox).value += 25
		elif thing is OptionButton:
			var option := thing as OptionButton
			var next := (option.selected + 1) % maxi(1, option.item_count)
			option.select(next)
			option.item_selected.emit(next)
		elif thing.toggle_mode:
			thing.button_pressed = not thing.button_pressed
			thing.pressed.emit()
		else:
			thing.pressed.emit()
		await _wait()
		# Windows opened on top (a confirmation) are closed again.
		var opened := false
		for other: ModalWindow in _host.find_children("*", "ModalWindow", true, false):
			if other != window and is_instance_valid(other) and not other.is_queued_for_deletion():
				opened = true
				other.queue_free()
		await process_frame
		if opened or not is_instance_valid(window) or window.is_queued_for_deletion():
			continue
		_compare(title, called, before, _measure(window))
	if is_instance_valid(window):
		window.queue_free()
	await process_frame


func _compare(title: String, called: String, before: Dictionary, after: Dictionary) -> void:
	var what: Array[String] = []
	var a: Rect2 = before.panel
	var b: Rect2 = after.panel
	if absf(a.size.x - b.size.x) > TOLERANCE or absf(a.size.y - b.size.y) > TOLERANCE:
		what.append("size %s -> %s" % [a.size, b.size])
	if a.position.distance_to(b.position) > TOLERANCE:
		what.append("place %s -> %s" % [a.position, b.position])
	if before.acts and absf(before.actions - after.actions) > TOLERANCE:
		what.append("actions %+.0f" % (after.actions - before.actions))
	if before.rects.size() == after.rects.size():
		var moved := 0
		var shifts: Array[String] = []
		for i in before.rects.size():
			if (before.rects[i] as Rect2).position.distance_to(after.rects[i].position) > TOLERANCE \
					or (before.rects[i] as Rect2).size.distance_to(after.rects[i].size) > TOLERANCE:
				moved += 1
				shifts.append("%s %s" % [before.names[i], (after.rects[i].position - before.rects[i].position).round()])
		if moved > 0:
			what.append("%d/%d buttons moved: %s" % [moved, before.rects.size(), ", ".join(shifts.slice(0, 5))])
	else:
		var gone: Array[String] = []
		for i in before.names.size():
			var named: String = before.names[i]
			var at: int = after.names.find(named)
			if at >= 0 and before.names.count(named) == 1 and after.names.count(named) == 1 \
					and (before.rects[i] as Rect2).position.distance_to(after.rects[at].position) > TOLERANCE:
				gone.append("%s %s" % [named, (after.rects[at].position - before.rects[i].position).round()])
		if not gone.is_empty():
			what.append("%d -> %d buttons, moved: %s" % [before.rects.size(), after.rects.size(), ", ".join(gone.slice(0, 4))])
	if not what.is_empty():
		print("MOVED %s | %s: %s" % [title, called, "; ".join(what)])


## Labels and buttons that stick out sideways of the scrolling area or panel they are in, and panels
## off the screen. "CUT": a one-line text that does not fit its label or button.
func _check_overflow(title: String, from: Node, panel: Control) -> void:
	var screen := root.get_visible_rect()
	if not screen.grow(TOLERANCE).encloses(panel.get_global_rect()):
		print("OVERFLOW %s: the panel %s leaves the screen" % [title, panel.get_global_rect()])
	for kind in ["Label", "BaseButton", "SpinBox", "TextureRect"]:
		for control: Control in from.find_children("*", kind, true, false):
			if not control.is_visible_in_tree():
				continue
			var place := panel.get_global_rect()
			var above := control.get_parent()
			while above != null and above != panel:
				if above is ScrollContainer and (above as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
					place = (above as Control).get_global_rect()
					break
				above = above.get_parent()
			var rect := control.get_global_rect()
			if rect.position.x < place.position.x - TOLERANCE or rect.end.x > place.end.x + TOLERANCE:
				print("OVERFLOW %s: %s %.0f..%.0f in %.0f..%.0f" % [title,
						_name(control) if control is not Label else "Label “%s”" % (control as Label).text.left(50),
						rect.position.x, rect.end.x, place.position.x, place.end.x])
			if (control is Label or control is Button) and control.clip_text:
				var room := rect.size.x - (control.get_theme_stylebox("normal").get_minimum_size().x if control is Button else 0.0)
				if control.get_theme_font("font").get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
						control.get_theme_font_size("font_size")).x > room + TOLERANCE:
					print("CUT %s: “%s” in %.0f" % [title, control.text, room])

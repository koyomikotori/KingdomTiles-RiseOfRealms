extends "res://tools/ui/window_audit.gd"
## Measures the full screens: the kingdom with its bars and side tabs, the panel beside both maps and
## the battle. Each part prints every size it saw; a screen whose map or panel changed its width
## says "MOVED", and texts wider than their place say "OVERFLOW" (window_audit.gd).
##
## Run: godot --headless --path . -s res://tools/ui/screen_audit.gd -- <save.json> kingdom|clans|realm|battle [k/n] [stock]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_save = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	_stock = int(args[3]) if args.size() > 3 else 3000
	root.size = Vector2i(1280, 720)
	_terrains = TerrainLibrary.load_all()
	_shapes = PieceShapeLibrary.load_all()
	_buildings = BuildingData.load_all()
	_units = UnitData.load_all()
	_types = ResourceTypeData.load_all()
	GameSettings.use_file("user://window_audit.cfg")
	AchievementStore.use_file("user://window_audit_achievements.cfg")
	_host = Control.new()
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_host)
	match args[1]:
		"kingdom": await _kingdom()
		"clans": await _clans()
		"realm": await _realm()
		"battle": await _battle()
	quit()


## Prints when `parts` (name -> Control) are not where they were at `first` (name -> Rect2).
func _hold_still(title: String, parts: Dictionary, first: Dictionary) -> void:
	for part: String in parts:
		var rect := (parts[part] as Control).get_global_rect()
		if not first.has(part):
			first[part] = rect
			print("CASE %s: %s %s" % [title, part, rect])
		# A column inside a scrolling panel may be longer, never wider.
		elif absf(rect.position.x - first[part].position.x) > 0.5 or absf(rect.size.x - first[part].size.x) > 0.5 \
				or part != "column" and not rect.is_equal_approx(first[part]):
			print("MOVED %s: %s %s -> %s" % [title, part, first[part], rect])


func _kingdom() -> void:
	GameLaunch._pending_game = _save.game.duplicate(true)
	var scene: Node = load("res://scenes/kingdom/kingdom.tscn").instantiate()
	scene.autosave = false
	root.add_child(scene)
	await create_timer(0.8).timeout
	var state: KingdomState = scene.state
	var first := {}
	var parts := {"side panel": scene.side_panel, "notices": scene._notices, "end turn": scene.end_turn_button}
	for amount: int in [0, 88, 9999, 99999, 987654, 12345678]:
		for type in _types:
			state.stockpile._amounts[type.resource_id] = amount
		scene._refresh_economy()
		await create_timer(0.5).timeout
		for tab in scene.tabs.get_tab_count():
			scene.tabs.current_tab = tab
			await _wait()
			_hold_still("kingdom stock %d tab %d" % [amount, tab], parts, first)
			_check_overflow("kingdom stock %d tab %d" % [amount, tab], scene.side_panel, scene.side_panel)
			_check_overflow("kingdom stock %d" % amount, scene.top_bar, scene.top_bar)
			_check_overflow("kingdom stock %d" % amount, scene._notices, scene._notices)
			if scene.top_bar.get_global_rect().end.x > scene.side_panel.global_position.x + TOLERANCE:
				print("OVERFLOW kingdom stock %d: the top bar runs under the side panel" % amount)


func _clans() -> void:
	var state := _state(false)
	for id: StringName in state.diplomacy.clans:
		state.wars.fronts[id].annexed = false
		state.diplomacy.clans[id].annexed = false
	var screen := WorldMapScreen.new()
	_host.add_child(screen)
	screen.open(state, _types)
	await _wait()
	var parts := {"map": screen._map, "panel": screen._panel.get_parent().get_parent().get_parent(), "column": screen._panel}
	var first := {}
	var ids: Array = state.diplomacy.clans.keys()
	for i in ids.size():
		var clan: Diplomacy.ClanState = state.diplomacy.clans[ids[i]]
		# Every kind of standing, with as much as a clan can have at once.
		match i % 4:
			1: state.wars.fronts[ids[i]].at_war = true
			2:
				clan.alliance_turns = 18
				clan.tribute_peace = 9
			3: clan.pact_turns = 9
		screen.select_clan(ids[i])
		await _wait()
		_hold_still("clan " + ids[i], parts, first)
		_check_overflow("clan " + ids[i], screen._panel, parts.panel)
		screen._panel._on_relation_toggle_pressed()
		await _wait()
		_hold_still("clan %s details" % ids[i], parts, first)
		_check_overflow("clan %s details" % ids[i], screen._panel, parts.panel)


func _realm() -> void:
	var state := _state(true)
	var realm := state.realm
	for i in 3:
		realm.submit(state, realm.nations.values()[i])
	for town_id in [6, 7, 11]:
		realm.towns[town_id].owner = Realm.PLAYER
	var screen := RealmScreen.new()
	_host.add_child(screen)
	screen.open(state, null)
	await _wait()
	var parts := {"map": screen._map, "panel": screen._scroll.get_parent(), "column": screen._panel}
	var first := {}
	screen._force = null
	for town in RealmMap.TOWN_COUNT:
		screen._force = null
		screen._siege_target = -1
		screen._town = town
		screen._refresh()
		await _wait()
		_hold_still("town %d" % town, parts, first)
		_check_overflow("town %d" % town, screen._panel, parts.panel)
	for i in realm.forces.size():
		realm.forces[i].order = [Realm.SIEGE, Realm.HOME][i % 2]
		realm.forces[i].target = 9
	for force in realm.forces:
		screen._select_force(force)
		await _wait()
		_hold_still("army %s" % force.general.name, parts, first)
		_check_overflow("army %s" % force.general.name, screen._panel, parts.panel)
		for town in RealmMap.TOWN_COUNT:
			screen._force = force
			screen._on_town_clicked(town)
			if screen._siege_target < 0:
				continue
			await _wait()
			_hold_still("army %s to %d" % [force.general.name, town], parts, first)
			_check_overflow("army %s to %d" % [force.general.name, town], screen._panel, parts.panel)


func _battle() -> void:
	var state := _state(false)
	var clan := _clan(state, true)
	state.wars.fronts[clan].strength = 1200
	var simulator := state.create_attack(clan, 1200)
	var screen := BattleScreen.new()
	_host.add_child(screen)
	screen.start(simulator, BattleRecord.ATTACKER, "Tấn công Thương Hội Kim Hải cùng đồng minh Điền Trang Thanh Lâm!", true)
	await _wait()
	var bars := {"left": screen._info_panels[0].get_parent().get_parent(), "field": screen._view, "right": screen._info_panels[1].get_parent().get_parent(),
			"controls": screen._pause_button.get_parent()}
	for button: Button in [screen._pause_button, screen._flank_button, screen._skill_button, screen._skip_button, screen._retreat_button] + screen._order_buttons:
		bars[_name(button)] = button
	var first := {}
	_hold_still("battle formation", bars, first)
	_check_overflow("battle formation", screen, screen)
	screen._end_formation()
	screen._on_retreat()
	await _wait()
	_hold_still("battle retreat asked", bars, first)
	_check_overflow("battle retreat asked", screen, screen)
	screen._order_swap(0)
	screen._order_flank()
	screen._order_skill()
	for situation: StringName in BattleDecision.SITUATIONS:
		screen._show_decision(situation)
		await _wait()
		_hold_still("battle " + situation, bars, first)
		_check_overflow("battle " + situation, screen, screen)
		screen._close_decision()
	for step in 12:
		await create_timer(0.8).timeout
		_hold_still("battle step %d" % step, bars, first)
		_check_overflow("battle step %d" % step, screen, screen)
	screen._on_skip()
	await create_timer(0.6).timeout
	_hold_still("battle over", bars, first)
	_check_overflow("battle over", screen, screen)
	screen.queue_free()
	var report := BattleReport.new()
	_host.add_child(report)
	var loot: Dictionary[StringName, int] = {}
	for type in _types:
		loot[type.resource_id] = _stock
	var lines: Array[String] = ["Chiến lợi phẩm: %s." % UiFormat.amounts(loot, _types)]
	report.show_battle("Chiến thắng!", true, "Vương quốc tấn công Thương Hội Kim Hải.", simulator.record, BattleRecord.ATTACKER, lines)
	await create_timer(0.4).timeout
	_check_overflow("battle report", report, report.get_child(1))

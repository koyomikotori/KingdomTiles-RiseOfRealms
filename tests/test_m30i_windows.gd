extends "res://tests/test_suite.gd"
## M30i windows that stand still (GDD §56i): the held frame and the room kept for lines that come later.
## Tests run outside the scene tree, so windows are not opened here: tools/ui/window_audit.gd does that with real frames.


func _state() -> KingdomState:
	var hand := PieceHand.new(PieceGenerator.new(PieceShapeLibrary.load_all(), TerrainLibrary.load_all(), 1))
	var state := KingdomState.new(BoardData.create_starting_board(12), hand, TerrainLibrary.load_all(),
			BuildingData.load_all(), UnitData.load_all(), 1)
	state.start()
	return state


func test_an_open_window_never_shrinks() -> void:
	var window := ModalWindow.new()
	var panel := Control.new()
	panel.size = Vector2(500, 400)
	window._hold(panel)
	check_eq(panel.custom_minimum_size, Vector2.ZERO, "Not before it has opened")
	window._holding = true
	window._hold(panel)
	var held := panel.custom_minimum_size
	check(held.x >= 500.0 and held.y >= 400.0, "Holds its size")
	panel.size = Vector2(300, 200)
	window._hold(panel)
	check_eq(panel.custom_minimum_size, held, "A shorter page changes nothing")
	panel.free()
	window.free()


func test_the_tax_buttons_keep_their_place() -> void:
	var state := _state()
	var window := PeopleWindow.new()
	window._state = state
	window._box = VBoxContainer.new()
	var rows: Array[int] = []
	for tax in Population.TAX_NAMES.size():
		state.population.set_tax(tax)
		window._refresh()
		rows.append(window._box.find_children("*", "GridContainer", false, false)[0].get_child_count())
	check_eq(rows.min(), rows.max(), "As many rows under every tax")
	window._box.free()
	window.free()


func test_a_leader_is_there_where_they_answer() -> void:
	for script: GDScript in [AllianceDialog, DeclareWarDialog, PactDialog, PeaceDialog, GiftDialog, AttackDialog]:
		var dialog: DiplomacyDialog = script.new()
		var answers := script.source_code.contains("leader_says(") if script.has_source_code() else dialog._leader_answers()
		check_eq(dialog._leader_answers(), answers, "The leader's place is kept: %s" % script.get_global_name())
		dialog.free()


## Costs and stocks keep a short text however rich the kingdom is.
func test_big_amounts_are_short() -> void:
	var types := ResourceTypeData.load_all()
	var amounts: Dictionary[StringName, int] = {&"food": 1234567, &"wood": 88}
	check_eq(UiFormat.amounts(amounts, types), "1,2tr Lương thực, 88 Gỗ", "Shortened")
	check_eq(UiFormat.amounts(amounts, types, true), "+1,2tr Lương thực, +88 Gỗ", "With signs")
	var stockpile := Stockpile.new()
	stockpile.add(amounts)
	var view := RequirementView.new()
	view.stock(stockpile, "Kho")
	var row := view.get_child(0)
	check_eq(row.get_child_count(), types.size() + 1, "Every resource has its place, held or not")
	check_eq((row.get_child(1).get_child(1) as Label).text, "1,2tr", "The number is short")
	check((row.get_child(1) as Control).tooltip_text.contains("1234567"), "The tooltip is exact")
	view.free()


func test_order_buttons_keep_their_width() -> void:
	var button := Button.new()
	button.text = "Rút lui"
	BattleScreen._hold_width(button, [BattleScreen.RETREAT_TEXT, BattleScreen.RETREAT_AGAIN_TEXT] as Array[String])
	var width := button.get_combined_minimum_size().x
	check_eq(button.text, "Rút lui", "Its text is back")
	button.text = BattleScreen.RETREAT_AGAIN_TEXT
	check_eq(button.get_combined_minimum_size().x, width, "Asking again never widens it")
	button.free()

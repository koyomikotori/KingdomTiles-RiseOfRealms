class_name ResearchPage
extends VBoxContainer
## The Học quán's Nghiên cứu tab (GDD §56b, M30a): the tree from left to right, a row per branch and a
## picture card per technique, joined by lines that light up as they are learned. A card asks to study it.

const GAP := 18
const LINE := 4.0

var _state: KingdomState
## Windows open over this one, and it shows the results.
var _host: ModalWindow
var _tree: VBoxContainer
var _cards: Dictionary[StringName, PictureCard] = {}


func setup(state: KingdomState, host: ModalWindow) -> void:
	_state = state
	_host = host
	state.research.changed.connect(refresh)


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_tree = VBoxContainer.new()
	_tree.add_theme_constant_override("separation", 4)
	_tree.draw.connect(_draw_lines)
	add_child(_tree)
	for branch in Research.BRANCHES.size():
		var head := Label.new()
		head.text = Research.BRANCHES[branch]
		head.add_theme_font_size_override("font_size", 15)
		head.add_theme_color_override("font_color", UiPalette.ACCENT)
		_tree.add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", GAP)
		_tree.add_child(row)
		for tier in Research.TIERS:
			var id := Research.at(branch, tier)
			_cards[id] = _card(id)
			row.add_child(_cards[id])
		row.add_child(Control.new())  # room for the scroll bar


func _card(id: StringName) -> PictureCard:
	var research := _state.research
	var card := PictureCard.new()
	var missing := research.missing(id)
	var too_low := _state.castle_level < Research.castle_level_for(id)
	if research.has(id):
		card.setup(GameArt.tech(id), Research.LIST[id].name, PictureCard.State.ACTIVE)
		card.line(Research.LIST[id].text, UiPalette.GOOD, 12)
	elif research.current == id:
		var whole := Research.turns_for(_state, id)
		card.setup(GameArt.tech(id), Research.LIST[id].name, PictureCard.State.BUSY, 0, 0,
				1.0 - research.turns_left / float(maxi(whole, research.turns_left)))
		card.line(Research.LIST[id].text, UiPalette.TEXT, 12)
		card.line("Còn %d lượt" % research.turns_left, UiPalette.ACCENT, 12)
	elif not missing.is_empty() or too_low:
		card.setup(GameArt.tech(id), Research.LIST[id].name, PictureCard.State.LOCKED)
		card.line(Research.LIST[id].text, UiPalette.MUTED, 12)
		# The one before it in the row is plain to see: only the others are named.
		var needs: Array[String] = []
		for need in missing:
			if Research.LIST[need].branch != Research.LIST[id].branch:
				needs.append(Research.LIST[need].name)
		if too_low:
			needs.append("thành cấp %d" % Research.castle_level_for(id))
		if not needs.is_empty():
			card.line("Cần %s" % ", ".join(needs), UiPalette.WARNING, 12)
	else:
		card.setup(GameArt.tech(id), Research.LIST[id].name, PictureCard.State.PLAIN)
		card.line(Research.LIST[id].text, UiPalette.TEXT, 12)
		if research.current == &"":
			card.pressed.connect(_ask.bind(id))
	return card


func _draw_lines() -> void:
	for id in _cards:
		var tier: int = Research.LIST[id].tier
		if tier == 0:
			continue
		var before := _cards[Research.at(Research.LIST[id].branch, tier - 1)]
		var after := _cards[id]
		var y := after.get_parent_control().position.y + PictureCard.EDGE + 30.0
		var from := before.position.x + before.size.x
		var known := _state.research.has(Research.at(Research.LIST[id].branch, tier - 1))
		_tree.draw_rect(Rect2(from, y - LINE * 0.5 - 1.0, after.position.x - from, LINE + 2.0), PictureCard.BORDER)
		_tree.draw_rect(Rect2(from, y - LINE * 0.5, after.position.x - from, LINE),
				PictureCard.GOLD if known else PictureCard.PAPER_LOCKED)


func _ask(id: StringName) -> void:
	ConfirmWindow.ask(_host, "Nghiên cứu", "Nghiên cứu %s?" % Research.LIST[id].name, func(view: RequirementView) -> void:
			view.line(&"gain", Research.LIST[id].text, UiPalette.GOOD)
			view.costs(Research.cost(id), _state.stockpile, "Chi phí:")
			view.line(&"time", "Xong sau %d lượt" % Research.turns_for(_state, id)), "Nghiên cứu", func() -> void:
		var started := _state.research.start(_state, id)
		if started == Research.Result.OK:
			_host.set_status("Bắt đầu nghiên cứu %s, xong sau %d lượt." % [Research.LIST[id].name, _state.research.turns_left])
			Sfx.play(&"build")
		elif started == Research.Result.CANNOT_AFFORD:
			_host.set_status("Không đủ tài nguyên.", false))

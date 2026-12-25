class_name PolicyPage
extends VBoxContainer
## The castle's Quốc sách tab (GDD §56a, M30a): the slots, then a row of three picture cards per group.
## A card opens the policy's own window (PolicyWindow), where it is enacted or repealed.

var _state: KingdomState
## Windows open over this one.
var _host: Control


func setup(state: KingdomState, host: Control) -> void:
	_state = state
	_host = host
	add_theme_constant_override("separation", 8)
	state.policies.changed.connect(refresh)


func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var policies := _state.policies
	var slots := Policies.slots(_state)
	var count := Label.new()
	count.text = "Ô Quốc sách: %d/%d" % [policies.active.size(), slots] if slots > 0 \
			else "Ô Quốc sách đầu tiên mở khi thăng %s." % Renown.RANK_NAMES[1]
	count.add_theme_font_size_override("font_size", 16)
	add_child(count)
	for group in Policies.GROUPS.size():
		var head := RequirementView.new()
		head.header(Policies.GROUPS[group])
		add_child(head)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		add_child(row)
		for id in Policies.LIST:
			if Policies.LIST[id].group == group:
				row.add_child(_card(id))
		row.add_child(Control.new())  # room for the scroll bar
	_level.call_deferred()


## Every card as tall as the tallest, so the three rows look alike whatever is enacted (M30h).
func _level() -> void:
	var cards := find_children("*", "PictureCard", true, false)
	var tallest := 0.0
	for card: PictureCard in cards:
		card.least_height = 0.0
		tallest = maxf(tallest, card.custom_minimum_size.y)
	for card: PictureCard in cards:
		card.least_height = tallest


func _card(id: StringName) -> PictureCard:
	var policies := _state.policies
	var card := PictureCard.new()
	var on := policies.active.has(id)
	var stage := policies.stage(id)
	var locked := not on and policies.free_slots(_state) == 0
	card.setup(GameArt.policy(id), Policies.LIST[id].name,
			PictureCard.State.ACTIVE if on else PictureCard.State.LOCKED if locked else PictureCard.State.PLAIN,
			stage + 1 if on else 0, Policies.LAST_STAGE + 1, policies.progress(id, _state.turn) if on else -1.0)
	for text in Policies.gain_lines(id, stage):
		card.line(text, UiPalette.GOOD if not locked else UiPalette.MUTED)
	card.pressed.connect(func() -> void:
		var window := PolicyWindow.new()
		_host.add_child(window)
		window.open(_state, id))
	return card

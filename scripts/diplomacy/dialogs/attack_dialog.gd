class_name AttackDialog
extends DiplomacyDialog
## Attacking a clan at war (GDD §9.6): both sides' forces (with allies and the clan's friends)
## and the stakes, then the player confirms and the kingdom scene runs the battle. With generals,
## the player picks the corps that go (GDD §50a, M24a): the first general picked leads, the
## others are deputies; the garrison may go too.

## The player confirmed; the kingdom scene closes the map and plays the battle. `party`:
## KingdomState.start_attack's (empty = the whole army).
signal attack_confirmed(clan_id: StringName, party: Array)

## Picked generals in order, and null for the garrison.
var _party: Array = []
var _party_box: HFlowContainer
var _forces: Label
var _preview: Label
var _attack_button: Button


func _title() -> String:
	return "Tấn công %s" % clan_data().display_name


func _build(content: VBoxContainer) -> void:
	if not state.generals.generals.is_empty():
		content.add_child(_label("Đem quân:", 15))
		_party_box = HFlowContainer.new()
		_party_box.add_theme_constant_override("h_separation", 6)
		_party_box.add_theme_constant_override("v_separation", 6)
		content.add_child(_party_box)
		# To start with: every ready general (the commander first) and the garrison.
		var ready := state.generals.generals.filter(func(g: General) -> bool: return state.general_free(g))
		ready.sort_custom(func(a: General, b: General) -> bool: return a == state.generals.commander and b != a)
		_party.assign(ready)
		_party.append(null)
	_forces = _label("", 15)
	content.add_child(_forces)
	var joined := state.wars.joined_ally(clan_id)
	if joined != &"":
		content.add_child(_label("Đang đánh giúp đồng minh %s: họ đầu hàng thì đất về tay %s, ta chỉ lấy chiến lợi phẩm." % [
				_clan_name(joined), _clan_name(joined)], 13))
	_preview = _label("", 15)
	content.add_child(_preview)


func _build_actions() -> void:
	_attack_button = add_action("Tấn công!", _on_attack_pressed, true)


func _refresh() -> void:
	var alliances := state.alliances
	var front := state.wars.fronts[clan_id]
	var soldiers := state.army.count_soldiers()
	var squads := state.army.count_squads()
	if _party_box != null:
		_fill_party()
		soldiers = 0
		squads = 0
		for member in _party:
			for squad in _members_squads(member):
				soldiers += squad.soldiers
				squads += 1
	var lines: Array[String] = ["Phe bạn: %d lính (%d đơn vị)" % [soldiers, squads]]
	for ally in alliances.helping_allies(clan_id):
		lines.append("  + Đồng minh %s: %d lính" % [_clan_name(ally), alliances.help_size(ally, clan_id)])
	lines.append("Phe %s: %d lính" % [clan_data().display_name, front.strength])
	for friend in alliances.helping_friends(clan_id):
		lines.append("  + %s (bạn của họ): %d lính" % [_clan_name(friend), alliances.help_size(friend)])
	_forces.text = "\n".join(lines)
	var has_army := state.army.count_squads() > 0 if _party_box == null else state.party_ready(_party)
	var result := state.wars.check_attack(clan_id, has_army)
	_attack_button.disabled = result != Wars.AttackResult.OK
	var ok_text := "Toàn bộ quân của bạn sẽ ra trận." if _party_box == null else "Quân không đi ở nhà giữ thành."
	set_preview(_preview, ok_text if result == Wars.AttackResult.OK else Wars.describe_attack(result),
			result == Wars.AttackResult.OK)


## The squads a member of the party brings: a general's corps at home, or the garrison.
func _members_squads(member: General) -> Array[Army.Squad]:
	if member == null:
		return state.army.garrison()
	return state.army.corps_of(member).filter(func(s: Army.Squad) -> bool: return not s.away)


func _fill_party() -> void:
	for child in _party_box.get_children():
		_party_box.remove_child(child)
		child.queue_free()
	var leaders := KingdomState.party_generals(_party)
	for general in state.generals.generals:
		var text := "%s %s · %d đơn vị" % [general.name, general.star_text(), _members_squads(general).size()]
		if not leaders.is_empty() and leaders[0] == general:
			text = "♛ " + text + " (chủ tướng)"
		elif leaders.has(general):
			text += " (phó tướng)"
		var button := _toggle(text, _party.has(general), _flip.bind(general))
		button.disabled = not state.general_free(general)
		if button.disabled:
			button.tooltip_text = general.away_text() if general.away else "Bị thương, còn %d lượt" % general.wounded_turns \
					if general.wounded_turns > 0 else "Lượt này đã ra trận"
			if general.is_ready():
				button.text += " (đã ra trận)"
		_party_box.add_child(button)
	_party_box.add_child(_toggle("Quân trấn thủ · %d đơn vị" % state.army.garrison().size(), _party.has(null),
			_flip.bind(null)))


func _toggle(text: String, on: bool, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = ("✓ " if on else "") + text
	button.toggle_mode = true
	button.button_pressed = on
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 36)
	button.pressed.connect(pressed)
	return button


func _flip(member: General) -> void:
	if _party.has(member):
		_party.erase(member)
	elif member == null:
		_party.append(null)
	else:
		# Generals keep the order they were picked in, ahead of the garrison.
		var at := _party.find(null)
		_party.insert(at if at >= 0 else _party.size(), member)
	_refresh()


func _on_attack_pressed() -> void:
	attack_confirmed.emit(clan_id, _party.duplicate() if _party_box != null else [])
	close()

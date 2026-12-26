class_name DeclareWarDialog
extends DiplomacyDialog
## Declaring war (GDD §9.6, §9.7): every consequence listed before the player confirms.

var _consequences: Label
var _preview: Label
var _declare_button: Button
## M19b: fight beside the ally already at war with them (the only way when they are not next to us).
var _join_button: Button


func _title() -> String:
	return "Tuyên chiến với %s" % clan_data().display_name


func _leader_answers() -> bool:
	return true


func _build(content: VBoxContainer) -> void:
	_consequences = _label("", 14)
	content.add_child(_consequences)
	_preview = _label("", 15)
	content.add_child(_preview)


func _build_actions() -> void:
	_declare_button = add_action("Tuyên chiến!", _on_declare_pressed.bind(false), true)
	_join_button = add_action("Tham chiến", _on_declare_pressed.bind(true), true)


func _refresh() -> void:
	var result := state.wars.check_declare(clan_id)
	var ally := state.wars.joinable_ally(clan_id)
	_declare_button.disabled = result != Wars.DeclareResult.OK
	_declare_button.visible = state.wars.is_neighbor(clan_id) or ally == &""
	_join_button.visible = ally != &"" and result == Wars.DeclareResult.OK
	_consequences.visible = result == Wars.DeclareResult.OK
	if result != Wars.DeclareResult.OK:
		set_preview(_preview, Wars.describe_declare(result), false)
		return
	set_preview(_preview, "Không thể rút lại. Hòa lại phải qua nghị hòa.", false)
	var lines := consequence_lines(state, clan_id)
	if ally != &"":
		_join_button.text = "Tham chiến cùng %s" % _clan_name(ally)
		lines.append("Tham chiến cùng đồng minh %s (đang đánh họ): không cần giáp ranh, %s gửi %d%% quân vào mỗi trận; họ thua thì đất về tay %s, ta lấy chiến lợi phẩm." % [
				_clan_name(ally), _clan_name(ally), roundi(Alliances.JOINT_HELP_SHARE * 100), _clan_name(ally)])
		if _declare_button.visible:
			lines.append("Tuyên chiến riêng: họ thua thì đất về tay ta.")
	_consequences.text = "\n".join(lines)


## What declaring war on `clan_id` costs, for the player to read first. `passage`: the ally that
## opens its land for it (M19b), which does not mind.
static func consequence_lines(state: KingdomState, clan_id: StringName, passage: StringName = &"") -> Array[String]:
	var clan := state.diplomacy.clans[clan_id]
	var lines: Array[String] = ["Hậu quả:",
			"  • Quan hệ với %s xuống Thù địch (tối đa %d)." % [clan.data.display_name, Wars.DECLARE_RELATION]]
	# M27a: our hostages there die.
	for entry in state.hostages.held_by(clan_id):
		lines.append("  • CẢNH BÁO: %s đang làm con tin ở đây và sẽ bị giết!" % entry.officer.name)
	if clan.agreement != null:
		lines.append("  • Hợp đồng giao thương với họ bị hủy (mất +%d)." % Diplomacy.AGREEMENT_BASE_BONUS)
	if clan.has_pact():
		lines.append("  • Phá hiệp định bất tương xâm (mất +%d; mọi gia tộc khác mất thêm %d)." % [Diplomacy.PACT_BASE_BONUS,
				absi(Wars.BREAK_PACT_PENALTY)])
	if clan.is_allied():
		lines.append("  • Phản bội liên minh (mất +%d)." % Diplomacy.ALLIANCE_BASE_BONUS)
	# 23 clans are too many to list: the friends by name, everyone else in one line.
	lines.append("  • Các gia tộc khác:")
	var others_penalty := 0
	var common_enemy := state.diplomacy.enemy_in_clan_war(clan_id)
	for other in state.diplomacy.clans:
		if other == clan_id or other == passage or state.diplomacy.clans[other].is_gone():
			continue
		var other_name := state.diplomacy.clans[other].data.display_name
		if other == common_enemy:
			lines.append("      %s (đang đánh họ, kẻ thù chung): quan hệ +%d" % [other_name,
					ClanWars.COMMON_ENEMY_RELATION])
		elif clan.data.friends.has(other):
			lines.append("      %s (bạn của họ): quan hệ %d" % [other_name, state.wars.declare_penalty(clan_id, other)])
		else:
			others_penalty = state.wars.declare_penalty(clan_id, other)
	if others_penalty != 0:
		lines.append("      Mọi gia tộc còn lại: quan hệ %d" % others_penalty)
	if state.wars.is_neighbor(clan_id):
		lines.append("  • Họ có thể kéo quân xâm lược bạn; bạn có thể đem quân tấn công họ mỗi lượt một lần.")
	else:
		lines.append("  • Họ ở xa nên không xâm lược được bạn; bạn có thể đem quân tấn công họ mỗi lượt một lần.")
	return lines


func _on_declare_pressed(join: bool) -> void:
	var result := state.wars.declare_war(clan_id, join)
	set_status(Wars.describe_declare(result), false)
	if result == Wars.DeclareResult.OK:
		leader_says(&"we_declare")

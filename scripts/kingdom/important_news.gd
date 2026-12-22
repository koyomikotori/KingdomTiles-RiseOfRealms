class_name ImportantNews
extends RefCounted
## The start-of-turn news that cannot wait in the notice column (GDD §15, M14g): wars declared,
## the commander or the military advisor hurt in the turn's battle, deserters,
## allies leaving, the castle in danger. Shown in ImportantReportWindow after the turn's battle
## and before the events. Pure: built from the state, the end_turn() report and the result of the
## turn's raid or invasion (empty when there was none).

## Which news the counselors talk about first (M16i).
const COUNSEL_ORDER: Array[StringName] = [&"news_castle_danger", &"news_war", &"news_officer",
		&"news_uprising", &"news_ally_left", &"news_deserted"]


## [{"title", "lines": Array[String], "topic": Counsel topic, "context"}]; empty when nothing
## important happened.
static func build(state: KingdomState, report: Dictionary, battle: Dictionary = {}) -> Array[Dictionary]:
	var clans := state.diplomacy.clans
	var result: Array[Dictionary] = []
	var declared: Array[String] = []
	for clan_id: StringName in report.get("war_declared", []):
		declared.append("%s đã tuyên chiến với vương quốc!" % clans[clan_id].data.display_name)
		# M26b: their leader's words.
		var words := state.clan_leaders.line(state, clan_id, &"they_declare")
		if not words.is_empty():
			declared.append("%s: “%s”" % [state.clan_leaders.title_of(state, clan_id), words])
	_add(result, "Bị tuyên chiến", declared, &"news_war",
			{"clan": clans[report.war_declared[0]].data.display_name} if not declared.is_empty() else {})


	# M27a: hostages.
	var hostage_news: Dictionary = report.get("hostages", {})
	var hostage_lines: Array[String] = []
	for line: Dictionary in hostage_news.get("killed", []):
		hostage_lines.append("Ta khai chiến với %s: con tin %s đã bị giết!" % [_name_of(state, line.clan), line.name])
	for line: Dictionary in hostage_news.get("returned", []):
		hostage_lines.append("%s không còn nữa: con tin %s đã trở về." % [_name_of(state, line.clan), line.name])
	for line: Dictionary in hostage_news.get("freed", []):
		hostage_lines.append("%s không còn nữa: %s được tự do nhưng không còn chỗ, đón về ở ngục trong thành." % [
				_name_of(state, line.clan), line.name])
	_add(result, "Con tin", hostage_lines, &"news_officer")

	var broke: Array = report.get("realm", {}).get("broke_away", [])
	var broke_lines: Array[String] = []
	for name in broke:
		broke_lines.append("Chư hầu %s ly khai và tuyên chiến với ta!" % name)
	_add(result, "Chư hầu ly khai", broke_lines, &"news_war", {"clan": broke[0]} if not broke.is_empty() else {})

	# An army announced an attack on our capital: losing it loses the game (GDD §40).
	var capital_lines: Array[String] = []
	var attacker := ""
	for threat in report.get("realm", {}).get("threats", []):
		var army := state.realm.army_by_id(int(threat.army))
		if int(threat.town) == Realm.HOME_CAPITAL and army != null and attacker.is_empty():
			attacker = state.realm.nations[army.nation].name
			capital_lines.append("%s sắp đánh kinh đô %s! Mất kinh đô là mất cả thiên hạ: gọi các đạo quân về giữ thành." % [
					attacker, state.realm.towns[Realm.HOME_CAPITAL].name])
	_add(result, "Kinh đô bị đe dọa", capital_lines, &"news_war", {"clan": attacker})

	var officers: Array[String] = []
	var general: Dictionary = battle.get("general", {})
	match general.get("fate", &"none"):
		&"dead":
			officers.append("Tổng tướng %s đã tử trận, mất luôn trang bị đang đeo!" % general.name)
		&"wounded":
			officers.append("Tổng tướng %s bị thương, nghỉ %d lượt." % [general.name, general.get("turns", Generals.WOUND_TURNS)])
	var advisor: Dictionary = battle.get("advisor", {})
	if advisor.get("fate", &"none") == &"wounded":
		officers.append("Mưu sĩ %s bị thương, nghỉ %d lượt." % [advisor.name, Advisors.WOUND_TURNS])
	_add(result, "Tướng sĩ", officers, &"news_officer")

	var deserted: Array[String] = []
	var gone: Dictionary = report.get("deserted", {})
	for unit_id: StringName in gone:
		deserted.append("%d %s bỏ đi vì thiếu lương thực." % [gone[unit_id], state.units[unit_id].display_name])
	_add(result, "Lính đào ngũ", deserted, &"news_deserted")

	# M19a: a neighbor or an ally swallowed by another clan.
	var absorbed: Array[String] = []
	for entry: Dictionary in report.get("clan_wars", {}).get("absorbed", []):
		if entry.get("allied", false) or entry.get("neighbor", false):
			absorbed.append("%s%s đã bị %s thôn tính! Lãnh thổ %s lớn thêm, quân lực mạnh hơn." % [
					"Đồng minh " if entry.get("allied", false) else "", clans[entry.loser].data.display_name,
					clans[entry.winner].data.display_name, clans[entry.winner].data.display_name])
	_add(result, "Gia tộc bị thôn tính", absorbed)

	var allies: Array[String] = []
	for entry: Dictionary in report.get("treaties", []):
		if entry.event == &"alliance_broken":
			allies.append("%s rời bỏ liên minh vì quan hệ đi xuống." % clans[entry.clan_id].data.display_name)
	_add(result, "Đồng minh rời bỏ", allies, &"news_ally_left")

	var expedition: Dictionary = report.get("expedition", {})
	var expedition_lines: Array[String] = []
	if report.get("dungeon_poured", false):
		expedition_lines.append("Cướp từ hầm ngục tràn ra, đông gấp đôi đạo tặc thường! Vùng loạn giờ rộng %d ô đất. Bấm vào vùng đỏ để thảo phạt." %
				state.uprising.cells.size())
	elif report.get("uprising", &"") == &"started":
		expedition_lines.append("Đạo tặc nổi loạn chiếm %d ô đất của vương quốc: công trình ở đó ngừng hoạt động. Bấm vào vùng đỏ để thảo phạt." %
				state.uprising.cells.size())
	match expedition.get("general_fate", &"none"):
		&"dead":
			expedition_lines.append("Tướng dẫn đội thảo phạt đã tử trận!")
		&"wounded":
			expedition_lines.append("Tướng dẫn đội thảo phạt bị thương, nghỉ %d lượt." % Generals.WOUND_TURNS)
	_add(result, "Nổi loạn", expedition_lines, &"news_uprising")

	if report.get("castle_in_danger", false):
		_add(result, "Thành chính nguy hiểm", ["Chỉ còn %d ô đất ngoài thành: mất hết là thua!" %
				state.board.count_land_outside_castle()] as Array[String], &"news_castle_danger")
	return result


## The counselors speak about the worst of the news (M16i): [topic, context] or [&"", {}].
static func counsel_topic(news: Array[Dictionary]) -> Array:
	for topic: StringName in COUNSEL_ORDER:
		for entry in news:
			if entry.get("topic", &"") == topic:
				return [topic, entry.get("context", {})]
	return [&"", {}]


static func _name_of(state: KingdomState, clan_id: StringName) -> String:
	return state.diplomacy.clans[clan_id].data.display_name if state.diplomacy.clans.has(clan_id) else "Gia tộc"


static func _add(result: Array[Dictionary], title: String, lines: Array[String], topic: StringName = &"",
		context: Dictionary = {}) -> void:
	if not lines.is_empty():
		result.append({"title": title, "lines": lines, "topic": topic, "context": context})

class_name Notices
extends RefCounted
## What the notice column shows (GDD §15, M14b): what is going on in the kingdom right now and
## what happened at the start of this turn, in three sections of items. Each item has a title
## and detail lines the player can fold away. Resources collected are left out on purpose.
## Pure: built from the state and the last end_turn() report (empty after loading a game).

const SECTIONS: Array[StringName] = [&"realm", &"buildings", &"diplomacy", &"clan_wars", &"army"]
const SECTION_TITLES: Dictionary[StringName, String] = {
	&"realm": "Thiên hạ",
	&"buildings": "Công trình",
	&"diplomacy": "Ngoại giao",
	&"clan_wars": "Chiến sự các gia tộc",
	&"army": "Quân đội & tướng sĩ",
}


## [{"id", "title", "items": [{"id", "title", "lines": Array[String], "warning": bool}]}]; empty
## items and sections are left out. Item ids are unique within their section.
static func build(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for section_id in SECTIONS:
		if section_id in [&"diplomacy", &"clan_wars"] and not state.unlocks.is_open(Unlocks.DIPLOMACY):
			continue
		var items: Array[Dictionary] = []
		match section_id:
			&"realm":
				items = _realm_items(state, report)
			&"buildings":
				items = _building_items(state, report)
			&"diplomacy":
				items = _diplomacy_items(state, report)
			&"clan_wars":
				items = _clan_war_items(state, report)
			&"army":
				items = _army_items(state, report)
		items = items.filter(func(item: Dictionary) -> bool: return not item.lines.is_empty())
		if not items.is_empty():
			result.append({"id": section_id, "title": SECTION_TITLES[section_id], "items": items})
	return result


## "section/item": the key the folded items are remembered by (GameSettings).
static func key(section_id: StringName, item_id: StringName) -> String:
	return "%s/%s" % [section_id, item_id]


static func _item(id: StringName, title: String, lines: Array[String], warning: bool = false) -> Dictionary:
	return {"id": id, "title": "%s (%d)" % [title, lines.size()] if lines.size() > 1 else title, "lines": lines,
			"warning": warning}


## The realm phase (M18f): what happens this turn start (battles to fight, revolts, enemy attacks)
## and what happened at the end of the last turn (marches, the nations' wars, announced attacks).
## Was the status line under the pieces, which grew past the panel late in the game.
static func _realm_items(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var realm := state.realm
	if realm == null or not realm.active:
		return []
	var realm_report: Dictionary = report.get("realm", {})
	var danger: Array[String] = []
	var marched: Array[String] = []
	var news: Array[String] = []
	var threats: Array[String] = []
	for revolt in realm_report.get("revolted", []):
		var lost: Realm.Town = realm.towns[revolt.town]
		danger.append("Trấn %s nổi loạn, về tay %s." % [lost.name, realm.owner_name(lost, state.kingdom_name)])
	if not realm.pending_revolt.is_empty():
		danger.append("Trấn %s nổi loạn: quân trấn giữ phải dẹp loạn." % realm.towns[realm.pending_revolt.town].name)
	for entry in realm_report.get("attacks", []):
		var group := realm.attack_armies(entry)
		if not group.is_empty():
			danger.append("Quân %s đánh trấn %s của ta." % [RealmWar.names_of(realm, group), realm.towns[entry.town].name])
	var sieges := realm.due_siege_groups(state.turn)
	if not sieges.is_empty():
		danger.append("%d trận công thành sắp diễn ra." % sieges.size())
	for march in realm_report.get("marched", []):
		marched.append(march_line(realm, march))
	for line in realm_report.get("news", []):
		news.append(line)
	for threat in realm_report.get("threats", []):
		var army := realm.army_by_id(threat.army)
		if army != null:
			threats.append("Đạo quân %s (%s) chuẩn bị đánh trấn %s (lượt sau)." % [army.general.name,
					realm.nations[army.nation].name, realm.towns[threat.town].name])
	return [_item(&"realm_danger", "Chiến sự", danger, true), _item(&"realm_threats", "Địch sắp đánh", threats, true),
			_item(&"realm_marched", "Hành quân", marched), _item(&"realm_news", "Tin các nước", news)]


static func _building_items(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var building: Array[String] = []
	if state.castle_turns > 0:
		building.append("Thành chính lên cấp %d: còn %d lượt" % [state.castle_level + 1, state.castle_turns])
	for origin in state.board.get_construction_origins():
		var cell := state.board.get_cell(origin)
		var data: BuildingData = state.buildings.get(cell.building_id)
		var building_name := data.name_at(cell.building_level, cell.building_path) if data != null else String(cell.building_id)
		if cell.building_upgrading:
			building.append("%s lên cấp %d: còn %d lượt" % [building_name, cell.building_level + 1, cell.building_turns])
		else:
			building.append("%s: còn %d lượt" % [building_name, cell.building_turns])
	var finished: Array[String] = []
	for entry: Dictionary in report.get("completed", []):
		finished.append("%s %s" % [entry.name, "lên cấp %d" % entry.level if entry.upgrade else "đã xây xong"])
	var studied: StringName = report.get("studied", &"")
	if studied != &"":
		finished.append("Nghiên cứu xong %s" % Research.LIST[studied].name)
	if state.research.current != &"":
		building.append("Nghiên cứu %s: còn %d lượt" % [Research.LIST[state.research.current].name,
				state.research.turns_left])
	var forge: Array[String] = []
	for forged: Item in report.get("forged", []):
		forge.append("Vừa rèn xong %s (%s)" % [forged.display_name, forged.rarity_text()])
	for job in state.equipment.forge_jobs:
		forge.append("Đang %s: còn %d lượt" % ["ghép đồ" if job.has("items") else "rèn", job.turns])
	# Put out of work by a war event (M16b): turns left, and those back at work this turn.
	var idle: Array[String] = []
	for cell in state.board.get_all_cells():
		if cell.disabled_turns > 0 and cell.has_building() and cell.coord == cell.building_origin:
			var data: BuildingData = state.buildings.get(cell.building_id)
			idle.append("%s bỏ hoang: còn %d lượt" % [data.name_at(cell.building_level, cell.building_path) if data != null else String(cell.building_id),
					cell.disabled_turns])
	for origin: Vector2i in report.get("back_to_work", []):
		var data: BuildingData = state.buildings.get(state.board.get_cell(origin).building_id)
		if data != null:
			idle.append("%s hoạt động trở lại" % data.name_at(state.board.get_building_level(origin), state.board.get_building_path(origin)))
	var unpaid: Array[String] = []
	if not state.buildings_supplied:
		unpaid.append("Không đủ phí duy trì: công trình ngưng tác dụng, Nông trại và Bến cá còn một nửa")
	elif state.buildings_worn:
		unpaid.append("Thiếu vật liệu tu bổ: công trình từ cấp %d chỉ còn nửa tác dụng" % BuildingData.MATERIAL_FROM)
	return [_item(&"constructing", "Đang thực hiện", building), _item(&"completed", "Vừa hoàn thành", finished),
			_item(&"forge", "Xưởng rèn", forge), _item(&"idle", "Bỏ hoang vì chiến sự", idle, true),
			_item(&"upkeep", "Thiếu phí duy trì", unpaid, true)]


static func _diplomacy_items(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var clans := state.diplomacy.clans
	var wars: Array[String] = []
	var truces: Array[String] = []
	var allies: Array[String] = []
	for clan_id in _sorted(clans.keys()):
		var front := state.wars.fronts[clan_id]
		var clan_name := clans[clan_id].data.display_name
		if state.wars.is_gone(clan_id):
			continue
		if front.at_war:
			wars.append("%s: quân %d/%d" % [clan_name, front.strength, front.max_strength])
		elif front.truce_turns > 0:
			truces.append("%s: còn %d lượt" % [clan_name, front.truce_turns])
		if clans[clan_id].is_allied():
			allies.append("%s: còn %d lượt" % [clan_name, clans[clan_id].alliance_turns])
	var declared: Array[String] = []
	for clan_id: StringName in report.get("war_declared", []):
		declared.append("%s đã tuyên chiến với vương quốc!" % clans[clan_id].data.display_name)
	var trade: Array[String] = []
	for agreement in state.diplomacy.agreements:
		trade.append("%s: đưa %d %s, nhận %d %s, còn %d lượt" % [clans[agreement.clan_id].data.display_name,
				agreement.give_amount, _resource_name(state, agreement.give_id), agreement.get_amount,
				_resource_name(state, agreement.get_id), agreement.turns_left])
	for entry: Dictionary in report.get("agreements", []):
		var agreement: Diplomacy.Agreement = entry.agreement
		var clan_name: String = clans[agreement.clan_id].data.display_name
		match entry.event:
			&"missed":
				trade.append("Không đủ hàng để giao cho %s (quan hệ −%d)" % [clan_name, Diplomacy.AGREEMENT_MISSED_PENALTY])
			&"cancelled":
				trade.append("%s đã hủy hợp đồng vì quan hệ thù địch" % clan_name)
		if entry.get("completed", false):
			trade.append("Hợp đồng với %s đã hoàn thành" % clan_name)
	var treaty_news: Array[String] = []
	for entry: Dictionary in report.get("treaties", []):
		var clan_name: String = clans[entry.clan_id].data.display_name
		if entry.event == &"alliance_broken":
			treaty_news.append("%s rời bỏ liên minh vì quan hệ đi xuống" % clan_name)
		elif entry.event == &"pact_expired":
			treaty_news.append("Hiệp định bất tương xâm với %s đã hết hạn" % clan_name)
		else:
			treaty_news.append("Liên minh với %s đã hết hạn" % clan_name)
	return [_item(&"declared", "Vừa bị tuyên chiến", declared, true), _item(&"wars", "Đang chiến tranh", wars, true),
			_item(&"truces", "Đình chiến", truces), _item(&"trade", "Hợp đồng giao thương", trade),
			_item(&"allies", "Đang liên minh", allies), _item(&"treaty_news", "Liên minh thay đổi", treaty_news)]


## M19a (GDD §42): wars between the clans that started, ended or swallowed a clan last turn, and
## the wars still going.
static func _clan_war_items(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var clans := state.diplomacy.clans
	var news: Dictionary = report.get("clan_wars", {})
	var happened: Array[String] = []
	for pair: Array in news.get("declared", []):
		happened.append("%s khởi binh đánh %s." % [clans[pair[0]].data.display_name, clans[pair[1]].data.display_name])
	for pair: Array in news.get("truces", []):
		happened.append("%s và %s đình chiến." % [clans[pair[0]].data.display_name, clans[pair[1]].data.display_name])
	for clan_id: StringName in news.get("joint_ended", []):
		happened.append("Đồng minh đình chiến, ta cũng lui quân khỏi %s." % clans[clan_id].data.display_name)
	for clan_id: StringName in report.get("lost_paths", []):
		happened.append("Đồng minh mở đường không còn: quân ta không tới được %s nữa." % clans[clan_id].data.display_name)
	var feuds: Array[String] = []
	for entry in state.clan_wars.visible_feuds():
		feuds.append("%s ghét đồng minh %s vì thân với ta (%d, đến %d thì đánh)" % [clans[entry.hater].data.display_name,
				clans[entry.ally].data.display_name, entry.value, ClanWars.FEUD_WAR])
	var absorbed: Array[String] = []
	for entry: Dictionary in news.get("absorbed", []):
		absorbed.append("%s đã thôn tính %s." % [clans[entry.winner].data.display_name, clans[entry.loser].data.display_name])
	var going: Array[String] = []
	for war in state.clan_wars.wars:
		going.append("%s đánh %s (%d lượt): %d so với %d" % [clans[war.attacker].data.display_name,
				clans[war.defender].data.display_name, war.turns, state.wars.fronts[war.attacker].strength,
				state.wars.fronts[war.defender].strength])
	return [_item(&"absorbed", "Gia tộc bị thôn tính", absorbed, true), _item(&"news", "Tin chiến sự", happened),
			_item(&"feuds", "Đồng minh bị ghét lây", feuds, true), _item(&"going", "Đang giao chiến", going)]


static func _army_items(state: KingdomState, report: Dictionary) -> Array[Dictionary]:
	var replenished: Array[String] = []
	var added: Dictionary = report.get("replenished", {})
	for unit_id: StringName in added:
		replenished.append("+%d %s" % [added[unit_id], state.units[unit_id].display_name])
	var deserted: Array[String] = []
	var gone: Dictionary = report.get("deserted", {})
	for unit_id: StringName in gone:
		deserted.append("%d %s bỏ đi vì thiếu lương thực" % [gone[unit_id], state.units[unit_id].display_name])
	var wounded: Array[String] = []
	for officer: Officer in _officers(state):
		if officer.wounded_turns > 0:
			wounded.append("%s: còn %d lượt" % [officer.name, officer.wounded_turns])
	var healed: Array[String] = []
	for key_name in ["generals_healed", "advisors_healed"]:
		for officer: Officer in report.get(key_name, []):
			healed.append("%s đã lành vết thương" % officer.name)
	var candidates: Array[String] = []
	if state.generals.candidates_turn == state.turn and not report.is_empty() \
			and state.unlocks.is_open(Unlocks.OFFICERS):
		candidates.append("Có ứng viên mới (thành chính, tab Chiêu hiền)")
	# The uprising and the expedition (GDD §15 M14i).
	var uprising: Array[String] = []
	if state.expedition != null:
		var stage: Dictionary = report.get("expedition", {})
		uprising.append("Đội thảo phạt ở ải %d/%d, đã thắng %d trận" % [mini(state.expedition.stage + 1, state.expedition.stages),
				state.expedition.stages, state.expedition.wins])
		if not stage.is_empty():
			uprising.append("Ải %d vừa đánh xong: bấm vùng đỏ để xem lại trận" % (stage.stage + 1))
	elif state.uprising.is_active():
		uprising.append("Quân nổi loạn chiếm %d ô đất: bấm vùng đỏ để thảo phạt" % state.uprising.cells.size())
	var dungeons: Array[String] = []
	for mark in state.finds.marks:
		if mark.kind == MapFinds.DUNGEON:
			dungeons.append("Cướp tràn ra sau %d lượt" % mark.turns_left)
	# Lasting morale changes left by events, and a warned invasion (GDD §21 M16e).
	var morale: Array[String] = []
	for entry in state.morale_effects.entries:
		morale.append(state.events.morale_line(state, entry.amount, entry.side == MoraleEffects.ENEMY, entry.clan_id,
				maxi(0, entry.turns)))
	if state.events.invasion_forced != &"":
		morale.append("%s sẽ kéo quân tấn công ở đầu lượt sau" % state.diplomacy.clans[state.events.invasion_forced].data.display_name)
	# The raid chance changes (M16e).
	var bandits: Array[String] = []
	for entry in state.raid_pressure.entries:
		bandits.append(RaidPressure.describe(entry.factor, entry.turns))
	var danger: Array[String] = []
	if report.get("castle_in_danger", false):
		danger.append("Chỉ còn %d ô đất ngoài thành!" % state.board.count_land_outside_castle())
	var anger: Array[String] = []
	var rising := state.population.turns_to_uprising(state) if KingdomState.population_on else 0
	if rising > 0:
		anger.append("Nổi dậy sau %d lượt" % rising)
	return [_item(&"danger", "Thành chính nguy hiểm", danger, true), _item(&"anger", "Dân oán than", anger, true),
			_item(&"uprising", "Thảo phạt", uprising, true), _item(&"dungeon", "Hầm ngục", dungeons, true),
			_item(&"deserted", "Lính bỏ trốn", deserted, true), _item(&"morale", "Nhuệ khí tối đa", morale),
			_item(&"bandits", "Đạo tặc", bandits), _item(&"prison", "Ngục", _prison_lines(state)),
			_item(&"replenished", "Bổ sung quân", replenished), _item(&"wounded", "Tướng sĩ bị thương", wounded),
			_item(&"healed", "Vừa lành vết thương", healed), _item(&"candidates", "Ứng viên mới", candidates)]


## Captives one may still try to win over this turn (GDD §52a, M26a).
static func _prison_lines(state: KingdomState) -> Array[String]:
	var lines: Array[String] = []
	for captive in state.prison.captives:
		if captive.tried_turn != state.turn:
			lines.append("%s %s (%s)" % [captive.officer.name, captive.officer.star_text(), Prison.origin_text(state, captive)])
	return lines


static func _officers(state: KingdomState) -> Array[Officer]:
	var result: Array[Officer] = []
	result.append_array(state.generals.generals)
	result.append_array(state.advisors.advisors)
	return result


static var _resource_types: Array[ResourceTypeData] = []


static func _resource_name(_state: KingdomState, resource_id: StringName) -> String:
	if _resource_types.is_empty():
		_resource_types = ResourceTypeData.load_all()
	for type in _resource_types:
		if type.resource_id == resource_id:
			return type.display_name.to_lower()
	return String(resource_id)


static func _sorted(ids: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(ids)
	result.sort()
	return result


## One entry of Realm.end_turn's "marched".
static func march_line(realm: Realm, march: Dictionary) -> String:
	var here := realm.towns[march.to].name
	if not march.has("goal") or march.goal == march.to:
		return "Đạo quân %s đã tới %s." % [march.general, here]
	var goal := realm.towns[march.goal].name
	if march.there:
		return "Đạo quân %s đã tới %s, sát %s." % [march.general, here, goal]
	if march.left == 0:
		return "Đạo quân %s dừng ở %s: đường tới %s bị chặn." % [march.general, here, goal]
	return "Đạo quân %s tới %s, còn %d chặng nữa." % [march.general, here, march.left]

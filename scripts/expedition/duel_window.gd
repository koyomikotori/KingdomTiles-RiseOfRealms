class_name DuelWindow
extends ModalWindow
## An enemy general bars the way of an expedition or a dungeon trip (GDD §21, M27g): both generals'
## numbers and equipment, then "Ra đấu" or "Từ chối". It must be answered.

signal answered(accept: bool)


## `to_the_death`: the loser dies (an expedition); in a dungeon ours only comes out wounded.
func open(ours: General, foe: General, to_the_death: bool) -> void:
	# The screen underneath has cream labels for its dark wood; this is paper.
	theme = Theme.new()
	theme.set_color("font_color", "Label", UiPalette.TEXT)
	var body := build_frame("%s chặn đường thách đấu!" % foe.name, UiPalette.WARNING, 0.5, false)
	var compare := DuelCompare.new()
	compare.setup(ours, foe, RaidSystem.BANDIT_COLOR)
	body.add_child(compare)
	body.add_child(HSeparator.new())
	var stakes := RequirementView.new()
	body.add_child(stakes)
	stakes.gain("Thắng: quân địch −%d nhuệ khí%s" % [Expedition.DUEL_MORALE,
			", lấy được trang bị tốt nhất của tướng địch" if not foe.items.is_empty() else ""])
	stakes.note("Thua: %s %s, quân ta −%d nhuệ khí" % [ours.name, "tử trận" if to_the_death and not ItemSet.cannot_die(ours)
			else "bị thương", Expedition.DUEL_MORALE])
	stakes.note("Từ chối: quân ta −%d nhuệ khí" % -Expedition.DECLINE_MORALE)
	add_action("Từ chối", _answer.bind(false))
	add_action("Ra đấu", _answer.bind(true))


func _answer(accept: bool) -> void:
	Sfx.play(&"charge" if accept else &"horn", -4.0)
	answered.emit(accept)
	close()

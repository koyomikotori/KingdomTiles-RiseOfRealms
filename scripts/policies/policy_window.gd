class_name PolicyWindow
extends ModalWindow
## One national policy (GDD §56a, M30a): its scene, what each stage gives (the one in force lit), the
## privilege of the last one, its burden, and the button that enacts or repeals it.

## Wide enough for the longest stage on one line, and every part keeps its height: all nine policies,
## enacted or not, open the same window (M30h).
const WIDTH := 0.6
const STAGE_HEIGHT := 48.0
const LAST_STAGE_HEIGHT := 54.0
const TERMS_HEIGHT := 48.0
const PICTURE_SCALE := 4.0

var _state: KingdomState
var _id: StringName
var _action: Button


func open(state: KingdomState, id: StringName) -> void:
	_state = state
	_id = id
	var policies := state.policies
	var policy := Policies.LIST[id]
	var on := policies.active.has(id)
	var body := build_frame("Quốc sách: %s" % policy.name, UiPalette.ACCENT, WIDTH)
	var picture := TextureRect.new()
	picture.texture = GameArt.policy(id)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.custom_minimum_size = picture.texture.get_size() * PICTURE_SCALE
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PictureCard.BORDER
	box.border_color = PictureCard.GOLD if on else PictureCard.BORDER
	box.set_border_width_all(3)
	box.set_content_margin_all(5)
	frame.add_theme_stylebox_override("panel", box)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.add_child(picture)
	body.add_child(frame)
	for stage in Policies.STAGE_NAMES.size():
		body.add_child(_stage_row(stage, on))
	var view := RequirementView.new()
	view.custom_minimum_size.y = TERMS_HEIGHT
	view.line(&"cross", policies.burden_text(id), UiPalette.WARNING)
	if not on:
		view.costs(Policies.cost(state, policy.group), state.stockpile, "Ban hành:")
	body.add_child(view)
	if on:
		var locked := policies.turns_locked(id, state.turn)
		_action = add_action("Bãi bỏ" if locked == 0 else "Bãi bỏ sau %d lượt" % locked, _ask_repeal, true)
		_action.disabled = locked > 0
		return
	_action = add_action(Touch.keys("Ban hành (Enter)"), _enact)
	var result := policies.check_enact(state, id)
	_action.disabled = result != Policies.Result.OK
	if result == Policies.Result.NO_SLOT:
		_action.text = "Hết ô Quốc sách" if Policies.slots(state) > 0 else "Chưa có ô Quốc sách"


## "Bậc II", when it comes, and what it gives; the stage in force on a gold strip.
func _stage_row(stage: int, on: bool) -> Control:
	var policies := _state.policies
	var now := on and policies.stage(_id) == stage
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = LAST_STAGE_HEIGHT if stage == Policies.LAST_STAGE else STAGE_HEIGHT
	var box := StyleBoxFlat.new()
	box.bg_color = Color(PictureCard.GOLD, 0.35) if now else Color(PictureCard.BORDER, 0.08)
	box.border_color = PictureCard.GOLD_DARK if now else Color(PictureCard.BORDER, 0.3)
	box.set_border_width_all(1)
	box.set_content_margin_all(5)
	box.content_margin_left = 10
	panel.add_theme_stylebox_override("panel", box)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", -2)
	head.custom_minimum_size.x = 104
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := _label("Bậc %s" % Policies.STAGE_NAMES[stage], 15, false)
	title.add_theme_color_override("font_color", UiPalette.ACCENT)
	head.add_child(title)
	var when := ""
	if on and stage == policies.stage(_id) + 1:
		when = "còn %d lượt" % policies.turns_to_next(_id, _state.turn)
	elif not on and stage > 0:
		when = "sau %d lượt" % policies.turns_of(stage)
	elif now:
		when = "đang có"
	if when != "":
		var note := _label(when, 13, false)
		note.add_theme_color_override("font_color", UiPalette.MUTED)
		head.add_child(note)
	var view := RequirementView.new()
	view.add_theme_constant_override("separation", 0)
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.line(&"gain", " · ".join(Policies.gain_lines(_id, stage)), UiPalette.GOOD)
	if stage == Policies.LAST_STAGE:
		view.line(&"renown", Policies.LIST[_id].perk_text, UiPalette.HEADER)
	panel.add_child(_row([head, view]))
	return panel


func _enact() -> void:
	if _action.disabled:
		return
	if _state.policies.enact(_state, _id) == Policies.Result.OK:
		close()


func _ask_repeal() -> void:
	ConfirmWindow.ask(self, "Quốc sách", "Bãi bỏ %s?" % Policies.LIST[_id].name, func(view: RequirementView) -> void:
			view.note("Ban hành lại sẽ bắt đầu từ bậc I."), "Bãi bỏ", func() -> void:
		if _state.policies.repeal(_state, _id) == Policies.Result.OK:
			close(), true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _state.policies.active.has(_id):
		_enact()
		get_viewport().set_input_as_handled()
		return
	super(event)

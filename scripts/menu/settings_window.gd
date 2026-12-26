class_name SettingsWindow
extends ModalWindow
## "Cài đặt" (M14a), from the in-game menu and the main menu: music and sound volumes, battle
## speed, map effects, full screen. Every change is saved at once (GameSettings) and applied by whoever listens to
## `GameSettings.notifier.changed`.

const ACCENT := UiPalette.ACCENT
const SLIDER_WIDTH := 320.0
const SCALE_STEP := 10


func open() -> void:
	var body := build_frame("Cài đặt", ACCENT, 0.52)
	body.add_child(_volume_row("Nhạc nền", GameSettings.music_volume(), GameSettings.set_music_volume, false))
	body.add_child(_volume_row("Âm thanh hiệu ứng", GameSettings.sound_volume(), GameSettings.set_sound_volume, true))
	body.add_child(_volume_row("Âm thanh nền", GameSettings.ambience_volume(), GameSettings.set_ambience_volume, false))
	body.add_child(_speed_row())
	# Two columns: everything shows without scrolling on a 720p screen (M30i).
	var toggles := GridContainer.new()
	toggles.columns = 2
	toggles.add_theme_constant_override("h_separation", 8)
	toggles.add_theme_constant_override("v_separation", 8)
	body.add_child(toggles)
	toggles.add_child(_toggle("Hiệu ứng bản đồ", GameSettings.map_effects, GameSettings.set_map_effects))
	toggles.add_child(_toggle("Ngày đêm", GameSettings.day_night, GameSettings.set_day_night))
	toggles.add_child(_toggle("Hoạt cảnh", GameSettings.cutscenes, GameSettings.set_cutscenes))
	toggles.add_child(_toggle("Rung màn hình", GameSettings.screen_shake, GameSettings.set_screen_shake))
	toggles.add_child(_toggle("Nhắc việc trước khi hết lượt", GameSettings.end_turn_reminder,
			GameSettings.set_end_turn_reminder))
	toggles.add_child(_toggle("Máy tự chọn quyết sách", GameSettings.auto_decisions,
			GameSettings.set_auto_decisions))
	if not OS.has_feature("mobile"):
		toggles.add_child(_toggle("Toàn màn hình", GameSettings.fullscreen, GameSettings.set_fullscreen))
	body.add_child(_scale_row())
	var hint := _label("Hiệu ứng bản đồ: công trình chuyển động, người và vật đi lại, pháo hoa. Âm thanh nền: tiếng mùa, chim và công trình trên bản đồ.", 13)
	hint.add_theme_color_override("font_color", MUTED_COLOR)
	body.add_child(hint)


func _volume_row(title: String, value: float, setter: Callable, sample: bool) -> Control:
	var name_label := _label(title, 16, false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := _label("%d%%" % roundi(value * 100), 16, false)
	amount.custom_minimum_size = Vector2(52, 0)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = roundi(value * 100)
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(percent: float) -> void:
		setter.call(percent / 100.0)
		amount.text = "%d%%" % roundi(percent))
	if sample:
		# Let go of the sound slider: hear how loud it is now.
		slider.drag_ended.connect(func(_changed: bool) -> void: Sfx.play(&"coins"))
	return _row([name_label, slider, amount])


## "Tốc độ trận đánh": a slider over BattlePlayback.SPEEDS (x1, x2, x4), the same setting the speed
## buttons in a battle or an expedition change.
func _speed_row() -> Control:
	var name_label := _label("Tốc độ trận đánh", 16, false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := _label("", 16, false)
	amount.custom_minimum_size = Vector2(52, 0)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = BattlePlayback.SPEEDS.size() - 1
	slider.step = 1
	slider.tick_count = BattlePlayback.SPEEDS.size()
	slider.ticks_on_borders = true
	slider.value = mini(GameSettings.battle_speed(), BattlePlayback.SPEEDS.size() - 1)
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var show := func(index: float) -> void: amount.text = "x%d" % roundi(BattlePlayback.SPEEDS[roundi(index)])
	show.call(slider.value)
	slider.value_changed.connect(func(index: float) -> void:
		GameSettings.set_battle_speed(roundi(index))
		show.call(index))
	return _row([name_label, slider, amount])


## "Cỡ giao diện" (M15a): the left end is "Tự động" (follows the screen), then 80–200%. The new size
## is applied when the slider is let go, so the window does not rescale under the finger.
func _scale_row() -> Control:
	var name_label := _label("Cỡ giao diện", 16, false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var amount := _label("", 16, false)
	amount.custom_minimum_size = Vector2(80, 0)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	var auto_step := roundi(GameSettings.MIN_UI_SCALE * 100) - SCALE_STEP
	slider.min_value = auto_step
	slider.max_value = roundi(GameSettings.MAX_UI_SCALE * 100)
	slider.step = SCALE_STEP
	var current := GameSettings.ui_scale()
	slider.value = auto_step if current == GameSettings.AUTO_UI_SCALE else roundi(current * 100)
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var show := func(percent: float) -> void:
		amount.text = "Tự động" if percent <= auto_step else "%d%%" % roundi(percent)
	show.call(slider.value)
	var dragging := [false]
	var apply := func() -> void:
		GameSettings.set_ui_scale(GameSettings.AUTO_UI_SCALE if slider.value <= auto_step else slider.value / 100.0)
	slider.drag_started.connect(func() -> void: dragging[0] = true)
	slider.drag_ended.connect(func(_changed: bool) -> void:
		dragging[0] = false
		apply.call())
	slider.value_changed.connect(func(percent: float) -> void:
		show.call(percent)
		if not dragging[0]:
			apply.call())
	return _row([name_label, slider, amount])


func _toggle(title: String, getter: Callable, setter: Callable) -> Button:
	var button := _button("", func() -> void: pass)
	button.custom_minimum_size = Vector2(0, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	var refresh := func() -> void: button.text = "%s: %s" % [title, "Bật" if getter.call() else "Tắt"]
	refresh.call()
	button.pressed.connect(func() -> void:
		setter.call(not getter.call())
		refresh.call())
	return button

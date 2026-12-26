class_name PeopleWindow
extends ModalWindow
## Dân chúng (GDD §47g, M21g), opened from the top bar: the people and their growth, lòng dân with
## every reason behind it, and the five tax rates.

const WIDTH := 0.46

var _state: KingdomState
var _box: VBoxContainer


func open(state: KingdomState) -> void:
	_state = state
	var body := build_frame("Dân chúng", UiPalette.ACCENT, WIDTH)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	body.add_child(_box)
	state.population.changed.connect(_refresh)
	_refresh()


static func order_color(tier: int) -> Color:
	return [UiPalette.WARNING, UiPalette.WARNING, UiPalette.TEXT, UiPalette.GOOD][tier]


## What lòng dân does now, e.g. "Sản lượng −5%, nổi loạn +50%" ("" when nothing).
static func order_effects(tier: int) -> String:
	var parts: Array[String] = []
	if Population.TIER_PRODUCTION[tier] != 0.0:
		parts.append("Sản lượng %s" % _percent(Population.TIER_PRODUCTION[tier]))
	if Population.TIER_UNREST[tier] != 1.0:
		parts.append("nổi loạn %s" % _percent(Population.TIER_UNREST[tier] - 1.0))
	if tier == 0:
		parts.append("dân bỏ đi")
	elif tier == Population.TIER_NAMES.size() - 1:
		parts.append("dân tăng %s" % _percent(Population.HAPPY_GROWTH))
	return ", ".join(parts)


static func _percent(share: float) -> String:
	return "%s%d%%" % ["+" if share > 0.0 else "−", absi(roundi(share * 100))]


func _refresh() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var population := _state.population
	var tier := population.tier()
	var people := RequirementView.new()
	_box.add_child(people)
	people.header("Dân số")
	people.line(&"people", "%d/%d dân (%+d mỗi lượt)" % [population.people, Population.room(_state),
			population.growth(_state)])
	if population.people_share() > 0.0:
		people.gain("Sản lượng %s" % _percent(population.people_share()))

	var mood := RequirementView.new()
	_box.add_child(mood)
	mood.header("Lòng dân")
	var goal := population.target(_state)
	var level := _label("%d · %s%s" % [population.order, population.tier_name(),
			"" if goal == population.order else " (đang %s tới %d)" % ["tăng" if goal > population.order else "giảm", goal]], 16)
	level.add_theme_color_override("font_color", order_color(tier))
	_box.add_child(level)
	var effects := order_effects(tier)
	if effects != "":
		_box.add_child(_label(effects, 14))
	var rising := population.turns_to_uprising(_state)
	if rising > 0:
		var warning := _label("Nổi dậy sau %d lượt nếu vẫn Oán than" % rising, 15)
		warning.add_theme_color_override("font_color", UiPalette.WARNING)
		_box.add_child(warning)
	var reasons := GridContainer.new()
	reasons.columns = 2
	reasons.add_theme_constant_override("h_separation", 16)
	_box.add_child(reasons)
	_reason(reasons, "Cơ bản", "%d" % Population.BASE_ORDER, true)
	for factor in population.factors(_state):
		_reason(reasons, factor.text, "%+d" % factor.amount, factor.amount > 0)
	# The tax's own row stays empty under the normal tax, so the tax buttons keep their place.
	if Population.TAX_ORDER[population.tax] == 0:
		_reason(reasons, "", "", true)

	var taxes := RequirementView.new()
	_box.add_child(taxes)
	taxes.header("Thuế")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_box.add_child(row)
	for i in Population.TAX_NAMES.size():
		var button := _button(Population.TAX_NAMES[i], population.set_tax.bind(i))
		button.toggle_mode = true
		button.button_pressed = i == population.tax
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 40)
		row.add_child(button)
	var tax := population.tax
	var text := "Không thay đổi gì"
	if tax != Population.Tax.NORMAL:
		text = "Sản lượng %s, lòng dân %+d" % [_percent(Population.TAX_PRODUCTION[tax]), Population.TAX_ORDER[tax]]
		if Population.TAX_GROWTH[tax] != 0.0:
			text += ", dân tăng %s" % _percent(Population.TAX_GROWTH[tax])
	_box.add_child(_label(text, 14))


func _reason(grid: GridContainer, text: String, amount: String, good: bool) -> void:
	var caption := _label(text, 14, false)
	caption.custom_minimum_size.x = 220
	grid.add_child(caption)
	var value := _label(amount, 14, false)
	value.add_theme_color_override("font_color", UiPalette.GOOD if good else UiPalette.WARNING)
	grid.add_child(value)

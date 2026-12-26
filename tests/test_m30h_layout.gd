extends "res://tests/test_suite.gd"
## M30h layouts that stand still (GDD §56h): short numbers on the top bar and choice cards of one size.


func test_big_stocks_are_shortened_and_never_rounded_up() -> void:
	var cases := {0: "0", 9999: "9999", 10000: "10,0k", 12737: "12,7k", 99999: "99,9k", 127370: "127k", 999999: "999k",
			1273700: "1,2tr", -12737: "-12,7k"}
	for amount: int in cases:
		check_eq(UiFormat.short(amount), cases[amount], "%d" % amount)
	check_eq(UiFormat.short_signed(385), "+385", "Income")
	check_eq(UiFormat.short_signed(0), "+0", "None")
	check_eq(UiFormat.short_signed(-20), "-20", "A loss")


func test_a_choice_card_keeps_its_size_whatever_it_says() -> void:
	var general := Generals.new().generate(5)
	var nothing := func() -> void: pass
	var plain := PickCard.of("Lý An", "5 đơn vị", "", false, nothing, general)
	var leader := PickCard.of("Nguyễn Hoàng Thiên Long ★★★★★★", "10 đơn vị · chủ tướng · một dòng dài hơn hẳn", "♛", true, nothing, general)
	check_eq(leader.get_combined_minimum_size(), plain.get_combined_minimum_size(), "Same room")
	check(leader.button_pressed and not plain.button_pressed, "The picked one is pressed")
	plain.free()
	leader.free()


func test_a_busy_general_says_why() -> void:
	var general := Generals.new().generate(3)
	general.wounded_turns = 2
	check_eq(PickCard.busy_text(general), "Bị thương, còn 2 lượt", "Wounded")
	general.wounded_turns = 0
	check_eq(PickCard.busy_text(general), "Lượt này đã ra trận", "Fought this turn")


func test_cards_of_a_page_can_match_the_tallest() -> void:
	var card := PictureCard.new()
	card.setup(GameArt.policy(&"farming"), "Trọng nông", PictureCard.State.PLAIN)
	var own := card.custom_minimum_size.y
	card.least_height = own + 40.0
	check_eq(card.custom_minimum_size.y, own + 40.0, "Taller")
	card.least_height = 0.0
	check_eq(card.custom_minimum_size.y, own, "Its own height again")
	card.free()

extends SceneTree
## Headless test runner. From the project folder:
##   <godot> --headless --path . -s res://tests/run_tests.gd
## TEST_ONLY=<part of a file name> runs just those files; TEST_PART=1/4 every fourth file (each part
## run at the same time needs its own APPDATA folder, or they share the test files in user://).
## Exits with code 0 when every test passes, 1 otherwise.

const TEST_FILES := [
	"res://tests/test_board.gd",
	"res://tests/test_pieces.gd",
	"res://tests/test_economy.gd",
	"res://tests/test_army.gd",
	"res://tests/test_battle.gd",
	"res://tests/test_diplomacy.gd",
	"res://tests/test_war.gd",
	"res://tests/test_alliances.gd",
	"res://tests/test_save.gd",
	"res://tests/test_victory.gd",
	"res://tests/test_admin.gd",
	"res://tests/test_events.gd",
	"res://tests/test_production.gd",
	"res://tests/test_generals.gd",
	"res://tests/test_experience.gd",
	"res://tests/test_advisors.gd",
	"res://tests/test_art.gd",
	"res://tests/test_officers.gd",
	"res://tests/test_construction.gd",
	"res://tests/test_equipment.gd",
	"res://tests/test_military.gd",
	"res://tests/test_map_life.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_campaign.gd",
	"res://tests/test_difficulty.gd",
	"res://tests/test_expedition.gd",
	"res://tests/test_war_events.gd",
	"res://tests/test_limit_break.gd",
	"res://tests/test_spar.gd",
	"res://tests/test_memory.gd",
	"res://tests/test_touch.gd",
	"res://tests/test_tutorial.gd",
	"res://tests/test_achievements.gd",
	"res://tests/test_black_market.gd",
	"res://tests/test_battle_events.gd",
	"res://tests/test_m16f_units.gd",
	"res://tests/test_m18c_diplomacy.gd",
	"res://tests/test_m18d_variety.gd",
	"res://tests/test_ruler.gd",
	"res://tests/test_counsel.gd",
	"res://tests/test_m18f_realm.gd",
	"res://tests/test_m18f_balance.gd",
	"res://tests/test_m18g_qol.gd",
	"res://tests/test_m18f_b1_war.gd",
	"res://tests/test_m18f_b2_vassals.gd",
	"res://tests/test_m18f_b2b_diplomacy.gd",
	"res://tests/test_m18f_b2c_submission.gd",
	"res://tests/test_m18f_c_emperor.gd",
	"res://tests/test_m18h_stats.gd",
	"res://tests/test_m19a_clan_wars.gd",
	"res://tests/test_m19b_ally_wars.gd",
	"res://tests/test_m19b_realm_map.gd",
	"res://tests/test_m20a_ai_hold.gd",
	"res://tests/test_m20b_land.gd",
	"res://tests/test_m20c_rows.gd",
	"res://tests/test_m20d_skills.gd",
	"res://tests/test_m20e_tree.gd",
	"res://tests/test_m20f_advisors.gd",
	"res://tests/test_m20g_strategists.gd",
	"res://tests/test_m21a_battle.gd",
	"res://tests/test_m21b_field.gd",
	"res://tests/test_m21c_edicts.gd",
	"res://tests/test_m21d_policies.gd",
	"res://tests/test_m30e_duels.gd",
	"res://tests/test_m30b_realm.gd",
	"res://tests/test_m30c_balance.gd",
	"res://tests/test_m30d_clicks.gd",
	"res://tests/test_m30f_ui.gd",
	"res://tests/test_m30h_layout.gd",
	"res://tests/test_m30i_windows.gd",
	"res://tests/test_m31a_castles.gd",
	"res://tests/test_m31b_sieges.gd",
	"res://tests/test_m21e_research.gd",
	"res://tests/test_m21f_loyalty.gd",
	"res://tests/test_m21g_population.gd",
	"res://tests/test_m22a_map_fx.gd",
	"res://tests/test_m22c_battle_fx.gd",
	"res://tests/test_m22c_realm_fx.gd",
	"res://tests/test_m22d_ui_sound.gd",
	"res://tests/test_m23b_land_match.gd",
	"res://tests/test_m23c_finds.gd",
	"res://tests/test_m23d_unlocks.gd",
	"res://tests/test_m24a_corps.gd",
	"res://tests/test_m24b_reserves.gd",
	"res://tests/test_m24c_jobs.gd",
	"res://tests/test_m25a_merge.gd",
	"res://tests/test_m25b_formations.gd",
	"res://tests/test_m25c_decisions.gd",
	"res://tests/test_m26a_captives.gd",
	"res://tests/test_m26b_leaders.gd",
	"res://tests/test_m27a_hostages.gd",
	"res://tests/test_m27b_honors.gd",
	"res://tests/test_m27c_weather.gd",
	"res://tests/test_m27d_council.gd",
	"res://tests/test_m28a_upkeep_forge.gd",
	"res://tests/test_m28b_jobs_paths.gd",
	"res://tests/test_m28c_cutscenes.gd",
	"res://tests/test_m27e_events.gd",
	"res://tests/test_m27e_hordes.gd",
	"res://tests/test_m27f_sets.gd",
	"res://tests/test_m27g_day.gd",
	"res://tests/test_m27g_play.gd",
	"res://tests/test_m27g_festivals.gd",
	"res://tests/test_m29a_recovery.gd",
	"res://tests/test_m29c_balance.gd",
	"res://tests/test_m29b_land_points.gd",
]


func _initialize() -> void:
	# Older tests expect buildings at once; test_construction.gd switches this off for its own tests.
	KingdomState.instant_construction = true
	KingdomState.castle_needs_clans = false
	KingdomState.origins_on = false
	KingdomState.shuffle_clans = false
	KingdomState.fields_on = false
	KingdomState.edicts_on = false
	KingdomState.population_on = false
	KingdomState.reserve_on = false
	KingdomState.land_rewards_on = false
	KingdomState.finds_on = false
	RealmEvents.enabled = false
	# Never the player's achievements (M18b).
	AchievementStore.use_file("user://test_achievements.cfg")
	var total := 0
	var failed := 0
	# TEST_ONLY=<part of a file name> runs just the matching files.
	var only := OS.get_environment("TEST_ONLY")
	var part := OS.get_environment("TEST_PART").split("/")
	# A test file missing from the list must not go unnoticed.
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_suite.gd" \
				and not TEST_FILES.has("res://tests/" + file):
			total += 1
			failed += 1
			print("  FAIL  %s is not in TEST_FILES" % file)
	for index in TEST_FILES.size():
		var path: String = TEST_FILES[index]
		if only != "" and not path.contains(only):
			continue
		if part.size() == 2 and index % int(part[1]) != int(part[0]) - 1:
			continue
		var suite_script: GDScript = load(path)
		# A test file that fails to compile must fail the run, not silently contribute 0 tests.
		if suite_script == null or not suite_script.can_instantiate():
			total += 1
			failed += 1
			print("  FAIL  %s could not be loaded (see the script error above)" % path)
			continue
		for method in suite_script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var suite = suite_script.new()
			suite.call(test_name)
			total += 1
			if suite.failures.is_empty():
				print("  PASS  %s" % test_name)
			else:
				failed += 1
				print("  FAIL  %s" % test_name)
				for failure in suite.failures:
					print("        - %s" % failure)
	print("\n%d/%d tests passed" % [total - failed, total])
	GameArt.clear_cache()
	quit(1 if failed > 0 else 0)

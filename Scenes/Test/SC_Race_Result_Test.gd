
extends Node


var passed_tests: int = 0
var failed_tests: int = 0


func _ready() -> void:
	print("")
	print("========== RACE RESULT TEST ==========")

	var result: RaceResult = RaceResult.new()

	result.session_id = RaceResult.generate_unique_id()
	result.track_id = "track_test_01"
	result.track_version = 1
	result.participant_id = "player_01"
	result.game_mode = GameTypes.GameMode.TIME_TRIAL
	result.expected_laps = 3

	var build: Dictionary = {
		"vehicle_type": 0,
		"chassis_id": "kart_chassis_a",
		"engine_id": "engine_a",
		"wheel_id": "wheel_set_a",
		"driver_id": "driver_default"
	}

	result.set_vehicle_build(build)

	check_test(
		"Unique result ID",
		not result.result_id.is_empty()
	)

	var other_result: RaceResult = RaceResult.new()

	check_test(
		"Different result IDs",
		result.result_id != other_result.result_id
	)

	build["chassis_id"] = "modified_chassis"

	check_test(
		"Vehicle build snapshot",
		result.get_vehicle_build()["chassis_id"]
		== "kart_chassis_a"
	)

	check_test(
		"Incomplete result rejected",
		not result.is_valid()
	)

	check_test(
		"Negative lap rejected",
		not result.add_lap_time(-5.0)
	)

	check_test(
		"Lap 1 accepted",
		result.add_lap_time(35.0)
	)

	check_test(
		"Lap 2 accepted",
		result.add_lap_time(32.0)
	)

	check_test(
		"Lap 3 accepted",
		result.add_lap_time(33.0)
	)

	check_test(
		"Correct lap count",
		result.completed_laps == 3
	)

	check_test(
		"Correct best lap",
		is_equal_approx(result.best_lap_time, 32.0)
	)

	check_test(
		"Correct average lap",
		is_equal_approx(
			result.get_average_lap_time(),
			100.0 / 3.0
		)
	)

	check_test(
		"Extra lap rejected",
		not result.add_lap_time(31.0)
	)

	check_test(
		"Incorrect total time rejected",
		not result.complete_result(110.0)
	)

	check_test(
		"Time Trial ranking rejected",
		not result.complete_result(100.0, 1)
	)

	check_test(
		"Race completion",
		result.complete_result(100.0)
	)

	check_test(
		"Completed result is valid",
		result.is_valid()
	)

	check_test(
		"Duplicate completion rejected",
		not result.complete_result(100.0)
	)

	check_test(
		"Correct record key",
		result.get_record_key() == "track_test_01_v1"
	)

	# SERIALIZATION

	var saved_data: Dictionary = result.to_dictionary()

	var json_text: String = JSON.stringify(saved_data)

	var parsed_data: Variant = JSON.parse_string(json_text)

	var restored_result: RaceResult = null

	if parsed_data is Dictionary:
		restored_result = RaceResult.from_dictionary(
			parsed_data
		)

	check_test(
		"JSON serialization and restoration",
		restored_result != null
	)

	if restored_result != null:
		check_test(
			"Restored result is valid",
			restored_result.is_valid()
		)

		check_test(
			"Restored ID preserved",
			restored_result.result_id == result.result_id
		)

		check_test(
			"Restored total time",
			is_equal_approx(
				restored_result.total_time,
				100.0
			)
		)

		check_test(
			"Restored vehicle build",
			restored_result.get_vehicle_build()["chassis_id"]
			== "kart_chassis_a"
		)
	else:
		check_test("Restored result is valid", false)
		check_test("Restored ID preserved", false)
		check_test("Restored total time", false)
		check_test("Restored vehicle build", false)

	# INVALID SAVE DATA

	var corrupted_data: Dictionary = saved_data.duplicate(true)

	corrupted_data["total_time"] = -10.0

	check_test(
		"Invalid saved result rejected",
		RaceResult.from_dictionary(corrupted_data) == null
	)

	# GRAND PRIX RESULT

	var gp_result: RaceResult = RaceResult.new()

	gp_result.session_id = RaceResult.generate_unique_id()
	gp_result.track_id = "track_test_01"
	gp_result.participant_id = "player_01"
	gp_result.game_mode = GameTypes.GameMode.GRAND_PRIX
	gp_result.expected_laps = 3

	gp_result.set_vehicle_build(build)

	gp_result.add_lap_time(35.0)
	gp_result.add_lap_time(32.0)
	gp_result.add_lap_time(33.0)

	check_test(
		"Grand Prix missing position rejected",
		not gp_result.complete_result(100.0)
	)

	check_test(
		"Grand Prix invalid position rejected",
		not gp_result.complete_result(100.0, 13)
	)

	check_test(
		"Grand Prix valid result",
		gp_result.complete_result(100.0, 2)
	)

	check_test(
		"Grand Prix finish position preserved",
		gp_result.finish_position == 2
	)

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed_tests)
	print("Failed: ", failed_tests)
	print("Total: ", passed_tests + failed_tests)
	print("==================================")


func check_test(test_name: String, condition: bool) -> void:
	if condition:
		passed_tests += 1
		print("[PASS] ", test_name)
	else:
		failed_tests += 1
		print("[FAIL] ", test_name)

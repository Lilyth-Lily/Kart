
extends Node


# ============================================================
# TEST CONFIGURATION
# ============================================================

var test_directory: String = ""
var test_path: String = ""

var storage: SaveStorage = SaveStorage.new()

var passed_tests: int = 0
var failed_tests: int = 0


# ============================================================
# TEST EXECUTION
# ============================================================

func _ready() -> void:

	test_directory = (
		"user://automated_tests/save_storage/"
		+ RaceResult.generate_unique_id()
	)

	test_path = test_directory + "/test_data.json"

	print("")
	print("========== SAVE STORAGE TEST ==========")
	print("Test directory: ", test_directory)

	test_path_validation()
	test_missing_file()
	test_json_roundtrip()
	test_empty_dictionary()
	test_invalid_data()
	test_corrupted_json()
	test_invalid_root()
	test_records_roundtrip()
	cleanup_test_files()

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed_tests)
	print("Failed: ", failed_tests)
	print("Total: ", passed_tests + failed_tests)
	print("==================================")


# ============================================================
# PATH VALIDATION
# ============================================================

func test_path_validation() -> void:

	print("")
	print("--- PATH VALIDATION ---")

	check_test(
		"Valid user path accepted",
		storage.is_valid_path(test_path)
	)

	check_test(
		"Resource path rejected",
		not storage.is_valid_path("res://test.json")
	)

	check_test(
		"Empty path rejected",
		not storage.is_valid_path("")
	)

	check_test(
		"Absolute path rejected",
		not storage.is_valid_path("C:/test.json")
	)

	check_test(
		"Parent traversal rejected",
		not storage.is_valid_path("user://../test.json")
	)

	check_test(
		"Empty user path rejected",
		not storage.is_valid_path("user://")
	)


# ============================================================
# MISSING FILE
# ============================================================

func test_missing_file() -> void:

	print("")
	print("--- MISSING FILE ---")

	check_test(
		"Missing file detected",
		not storage.file_exists(test_path)
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"Missing file returns empty dictionary",
		loaded.is_empty()
	)

	check_test(
		"Missing file status reported",
		storage.last_status
		== SaveStorage.Status.FILE_NOT_FOUND
	)


# ============================================================
# JSON ROUNDTRIP
# ============================================================

func test_json_roundtrip() -> void:

	print("")
	print("--- JSON ROUNDTRIP ---")

	var data: Dictionary = {
		"data_version": 1,
		"player_name": "TestPlayer",
		"best_time": 247.350000000089,
		"is_valid": true,
		"lap_times": [
			88.5833333333296,
			79.2499999999968,
			79.5166666666634
		],
		"vehicle": {
			"build_id": "test_vehicle"
		}
	}

	check_test(
		"JSON file written",
		storage.write_json(test_path, data)
	)

	check_test(
		"Write success status",
		storage.was_successful()
	)

	check_test(
		"Written file exists",
		storage.file_exists(test_path)
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"JSON file read",
		storage.was_successful()
	)

	check_test(
		"Data version preserved",
		loaded.get("data_version") == 1
	)

	check_test(
		"String preserved",
		loaded.get("player_name") == "TestPlayer"
	)

	check_test(
		"Boolean preserved",
		loaded.get("is_valid") == true
	)

	check_test(
		"Time precision preserved",
		absf(
			float(loaded.get("best_time", -1.0))
			- 247.350000000089
		) < 0.000000001
	)

	check_test(
		"Array preserved",
		loaded.get("lap_times", []) == data["lap_times"]
	)

	check_test(
		"Nested dictionary preserved",
		loaded.get("vehicle", {}) == data["vehicle"]
	)


# ============================================================
# EMPTY DICTIONARY
# ============================================================

func test_empty_dictionary() -> void:

	print("")
	print("--- EMPTY DICTIONARY ---")

	check_test(
		"Empty dictionary written",
		storage.write_json(test_path, {})
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"Empty dictionary restored",
		loaded.is_empty()
	)

	check_test(
		"Empty dictionary is a successful read",
		storage.was_successful()
	)


# ============================================================
# INVALID DATA
# ============================================================

func test_invalid_data() -> void:

	print("")
	print("--- INVALID DATA ---")

	check_test(
		"Infinite value rejected",
		not storage.write_json(
			test_path,
			{"time": INF}
		)
	)

	check_test(
		"Invalid data status reported",
		storage.last_status
		== SaveStorage.Status.INVALID_DATA
	)

	check_test(
		"NaN value rejected",
		not storage.write_json(
			test_path,
			{"time": NAN}
		)
	)

	check_test(
		"Unsupported Vector3 rejected",
		not storage.write_json(
			test_path,
			{"position": Vector3.ZERO}
		)
	)

	check_test(
		"Non-string dictionary key rejected",
		not storage.write_json(
			test_path,
			{123: "invalid"}
		)
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"Previous file preserved after invalid writes",
		storage.was_successful()
		and loaded.is_empty()
	)


# ============================================================
# CORRUPTED JSON
# ============================================================

func test_corrupted_json() -> void:

	print("")
	print("--- CORRUPTED JSON ---")

	var written: bool = write_raw_text(
		"{ invalid json"
	)

	check_test(
		"Corrupted test file created",
		written
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"Corrupted JSON rejected",
		loaded.is_empty()
		and not storage.was_successful()
	)

	check_test(
		"Invalid JSON status reported",
		storage.last_status
		== SaveStorage.Status.INVALID_JSON
	)


# ============================================================
# INVALID ROOT
# ============================================================

func test_invalid_root() -> void:

	print("")
	print("--- INVALID ROOT ---")

	check_test(
		"Array root test file created",
		write_raw_text("[1, 2, 3]")
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"Array root rejected",
		loaded.is_empty()
		and not storage.was_successful()
	)

	check_test(
		"Invalid root status reported",
		storage.last_status
		== SaveStorage.Status.INVALID_DATA
	)


# ============================================================
# PLAYER RECORDS ROUNDTRIP
# ============================================================

func test_records_roundtrip() -> void:

	print("")
	print("--- PLAYER RECORDS ROUNDTRIP ---")

	var source: PlayerRecords = PlayerRecords.new()

	var result: RaceResult = RaceResult.new()

	result.session_id = "storage_test_session"
	result.track_id = "track_test_01"
	result.track_version = 1
	result.participant_id = "local_player_01"
	result.game_mode = GameTypes.GameMode.TIME_TRIAL
	result.expected_laps = 3

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	result.add_lap_time(88.5833333333296)
	result.add_lap_time(79.2499999999968)
	result.add_lap_time(79.5166666666634)

	check_test(
		"Structured race result completed",
		result.complete_result(
			result.get_accumulated_lap_time()
		)
	)

	check_test(
		"Structured race result registered",
		source.register_result(result)
	)

	check_test(
		"PlayerRecords written to disk",
		storage.write_json(
			test_path,
			source.to_dictionary()
		)
	)

	var loaded: Dictionary = storage.read_json(test_path)

	check_test(
		"PlayerRecords read from disk",
		storage.was_successful()
	)

	var restored: PlayerRecords = PlayerRecords.new()

	check_test(
		"PlayerRecords successfully reconstructed",
		restored.load_from_dictionary(loaded)
	)

	var record_key: String = "track_test_01_v1"

	check_test(
		"Race leaderboard restored",
		restored.get_race_record_count(record_key) == 1
	)

	check_test(
		"Lap leaderboard restored",
		restored.get_lap_record_count(record_key) == 1
	)

	check_test(
		"Race time restored",
		absf(
			restored.get_best_race_time(record_key)
			- result.total_time
		) < 0.000000001
	)

	check_test(
		"Best lap restored",
		absf(
			restored.get_best_lap_time(record_key)
			- result.best_lap_time
		) < 0.000000001
	)

	var restored_result: RaceResult = (
		restored.get_best_race_result(record_key)
	)

	check_test(
		"Original result ID preserved",
		restored_result != null
		and restored_result.result_id == result.result_id
	)

	check_test(
		"Original session ID preserved",
		restored_result != null
		and restored_result.session_id == result.session_id
	)


# ============================================================
# TEST FILE HELPERS
# ============================================================

func write_raw_text(content: String) -> bool:

	var file: FileAccess = FileAccess.open(
		test_path,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(content)
	file.flush()

	var success: bool = file.get_error() == OK

	file.close()

	return success


func cleanup_test_files() -> void:

	print("")
	print("--- CLEANUP ---")

	if FileAccess.file_exists(test_path):

		DirAccess.remove_absolute(
			ProjectSettings.globalize_path(test_path)
		)

	check_test(
		"Temporary test file removed",
		not FileAccess.file_exists(test_path)
	)

	var absolute_directory: String = (
		ProjectSettings.globalize_path(test_directory)
	)

	if DirAccess.dir_exists_absolute(absolute_directory):

		DirAccess.remove_absolute(absolute_directory)

	check_test(
		"Temporary test directory removed",
		not DirAccess.dir_exists_absolute(absolute_directory)
	)


# ============================================================
# TEST HELPER
# ============================================================

func check_test(
	test_name: String,
	condition: bool
) -> void:

	if condition:

		passed_tests += 1
		print("[PASS] ", test_name)

	else:

		failed_tests += 1
		print("[FAIL] ", test_name)

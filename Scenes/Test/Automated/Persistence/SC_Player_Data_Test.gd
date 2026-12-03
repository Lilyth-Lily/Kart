
extends Node


const RECORD_KEY: String = "track_test_01_v1"

var passed_tests: int = 0
var failed_tests: int = 0

var records_changed_count: int = 0
var records_reset_count: int = 0
var player_data_changed_count: int = 0

var last_changed_key: String = ""


# ============================================================
# TEST EXECUTION
# ============================================================

func _ready() -> void:

	# Preserve existing runtime data.

	var original_data: Dictionary = (
		PlayerData.export_records()
	)

	var original_debug: bool = (
		PlayerData.debug_output_enabled
	)

	PlayerData.debug_output_enabled = false

	PlayerData.reset_all_records()

	PlayerData.records_changed.connect(
		_on_records_changed
	)

	PlayerData.records_reset.connect(
		_on_records_reset
	)

	PlayerData.player_data_changed.connect(
		_on_player_data_changed
	)

	print("")
	print("========== PLAYER DATA TEST ==========")

	test_initialization()
	test_signal_integration()
	test_session_independence()
	test_serialization()
	test_time_formatting()
	test_reset()

	# Disconnect test observers.

	PlayerData.records_changed.disconnect(
		_on_records_changed
	)

	PlayerData.records_reset.disconnect(
		_on_records_reset
	)

	PlayerData.player_data_changed.disconnect(
		_on_player_data_changed
	)

	# Restore previous runtime data.

	var restored: bool = PlayerData.import_records(
		original_data
	)

	PlayerData.debug_output_enabled = original_debug

	check_test(
		"Original player data restored",
		restored
	)

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed_tests)
	print("Failed: ", failed_tests)
	print("Total: ", passed_tests + failed_tests)
	print("==================================")


# ============================================================
# RESULT FACTORY
# ============================================================

func create_result(
	session_id: String,
	times: Array[float]
) -> RaceResult:

	var result: RaceResult = RaceResult.new()

	result.session_id = session_id
	result.track_id = "track_test_01"
	result.track_version = 1

	result.participant_id = "local_player_01"

	result.game_mode = GameTypes.GameMode.TIME_TRIAL

	result.expected_laps = times.size()

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	var total: float = 0.0

	for lap_time: float in times:

		result.add_lap_time(lap_time)

		total += lap_time

	if not result.complete_result(total):

		push_error("PlayerData test result creation failed")

	return result


# ============================================================
# INITIALIZATION
# ============================================================

func test_initialization() -> void:

	print("")
	print("--- INITIALIZATION ---")

	check_test(
		"PlayerRecords instance exists",
		PlayerData.records != null
	)

	check_test(
		"TimeTrialSession signal connected",
		TimeTrialSession.race_result_registered.is_connected(
			PlayerData._on_race_result_registered
		)
	)

	check_test(
		"Empty race leaderboard",
		PlayerData.get_race_record_count(RECORD_KEY) == 0
	)

	check_test(
		"Empty lap leaderboard",
		PlayerData.get_lap_record_count(RECORD_KEY) == 0
	)


# ============================================================
# SIGNAL INTEGRATION
# ============================================================

func test_signal_integration() -> void:

	print("")
	print("--- SIGNAL INTEGRATION ---")

	var result_a: RaceResult = create_result(
		"session_a",
		[34.0, 33.0, 33.0]
	)

	var result_b: RaceResult = create_result(
		"session_a",
		[35.0, 30.0, 38.0]
	)

	TimeTrialSession.race_result_registered.emit(
		result_a
	)

	check_test(
		"Race result received through signal",
		PlayerData.has_track_records(RECORD_KEY)
	)

	check_test(
		"First race time registered",
		PlayerData.get_best_race_time(RECORD_KEY) == 100.0
	)

	check_test(
		"First lap time registered",
		PlayerData.get_best_lap_time(RECORD_KEY) == 33.0
	)

	check_test(
		"Records changed signal forwarded",
		records_changed_count == 1
	)

	check_test(
		"Player data changed signal emitted",
		player_data_changed_count == 1
	)

	check_test(
		"Correct record key forwarded",
		last_changed_key == RECORD_KEY
	)

	TimeTrialSession.race_result_registered.emit(
		result_b
	)

	check_test(
		"Best race preserved",
		PlayerData.get_best_race_time(RECORD_KEY) == 100.0
	)

	check_test(
		"Best lap independently improved",
		PlayerData.get_best_lap_time(RECORD_KEY) == 30.0
	)

	check_test(
		"One race entry for the session",
		PlayerData.get_race_record_count(RECORD_KEY) == 1
	)

	check_test(
		"One lap entry for the session",
		PlayerData.get_lap_record_count(RECORD_KEY) == 1
	)

	var previous_count: int = records_changed_count

	TimeTrialSession.race_result_registered.emit(
		result_a
	)

	check_test(
		"Duplicate result does not emit change",
		records_changed_count == previous_count
	)

	check_test(
		"Null result rejected",
		not PlayerData.register_race_result(null)
	)


# ============================================================
# SESSION INDEPENDENCE
# ============================================================

func test_session_independence() -> void:

	print("")
	print("--- SESSION INDEPENDENCE ---")

	var result: RaceResult = create_result(
		"session_b",
		[32.0, 32.0, 32.0]
	)

	TimeTrialSession.race_result_registered.emit(
		result
	)

	check_test(
		"Second session race entry added",
		PlayerData.get_race_record_count(RECORD_KEY) == 2
	)

	check_test(
		"Second session lap entry added",
		PlayerData.get_lap_record_count(RECORD_KEY) == 2
	)

	check_test(
		"New session best race registered",
		PlayerData.get_best_race_time(RECORD_KEY) == 96.0
	)

	check_test(
		"Previous session best lap preserved",
		PlayerData.get_best_lap_time(RECORD_KEY) == 30.0
	)

	check_test(
		"Records accessible without active Time Trial",
		not TimeTrialSession.is_active()
		and PlayerData.has_track_records(RECORD_KEY)
	)


# ============================================================
# SERIALIZATION
# ============================================================

func test_serialization() -> void:

	print("")
	print("--- SERIALIZATION ---")

	var data: Dictionary = PlayerData.export_records()

	var json_text: String = JSON.stringify(data)

	var parsed: Variant = JSON.parse_string(json_text)

	PlayerData.reset_all_records()

	check_test(
		"Records removed before import",
		not PlayerData.has_track_records(RECORD_KEY)
	)

	var loaded: bool = false

	if parsed is Dictionary:

		loaded = PlayerData.import_records(parsed)

	check_test(
		"Player data imported successfully",
		loaded
	)

	check_test(
		"Race records restored",
		PlayerData.get_race_record_count(RECORD_KEY) == 2
	)

	check_test(
		"Lap records restored",
		PlayerData.get_lap_record_count(RECORD_KEY) == 2
	)

	check_test(
		"Best race restored",
		PlayerData.get_best_race_time(RECORD_KEY) == 96.0
	)

	check_test(
		"Best lap restored",
		PlayerData.get_best_lap_time(RECORD_KEY) == 30.0
	)

	var invalid_data: Dictionary = data.duplicate(true)

	invalid_data["data_version"] = 999

	check_test(
		"Invalid import rejected",
		not PlayerData.import_records(invalid_data)
	)

	check_test(
		"Records preserved after invalid import",
		PlayerData.get_best_race_time(RECORD_KEY) == 96.0
	)


# ============================================================
# TIME FORMATTING
# ============================================================

func test_time_formatting() -> void:

	print("")
	print("--- TIME FORMATTING ---")

	check_test(
		"Zero time formatting",
		PlayerData.format_time(0.0) == "00:00.000"
	)

	check_test(
		"Seconds formatting",
		PlayerData.format_time(30.125) == "00:30.125"
	)

	check_test(
		"Minutes formatting",
		PlayerData.format_time(238.9167) == "03:58.917"
	)

	check_test(
		"Minute rollover formatting",
		PlayerData.format_time(59.9999) == "01:00.000"
	)

	check_test(
		"Missing time formatting",
		PlayerData.format_time(-1.0) == "--:--.---"
	)

	check_test(
		"Infinite time rejected",
		PlayerData.format_time(INF) == "--:--.---"
	)

	check_test(
		"NaN time rejected",
		PlayerData.format_time(NAN) == "--:--.---"
	)


# ============================================================
# RESET
# ============================================================

func test_reset() -> void:

	print("")
	print("--- RESET ---")

	var previous_changes: int = records_changed_count

	check_test(
		"Individual reset successful",
		PlayerData.reset_track_records(RECORD_KEY)
	)

	check_test(
		"Individual records removed",
		not PlayerData.has_track_records(RECORD_KEY)
	)

	check_test(
		"Individual reset emits change",
		records_changed_count == previous_changes + 1
	)

	var result: RaceResult = create_result(
		"session_reset",
		[30.0, 30.0, 30.0]
	)

	PlayerData.register_race_result(result)

	var previous_resets: int = records_reset_count

	var previous_data_changes: int = (
		player_data_changed_count
	)

	PlayerData.reset_all_records()

	check_test(
		"Global reset removes all records",
		PlayerData.get_record_keys().is_empty()
	)

	check_test(
		"Global reset signal forwarded",
		records_reset_count == previous_resets + 1
	)

	check_test(
		"Global reset emits player data change",
		player_data_changed_count == previous_data_changes + 1
	)


# ============================================================
# SIGNAL OBSERVERS
# ============================================================

func _on_records_changed(record_key: String) -> void:

	records_changed_count += 1

	last_changed_key = record_key


func _on_records_reset() -> void:

	records_reset_count += 1


func _on_player_data_changed() -> void:

	player_data_changed_count += 1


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

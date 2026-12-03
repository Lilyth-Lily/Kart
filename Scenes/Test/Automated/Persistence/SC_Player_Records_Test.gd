
extends Node


var passed_tests: int = 0
var failed_tests: int = 0


# ============================================================
# TEST EXECUTION
# ============================================================

func _ready() -> void:

	print("")
	print("========== PLAYER RECORDS TEST ==========")

	test_empty_records()
	test_session_records()
	test_track_separation()
	test_record_capacity()
	test_equal_times()
	test_data_protection()
	test_invalid_results()
	test_serialization()
	test_reset()
	test_time_trial_manager()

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
	times: Array[float],
	track_id: String = "track_test_01",
	track_version: int = 1,
	mode: GameTypes.GameMode = GameTypes.GameMode.TIME_TRIAL
) -> RaceResult:

	var result: RaceResult = RaceResult.new()

	result.session_id = session_id
	result.track_id = track_id
	result.track_version = track_version
	result.participant_id = "local_player_01"
	result.game_mode = mode
	result.expected_laps = times.size()

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	var total: float = 0.0

	for lap_time: float in times:

		result.add_lap_time(lap_time)

		total += lap_time

	var position: int = 0

	if mode != GameTypes.GameMode.TIME_TRIAL:

		position = 1

	if not result.complete_result(total, position):

		push_error("Test result creation failed.")

	return result


# ============================================================
# EMPTY RECORDS
# ============================================================

func test_empty_records() -> void:

	print("")
	print("--- EMPTY RECORDS ---")

	var records: PlayerRecords = PlayerRecords.new()

	check_test(
		"Empty race records",
		records.get_race_record_count("track_test_01_v1") == 0
	)

	check_test(
		"Empty lap records",
		records.get_lap_record_count("track_test_01_v1") == 0
	)

	check_test(
		"Missing best race time",
		records.get_best_race_time("track_test_01_v1") == -1.0
	)

	check_test(
		"Missing best lap time",
		records.get_best_lap_time("track_test_01_v1") == -1.0
	)


# ============================================================
# SESSION RECORDS
# ============================================================

func test_session_records() -> void:

	print("")
	print("--- SESSION RECORDS ---")

	var records: PlayerRecords = PlayerRecords.new()

	var key: String = "track_test_01_v1"

	var result_a: RaceResult = create_result(
		"session_a",
		[34.0, 33.0, 33.0]
	)

	var result_b: RaceResult = create_result(
		"session_a",
		[35.0, 30.0, 38.0]
	)

	var result_c: RaceResult = create_result(
		"session_a",
		[40.0, 40.0, 40.0]
	)

	check_test(
		"First result registered",
		records.register_result(result_a)
	)

	check_test(
		"First race record",
		records.get_best_race_time(key) == 100.0
	)

	check_test(
		"First lap record",
		records.get_best_lap_time(key) == 33.0
	)

	check_test(
		"Independent lap improvement registered",
		records.register_result(result_b)
	)

	check_test(
		"Best race preserved",
		records.get_best_race_time(key) == 100.0
	)

	check_test(
		"Best lap updated",
		records.get_best_lap_time(key) == 30.0
	)

	check_test(
		"Different best result IDs",
		records.get_best_race_result(key).result_id
		!= records.get_best_lap_result(key).result_id
	)

	check_test(
		"One race record per session",
		records.get_race_record_count(key) == 1
	)

	check_test(
		"One lap record per session",
		records.get_lap_record_count(key) == 1
	)

	check_test(
		"Slower attempt ignored",
		not records.register_result(result_c)
	)

	check_test(
		"Duplicate result ignored",
		not records.register_result(result_a)
	)

	var result_d: RaceResult = create_result(
		"session_b",
		[32.0, 32.0, 32.0]
	)

	check_test(
		"New session registered",
		records.register_result(result_d)
	)

	check_test(
		"Two race records",
		records.get_race_record_count(key) == 2
	)

	check_test(
		"Two lap records",
		records.get_lap_record_count(key) == 2
	)

	check_test(
		"New best race time",
		records.get_best_race_time(key) == 96.0
	)

	check_test(
		"Previous best lap preserved",
		records.get_best_lap_time(key) == 30.0
	)


# ============================================================
# TRACK SEPARATION
# ============================================================

func test_track_separation() -> void:

	print("")
	print("--- TRACK SEPARATION ---")

	var records: PlayerRecords = PlayerRecords.new()

	records.register_result(
		create_result(
			"session_a",
			[30.0, 30.0, 30.0]
		)
	)

	records.register_result(
		create_result(
			"session_b",
			[20.0, 20.0, 20.0],
			"track_test_02"
		)
	)

	records.register_result(
		create_result(
			"session_c",
			[40.0, 40.0, 40.0],
			"track_test_01",
			2
		)
	)

	check_test(
		"Three independent record keys",
		records.get_tracked_circuit_count() == 3
	)

	check_test(
		"Track 01 version 1",
		records.get_best_race_time("track_test_01_v1") == 90.0
	)

	check_test(
		"Track 02 version 1",
		records.get_best_race_time("track_test_02_v1") == 60.0
	)

	check_test(
		"Track 01 version 2",
		records.get_best_race_time("track_test_01_v2") == 120.0
	)


# ============================================================
# RECORD CAPACITY
# ============================================================

func test_record_capacity() -> void:

	print("")
	print("--- RECORD CAPACITY ---")

	var records: PlayerRecords = PlayerRecords.new()

	var key: String = "track_test_01_v1"

	for index: int in range(15):

		var lap_time: float = 50.0 - float(index)

		var result: RaceResult = create_result(
			"session_%d" % index,
			[lap_time, lap_time, lap_time]
		)

		records.register_result(result)

	check_test(
		"Race records limited to 10",
		records.get_race_record_count(key) == 10
	)

	check_test(
		"Lap records limited to 10",
		records.get_lap_record_count(key) == 10
	)

	check_test(
		"Fastest race retained",
		records.get_best_race_time(key) == 108.0
	)

	check_test(
		"Fastest lap retained",
		records.get_best_lap_time(key) == 36.0
	)

	var race_records: Array[RaceResult] = (
		records.get_race_records(key)
	)

	var lap_records: Array[RaceResult] = (
		records.get_lap_records(key)
	)

	var races_sorted: bool = true
	var laps_sorted: bool = true

	for index: int in range(1, race_records.size()):

		if (
			race_records[index].total_time
			< race_records[index - 1].total_time
		):
			races_sorted = false

	for index: int in range(1, lap_records.size()):

		if (
			lap_records[index].best_lap_time
			< lap_records[index - 1].best_lap_time
		):
			laps_sorted = false

	check_test(
		"Race records correctly sorted",
		races_sorted
	)

	check_test(
		"Lap records correctly sorted",
		laps_sorted
	)

	check_test(
		"Correct tenth race record",
		race_records[9].total_time == 135.0
	)

	check_test(
		"Correct tenth lap record",
		lap_records[9].best_lap_time == 45.0
	)

	var slow_result: RaceResult = create_result(
		"slow_session",
		[100.0, 100.0, 100.0]
	)

	check_test(
		"Non-qualifying result ignored",
		not records.register_result(slow_result)
	)

	var fast_result: RaceResult = create_result(
		"fast_session",
		[25.0, 25.0, 25.0]
	)

	check_test(
		"New qualifying result accepted",
		records.register_result(fast_result)
	)

	check_test(
		"New fastest race",
		records.get_best_race_time(key) == 75.0
	)

	check_test(
		"Capacity preserved after insertion",
		records.get_race_record_count(key) == 10
	)


# ============================================================
# EQUAL TIMES
# ============================================================

func test_equal_times() -> void:

	print("")
	print("--- EQUAL TIMES ---")

	var records: PlayerRecords = PlayerRecords.new()

	var key: String = "track_test_01_v1"

	var older: RaceResult = create_result(
		"older_session",
		[30.0, 30.0, 30.0]
	)

	var newer: RaceResult = create_result(
		"newer_session",
		[30.0, 30.0, 30.0]
	)

	older.timestamp = 1000
	newer.timestamp = 2000

	records.register_result(newer)
	records.register_result(older)

	check_test(
		"Equal times preserve both sessions",
		records.get_race_record_count(key) == 2
	)

	check_test(
		"Older equal record ranked first",
		records.get_best_race_result(key).session_id
		== "older_session"
	)


# ============================================================
# DATA PROTECTION
# ============================================================

func test_data_protection() -> void:

	print("")
	print("--- DATA PROTECTION ---")

	var records: PlayerRecords = PlayerRecords.new()

	var key: String = "track_test_01_v1"

	var result: RaceResult = create_result(
		"session_a",
		[30.0, 30.0, 30.0]
	)

	records.register_result(result)

	result.total_time = 999.0

	check_test(
		"Original result modification isolated",
		records.get_best_race_time(key) == 90.0
	)

	var retrieved: RaceResult = (
		records.get_best_race_result(key)
	)

	retrieved.total_time = 500.0

	check_test(
		"Retrieved result modification isolated",
		records.get_best_race_time(key) == 90.0
	)

	var retrieved_list: Array[RaceResult] = (
		records.get_race_records(key)
	)

	retrieved_list.clear()

	check_test(
		"Retrieved array modification isolated",
		records.get_race_record_count(key) == 1
	)


# ============================================================
# INVALID RESULTS
# ============================================================

func test_invalid_results() -> void:

	print("")
	print("--- INVALID RESULTS ---")

	var records: PlayerRecords = PlayerRecords.new()

	check_test(
		"Null result rejected",
		not records.register_result(null)
	)

	var incomplete: RaceResult = RaceResult.new()

	check_test(
		"Incomplete result rejected",
		not records.register_result(incomplete)
	)

	var gp_result: RaceResult = create_result(
		"gp_session",
		[30.0, 30.0, 30.0],
		"track_test_01",
		1,
		GameTypes.GameMode.GRAND_PRIX
	)

	check_test(
		"Grand Prix result rejected",
		not records.register_result(gp_result)
	)

	check_test(
		"Invalid results create no records",
		records.get_tracked_circuit_count() == 0
	)


# ============================================================
# SERIALIZATION
# ============================================================

func test_serialization() -> void:

	print("")
	print("--- SERIALIZATION ---")

	var records: PlayerRecords = PlayerRecords.new()

	var key: String = "track_test_01_v1"

	var result_a: RaceResult = create_result(
		"session_a",
		[34.0, 33.0, 33.0]
	)

	var result_b: RaceResult = create_result(
		"session_a",
		[35.0, 30.0, 38.0]
	)

	records.register_result(result_a)
	records.register_result(result_b)

	var saved_data: Dictionary = records.to_dictionary()

	var json_text: String = JSON.stringify(saved_data)

	var parsed_data: Variant = JSON.parse_string(json_text)

	var restored: PlayerRecords = PlayerRecords.new()

	var loaded: bool = false

	if parsed_data is Dictionary:

		loaded = restored.load_from_dictionary(parsed_data)

	check_test(
		"JSON restoration successful",
		loaded
	)

	check_test(
		"Restored best race time",
		restored.get_best_race_time(key) == 100.0
	)

	check_test(
		"Restored best lap time",
		restored.get_best_lap_time(key) == 30.0
	)

	var restored_race: RaceResult = (
		restored.get_best_race_result(key)
	)

	var restored_lap: RaceResult = (
		restored.get_best_lap_result(key)
	)

	check_test(
		"Restored race result ID",
		restored_race != null
		and restored_race.result_id == result_a.result_id
	)

	check_test(
		"Restored lap result ID",
		restored_lap != null
		and restored_lap.result_id == result_b.result_id
	)

	var invalid_data: Dictionary = saved_data.duplicate(true)

	invalid_data["data_version"] = 999

	check_test(
		"Unsupported data version rejected",
		not restored.load_from_dictionary(invalid_data)
	)

	check_test(
		"Records preserved after failed load",
		restored.get_best_race_time(key) == 100.0
	)

	var corrupted_data: Dictionary = saved_data.duplicate(true)

	corrupted_data["tracks"][key]["race_records"][0]["total_time"] = -10.0

	check_test(
		"Corrupted result rejected",
		not restored.load_from_dictionary(corrupted_data)
	)

	check_test(
		"Records preserved after corrupted load",
		restored.get_best_lap_time(key) == 30.0
	)


# ============================================================
# RESET
# ============================================================

func test_reset() -> void:

	print("")
	print("--- RESET ---")

	var records: PlayerRecords = PlayerRecords.new()

	records.register_result(
		create_result(
			"session_a",
			[30.0, 30.0, 30.0]
		)
	)

	records.register_result(
		create_result(
			"session_b",
			[20.0, 20.0, 20.0],
			"track_test_02"
		)
	)

	check_test(
		"Individual track reset successful",
		records.reset_track_records("track_test_01_v1")
	)

	check_test(
		"Selected track records removed",
		not records.has_track_records("track_test_01_v1")
	)

	check_test(
		"Other track records preserved",
		records.has_track_records("track_test_02_v1")
	)

	check_test(
		"Missing track reset rejected",
		not records.reset_track_records("unknown_track")
	)

	records.reset_all_records()

	check_test(
		"All records removed",
		records.get_tracked_circuit_count() == 0
	)

	check_test(
		"Empty records serialized",
		records.to_dictionary()["tracks"].is_empty()
	)


# ============================================================
# TIME TRIAL MANAGER
# ============================================================

func test_time_trial_manager() -> void:

	print("")
	print("--- TIME TRIAL MANAGER ---")

	var manager: TimeTrialManager = TimeTrialManager.new()

	add_child(manager)

	var rules: RaceRules = preload(
		"res://Data/RaceRules/RULES_TimeTrial.tres"
	)

	var initialized: bool = manager.initialize(rules)

	var started: bool = false

	if initialized:

		started = manager.start_mode()

	check_test(
		"Time Trial Manager initialized",
		initialized and started
	)

	var result_a: RaceResult = create_result(
		manager.session_id,
		[34.0, 33.0, 33.0]
	)

	var result_b: RaceResult = create_result(
		manager.session_id,
		[35.0, 30.0, 38.0]
	)

	var first_attempt: bool = manager.start_attempt()

	var first_completed: bool = (
		manager.complete_attempt_with_result(result_a)
	)

	check_test(
		"First structured attempt accepted",
		first_attempt and first_completed
	)

	var second_attempt: bool = manager.start_attempt()

	var second_completed: bool = (
		manager.complete_attempt_with_result(result_b)
	)

	check_test(
		"Second structured attempt accepted",
		second_attempt and second_completed
	)

	check_test(
		"Manager preserves best race result",
		manager.session_best_race_result != null
		and manager.session_best_race_result.result_id
		== result_a.result_id
	)

	check_test(
		"Manager preserves independent best lap result",
		manager.session_best_lap_result != null
		and manager.session_best_lap_result.result_id
		== result_b.result_id
	)

	manager.finish_mode()
	manager.queue_free()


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

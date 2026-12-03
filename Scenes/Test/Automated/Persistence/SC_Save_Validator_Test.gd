
extends Node


# ============================================================
# CONFIGURATION
# ============================================================

const RECORD_KEY: String = "track_test_01_v1"

var validator: SaveValidator = SaveValidator.new()
var storage: SaveStorage = SaveStorage.new()
var transaction: SaveTransaction = SaveTransaction.new()

var passed_tests: int = 0
var failed_tests: int = 0


# ============================================================
# EXECUTION
# ============================================================

func _ready() -> void:

	print("")
	print("========== SAVE VALIDATOR TEST ==========")

	test_valid_results()
	test_invalid_result_types()
	test_invalid_result_values()
	test_invalid_lap_history()
	test_valid_leaderboards()
	test_invalid_structure()
	test_invalid_leaderboards()
	test_result_consistency()
	test_independent_leaderboards()
	test_transaction_integration()

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed_tests)
	print("Failed: ", failed_tests)
	print("Total: ", passed_tests + failed_tests)
	print("==================================")


# ============================================================
# TEST DATA
# ============================================================

func create_result(
	session_id: String,
	times: Array[float],
	mode: GameTypes.GameMode = GameTypes.GameMode.TIME_TRIAL
) -> RaceResult:

	var result: RaceResult = RaceResult.new()

	result.session_id = session_id
	result.track_id = "track_test_01"
	result.track_version = 1
	result.participant_id = "local_player_01"
	result.game_mode = mode
	result.expected_laps = times.size()

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	for lap_time: float in times:

		result.add_lap_time(lap_time)

	var position: int = (
		0
		if mode == GameTypes.GameMode.TIME_TRIAL
		else 1
	)

	result.complete_result(
		result.get_accumulated_lap_time(),
		position
	)

	return result


func create_result_data() -> Dictionary:

	var result: RaceResult = create_result(
		"session_a",
		[34.0, 33.0, 33.0]
	)

	return result.to_dictionary()


func create_records_data() -> Dictionary:

	var records: PlayerRecords = PlayerRecords.new()

	records.register_result(
		create_result(
			"session_a",
			[34.0, 33.0, 33.0]
		)
	)

	records.register_result(
		create_result(
			"session_b",
			[32.0, 32.0, 32.0]
		)
	)

	return records.to_dictionary()


func get_category(
	data: Dictionary,
	category: String
) -> Array:

	return data["tracks"][RECORD_KEY][category]


# ============================================================
# VALID RESULTS
# ============================================================

func test_valid_results() -> void:

	print("")
	print("--- VALID RESULTS ---")

	var data: Dictionary = create_result_data()

	check_test(
		"Valid Time Trial result accepted",
		validator.validate_race_result(data)
	)

	check_test(
		"No validation error for valid result",
		validator.last_error.is_empty()
	)

	var parsed: Variant = JSON.parse_string(
		JSON.stringify(data, "", true, true)
	)

	check_test(
		"JSON roundtrip result accepted",
		parsed is Dictionary
		and validator.validate_race_result(parsed)
	)

	var gp_result: RaceResult = create_result(
		"gp_session",
		[34.0, 33.0, 33.0],
		GameTypes.GameMode.GRAND_PRIX
	)

	check_test(
		"Valid Grand Prix result accepted",
		validator.validate_race_result(
			gp_result.to_dictionary()
		)
	)


# ============================================================
# INVALID RESULT TYPES
# ============================================================

func test_invalid_result_types() -> void:

	print("")
	print("--- INVALID RESULT TYPES ---")

	reject_result_field(
		"Numeric result ID rejected",
		"result_id",
		123
	)

	reject_result_field(
		"Boolean session ID rejected",
		"session_id",
		true
	)

	reject_result_field(
		"Numeric track ID rejected",
		"track_id",
		123
	)

	reject_result_field(
		"Null participant ID rejected",
		"participant_id",
		null
	)

	reject_result_field(
		"String track version rejected",
		"track_version",
		"1"
	)

	reject_result_field(
		"Fractional track version rejected",
		"track_version",
		1.5
	)

	reject_result_field(
		"String game mode rejected",
		"game_mode",
		"0"
	)

	reject_result_field(
		"String timestamp rejected",
		"timestamp",
		"1000"
	)

	reject_result_field(
		"String total time rejected",
		"total_time",
		"100.0"
	)

	reject_result_field(
		"Boolean best lap rejected",
		"best_lap_time",
		true
	)

	reject_result_field(
		"Fractional completed laps rejected",
		"completed_laps",
		3.5
	)

	reject_result_field(
		"Fractional expected laps rejected",
		"expected_laps",
		3.5
	)

	reject_result_field(
		"Fractional finish position rejected",
		"finish_position",
		0.5
	)

	reject_result_field(
		"Numeric completion flag rejected",
		"is_completed",
		1
	)

	reject_result_field(
		"Array vehicle build rejected",
		"vehicle_build",
		[]
	)

	reject_result_field(
		"Dictionary lap history rejected",
		"lap_times",
		{}
	)


# ============================================================
# INVALID RESULT VALUES
# ============================================================

func test_invalid_result_values() -> void:

	print("")
	print("--- INVALID RESULT VALUES ---")

	reject_result_field(
		"Empty result ID rejected",
		"result_id",
		""
	)

	reject_result_field(
		"Whitespace session ID rejected",
		"session_id",
		"   "
	)

	reject_result_field(
		"Negative track version rejected",
		"track_version",
		-1
	)

	reject_result_field(
		"Unknown game mode rejected",
		"game_mode",
		999
	)

	reject_result_field(
		"Zero timestamp rejected",
		"timestamp",
		0
	)

	reject_result_field(
		"Negative total time rejected",
		"total_time",
		-100.0
	)

	reject_result_field(
		"Infinite total time rejected",
		"total_time",
		INF
	)

	reject_result_field(
		"NaN best lap rejected",
		"best_lap_time",
		NAN
	)

	reject_result_field(
		"Zero expected laps rejected",
		"expected_laps",
		0
	)

	reject_result_field(
		"Incomplete result rejected",
		"is_completed",
		false
	)

	reject_result_field(
		"Time Trial ranking position rejected",
		"finish_position",
		1
	)

	reject_result_field(
		"Unsafe integer rejected",
		"timestamp",
		9007199254740992
	)

	var data: Dictionary = create_result_data()

	data.erase("vehicle_build")

	check_test(
		"Missing vehicle build rejected",
		not validator.validate_race_result(data)
	)

	data = create_result_data()

	data.erase("track_version")

	check_test(
		"Missing track version rejected",
		not validator.validate_race_result(data)
	)


# ============================================================
# INVALID LAP HISTORY
# ============================================================

func test_invalid_lap_history() -> void:

	print("")
	print("--- INVALID LAP HISTORY ---")

	reject_result_field(
		"Empty lap history rejected",
		"lap_times",
		[]
	)

	reject_result_field(
		"Missing lap rejected",
		"lap_times",
		[34.0, 33.0]
	)

	reject_result_field(
		"Extra lap rejected",
		"lap_times",
		[34.0, 33.0, 33.0, 33.0]
	)

	reject_result_field(
		"String lap time rejected",
		"lap_times",
		[34.0, "33.0", 33.0]
	)

	reject_result_field(
		"Negative lap time rejected",
		"lap_times",
		[34.0, -33.0, 33.0]
	)

	reject_result_field(
		"Zero lap time rejected",
		"lap_times",
		[34.0, 0.0, 33.0]
	)

	reject_result_field(
		"Incorrect best lap rejected",
		"best_lap_time",
		30.0
	)

	reject_result_field(
		"Incorrect total time rejected",
		"total_time",
		110.0
	)

	reject_result_field(
		"Incorrect completed lap count rejected",
		"completed_laps",
		2
	)


# ============================================================
# VALID LEADERBOARDS
# ============================================================

func test_valid_leaderboards() -> void:

	print("")
	print("--- VALID LEADERBOARDS ---")

	var empty_records: PlayerRecords = PlayerRecords.new()

	check_test(
		"Empty PlayerRecords accepted",
		validator.validate_player_records(
			empty_records.to_dictionary()
		)
	)

	var data: Dictionary = create_records_data()

	check_test(
		"Valid leaderboards accepted",
		validator.validate_player_records(data)
	)

	var parsed: Variant = JSON.parse_string(
		JSON.stringify(data, "", true, true)
	)

	check_test(
		"JSON leaderboards accepted",
		parsed is Dictionary
		and validator.validate_player_records(parsed)
	)

	check_test(
		"Validation error cleared after success",
		validator.last_error.is_empty()
	)


# ============================================================
# INVALID SAVE STRUCTURE
# ============================================================

func test_invalid_structure() -> void:

	print("")
	print("--- INVALID SAVE STRUCTURE ---")

	var data: Dictionary = create_records_data()

	data["data_version"] = "1"

	check_test(
		"String data version rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["data_version"] = 2

	check_test(
		"Incompatible data version rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data.erase("data_version")

	check_test(
		"Missing data version rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["tracks"] = []

	check_test(
		"Invalid tracks structure rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["tracks"][RECORD_KEY] = []

	check_test(
		"Invalid track structure rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["tracks"][RECORD_KEY].erase(
		PlayerRecords.RACE_RECORDS
	)

	check_test(
		"Missing race leaderboard rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["tracks"][RECORD_KEY][
		PlayerRecords.LAP_RECORDS
	] = {}

	check_test(
		"Invalid lap leaderboard rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	data["tracks"][""] = {
		"race_records": [],
		"lap_records": []
	}

	check_test(
		"Empty record key rejected",
		not validator.validate_player_records(data)
	)


# ============================================================
# INVALID LEADERBOARDS
# ============================================================

func test_invalid_leaderboards() -> void:

	print("")
	print("--- INVALID LEADERBOARDS ---")

	var data: Dictionary = create_records_data()

	var races: Array = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races.append("invalid result")

	check_test(
		"Invalid leaderboard entry rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races[1]["session_id"] = races[0]["session_id"]

	check_test(
		"Duplicate session rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races[1]["result_id"] = races[0]["result_id"]

	check_test(
		"Duplicate result ID rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races[0]["track_id"] = "wrong_track"

	check_test(
		"Incorrect track ID rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races[0]["track_version"] = 2

	check_test(
		"Incorrect track version rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races.reverse()

	check_test(
		"Incorrect race leaderboard order rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	var laps: Array = get_category(
		data,
		PlayerRecords.LAP_RECORDS
	)

	laps.reverse()

	check_test(
		"Incorrect lap leaderboard order rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	var gp_result: RaceResult = create_result(
		"gp_session",
		[34.0, 33.0, 33.0],
		GameTypes.GameMode.GRAND_PRIX
	)

	races.append(gp_result.to_dictionary())

	check_test(
		"Grand Prix result in Time Trial rejected",
		not validator.validate_player_records(data)
	)

	data = create_records_data()

	races = get_category(
		data,
		PlayerRecords.RACE_RECORDS
	)

	races.clear()

	for index: int in range(
		GameConstants.MAX_RECORDS_PER_TRACK + 1
	):

		var lap_time: float = 30.0 + float(index)

		var result: RaceResult = create_result(
			"capacity_session_" + str(index),
			[lap_time, lap_time, lap_time]
		)

		races.append(result.to_dictionary())

	check_test(
		"Leaderboard above capacity rejected",
		not validator.validate_player_records(data)
	)


# ============================================================
# RESULT CONSISTENCY
# ============================================================

func test_result_consistency() -> void:

	print("")
	print("--- RESULT CONSISTENCY ---")

	var data: Dictionary = create_records_data()

	var laps: Array = get_category(
		data,
		PlayerRecords.LAP_RECORDS
	)

	laps[0]["vehicle_build"]["build_id"] = (
		"conflicting_vehicle"
	)

	check_test(
		"Conflicting result content rejected",
		not validator.validate_player_records(data)
	)

	check_test(
		"Validation error is available",
		not validator.last_error.is_empty()
	)

	data = create_records_data()

	check_test(
		"Identical result in both leaderboards accepted",
		validator.validate_player_records(data)
	)


# ============================================================
# INDEPENDENT LEADERBOARDS
# ============================================================

func test_independent_leaderboards() -> void:

	print("")
	print("--- INDEPENDENT LEADERBOARDS ---")

	var records: PlayerRecords = PlayerRecords.new()

	var race_result: RaceResult = create_result(
		"same_session",
		[34.0, 33.0, 33.0]
	)

	var lap_result: RaceResult = create_result(
		"same_session",
		[35.0, 30.0, 38.0]
	)

	records.register_result(race_result)
	records.register_result(lap_result)

	check_test(
		"Independent race best preserved",
		records.get_best_race_result(
			RECORD_KEY
		).result_id == race_result.result_id
	)

	check_test(
		"Independent lap best preserved",
		records.get_best_lap_result(
			RECORD_KEY
		).result_id == lap_result.result_id
	)

	check_test(
		"Different results from same session accepted",
		validator.validate_player_records(
			records.to_dictionary()
		)
	)


# ============================================================
# TRANSACTION INTEGRATION
# ============================================================

func test_transaction_integration() -> void:

	print("")
	print("--- TRANSACTION INTEGRATION ---")

	var directory: String = (
		"user://automated_tests/save_validator/"
		+ RaceResult.generate_unique_id()
	)

	var path: String = directory + "/records.json"

	var data: Dictionary = create_records_data()

	check_test(
		"Strictly validated save successful",
		transaction.save(
			path,
			data,
			PlayerRecords.DATA_VERSION,
			validator.validate_player_records
		)
	)

	var loaded: Dictionary = transaction.load(
		path,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)

	check_test(
		"Strictly validated load successful",
		transaction.was_successful()
	)

	check_test(
		"Loaded records remain valid",
		validator.validate_player_records(loaded)
	)

	check_test(
		"Second valid save creates backup",
		transaction.save(
			path,
			data,
			PlayerRecords.DATA_VERSION,
			validator.validate_player_records
		)
	)

	var invalid_data: Dictionary = data.duplicate(true)

	var races: Array = get_category(
		invalid_data,
		PlayerRecords.RACE_RECORDS
	)

	races[0]["total_time"] = "96.0"

	check_test(
		"Invalid transaction refused",
		not transaction.save(
			path,
			invalid_data,
			PlayerRecords.DATA_VERSION,
			validator.validate_player_records
		)
	)

	check_test(
		"Invalid transaction status reported",
		transaction.last_status
		== SaveTransaction.Status.INVALID_DATA
	)

	check_test(
		"Primary preserved after invalid transaction",
		validator.validate_player_records(
			storage.read_json(path)
		)
	)

	# Bypass the transaction to simulate a JSON file
	# that is readable but contains invalid records.

	check_test(
		"Semantically corrupted primary created",
		storage.write_json(path, invalid_data)
	)

	var recovered: Dictionary = transaction.load(
		path,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)

	check_test(
		"Semantic corruption triggers backup recovery",
		transaction.last_status
		== SaveTransaction.Status.RECOVERED_BACKUP
	)

	check_test(
		"Recovered records are valid",
		validator.validate_player_records(recovered)
	)

	check_test(
		"Restored primary is valid",
		validator.validate_player_records(
			storage.read_json(path)
		)
	)

	check_test(
		"Isolated transaction files removed",
		cleanup_directory(directory)
	)


# ============================================================
# CLEANUP
# ============================================================

func cleanup_directory(path: String) -> bool:

	var absolute_path: String = (
		ProjectSettings.globalize_path(path)
	)

	var directory: DirAccess = DirAccess.open(
		absolute_path
	)

	if directory == null:
		return false

	var success: bool = true

	for file_name: String in directory.get_files():

		var file_path: String = (
			absolute_path.path_join(file_name)
		)

		if DirAccess.remove_absolute(file_path) != OK:

			success = false

	if DirAccess.remove_absolute(absolute_path) != OK:

		success = false

	return success


# ============================================================
# TEST HELPERS
# ============================================================

func reject_result_field(
	test_name: String,
	field: String,
	value: Variant
) -> void:

	var data: Dictionary = create_result_data()

	data[field] = value

	check_test(
		test_name,
		not validator.validate_race_result(data)
	)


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
		print("Validator error: ", validator.last_error)

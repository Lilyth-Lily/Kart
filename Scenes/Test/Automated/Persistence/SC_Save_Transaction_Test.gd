
extends Node


# ============================================================
# CONFIGURATION
# ============================================================

const DATA_VERSION: int = 1

var storage: SaveStorage = SaveStorage.new()
var transaction: SaveTransaction = SaveTransaction.new()

var test_directory: String = ""

var passed_tests: int = 0
var failed_tests: int = 0


# ============================================================
# EXECUTION
# ============================================================

func _ready() -> void:

	test_directory = (
		"user://automated_tests/save_transaction/"
		+ RaceResult.generate_unique_id()
	)

	print("")
	print("========== SAVE TRANSACTION TEST ==========")
	print("Test directory: ", test_directory)

	test_first_launch()
	test_first_save()
	test_backup_rotation()
	test_invalid_data()
	test_interrupted_write()
	test_corrupted_primary()
	test_missing_primary()
	test_interrupted_commit()
	test_temporary_recovery()
	test_incompatible_primary()
	test_incompatible_backup()
	test_incompatible_temporary()
	test_unrecoverable_files()
	test_player_records()

	cleanup_tests()

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed_tests)
	print("Failed: ", failed_tests)
	print("Total: ", passed_tests + failed_tests)
	print("==================================")


# ============================================================
# TEST DATA
# ============================================================

func create_data(value: int) -> Dictionary:

	return {
		"data_version": DATA_VERSION,
		"value": value
	}


func validate_test_data(data: Dictionary) -> bool:

	if not data.has("value"):
		return false

	var value: Variant = data["value"]

	if not (value is int or value is float):
		return false

	var number: float = float(value)

	return (
		is_finite(number)
		and number >= 0.0
		and number == floorf(number)
	)


func get_test_path(test_name: String) -> String:

	return (
		test_directory
		+ "/"
		+ test_name
		+ "/data.json"
	)


func save_value(path: String, value: int) -> bool:

	return transaction.save(
		path,
		create_data(value),
		DATA_VERSION,
		validate_test_data
	)


func load_value(path: String) -> Dictionary:

	return transaction.load(
		path,
		DATA_VERSION,
		validate_test_data
	)


func read_value(path: String) -> int:

	var data: Dictionary = storage.read_json(path)

	if not storage.was_successful():
		return -1

	return int(data.get("value", -1))


# ============================================================
# FIRST LAUNCH
# ============================================================

func test_first_launch() -> void:

	print("")
	print("--- FIRST LAUNCH ---")

	var path: String = get_test_path("first_launch")

	var data: Dictionary = load_value(path)

	check_test(
		"Missing save returns empty data",
		data.is_empty()
	)

	check_test(
		"Missing save status reported",
		transaction.last_status
		== SaveTransaction.Status.FILE_NOT_FOUND
	)

	check_test(
		"No primary file created during load",
		not storage.file_exists(path)
	)


# ============================================================
# FIRST SAVE
# ============================================================

func test_first_save() -> void:

	print("")
	print("--- FIRST SAVE ---")

	var path: String = get_test_path("first_save")

	check_test(
		"First save successful",
		save_value(path, 100)
	)

	check_test(
		"Primary file created",
		storage.file_exists(path)
	)

	check_test(
		"No unnecessary backup created",
		not storage.file_exists(path + ".bak")
	)

	check_test(
		"Temporary file removed after commit",
		not storage.file_exists(path + ".tmp")
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Saved data restored",
		data.get("value") == 100
	)

	check_test(
		"Normal load status reported",
		transaction.last_status
		== SaveTransaction.Status.SUCCESS
	)


# ============================================================
# BACKUP ROTATION
# ============================================================

func test_backup_rotation() -> void:

	print("")
	print("--- BACKUP ROTATION ---")

	var path: String = get_test_path("backup_rotation")

	check_test(
		"Initial save successful",
		save_value(path, 100)
	)

	check_test(
		"Second save successful",
		save_value(path, 200)
	)

	check_test(
		"Primary contains newest data",
		read_value(path) == 200
	)

	check_test(
		"Backup contains previous data",
		read_value(path + ".bak") == 100
	)

	check_test(
		"Third save successful",
		save_value(path, 300)
	)

	check_test(
		"Primary updated again",
		read_value(path) == 300
	)

	check_test(
		"Backup correctly replaced",
		read_value(path + ".bak") == 200
	)

	check_test(
		"No temporary file remaining",
		not storage.file_exists(path + ".tmp")
	)


# ============================================================
# INVALID DATA
# ============================================================

func test_invalid_data() -> void:

	print("")
	print("--- INVALID DATA ---")

	var path: String = get_test_path("invalid_data")

	check_test(
		"Initial valid save created",
		save_value(path, 100)
	)

	check_test(
		"Invalid value rejected",
		not save_value(path, -100)
	)

	check_test(
		"Invalid data status reported",
		transaction.last_status
		== SaveTransaction.Status.INVALID_DATA
	)

	check_test(
		"Original primary preserved",
		read_value(path) == 100
	)

	check_test(
		"Invalid write did not create temporary file",
		not storage.file_exists(path + ".tmp")
	)


# ============================================================
# INTERRUPTED WRITE
# ============================================================

func test_interrupted_write() -> void:

	print("")
	print("--- INTERRUPTED WRITE ---")

	var path: String = get_test_path("interrupted_write")

	check_test(
		"Valid primary created",
		save_value(path, 100)
	)

	check_test(
		"Incomplete temporary file created",
		write_raw_text(path + ".tmp", "{\"data_version\":")
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Valid primary preferred",
		data.get("value") == 100
	)

	check_test(
		"No recovery required",
		transaction.last_status
		== SaveTransaction.Status.SUCCESS
	)

	check_test(
		"Saving after interrupted write succeeds",
		save_value(path, 200)
	)

	check_test(
		"New primary correctly installed",
		read_value(path) == 200
	)


# ============================================================
# CORRUPTED PRIMARY
# ============================================================

func test_corrupted_primary() -> void:

	print("")
	print("--- CORRUPTED PRIMARY ---")

	var path: String = get_test_path("corrupted_primary")

	check_test(
		"Initial save created",
		save_value(path, 100)
	)

	check_test(
		"Backup created",
		save_value(path, 200)
	)

	check_test(
		"Primary deliberately corrupted",
		write_raw_text(path, "{ corrupted json")
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Backup data recovered",
		data.get("value") == 100
	)

	check_test(
		"Backup recovery status reported",
		transaction.last_status
		== SaveTransaction.Status.RECOVERED_BACKUP
	)

	check_test(
		"Recovery source correctly reported",
		transaction.last_source_path == path + ".bak"
	)

	check_test(
		"Primary restored on disk",
		read_value(path) == 100
	)

	check_test(
		"Backup preserved",
		read_value(path + ".bak") == 100
	)

	check_test(
		"Corrupted primary archived",
		count_corrupted_files(path) == 1
	)


# ============================================================
# MISSING PRIMARY
# ============================================================

func test_missing_primary() -> void:

	print("")
	print("--- MISSING PRIMARY ---")

	var path: String = get_test_path("missing_primary")

	check_test(
		"Backup fixture created",
		storage.write_json(
			path + ".bak",
			create_data(100)
		)
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Missing primary recovered from backup",
		data.get("value") == 100
	)

	check_test(
		"Recovery status correct",
		transaction.last_status
		== SaveTransaction.Status.RECOVERED_BACKUP
	)

	check_test(
		"Primary reconstructed",
		read_value(path) == 100
	)


# ============================================================
# INTERRUPTED COMMIT
# ============================================================

func test_interrupted_commit() -> void:

	print("")
	print("--- INTERRUPTED COMMIT ---")

	var path: String = get_test_path("interrupted_commit")

	check_test(
		"Previous backup fixture created",
		storage.write_json(
			path + ".bak",
			create_data(100)
		)
	)

	check_test(
		"Verified temporary fixture created",
		storage.write_json(
			path + ".tmp",
			create_data(200)
		)
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Newest temporary data recovered",
		data.get("value") == 200
	)

	check_test(
		"Temporary recovery status reported",
		transaction.last_status
		== SaveTransaction.Status.RECOVERED_TEMPORARY
	)

	check_test(
		"Primary restored with newest data",
		read_value(path) == 200
	)

	check_test(
		"Previous backup preserved",
		read_value(path + ".bak") == 100
	)

	check_test(
		"Saving after recovery succeeds",
		save_value(path, 300)
	)

	check_test(
		"Recovered primary becomes backup",
		read_value(path + ".bak") == 200
	)

	check_test(
		"Temporary file consumed by next save",
		not storage.file_exists(path + ".tmp")
	)


# ============================================================
# TEMPORARY RECOVERY
# ============================================================

func test_temporary_recovery() -> void:

	print("")
	print("--- TEMPORARY RECOVERY ---")

	var path: String = get_test_path("temporary_recovery")

	check_test(
		"Corrupted primary fixture created",
		write_raw_text(path, "{ invalid")
	)

	check_test(
		"Valid temporary fixture created",
		storage.write_json(
			path + ".tmp",
			create_data(200)
		)
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Temporary file used as last recovery source",
		data.get("value") == 200
	)

	check_test(
		"Temporary recovery status correct",
		transaction.last_status
		== SaveTransaction.Status.RECOVERED_TEMPORARY
	)

	check_test(
		"Primary restored",
		read_value(path) == 200
	)


# ============================================================
# INCOMPATIBLE PRIMARY
# ============================================================

func test_incompatible_primary() -> void:

	print("")
	print("--- INCOMPATIBLE PRIMARY ---")

	var path: String = get_test_path("incompatible_primary")

	var future_data: Dictionary = {
		"data_version": 2,
		"value": 999
	}

	check_test(
		"Future version fixture created",
		storage.write_json(path, future_data)
	)

	check_test(
		"Compatible backup fixture created",
		storage.write_json(
			path + ".bak",
			create_data(100)
		)
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Incompatible primary not loaded",
		data.is_empty()
	)

	check_test(
		"Incompatible version reported",
		transaction.last_status
		== SaveTransaction.Status.INCOMPATIBLE_VERSION
	)

	check_test(
		"Overwriting incompatible primary refused",
		not save_value(path, 200)
	)

	var preserved: Dictionary = storage.read_json(path)

	check_test(
		"Future version preserved",
		preserved.get("data_version") == 2
		and preserved.get("value") == 999
	)

	check_test(
		"Existing backup preserved",
		read_value(path + ".bak") == 100
	)


# ============================================================
# INCOMPATIBLE BACKUP
# ============================================================

func test_incompatible_backup() -> void:

	print("")
	print("--- INCOMPATIBLE BACKUP ---")

	var path: String = get_test_path("incompatible_backup")

	check_test(
		"Compatible primary created",
		save_value(path, 100)
	)

	check_test(
		"Incompatible backup created",
		storage.write_json(
			path + ".bak",
			{
				"data_version": 2,
				"value": 999
			}
		)
	)

	var data: Dictionary = load_value(path)

	check_test(
		"Compatible primary remains readable",
		data.get("value") == 100
	)

	check_test(
		"Save refused to protect future backup",
		not save_value(path, 200)
	)

	check_test(
		"Incompatible backup status reported",
		transaction.last_status
		== SaveTransaction.Status.INCOMPATIBLE_VERSION
	)

	check_test(
		"Primary preserved",
		read_value(path) == 100
	)

	check_test(
		"Future backup preserved",
		read_value(path + ".bak") == 999
	)


# ============================================================
# INCOMPATIBLE TEMPORARY
# ============================================================

func test_incompatible_temporary() -> void:

	print("")
	print("--- INCOMPATIBLE TEMPORARY ---")

	var path: String = get_test_path(
		"incompatible_temporary"
	)

	check_test(
		"Compatible primary created",
		save_value(path, 100)
	)

	check_test(
		"Incompatible temporary created",
		storage.write_json(
			path + ".tmp",
			{
				"data_version": 2,
				"value": 999
			}
		)
	)

	check_test(
		"Save refused to protect future temporary",
		not save_value(path, 200)
	)

	check_test(
		"Incompatible temporary status reported",
		transaction.last_status
		== SaveTransaction.Status.INCOMPATIBLE_VERSION
	)

	check_test(
		"Original primary preserved",
		read_value(path) == 100
	)

	check_test(
		"Future temporary preserved",
		read_value(path + ".tmp") == 999
	)


# ============================================================
# UNRECOVERABLE FILES
# ============================================================

func test_unrecoverable_files() -> void:

	print("")
	print("--- UNRECOVERABLE FILES ---")

	var path: String = get_test_path("unrecoverable_files")

	check_test(
		"Corrupted primary created",
		write_raw_text(path, "{ invalid primary")
	)

	check_test(
		"Corrupted backup created",
		write_raw_text(path + ".bak", "{ invalid backup")
	)

	check_test(
		"Corrupted temporary created",
		write_raw_text(path + ".tmp", "{ invalid temporary")
	)

	var data: Dictionary = load_value(path)

	check_test(
		"No invalid data returned",
		data.is_empty()
	)

	check_test(
		"Recovery failure reported",
		transaction.last_status
		== SaveTransaction.Status.RECOVERY_FAILED
	)

	check_test(
		"Automatic overwrite refused",
		not save_value(path, 100)
	)

	check_test(
		"Corrupted primary preserved",
		FileAccess.get_file_as_string(path)
		== "{ invalid primary"
	)

	check_test(
		"Corrupted backup preserved",
		FileAccess.get_file_as_string(path + ".bak")
		== "{ invalid backup"
	)

	check_test(
		"Corrupted temporary preserved",
		FileAccess.get_file_as_string(path + ".tmp")
		== "{ invalid temporary"
	)


# ============================================================
# PLAYER RECORDS INTEGRATION
# ============================================================

func validate_records(data: Dictionary) -> bool:

	var records: PlayerRecords = PlayerRecords.new()

	return records.load_from_dictionary(data)


func test_player_records() -> void:

	print("")
	print("--- PLAYER RECORDS INTEGRATION ---")

	var path: String = get_test_path("player_records")

	var records: PlayerRecords = PlayerRecords.new()

	var result: RaceResult = RaceResult.new()

	result.session_id = "transaction_test_session"
	result.track_id = "track_test_01"
	result.track_version = 1
	result.participant_id = "local_player_01"
	result.game_mode = GameTypes.GameMode.TIME_TRIAL
	result.expected_laps = 3

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	result.add_lap_time(34.0)
	result.add_lap_time(33.0)
	result.add_lap_time(33.0)

	check_test(
		"RaceResult completed",
		result.complete_result(100.0)
	)

	check_test(
		"RaceResult registered",
		records.register_result(result)
	)

	check_test(
		"PlayerRecords transaction saved",
		transaction.save(
			path,
			records.to_dictionary(),
			PlayerRecords.DATA_VERSION,
			validate_records
		)
	)

	var data: Dictionary = transaction.load(
		path,
		PlayerRecords.DATA_VERSION,
		validate_records
	)

	check_test(
		"PlayerRecords transaction loaded",
		transaction.was_successful()
	)

	var restored: PlayerRecords = PlayerRecords.new()

	check_test(
		"PlayerRecords reconstructed",
		restored.load_from_dictionary(data)
	)

	var key: String = "track_test_01_v1"

	check_test(
		"Race leaderboard preserved",
		restored.get_race_record_count(key) == 1
	)

	check_test(
		"Lap leaderboard preserved",
		restored.get_lap_record_count(key) == 1
	)

	check_test(
		"Total race time preserved",
		is_equal_approx(
			restored.get_best_race_time(key),
			100.0
		)
	)

	check_test(
		"Best lap time preserved",
		is_equal_approx(
			restored.get_best_lap_time(key),
			33.0
		)
	)

	var restored_result: RaceResult = (
		restored.get_best_race_result(key)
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
# FILE HELPERS
# ============================================================

func write_raw_text(
	path: String,
	content: String
) -> bool:

	if not storage.ensure_directory(path):
		return false

	var file: FileAccess = FileAccess.open(
		path,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(content)
	file.flush()

	var success: bool = file.get_error() == OK

	file.close()

	return success


func count_corrupted_files(path: String) -> int:

	var directory: DirAccess = DirAccess.open(
		path.get_base_dir()
	)

	if directory == null:
		return 0

	var count: int = 0

	var prefix: String = (
		path.get_file() + ".corrupted."
	)

	for file_name: String in directory.get_files():

		if file_name.begins_with(prefix):
			count += 1

	return count


# ============================================================
# CLEANUP
# ============================================================

func cleanup_tests() -> void:

	print("")
	print("--- CLEANUP ---")

	var absolute_path: String = (
		ProjectSettings.globalize_path(test_directory)
	)

	check_test(
		"Isolated test directory removed",
		remove_directory_recursive(absolute_path)
	)

	check_test(
		"No isolated test files remaining",
		not DirAccess.dir_exists_absolute(absolute_path)
	)


func remove_directory_recursive(path: String) -> bool:

	var directory: DirAccess = DirAccess.open(path)

	if directory == null:
		return not DirAccess.dir_exists_absolute(path)

	var success: bool = true

	for file_name: String in directory.get_files():

		var file_path: String = path.path_join(file_name)

		if DirAccess.remove_absolute(file_path) != OK:
			success = false

	for directory_name: String in directory.get_directories():

		var child_path: String = path.path_join(
			directory_name
		)

		if not remove_directory_recursive(child_path):
			success = false

	if DirAccess.remove_absolute(path) != OK:
		success = false

	return success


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

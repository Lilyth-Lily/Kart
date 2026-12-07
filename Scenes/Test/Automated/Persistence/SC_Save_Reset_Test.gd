extends Node


# ============================================================
# DEPENDENCIES
# ============================================================

var storage: SaveStorage = SaveStorage.new()
var transaction: SaveTransaction = SaveTransaction.new()
var resetter: SaveReset = SaveReset.new()
var validator: SaveValidator = SaveValidator.new()


# ============================================================
# TEST STATE
# ============================================================

var passed: int = 0
var failed: int = 0
var test_root: String = ""


# ============================================================
# ENTRY POINT
# ============================================================

func _ready() -> void:

	test_root = (
		"user://automated_tests/save_reset/"
		+ Crypto.new().generate_random_bytes(16).hex_encode()
	)

	print("")
	print("========== SAVE RESET TESTS ==========")
	print("Test directory: ", test_root)

	if not storage.ensure_directory(
		test_root.path_join("init.json")
	):
		push_error("Unable to create test directory.")
		return

	_test_fresh_reset()
	_test_full_reset()
	_test_partial_reset()
	_test_invalid_data()
	_test_invalid_paths()
	_test_incompatible_version()
	_test_pending_reset()
	_test_corrupted_pending_reset()
	_test_save_after_reset()
	_test_no_old_recovery()
	_test_recovery_file_discovery()
	_test_cleanup()

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed)
	print("Failed: ", failed)
	print("Total: ", passed + failed)
	print("==================================")

	if failed > 0:
		push_error("SaveReset tests failed.")


# ============================================================
# TEST HELPERS
# ============================================================

func _check(
	condition: bool,
	description: String
) -> void:

	if condition:
		passed += 1
		print("[PASS] ", description)
	else:
		failed += 1
		print("[FAIL] ", description)


func _section(name: String) -> void:

	print("")
	print("---------- ", name, " ----------")


func _path(scenario: String) -> String:

	return test_root.path_join(
		scenario
	).path_join(
		"track_records.json"
	)


func _empty_records() -> Dictionary:

	return {
		"data_version": PlayerRecords.DATA_VERSION,
		"tracks": {}
	}


func _create_result(
	track_id: String,
	session_id: String,
	lap_time: float
) -> RaceResult:

	var result: RaceResult = RaceResult.new()

	result.session_id = session_id
	result.track_id = track_id
	result.track_version = 1
	result.participant_id = "local_player_01"
	result.game_mode = GameTypes.GameMode.TIME_TRIAL
	result.expected_laps = 3

	result.set_vehicle_build({
		"build_id": "test_vehicle",
		"is_prototype": true
	})

	for index: int in range(3):

		if not result.add_lap_time(lap_time):
			push_error(
				"Unable to add test lap: "
				+ str(index)
			)
			return null

	if not result.complete_result(
		lap_time * 3.0
	):
		push_error("Unable to complete test result.")
		return null

	return result


func _sample_records() -> Dictionary:

	var records: PlayerRecords = PlayerRecords.new()

	var result_a: RaceResult = _create_result(
		"track_test_01",
		"session_a",
		30.0
	)

	var result_b: RaceResult = _create_result(
		"track_test_02",
		"session_b",
		40.0
	)

	records.register_result(result_a)
	records.register_result(result_b)

	return records.to_dictionary()


func _write(
	path: String,
	data: Dictionary
) -> bool:

	return storage.write_json(path, data)


func _write_text(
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

	var result: Error = file.get_error()

	file.close()

	return result == OK


func _same_data(
	first: Dictionary,
	second: Dictionary
) -> bool:

	var first_parser: JSON = JSON.new()
	var second_parser: JSON = JSON.new()

	if first_parser.parse(
		JSON.stringify(first, "", true, true)
	) != OK:
		return false

	if second_parser.parse(
		JSON.stringify(second, "", true, true)
	) != OK:
		return false

	return (
		JSON.stringify(
			first_parser.data,
			"",
			true,
			true
		)
		==
		JSON.stringify(
			second_parser.data,
			"",
			true,
			true
		)
	)


func _reset(
	path: String,
	data: Dictionary
) -> bool:

	return resetter.reset(
		path,
		data,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)


func _resume(path: String) -> bool:

	return resetter.resume_pending_reset(
		path,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)


func _load(path: String) -> Dictionary:

	return transaction.load(
		path,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)


func _save(
	path: String,
	data: Dictionary
) -> bool:

	return transaction.save(
		path,
		data,
		PlayerRecords.DATA_VERSION,
		validator.validate_player_records
	)


# ============================================================
# TEST 01 - FRESH RESET
# ============================================================

func _test_fresh_reset() -> void:

	_section("FRESH RESET")

	var path: String = _path("fresh_reset")

	_check(
		not storage.file_exists(path),
		"No initial save exists"
	)

	_check(
		_reset(path, _empty_records()),
		"Fresh reset succeeds"
	)

	_check(
		resetter.was_successful(),
		"Reset reports success"
	)

	_check(
		storage.file_exists(path),
		"Primary save created"
	)

	_check(
		not resetter.has_pending_reset(path),
		"No pending reset remains"
	)

	_check(
		_same_data(_load(path), _empty_records()),
		"Empty records load correctly"
	)


# ============================================================
# TEST 02 - FULL RESET
# ============================================================

func _test_full_reset() -> void:

	_section("FULL RESET")

	var path: String = _path("full_reset")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Primary save created"
	)

	_check(
		_write(path + ".bak", data),
		"Backup created"
	)

	_check(
		_write(path + ".tmp", data),
		"Temporary file created"
	)

	_check(
		_write(path + ".corrupted.test", data),
		"Corrupted archive created"
	)

	_check(
		_write(path + ".recovery.test", data),
		"Recovery file created"
	)

	var settings_path: String = (
		path.get_base_dir().path_join(
			"settings.cfg"
		)
	)

	_check(
		_write_text(
			settings_path,
			"[audio]\nmaster_volume=75\n"
		),
		"Settings file created"
	)

	_check(
		_reset(path, _empty_records()),
		"Full reset succeeds"
	)

	_check(
		resetter.removed_file_count == 5,
		"Four recovery files and marker removed"
	)

	_check(
		not storage.file_exists(path + ".bak"),
		"Backup removed"
	)

	_check(
		not storage.file_exists(path + ".tmp"),
		"Temporary file removed"
	)

	_check(
		not storage.file_exists(
			path + ".corrupted.test"
		),
		"Corrupted archive removed"
	)

	_check(
		not storage.file_exists(
			path + ".recovery.test"
		),
		"Recovery file removed"
	)

	_check(
		not resetter.has_pending_reset(path),
		"Reset marker removed"
	)

	_check(
		_same_data(_load(path), _empty_records()),
		"All records removed"
	)

	_check(
		FileAccess.get_file_as_string(settings_path)
		== "[audio]\nmaster_volume=75\n",
		"Settings remain unchanged"
	)


# ============================================================
# TEST 03 - PARTIAL RESET
# ============================================================

func _test_partial_reset() -> void:

	_section("PARTIAL RESET")

	var path: String = _path("partial_reset")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Original records saved"
	)

	_check(
		_write(path + ".bak", data),
		"Original backup saved"
	)

	var replacement: PlayerRecords = (
		PlayerRecords.new()
	)

	_check(
		replacement.load_from_dictionary(data),
		"Records imported"
	)

	_check(
		replacement.reset_track_records(
			"track_test_01_v1"
		),
		"Selected circuit removed"
	)

	_check(
		_reset(
			path,
			replacement.to_dictionary()
		),
		"Partial reset succeeds"
	)

	var loaded: PlayerRecords = PlayerRecords.new()

	_check(
		loaded.load_from_dictionary(_load(path)),
		"Replacement records load"
	)

	_check(
		not loaded.has_track_records(
			"track_test_01_v1"
		),
		"Selected circuit remains removed"
	)

	_check(
		loaded.has_track_records(
			"track_test_02_v1"
		),
		"Other circuit preserved"
	)

	_check(
		is_equal_approx(
			loaded.get_best_race_time(
				"track_test_02_v1"
			),
			120.0
		),
		"Other circuit race time unchanged"
	)

	_check(
		is_equal_approx(
			loaded.get_best_lap_time(
				"track_test_02_v1"
			),
			40.0
		),
		"Other circuit lap time unchanged"
	)

	_check(
		not storage.file_exists(path + ".bak"),
		"Old backup removed"
	)


# ============================================================
# TEST 04 - INVALID DATA
# ============================================================

func _test_invalid_data() -> void:

	_section("INVALID DATA")

	var path: String = _path("invalid_data")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Original save created"
	)

	_check(
		_write(path + ".bak", data),
		"Original backup created"
	)

	_check(
		not _reset(path, {}),
		"Invalid replacement rejected"
	)

	_check(
		resetter.last_status
		== SaveReset.Status.INVALID_DATA,
		"Invalid data status returned"
	)

	_check(
		_same_data(storage.read_json(path), data),
		"Original primary preserved"
	)

	_check(
		_same_data(
			storage.read_json(path + ".bak"),
			data
		),
		"Original backup preserved"
	)

	_check(
		not resetter.has_pending_reset(path),
		"No reset marker created"
	)


# ============================================================
# TEST 05 - INVALID PATHS
# ============================================================

func _test_invalid_paths() -> void:

	_section("INVALID PATHS")

	var paths: PackedStringArray = [
		"",
		"res://invalid.json",
		"user://../invalid.json",
		"user://invalid.txt",
		"user://folder//invalid.json"
	]

	for path: String in paths:

		_check(
			not _reset(path, _empty_records()),
			"Invalid path rejected: " + path
		)

		_check(
			resetter.last_status
			== SaveReset.Status.INVALID_PATH,
			"Invalid path status returned"
		)


# ============================================================
# TEST 06 - INCOMPATIBLE VERSION
# ============================================================

func _test_incompatible_version() -> void:

	_section("INCOMPATIBLE VERSION")

	var path: String = _path("incompatible")
	var data: Dictionary = _sample_records()

	var incompatible: Dictionary = {
		"data_version": 999,
		"tracks": {}
	}

	_check(
		_write(path, incompatible),
		"Incompatible primary created"
	)

	_check(
		not _reset(path, _empty_records()),
		"Incompatible primary protected"
	)

	_check(
		resetter.last_status
		== SaveReset.Status.INCOMPATIBLE_VERSION,
		"Incompatible version status returned"
	)

	_check(
		_same_data(
			storage.read_json(path),
			incompatible
		),
		"Incompatible primary unchanged"
	)

	_check(
		not resetter.has_pending_reset(path),
		"No reset marker created"
	)

	_check(
		_write(path, data),
		"Compatible primary created"
	)

	_check(
		_write(path + ".bak", incompatible),
		"Incompatible backup created"
	)

	_check(
		not _reset(path, _empty_records()),
		"Incompatible backup protected"
	)

	_check(
		_same_data(storage.read_json(path), data),
		"Compatible primary preserved"
	)

	_check(
		_same_data(
			storage.read_json(path + ".bak"),
			incompatible
		),
		"Incompatible backup preserved"
	)


# ============================================================
# TEST 07 - PENDING RESET
# ============================================================

func _test_pending_reset() -> void:

	_section("PENDING RESET")

	var path: String = _path("pending_reset")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Original primary created"
	)

	_check(
		_write(path + ".bak", data),
		"Original backup created"
	)

	_check(
		_write(
			resetter.get_reset_path(path),
			_empty_records()
		),
		"Interrupted reset simulated"
	)

	_check(
		resetter.has_pending_reset(path),
		"Pending reset detected"
	)

	_check(
		not _reset(path, data),
		"Second reset rejected"
	)

	_check(
		resetter.last_status
		== SaveReset.Status.RESET_PENDING,
		"Pending reset status returned"
	)

	_check(
		_resume(path),
		"Interrupted reset resumed"
	)

	_check(
		not resetter.has_pending_reset(path),
		"Pending marker removed"
	)

	_check(
		not storage.file_exists(path + ".bak"),
		"Old backup removed"
	)

	_check(
		_same_data(_load(path), _empty_records()),
		"Resumed reset data loaded"
	)

	_check(
		_resume(path),
		"Resume without pending reset is safe"
	)


# ============================================================
# TEST 08 - CORRUPTED PENDING RESET
# ============================================================

func _test_corrupted_pending_reset() -> void:

	_section("CORRUPTED PENDING RESET")

	var path: String = _path("corrupted_pending")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Original primary created"
	)

	_check(
		_write(path + ".bak", data),
		"Original backup created"
	)

	_check(
		_write_text(
			resetter.get_reset_path(path),
			"{broken json"
		),
		"Corrupted marker created"
	)

	_check(
		not _resume(path),
		"Corrupted reset rejected"
	)

	_check(
		resetter.last_status
		== SaveReset.Status.VERIFICATION_FAILED,
		"Verification failure reported"
	)

	_check(
		_same_data(storage.read_json(path), data),
		"Original primary preserved"
	)

	_check(
		_same_data(
			storage.read_json(path + ".bak"),
			data
		),
		"Original backup preserved"
	)

	_check(
		resetter.has_pending_reset(path),
		"Corrupted marker retained for diagnosis"
	)


# ============================================================
# TEST 09 - SAVE AFTER RESET
# ============================================================

func _test_save_after_reset() -> void:

	_section("SAVE AFTER RESET")

	var path: String = _path("save_after_reset")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Old records created"
	)

	_check(
		_reset(path, _empty_records()),
		"Records reset"
	)

	var records: PlayerRecords = PlayerRecords.new()

	_check(
		records.register_result(
			_create_result(
				"track_test_01",
				"new_session",
				25.0
			)
		),
		"New result registered"
	)

	_check(
		_save(path, records.to_dictionary()),
		"New records saved"
	)

	_check(
		_same_data(
			_load(path),
			records.to_dictionary()
		),
		"New records loaded"
	)

	_check(
		storage.file_exists(path + ".bak"),
		"New backup created"
	)

	_check(
		_same_data(
			storage.read_json(path + ".bak"),
			_empty_records()
		),
		"New backup contains only reset data"
	)

	_check(
		not storage.file_exists(path + ".tmp"),
		"No temporary file remains"
	)


# ============================================================
# TEST 10 - NO OLD RECOVERY
# ============================================================

func _test_no_old_recovery() -> void:

	_section("NO OLD RECOVERY")

	var path: String = _path("no_old_recovery")
	var data: Dictionary = _sample_records()

	_check(
		_write(path, data),
		"Old primary created"
	)

	_check(
		_write(path + ".bak", data),
		"Old backup created"
	)

	_check(
		_write(path + ".tmp", data),
		"Old temporary file created"
	)

	_check(
		_reset(path, _empty_records()),
		"Reset completed"
	)

	_check(
		_write_text(path, "{broken json"),
		"Primary corruption simulated"
	)

	_load(path)

	_check(
		not transaction.was_successful(),
		"No old records can be recovered"
	)

	_check(
		transaction.last_status
		== SaveTransaction.Status.RECOVERY_FAILED,
		"Recovery failure correctly reported"
	)


# ============================================================
# TEST 11 - FILE DISCOVERY
# ============================================================

func _test_recovery_file_discovery() -> void:

	_section("RECOVERY FILE DISCOVERY")

	var path: String = _path("file_discovery")
	var data: Dictionary = _sample_records()

	var expected: PackedStringArray = [
		path + ".bak",
		path + ".tmp",
		path + ".corrupted.test",
		path + ".recovery.test"
	]

	for recovery_path: String in expected:

		_check(
			_write(recovery_path, data),
			"Recovery candidate created"
		)

	var unrelated: String = (
		path.get_base_dir().path_join(
			"other_records.json.bak"
		)
	)

	_check(
		_write(unrelated, data),
		"Unrelated backup created"
	)

	_check(
		_write(path + ".backup", data),
		"Similar unrelated file created"
	)

	var discovered: PackedStringArray = (
		resetter.get_recovery_files(path)
	)

	_check(
		discovered.size() == 4,
		"Exactly four recovery files discovered"
	)

	for recovery_path: String in expected:

		_check(
			discovered.has(recovery_path),
			"Correct recovery path returned"
		)

	_check(
		_reset(path, _empty_records()),
		"Targeted reset succeeds"
	)

	_check(
		storage.file_exists(unrelated),
		"Unrelated backup preserved"
	)

	_check(
		storage.file_exists(path + ".backup"),
		"Similar unrelated file preserved"
	)

	_check(
		resetter.get_recovery_files(path).is_empty(),
		"No targeted recovery files remain"
	)


# ============================================================
# TEST 12 - CLEANUP
# ============================================================

func _test_cleanup() -> void:

	_section("TEST CLEANUP")

	_check(
		_remove_test_directory(test_root),
		"Temporary test directory removed"
	)

	_check(
		not DirAccess.dir_exists_absolute(
			ProjectSettings.globalize_path(
				test_root
			)
		),
		"Test directory no longer exists"
	)


func _remove_test_directory(
	path: String
) -> bool:

	if test_root.is_empty():
		return false

	if not (
		path == test_root
		or path.begins_with(test_root + "/")
	):
		return false

	if not path.begins_with(
		"user://automated_tests/save_reset/"
	):
		return false

	var absolute_path: String = (
		ProjectSettings.globalize_path(path)
	)

	var directory: DirAccess = (
		DirAccess.open(absolute_path)
	)

	if directory == null:
		return false

	directory.include_hidden = true

	if directory.list_dir_begin() != OK:
		return false

	var files: PackedStringArray = (
		PackedStringArray()
	)

	var directories: PackedStringArray = (
		PackedStringArray()
	)

	var entry: String = directory.get_next()

	while not entry.is_empty():

		if entry != "." and entry != "..":

			if directory.is_link(entry):
				directory.list_dir_end()
				return false

			if directory.current_is_dir():
				directories.append(entry)
			else:
				files.append(entry)

		entry = directory.get_next()

	directory.list_dir_end()

	for file_name: String in files:

		var file_path: String = (
			absolute_path.path_join(file_name)
		)

		if DirAccess.remove_absolute(
			file_path
		) != OK:
			return false

	for directory_name: String in directories:

		if not _remove_test_directory(
			path.path_join(directory_name)
		):
			return false

	return (
		DirAccess.remove_absolute(
			absolute_path
		) == OK
	)

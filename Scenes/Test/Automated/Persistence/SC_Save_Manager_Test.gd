
extends Node


# ============================================================
# CONSTANTS
# ============================================================

const TRACK_A: String = "track_test_01"
const TRACK_B: String = "track_test_02"

const KEY_A: String = "track_test_01_v1"
const KEY_B: String = "track_test_02_v1"

const VERSION: int = PlayerRecords.DATA_VERSION


# ============================================================
# DEPENDENCIES
# ============================================================

var storage: SaveStorage = SaveStorage.new()


# ============================================================
# TEST STATE
# ============================================================

var passed: int = 0
var failed: int = 0

var test_path: String = ""

var reset_started_count: int = 0
var reset_completed_count: int = 0
var reset_failed_count: int = 0
var recovered_count: int = 0
var load_failed_count: int = 0

var saving_blocked_during_reset: bool = false
var resetting_observed: bool = false

var last_reset_key: String = ""


# ============================================================
# ENTRY POINT
# ============================================================

func _ready() -> void:

	_run_tests.call_deferred()


func _run_tests() -> void:

	if not SaveManager.is_initialized:
		await SaveManager.persistence_initialized

	print("")
	print("========== SAVE MANAGER TESTS ==========")

	# Abort before changing any data if isolation
	# has not been enabled correctly.

	if not SaveManager.is_test_mode():

		push_error(
			"Test aborted: isolated mode is not active."
		)

		return

	test_path = SaveManager.get_save_path()

	if not test_path.begins_with(
		SaveManager.TEST_FILE_PREFIX
	):

		push_error(
			"Test aborted: invalid test save path."
		)

		return

	if test_path == SaveManager.RECORDS_PATH:

		push_error(
			"Test aborted: production save path detected."
		)

		return

	if not SaveManager.can_save():

		push_error(
			"Test aborted: isolated persistence unavailable."
		)

		return

	print("Isolated save path: ", test_path)

	SaveManager.debug_output_enabled = false
	PlayerData.debug_output_enabled = false

	_connect_observers()

	_test_initialization()
	_test_automatic_saving()
	_test_reset_protection()
	_test_partial_reset()
	_test_full_reset()
	_test_save_after_reset()
	_test_pending_reset()
	_test_incompatible_reset()
	_test_corrupted_pending_reset()
	_test_cleanup()

	_disconnect_observers()

	print("")
	print("========== TEST SUMMARY ==========")
	print("Passed: ", passed)
	print("Failed: ", failed)
	print("Total: ", passed + failed)
	print("==================================")

	if failed > 0:

		push_error(
			"SaveManager functional tests failed."
		)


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


func _empty_records() -> Dictionary:

	return {
		"data_version": VERSION,
		"tracks": {}
	}


func _create_result(
	track_id: String,
	session_id: String,
	lap_time: float
) -> RaceResult:

	var result: RaceResult = RaceResult.new()

	result.track_id = track_id
	result.track_version = 1

	result.session_id = session_id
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


func _disk_matches_runtime() -> bool:

	var disk_data: Dictionary = (
		storage.read_json(test_path)
	)

	if not storage.was_successful():
		return false

	return _same_data(
		disk_data,
		PlayerData.export_records()
	)


func _write_text(
	path: String,
	content: String
) -> bool:

	if not path.begins_with(test_path):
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


# ============================================================
# SIGNAL OBSERVERS
# ============================================================

func _connect_observers() -> void:

	SaveManager.reset_started.connect(
		_on_reset_started
	)

	SaveManager.reset_completed.connect(
		_on_reset_completed
	)

	SaveManager.reset_failed.connect(
		_on_reset_failed
	)

	SaveManager.pending_reset_recovered.connect(
		_on_pending_reset_recovered
	)

	SaveManager.load_failed.connect(
		_on_load_failed
	)


func _disconnect_observers() -> void:

	SaveManager.reset_started.disconnect(
		_on_reset_started
	)

	SaveManager.reset_completed.disconnect(
		_on_reset_completed
	)

	SaveManager.reset_failed.disconnect(
		_on_reset_failed
	)

	SaveManager.pending_reset_recovered.disconnect(
		_on_pending_reset_recovered
	)

	SaveManager.load_failed.disconnect(
		_on_load_failed
	)


func _on_reset_started() -> void:

	reset_started_count += 1

	resetting_observed = SaveManager.is_resetting

	saving_blocked_during_reset = (
		not SaveManager.can_save()
		and not SaveManager.save_records()
	)


func _on_reset_completed(
	record_key: String
) -> void:

	reset_completed_count += 1

	last_reset_key = record_key


func _on_reset_failed(
	_message: String
) -> void:

	reset_failed_count += 1


func _on_pending_reset_recovered() -> void:

	recovered_count += 1


func _on_load_failed(
	_message: String
) -> void:

	load_failed_count += 1


# ============================================================
# TEST 01 - INITIALIZATION
# ============================================================

func _test_initialization() -> void:

	_section("INITIALIZATION")

	_check(
		SaveManager.is_initialized,
		"SaveManager initialized"
	)

	_check(
		SaveManager.is_test_mode(),
		"Isolated test mode active"
	)

	_check(
		SaveManager.is_persistence_active(),
		"Test persistence active"
	)

	_check(
		test_path != SaveManager.RECORDS_PATH,
		"Production save path not used"
	)

	_check(
		not test_path.trim_prefix("user://").contains("/"),
		"Test file located at user root"
	)

	_check(
		PlayerData.get_record_keys().is_empty(),
		"Fresh runtime records are empty"
	)

	_check(
		not storage.file_exists(test_path),
		"No initial test save"
	)

	_check(
		SaveManager.can_reset_records(),
		"Reset initially available"
	)


# ============================================================
# TEST 02 - AUTOMATIC SAVING
# ============================================================

func _test_automatic_saving() -> void:

	_section("AUTOMATIC SAVING")

	var previous_saves: int = (
		SaveManager.successful_save_count
	)

	_check(
		PlayerData.register_race_result(
			_create_result(
				TRACK_A,
				"session_a",
				30.0
			)
		),
		"First track result registered"
	)

	_check(
		PlayerData.register_race_result(
			_create_result(
				TRACK_B,
				"session_b",
				40.0
			)
		),
		"Second track result registered"
	)

	_check(
		storage.file_exists(test_path),
		"Test primary save created"
	)

	_check(
		storage.file_exists(test_path + ".bak"),
		"Test backup created"
	)

	_check(
		SaveManager.successful_save_count
		== previous_saves + 2,
		"Both changes automatically saved"
	)

	_check(
		_disk_matches_runtime(),
		"Disk and runtime synchronized"
	)

	_check(
		not SaveManager.has_pending_changes(),
		"No unsaved changes"
	)


# ============================================================
# TEST 03 - RESET PROTECTION
# ============================================================

func _test_reset_protection() -> void:

	_section("RESET PROTECTION")

	var original_data: Dictionary = (
		PlayerData.export_records()
	)

	var previous_failures: int = reset_failed_count

	var original_session_state: bool = (
		GameSession.is_active
	)

	GameSession.is_active = true

	_check(
		not SaveManager.can_reset_records(),
		"Reset blocked during active session"
	)

	_check(
		not SaveManager.reset_all_records(),
		"Full reset rejected during active session"
	)

	_check(
		not SaveManager.reset_track_records(KEY_A),
		"Partial reset rejected during active session"
	)

	GameSession.is_active = original_session_state

	var original_transition_state: bool = (
		SceneManager.is_transitioning
	)

	SceneManager.is_transitioning = true

	_check(
		not SaveManager.can_reset_records(),
		"Reset blocked during transition"
	)

	_check(
		not SaveManager.reset_all_records(),
		"Reset rejected during transition"
	)

	SceneManager.is_transitioning = (
		original_transition_state
	)

	_check(
		not SaveManager.reset_track_records(""),
		"Empty record key rejected"
	)

	_check(
		not SaveManager.reset_track_records(
			"unknown_track_v1"
		),
		"Unknown record key rejected"
	)

	_check(
		reset_failed_count == previous_failures + 5,
		"Expected failure signals emitted"
	)

	_check(
		_same_data(
			original_data,
			PlayerData.export_records()
		),
		"Protected runtime records unchanged"
	)

	_check(
		_disk_matches_runtime(),
		"Protected disk records unchanged"
	)

	_check(
		SaveManager.can_reset_records(),
		"Reset available again"
	)


# ============================================================
# TEST 04 - PARTIAL RESET
# ============================================================

func _test_partial_reset() -> void:

	_section("PARTIAL RESET")

	var previous_saves: int = (
		SaveManager.successful_save_count
	)

	var previous_resets: int = (
		SaveManager.successful_reset_count
	)

	var previous_started: int = reset_started_count

	var previous_completed: int = (
		reset_completed_count
	)

	_check(
		SaveManager.reset_track_records(KEY_A),
		"Partial reset succeeds"
	)

	_check(
		not PlayerData.has_track_records(KEY_A),
		"Selected track removed from memory"
	)

	_check(
		PlayerData.has_track_records(KEY_B),
		"Other track preserved"
	)

	_check(
		PlayerData.get_best_race_time(KEY_B) == 120.0,
		"Other track race time unchanged"
	)

	_check(
		PlayerData.get_best_lap_time(KEY_B) == 40.0,
		"Other track lap time unchanged"
	)

	_check(
		_disk_matches_runtime(),
		"Partial reset synchronized to disk"
	)

	_check(
		not storage.file_exists(test_path + ".bak"),
		"Old backup removed"
	)

	_check(
		not SaveManager.has_pending_reset(),
		"No pending reset remains"
	)

	_check(
		reset_started_count == previous_started + 1,
		"Reset started signal emitted"
	)

	_check(
		reset_completed_count == previous_completed + 1,
		"Reset completed signal emitted"
	)

	_check(
		last_reset_key == KEY_A,
		"Correct reset key emitted"
	)

	_check(
		resetting_observed,
		"Reset state observed during operation"
	)

	_check(
		saving_blocked_during_reset,
		"Saving blocked during reset"
	)

	_check(
		SaveManager.successful_save_count == previous_saves,
		"No automatic save triggered by reset"
	)

	_check(
		SaveManager.successful_reset_count
		== previous_resets + 1,
		"Successful reset counted"
	)

	_check(
		SaveManager.can_save(),
		"Saving reenabled after reset"
	)

	_check(
		not SaveManager.has_pending_changes(),
		"No unsaved changes after reset"
	)


# ============================================================
# TEST 05 - FULL RESET
# ============================================================

func _test_full_reset() -> void:

	_section("FULL RESET")

	var previous_saves: int = (
		SaveManager.successful_save_count
	)

	var previous_resets: int = (
		SaveManager.successful_reset_count
	)

	_check(
		SaveManager.reset_all_records(),
		"Full reset succeeds"
	)

	_check(
		PlayerData.get_record_keys().is_empty(),
		"All runtime records removed"
	)

	_check(
		_same_data(
			storage.read_json(test_path),
			_empty_records()
		),
		"All disk records removed"
	)

	_check(
		_disk_matches_runtime(),
		"Empty disk and runtime synchronized"
	)

	_check(
		last_reset_key.is_empty(),
		"Global reset signal identified"
	)

	_check(
		SaveManager.successful_save_count == previous_saves,
		"No automatic save during full reset"
	)

	_check(
		SaveManager.successful_reset_count
		== previous_resets + 1,
		"Full reset counted"
	)

	_check(
		not SaveManager.has_pending_reset(),
		"No pending reset after full reset"
	)

	_check(
		SaveManager.can_save(),
		"Saving remains available"
	)


# ============================================================
# TEST 06 - SAVE AFTER RESET
# ============================================================

func _test_save_after_reset() -> void:

	_section("SAVE AFTER RESET")

	var previous_saves: int = (
		SaveManager.successful_save_count
	)

	_check(
		PlayerData.register_race_result(
			_create_result(
				TRACK_A,
				"new_session",
				25.0
			)
		),
		"New result registered after reset"
	)

	_check(
		SaveManager.successful_save_count
		== previous_saves + 1,
		"New result automatically saved"
	)

	_check(
		PlayerData.get_best_race_time(KEY_A) == 75.0,
		"New race time correct"
	)

	_check(
		PlayerData.get_best_lap_time(KEY_A) == 25.0,
		"New lap time correct"
	)

	_check(
		not PlayerData.has_track_records(KEY_B),
		"Old track records remain removed"
	)

	_check(
		_disk_matches_runtime(),
		"New records synchronized"
	)

	_check(
		_same_data(
			storage.read_json(test_path + ".bak"),
			_empty_records()
		),
		"Backup contains only reset data"
	)

	_check(
		not storage.file_exists(test_path + ".tmp"),
		"No temporary file remains"
	)


# ============================================================
# TEST 07 - PENDING RESET
# ============================================================

func _test_pending_reset() -> void:

	_section("PENDING RESET RECOVERY")

	var previous_recoveries: int = recovered_count

	var previous_saves: int = (
		SaveManager.successful_save_count
	)

	_check(
		storage.write_json(
			test_path + ".reset",
			_empty_records()
		),
		"Interrupted reset simulated"
	)

	_check(
		SaveManager.has_pending_reset(),
		"Pending reset detected"
	)

	_check(
		not SaveManager.can_save(),
		"Saving blocked by pending reset"
	)

	_check(
		not SaveManager.can_reset_records(),
		"Additional reset blocked"
	)

	_check(
		SaveManager.load_records(),
		"Normal load resumes interrupted reset"
	)

	_check(
		recovered_count == previous_recoveries + 1,
		"Pending recovery signal emitted"
	)

	_check(
		PlayerData.get_record_keys().is_empty(),
		"Recovered runtime records are empty"
	)

	_check(
		_disk_matches_runtime(),
		"Recovered records synchronized"
	)

	_check(
		not SaveManager.has_pending_reset(),
		"Recovered marker removed"
	)

	_check(
		not storage.file_exists(test_path + ".bak"),
		"Old recovery backup removed"
	)

	_check(
		SaveManager.successful_save_count == previous_saves,
		"No autosave during recovery"
	)

	_check(
		SaveManager.can_save(),
		"Saving reenabled after recovery"
	)

	_check(
		SaveManager.resume_pending_reset(),
		"Resume without marker is safe"
	)


# ============================================================
# TEST 08 - INCOMPATIBLE RESET
# ============================================================

func _test_incompatible_reset() -> void:

	_section("INCOMPATIBLE RESET")

	_check(
		PlayerData.register_race_result(
			_create_result(
				TRACK_B,
				"protected_session",
				35.0
			)
		),
		"Protected records created"
	)

	var original_data: Dictionary = (
		PlayerData.export_records()
	)

	var incompatible: Dictionary = {
		"data_version": 999,
		"tracks": {}
	}

	_check(
		storage.write_json(
			test_path + ".bak",
			incompatible
		),
		"Incompatible backup simulated"
	)

	var previous_failures: int = reset_failed_count

	_check(
		not SaveManager.reset_all_records(),
		"Reset rejected for incompatible backup"
	)

	_check(
		reset_failed_count == previous_failures + 1,
		"Reset failure signal emitted"
	)

	_check(
		not SaveManager.writes_allowed,
		"Writes disabled after failed reset"
	)

	_check(
		not SaveManager.can_save(),
		"Saving unavailable after failed reset"
	)

	_check(
		not SaveManager.is_resetting,
		"Reset state released after failure"
	)

	_check(
		_same_data(
			original_data,
			PlayerData.export_records()
		),
		"Runtime data preserved after failure"
	)

	_check(
		_disk_matches_runtime(),
		"Primary data preserved after failure"
	)

	_check(
		_same_data(
			storage.read_json(test_path + ".bak"),
			incompatible
		),
		"Incompatible backup preserved"
	)

	_check(
		not SaveManager.has_pending_reset(),
		"No marker created for rejected reset"
	)

	# Restore the isolated backup before continuing.

	_check(
		storage.write_json(
			test_path + ".bak",
			original_data
		),
		"Compatible test backup restored"
	)

	_check(
		SaveManager.load_records(),
		"Normal loading restored"
	)

	_check(
		SaveManager.can_save(),
		"Saving available after valid reload"
	)


# ============================================================
# TEST 09 - CORRUPTED PENDING RESET
# ============================================================

func _test_corrupted_pending_reset() -> void:

	_section("CORRUPTED PENDING RESET")

	var original_data: Dictionary = (
		PlayerData.export_records()
	)

	var previous_failures: int = load_failed_count

	_check(
		_write_text(
			test_path + ".reset",
			"{broken json"
		),
		"Corrupted reset marker simulated"
	)

	_check(
		not SaveManager.load_records(),
		"Corrupted pending reset rejected"
	)

	_check(
		load_failed_count == previous_failures + 1,
		"Load failure signal emitted"
	)

	_check(
		not SaveManager.writes_allowed,
		"Writes blocked after recovery failure"
	)

	_check(
		not SaveManager.can_save(),
		"Saving blocked after recovery failure"
	)

	_check(
		not SaveManager.is_loading,
		"Loading state released after failure"
	)

	_check(
		SaveManager.has_pending_reset(),
		"Corrupted marker preserved"
	)

	_check(
		_same_data(
			original_data,
			PlayerData.export_records()
		),
		"Runtime records preserved"
	)

	_check(
		_disk_matches_runtime(),
		"Primary records preserved"
	)

	# Repair only the isolated test marker.

	_check(
		storage.write_json(
			test_path + ".reset",
			_empty_records()
		),
		"Test marker repaired"
	)

	_check(
		SaveManager.resume_pending_reset(),
		"Repaired reset resumed"
	)

	_check(
		PlayerData.get_record_keys().is_empty(),
		"Repaired reset cleared runtime records"
	)

	_check(
		_disk_matches_runtime(),
		"Repaired reset synchronized"
	)

	_check(
		not SaveManager.has_pending_reset(),
		"Repaired marker removed"
	)

	_check(
		SaveManager.can_save(),
		"Saving available after repaired reset"
	)


# ============================================================
# TEST 10 - CLEANUP
# ============================================================

func _test_cleanup() -> void:

	_section("TEST CLEANUP")

	_check(
		SaveManager.cleanup_test_files(),
		"Isolated test files cleaned"
	)

	_check(
		not storage.file_exists(test_path),
		"Test primary removed"
	)

	_check(
		not storage.file_exists(test_path + ".bak"),
		"Test backup removed"
	)

	_check(
		not storage.file_exists(test_path + ".tmp"),
		"Test temporary file removed"
	)

	_check(
		not storage.file_exists(test_path + ".reset"),
		"Test marker removed"
	)

	_check(
		not SaveManager.is_persistence_active(),
		"Test persistence disabled after cleanup"
	)

	_check(
		not SaveManager.can_save(),
		"Saving disabled after cleanup"
	)

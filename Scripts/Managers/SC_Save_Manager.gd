
extends Node


# ============================================================
# SIGNALS
# ============================================================

signal persistence_initialized(is_enabled: bool)
signal records_loaded(was_recovered: bool)
signal records_saved
signal save_failed(message: String)
signal load_failed(message: String)

signal reset_started
signal reset_completed(record_key: String)
signal reset_failed(message: String)
signal pending_reset_recovered


# ============================================================
# CONSTANTS
# ============================================================

const RECORDS_PATH: String = "user://track_records.json"

const RECORDS_DATA_VERSION: int = PlayerRecords.DATA_VERSION

const TEST_SCENE: String = (
	"res://Scenes/Test/Automated/Persistence/"
	+ "SCN_Save_Manager_Test.tscn"
)

const TEST_FILE_PREFIX: String = (
	"user://automated_save_manager_test_"
)


# ============================================================
# DEPENDENCIES
# ============================================================

var transaction: SaveTransaction = SaveTransaction.new()
var validator: SaveValidator = SaveValidator.new()
var resetter: SaveReset = SaveReset.new()


# ============================================================
# RUNTIME STATE
# ============================================================

var is_initialized: bool = false
var persistence_enabled: bool = false
var writes_allowed: bool = false

var is_loading: bool = false
var is_saving: bool = false
var is_resetting: bool = false

var has_unsaved_changes: bool = false

var debug_output_enabled: bool = true

var last_error: String = ""

var successful_save_count: int = 0
var successful_reset_count: int = 0

var _test_mode: bool = false
var _active_records_path: String = RECORDS_PATH


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	PlayerData.player_data_changed.connect(
		_on_player_data_changed
	)

	_initialize_persistence.call_deferred()


func _initialize_persistence() -> void:

	if is_initialized:
		return

	var tree: SceneTree = get_tree()

	if tree.current_scene == null:
		await tree.scene_changed

	var startup_scene: String = (
		SceneManager.get_current_scene_path()
	)

	if startup_scene == TEST_SCENE:

		_test_mode = true

		_active_records_path = (
			TEST_FILE_PREFIX
			+ Crypto.new().generate_random_bytes(16).hex_encode()
			+ ".json"
		)

		persistence_enabled = true

		_log("Isolated test persistence enabled.")
		_log("Test save path: " + _active_records_path)

	elif startup_scene == SceneManager.TITLE_SCREEN:

		_test_mode = false
		_active_records_path = RECORDS_PATH
		persistence_enabled = true

		_log("Production persistence enabled.")

	else:

		is_initialized = true
		persistence_enabled = false
		writes_allowed = false

		_log("Persistence disabled for isolated startup.")
		_log("Startup scene: " + startup_scene)

		persistence_initialized.emit(false)

		return

	load_records()

	is_initialized = true

	persistence_initialized.emit(
		persistence_enabled
	)


# ============================================================
# STATE ACCESS
# ============================================================

func is_persistence_active() -> bool:

	return (
		is_initialized
		and persistence_enabled
	)


func is_test_mode() -> bool:

	return _test_mode


func _has_safe_active_path() -> bool:

	if not _test_mode:
		return _active_records_path == RECORDS_PATH

	if SceneManager.get_current_scene_path() != TEST_SCENE:
		return false

	if not _active_records_path.begins_with(
		TEST_FILE_PREFIX
	):
		return false

	if not _active_records_path.ends_with(".json"):
		return false

	var identifier: String = (
		_active_records_path
		.trim_prefix(TEST_FILE_PREFIX)
		.trim_suffix(".json")
	)

	if identifier.length() != 32:
		return false

	for index: int in range(identifier.length()):

		if not "0123456789abcdef".contains(
			identifier.substr(index, 1)
		):
			return false

	return _active_records_path != RECORDS_PATH


func can_save() -> bool:

	return (
		is_initialized
		and persistence_enabled
		and writes_allowed
		and _has_safe_active_path()
		and not is_loading
		and not is_saving
		and not is_resetting
		and not has_pending_reset()
	)


func can_reset_records() -> bool:

	return (
		can_save()
		and not has_unsaved_changes
		and not GameSession.is_active
		and not SceneManager.is_transitioning
		and not SceneManager.is_in_race()
	)


func has_pending_changes() -> bool:

	return has_unsaved_changes


func has_pending_reset() -> bool:

	if not persistence_enabled:
		return false

	if not _has_safe_active_path():
		return false

	return resetter.has_pending_reset(
		_active_records_path
	)


func get_save_path() -> String:

	return _active_records_path


func get_absolute_save_path() -> String:

	return ProjectSettings.globalize_path(
		_active_records_path
	)


# ============================================================
# RECORD LOADING
# ============================================================

func load_records() -> bool:

	if not persistence_enabled:
		return false

	if not _has_safe_active_path():
		return false

	if is_loading or is_saving or is_resetting:
		return false

	if has_unsaved_changes:
		return false

	is_loading = true
	writes_allowed = false
	last_error = ""

	_log("Loading player records...")

	var recovered_reset: bool = false

	if has_pending_reset():

		_log("Pending reset detected.")

		var resumed: bool = (
			resetter.resume_pending_reset(
				_active_records_path,
				RECORDS_DATA_VERSION,
				validator.validate_player_records
			)
		)

		if not resumed:

			is_loading = false

			return _report_load_failure(
				"Pending reset recovery failed: "
				+ resetter.get_status_name()
				+ ": "
				+ resetter.last_error
			)

		recovered_reset = true

		_log("Pending reset completed successfully.")

	var data: Dictionary = transaction.load(
		_active_records_path,
		RECORDS_DATA_VERSION,
		validator.validate_player_records
	)

	if (
		transaction.last_status
		== SaveTransaction.Status.FILE_NOT_FOUND
	):

		var empty_records: PlayerRecords = (
			PlayerRecords.new()
		)

		var imported_empty: bool = (
			PlayerData.import_records(
				empty_records.to_dictionary()
			)
		)

		is_loading = false

		if not imported_empty:

			return _report_load_failure(
				"Unable to initialize empty records."
			)

		writes_allowed = true
		has_unsaved_changes = false

		_log("No existing records. Fresh profile.")

		records_loaded.emit(false)

		return true

	if not transaction.was_successful():

		is_loading = false

		return _report_load_failure(
			transaction.get_status_name()
			+ ": "
			+ transaction.last_error
		)

	var recovered: bool = transaction.was_recovered()

	var imported: bool = PlayerData.import_records(
		data
	)

	is_loading = false

	if not imported:

		return _report_load_failure(
			"PlayerData import failed."
		)

	writes_allowed = true
	has_unsaved_changes = false

	if recovered:

		_log(
			"Records recovered from: "
			+ transaction.last_source_path
		)

	else:

		_log("Player records loaded successfully.")

	_log(
		"Tracked circuits: "
		+ str(PlayerData.get_record_keys().size())
	)

	if debug_output_enabled:
		PlayerData.print_all_records()

	if recovered_reset:
		pending_reset_recovered.emit()

	records_loaded.emit(
		recovered or recovered_reset
	)

	return true


# ============================================================
# RECORD SAVING
# ============================================================

func save_records() -> bool:

	if not can_save():
		return false

	if not has_unsaved_changes:
		return true

	is_saving = true
	last_error = ""

	var data: Dictionary = PlayerData.export_records()

	var saved: bool = transaction.save(
		_active_records_path,
		data,
		RECORDS_DATA_VERSION,
		validator.validate_player_records
	)

	is_saving = false

	if not saved:

		writes_allowed = false

		return _report_save_failure(
			transaction.get_status_name()
			+ ": "
			+ transaction.last_error
		)

	has_unsaved_changes = false
	successful_save_count += 1

	_log("Player records saved successfully.")

	_log(
		"Successful saves this launch: "
		+ str(successful_save_count)
	)

	records_saved.emit()

	return true


# ============================================================
# SINGLE TRACK RESET
# ============================================================

func reset_track_records(
	record_key: String
) -> bool:

	if not can_reset_records():

		return _report_reset_failure(
			"Record reset is currently unavailable."
		)

	if record_key.strip_edges().is_empty():

		return _report_reset_failure(
			"Invalid record key."
		)

	var replacement: PlayerRecords = (
		PlayerRecords.new()
	)

	if not replacement.load_from_dictionary(
		PlayerData.export_records()
	):

		return _report_reset_failure(
			"Unable to copy current player records."
		)

	if not replacement.has_track_records(
		record_key
	):

		return _report_reset_failure(
			"No records found for: " + record_key
		)

	if not replacement.reset_track_records(
		record_key
	):

		return _report_reset_failure(
			"Unable to remove selected track records."
		)

	return _perform_records_reset(
		replacement.to_dictionary(),
		record_key
	)


# ============================================================
# FULL RECORD RESET
# ============================================================

func reset_all_records() -> bool:

	if not can_reset_records():

		return _report_reset_failure(
			"Record reset is currently unavailable."
		)

	var replacement: PlayerRecords = (
		PlayerRecords.new()
	)

	return _perform_records_reset(
		replacement.to_dictionary(),
		""
	)


# ============================================================
# RESET EXECUTION
# ============================================================

func _perform_records_reset(
	replacement_data: Dictionary,
	record_key: String
) -> bool:

	if not can_reset_records():

		return _report_reset_failure(
			"Record reset is currently unavailable."
		)

	if not validator.validate_player_records(
		replacement_data
	):

		return _report_reset_failure(
			"Invalid replacement records: "
			+ validator.last_error
		)

	is_resetting = true
	writes_allowed = false
	last_error = ""

	reset_started.emit()

	if record_key.is_empty():

		_log("Resetting all player records...")

	else:

		_log(
			"Resetting track records: "
			+ record_key
		)

	var reset_success: bool = resetter.reset(
		_active_records_path,
		replacement_data,
		RECORDS_DATA_VERSION,
		validator.validate_player_records
	)

	if not reset_success:

		is_resetting = false
		writes_allowed = false

		return _report_reset_failure(
			resetter.get_status_name()
			+ ": "
			+ resetter.last_error
		)

	var imported: bool = PlayerData.import_records(
		replacement_data
	)

	if not imported:

		is_resetting = false
		writes_allowed = false

		return _report_reset_failure(
			"Disk reset completed, but runtime import failed. "
			+ "Restart the game before continuing."
		)

	has_unsaved_changes = false
	is_resetting = false
	writes_allowed = true

	successful_reset_count += 1

	_log("Player records reset successfully.")

	_log(
		"Removed recovery files: "
		+ str(resetter.removed_file_count)
	)

	_log(
		"Successful resets this launch: "
		+ str(successful_reset_count)
	)

	if debug_output_enabled:
		PlayerData.print_all_records()

	reset_completed.emit(record_key)

	return true


# ============================================================
# PENDING RESET RECOVERY
# ============================================================

func resume_pending_reset() -> bool:

	if not is_persistence_active():
		return false

	if not _has_safe_active_path():
		return false

	if is_loading or is_saving or is_resetting:
		return false

	if GameSession.is_active:
		return false

	if SceneManager.is_in_race():
		return false

	if SceneManager.is_transitioning:
		return false

	if has_unsaved_changes:

		return _report_reset_failure(
			"Unsaved runtime changes exist. "
			+ "Restart the game to recover the pending reset."
		)

	if not has_pending_reset():
		return true

	return load_records()


# ============================================================
# AUTOMATIC SAVING
# ============================================================

func _on_player_data_changed() -> void:

	if not is_initialized:
		return

	if not persistence_enabled:
		return

	if is_loading or is_resetting:
		return

	has_unsaved_changes = true

	if not can_save():

		_log(
			"Changes kept in memory. "
			+ "Automatic saving is unavailable."
		)

		return

	save_records()


# ============================================================
# ISOLATED TEST CLEANUP
# ============================================================

func cleanup_test_files() -> bool:

	if not _test_mode:
		return false

	if not _has_safe_active_path():
		return false

	if is_loading or is_saving or is_resetting:
		return false

	writes_allowed = false

	var files: PackedStringArray = (
		resetter.get_recovery_files(
			_active_records_path
		)
	)

	if not resetter.was_successful():
		return false

	files.append(_active_records_path)
	files.append(_active_records_path + ".reset")

	for path: String in files:

		if not path.begins_with(
			_active_records_path
		):
			return false

		if FileAccess.file_exists(path):

			var result: Error = (
				DirAccess.remove_absolute(
					ProjectSettings.globalize_path(path)
				)
			)

			if result != OK:
				return false

			if FileAccess.file_exists(path):
				return false

	persistence_enabled = false
	has_unsaved_changes = false

	_log("Isolated test files removed.")

	return true


# ============================================================
# ERROR MANAGEMENT
# ============================================================

func _report_load_failure(
	message: String
) -> bool:

	last_error = message
	writes_allowed = false

	push_warning(
		"[SaveManager] Load failed: " + message
	)

	load_failed.emit(message)

	return false


func _report_save_failure(
	message: String
) -> bool:

	last_error = message

	push_warning(
		"[SaveManager] Save failed: " + message
	)

	save_failed.emit(message)

	return false


func _report_reset_failure(
	message: String
) -> bool:

	last_error = message

	push_warning(
		"[SaveManager] Reset failed: " + message
	)

	reset_failed.emit(message)

	return false


# ============================================================
# DEBUG OUTPUT
# ============================================================

func _log(message: String) -> void:

	if not debug_output_enabled:
		return

	print("[SaveManager] ", message)


func print_save_status() -> void:

	print("")
	print("========== SAVE MANAGER STATUS ==========")

	print("Initialized: ", is_initialized)
	print("Persistence enabled: ", persistence_enabled)
	print("Test mode: ", _test_mode)
	print("Writes allowed: ", writes_allowed)

	print("Loading: ", is_loading)
	print("Saving: ", is_saving)
	print("Resetting: ", is_resetting)

	print("Can reset records: ", can_reset_records())
	print("Pending reset: ", has_pending_reset())
	print("Unsaved changes: ", has_unsaved_changes)

	print("Successful saves: ", successful_save_count)
	print("Successful resets: ", successful_reset_count)

	print("Last error: ", last_error)

	print("Save path: ", get_save_path())
	print("Absolute path: ", get_absolute_save_path())

	print("=========================================")

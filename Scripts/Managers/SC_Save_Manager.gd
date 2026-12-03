
extends Node


# ============================================================
# SIGNALS
# ============================================================

signal persistence_initialized(is_enabled: bool)

signal records_loaded(was_recovered: bool)

signal records_saved

signal save_failed(message: String)

signal load_failed(message: String)


# ============================================================
# CONSTANTS
# ============================================================

const RECORDS_PATH: String = "user://track_records.json"

const RECORDS_DATA_VERSION: int = PlayerRecords.DATA_VERSION


# ============================================================
# DEPENDENCIES
# ============================================================

var transaction: SaveTransaction = SaveTransaction.new()

var validator: SaveValidator = SaveValidator.new()


# ============================================================
# RUNTIME STATE
# ============================================================

var is_initialized: bool = false

var persistence_enabled: bool = false

var writes_allowed: bool = false

var is_loading: bool = false

var is_saving: bool = false

var has_unsaved_changes: bool = false

var debug_output_enabled: bool = true

var last_error: String = ""

var successful_save_count: int = 0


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

	# Only a normal startup through the title screen
	# enables production persistence.

	if startup_scene != SceneManager.TITLE_SCREEN:

		is_initialized = true

		persistence_enabled = false

		writes_allowed = false

		_log("Persistence disabled for isolated startup.")
		_log("Startup scene: " + startup_scene)

		persistence_initialized.emit(false)

		return

	persistence_enabled = true

	_log("Production persistence enabled.")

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


func can_save() -> bool:

	return (
		is_initialized
		and persistence_enabled
		and writes_allowed
		and not is_loading
		and not is_saving
	)


func has_pending_changes() -> bool:

	return has_unsaved_changes


func get_save_path() -> String:

	return RECORDS_PATH


func get_absolute_save_path() -> String:

	return ProjectSettings.globalize_path(
		RECORDS_PATH
	)


# ============================================================
# RECORD LOADING
# ============================================================

func load_records() -> bool:

	if not persistence_enabled:
		return false

	if is_loading or is_saving:
		return false

	# Never replace unsaved runtime changes
	# through an accidental reload.

	if has_unsaved_changes:
		return false

	is_loading = true

	writes_allowed = false

	last_error = ""

	_log("Loading player records...")

	var data: Dictionary = transaction.load(
		RECORDS_PATH,
		RECORDS_DATA_VERSION,
		validator.validate_player_records
	)

	# Missing save files are normal on first launch.

	if (
		transaction.last_status
		== SaveTransaction.Status.FILE_NOT_FOUND
	):

		is_loading = false

		writes_allowed = true

		has_unsaved_changes = false

		_log("No existing records. Fresh profile.")

		records_loaded.emit(false)

		return true

	# Do not overwrite incompatible or unrecoverable
	# saves with empty runtime data.

	if not transaction.was_successful():

		is_loading = false

		return _report_load_failure(
			transaction.get_status_name()
			+ ": "
			+ transaction.last_error
		)

	var recovered: bool = transaction.was_recovered()

	# PlayerData emits change signals during import.
	# is_loading prevents those signals from saving.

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

	records_loaded.emit(recovered)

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
		RECORDS_PATH,
		data,
		RECORDS_DATA_VERSION,
		validator.validate_player_records
	)

	is_saving = false

	if not saved:

		# Keep runtime changes pending.
		# Disable further automatic writes until
		# the failure has been investigated.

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
# AUTOMATIC SAVING
# ============================================================

func _on_player_data_changed() -> void:

	if not is_initialized:
		return

	if not persistence_enabled:
		return

	if is_loading:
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
# ERROR MANAGEMENT
# ============================================================

func _report_load_failure(message: String) -> bool:

	last_error = message

	writes_allowed = false

	push_warning(
		"[SaveManager] Load failed: " + message
	)

	load_failed.emit(message)

	return false


func _report_save_failure(message: String) -> bool:

	last_error = message

	push_warning(
		"[SaveManager] Save failed: " + message
	)

	save_failed.emit(message)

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

	print("Writes allowed: ", writes_allowed)

	print("Loading: ", is_loading)

	print("Saving: ", is_saving)

	print("Unsaved changes: ", has_unsaved_changes)

	print("Successful saves: ", successful_save_count)

	print("Last error: ", last_error)

	print("Save path: ", RECORDS_PATH)

	print("Absolute path: ", get_absolute_save_path())

	print("=========================================")

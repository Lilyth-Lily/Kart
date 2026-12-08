
extends "res://Scripts/Managers/SC_Settings_Manager.gd"


# ============================================================
# SIGNALS
# ============================================================

signal persistence_initialized(is_enabled: bool)

signal settings_loaded(was_recovered: bool)
signal settings_saved

signal settings_save_failed(message: String)
signal settings_load_failed(message: String)

signal unsaved_changes_changed(has_changes: bool)


# ============================================================
# CONSTANTS
# ============================================================

const SETTINGS_PATH: String = "user://settings.cfg"

const STARTUP_SCENE: String = (
	"res://Scenes/UI/TitleScreen/SCN_Title_Screen.tscn"
)


# ============================================================
# STATE
# ============================================================

var is_persistence_initialized: bool = false

var persistence_enabled: bool = false
var writes_allowed: bool = false

var is_loading: bool = false
var is_saving: bool = false

var has_unsaved_changes: bool = false

var last_error: String = ""

var successful_save_count: int = 0

var _saved_snapshot: Dictionary = {}

var _persistence: SettingsPersistence = (
	SettingsPersistence.new()
)


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	super._ready()

	_saved_snapshot = get_all_settings()

	setting_changed.connect(
		_on_persistent_setting_changed
	)

	call_deferred("_initialize_persistence")


func _initialize_persistence() -> void:

	if is_persistence_initialized:
		return

	var current_scene: Node = get_tree().current_scene

	if current_scene == null:

		await get_tree().process_frame

		current_scene = get_tree().current_scene

	if current_scene == null:

		_finish_persistence_initialization(false)

		return

	if current_scene.scene_file_path != STARTUP_SCENE:

		_finish_persistence_initialization(false)

		_debug_print(
			"Settings persistence disabled for direct scene launch."
		)

		return

	_finish_persistence_initialization(true)


func _finish_persistence_initialization(
	enabled: bool
) -> void:

	if is_persistence_initialized:
		return

	persistence_enabled = enabled
	writes_allowed = false

	if persistence_enabled:

		load_settings()

	is_persistence_initialized = true

	persistence_initialized.emit(
		persistence_enabled
	)


# ============================================================
# STORAGE PATH
# ============================================================

func _get_settings_path() -> String:

	return SETTINGS_PATH


func _has_safe_settings_path() -> bool:

	return (
		_get_settings_path() == SETTINGS_PATH
		and _persistence.is_valid_settings_path(
			_get_settings_path()
		)
	)


# ============================================================
# SAVE PROTECTION
# ============================================================

func can_save_settings() -> bool:

	return (
		is_initialized
		and is_persistence_initialized
		and persistence_enabled
		and writes_allowed
		and not is_loading
		and not is_saving
		and _has_safe_settings_path()
	)


# ============================================================
# LOAD SETTINGS
# ============================================================

func load_settings() -> bool:

	if not persistence_enabled:
		return false

	if not _has_safe_settings_path():
		return false

	if is_loading or is_saving:
		return false

	if has_unsaved_changes:
		return false

	is_loading = true
	writes_allowed = false

	last_error = ""

	var loaded_settings: Dictionary = (
		_persistence.load_settings(
			_get_settings_path()
		)
	)

	if (
		_persistence.last_status
		== SettingsPersistence.Status.FILE_NOT_FOUND
	):

		# No configuration exists. Restore defaults.

		if not _apply_settings_snapshot(
			get_default_settings()
		):

			return _finish_load_failure(
				"Unable to restore default settings."
			)

		_saved_snapshot = get_all_settings()

		is_loading = false
		writes_allowed = true

		_update_unsaved_state()

		settings_loaded.emit(false)

		_debug_print(
			"No saved settings found. Using defaults."
		)

		return true

	if not _persistence.was_successful():

		return _finish_load_failure(
			_persistence.last_error
		)

	var recovered: bool = _persistence.was_recovered()

	if not _apply_settings_snapshot(loaded_settings):

		return _finish_load_failure(
			"Unable to apply loaded settings."
		)

	_saved_snapshot = get_all_settings()

	is_loading = false
	writes_allowed = true

	_update_unsaved_state()

	settings_loaded.emit(recovered)

	_debug_print("Saved settings loaded.")

	return true


func _finish_load_failure(message: String) -> bool:

	is_loading = false
	writes_allowed = false

	last_error = message

	settings_load_failed.emit(last_error)

	push_warning(
		"[SettingsManager] " + last_error
	)

	return false


# ============================================================
# SAVE SETTINGS
# ============================================================

func save_settings() -> bool:

	if not can_save_settings():
		return false

	is_saving = true

	last_error = ""

	var snapshot: Dictionary = get_all_settings()

	var success: bool = _persistence.save(
		_get_settings_path(),
		snapshot
	)

	is_saving = false

	if not success:

		writes_allowed = false

		last_error = _persistence.last_error

		settings_save_failed.emit(last_error)

		push_warning(
			"[SettingsManager] " + last_error
		)

		return false

	_saved_snapshot = snapshot.duplicate(true)

	successful_save_count += 1

	_update_unsaved_state()

	settings_saved.emit()

	_debug_print("Settings saved successfully.")

	return true


# ============================================================
# SNAPSHOT ACCESS
# ============================================================

func get_saved_settings() -> Dictionary:

	return _saved_snapshot.duplicate(true)


# ============================================================
# DISCARD CHANGES
# ============================================================

func discard_unsaved_changes() -> bool:

	if not is_persistence_initialized:
		return false

	if is_loading or is_saving:
		return false

	if _saved_snapshot.is_empty():
		return false

	if not _apply_settings_snapshot(
		_saved_snapshot
	):

		return false

	_update_unsaved_state()

	return true


# ============================================================
# SNAPSHOT APPLICATION
# ============================================================

func _apply_settings_snapshot(
	snapshot: Dictionary
) -> bool:

	var config_data: Dictionary = (
		_persistence.create_config_data(snapshot)
	)

	if not _persistence.validate_config_data(
		config_data
	):

		return false

	for category: String in get_categories():

		var category_data: Dictionary = snapshot[category]

		for key: Variant in category_data.keys():

			if not set_setting(
				category,
				str(key),
				category_data[key]
			):

				return false

	return true


# ============================================================
# CHANGE TRACKING
# ============================================================

func _on_persistent_setting_changed(
	_category: String,
	_key: String,
	_value: Variant
) -> void:

	if is_loading:
		return

	_update_unsaved_state()


func _update_unsaved_state() -> void:

	var new_state: bool = (
		get_all_settings() != _saved_snapshot
	)

	if new_state == has_unsaved_changes:
		return

	has_unsaved_changes = new_state

	unsaved_changes_changed.emit(
		has_unsaved_changes
	)


# ============================================================
# DEBUG
# ============================================================

func print_persistence_status() -> void:

	print("")
	print("========================================")
	print("       SETTINGS PERSISTENCE STATUS")
	print("========================================")

	print("Initialized: ", is_persistence_initialized)
	print("Enabled: ", persistence_enabled)
	print("Writes allowed: ", writes_allowed)
	print("Loading: ", is_loading)
	print("Saving: ", is_saving)
	print("Unsaved changes: ", has_unsaved_changes)
	print("Successful saves: ", successful_save_count)
	print("Last error: ", last_error)

	print("Active path: ", _get_settings_path())

	print(
		"Storage status: ",
		_persistence.get_status_name()
	)

	print(
		"Last source: ",
		_persistence.last_source_path
	)

	print("========================================")
	print("")

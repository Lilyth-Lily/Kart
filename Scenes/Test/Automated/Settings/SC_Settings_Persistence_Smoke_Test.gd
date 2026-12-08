
extends Node


# ============================================================
# CONSTANTS
# ============================================================

const MANAGER_SCRIPT = preload(
	"res://Scripts/Managers/SC_Settings_Manager.gd"
)


# ============================================================
# STATE
# ============================================================

var _passed_tests: int = 0
var _failed_tests: int = 0

var _directory: String = ""
var _path: String = ""

var _persistence: SettingsPersistence = (
	SettingsPersistence.new()
)

var _storage: SettingsStorage = (
	SettingsStorage.new()
)


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	call_deferred("_run_tests")


func _run_tests() -> void:

	print("")
	print("========================================")
	print("   SETTINGS PERSISTENCE SMOKE TEST")
	print("========================================")

	var unique_id: String = (
		Crypto.new()
		.generate_random_bytes(16)
		.hex_encode()
	)

	_directory = (
		"user://automated_tests/"
		+ "settings_persistence_"
		+ unique_id
	)

	_path = _directory + "/settings.cfg"

	var manager = MANAGER_SCRIPT.new()

	manager.initialize_settings()

	var first_settings: Dictionary = (
		manager.get_all_settings()
	)

	manager.set_setting(
		"audio",
		"master_volume",
		0.5
	)

	manager.set_setting(
		"display",
		"max_fps",
		144
	)

	var second_settings: Dictionary = (
		manager.get_all_settings()
	)

	manager.free()

	_test_missing_file()

	_test_first_save(first_settings)

	_test_second_save(
		first_settings,
		second_settings
	)

	_test_invalid_data(second_settings)

	_test_recovery(first_settings)

	_test_autoload_protection()

	_cleanup()

	_print_results()


# ============================================================
# MISSING FILE
# ============================================================

func _test_missing_file() -> void:

	_section("01 - MISSING FILE")

	var loaded: Dictionary = (
		_persistence.load_settings(_path)
	)

	_check(
		loaded.is_empty(),
		"Missing configuration returns empty data"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.FILE_NOT_FOUND,
		"Missing configuration status reported"
	)


# ============================================================
# FIRST SAVE
# ============================================================

func _test_first_save(
	settings: Dictionary
) -> void:

	_section("02 - FIRST SAVE")

	_check(
		_persistence.save(_path, settings),
		"First save succeeds"
	)

	_check(
		_storage.file_exists(_path),
		"Primary configuration created"
	)

	_check(
		not _storage.file_exists(
			_persistence.get_temporary_path(_path)
		),
		"No temporary file after commit"
	)

	_check(
		not _storage.file_exists(
			_persistence.get_backup_path(_path)
		),
		"No backup required for first save"
	)

	var loaded: Dictionary = (
		_persistence.load_settings(_path)
	)

	_check(
		loaded == settings,
		"First configuration round-trip succeeds"
	)

	_check(
		_persistence.was_successful(),
		"Load success reported"
	)


# ============================================================
# SECOND SAVE
# ============================================================

func _test_second_save(
	first_settings: Dictionary,
	second_settings: Dictionary
) -> void:

	_section("03 - SECOND SAVE")

	_check(
		_persistence.save(_path, second_settings),
		"Second save succeeds"
	)

	var backup_path: String = (
		_persistence.get_backup_path(_path)
	)

	_check(
		_storage.file_exists(backup_path),
		"Previous configuration backed up"
	)

	var backup_data: Dictionary = (
		_storage.read_config(backup_path)
	)

	_check(
		_persistence.extract_settings(backup_data)
		== first_settings,
		"Backup contains previous settings"
	)

	_check(
		_persistence.load_settings(_path)
		== second_settings,
		"Primary contains new settings"
	)

	_check(
		not _storage.file_exists(
			_persistence.get_temporary_path(_path)
		),
		"Temporary file removed after commit"
	)


# ============================================================
# INVALID DATA
# ============================================================

func _test_invalid_data(
	expected_settings: Dictionary
) -> void:

	_section("04 - INVALID DATA")

	var invalid_settings: Dictionary = (
		expected_settings.duplicate(true)
	)

	invalid_settings["audio"]["master_volume"] = 5.0

	_check(
		not _persistence.save(
			_path,
			invalid_settings
		),
		"Invalid settings rejected"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INVALID_DATA,
		"Invalid settings status reported"
	)

	_check(
		_persistence.load_settings(_path)
		== expected_settings,
		"Invalid save preserves primary"
	)


# ============================================================
# RECOVERY
# ============================================================

func _test_recovery(
	expected_settings: Dictionary
) -> void:

	_section("05 - BACKUP RECOVERY")

	var file: FileAccess = FileAccess.open(
		_path,
		FileAccess.WRITE
	)

	_check(
		file != null,
		"Test primary opened for corruption"
	)

	if file == null:
		return

	# Valid CFG syntax, but invalid settings structure.
	# This avoids intentional parser error messages.

	file.store_string(
		"[metadata]\nsettings_version=1\n"
	)

	file.close()

	var loaded: Dictionary = (
		_persistence.load_settings(_path)
	)

	_check(
		_persistence.was_recovered(),
		"Recovery reported"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.RECOVERED_BACKUP,
		"Backup selected as recovery source"
	)

	_check(
		loaded == expected_settings,
		"Previous valid settings recovered"
	)

	_check(
		_storage.file_exists(_path),
		"Primary configuration restored"
	)

	_check(
		_persistence.load_settings(_path)
		== expected_settings,
		"Restored primary can be loaded normally"
	)

	var archived_count: int = 0

	for file_name: String in DirAccess.get_files_at(
		_directory
	):

		if file_name.begins_with(
			"settings_corrupted_"
		):

			archived_count += 1

	_check(
		archived_count == 1,
		"Damaged primary preserved"
	)


# ============================================================
# AUTOLOAD PROTECTION
# ============================================================

func _test_autoload_protection() -> void:

	_section("06 - AUTOLOAD PROTECTION")

	_check(
		SettingsManager.is_persistence_initialized,
		"Persistence initialization completed"
	)

	_check(
		not SettingsManager.persistence_enabled,
		"Production persistence disabled in F6"
	)

	_check(
		not SettingsManager.can_save_settings(),
		"Production save blocked in test scene"
	)

	_check(
		not SettingsManager.save_settings(),
		"Direct production save attempt rejected"
	)


# ============================================================
# CLEANUP
# ============================================================

func _cleanup() -> void:

	_section("07 - CLEANUP")

	var safe_prefix: String = (
		"user://automated_tests/settings_persistence_"
	)

	var safe_directory: bool = (
		_directory.begins_with(safe_prefix)
		and _directory.trim_prefix(safe_prefix).length() == 32
		and not _directory.trim_prefix(safe_prefix).contains("/")
	)

	_check(
		safe_directory,
		"Cleanup path restricted to test directory"
	)

	if not safe_directory:
		return

	var cleanup_success: bool = true

	for file_name: String in DirAccess.get_files_at(
		_directory
	):

		var file_path: String = (
			_directory + "/" + file_name
		)

		var result: Error = DirAccess.remove_absolute(
			ProjectSettings.globalize_path(file_path)
		)

		if result != OK:
			cleanup_success = false

	_check(
		cleanup_success,
		"Test files removed"
	)

	var directory_result: Error = (
		DirAccess.remove_absolute(
			ProjectSettings.globalize_path(_directory)
		)
	)

	_check(
		directory_result == OK,
		"Test directory removed"
	)

	_check(
		not DirAccess.dir_exists_absolute(
			ProjectSettings.globalize_path(_directory)
		),
		"No residual test directory"
	)


# ============================================================
# HELPERS
# ============================================================

func _section(section_name: String) -> void:

	print("")
	print("----------------------------------------")
	print(section_name)
	print("----------------------------------------")


func _check(
	condition: bool,
	test_name: String
) -> void:

	if condition:

		_passed_tests += 1

		print("[PASS] ", test_name)

	else:

		_failed_tests += 1

		printerr("[FAIL] ", test_name)


func _print_results() -> void:

	print("")
	print("========================================")
	print("              TEST RESULTS")
	print("========================================")

	print(
		"Total tests: ",
		_passed_tests + _failed_tests
	)

	print("Passed: ", _passed_tests)
	print("Failed: ", _failed_tests)

	if _failed_tests == 0:

		print("")
		print("ALL SETTINGS PERSISTENCE SMOKE TESTS PASSED")

	else:

		print("")
		printerr("SETTINGS PERSISTENCE SMOKE TESTS FAILED")

	print("========================================")
	print("")

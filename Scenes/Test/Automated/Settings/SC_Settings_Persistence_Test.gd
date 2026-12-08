
extends Node


# ============================================================
# TEST MANAGER
# ============================================================

class TestSettingsManager extends "res://Scripts/Managers/SC_Persistent_Settings_Manager.gd":

	var test_path: String = ""

	func _initialize_persistence() -> void:

		_finish_persistence_initialization(
			_has_safe_settings_path()
		)

	func _get_settings_path() -> String:

		return test_path

	func _has_safe_settings_path() -> bool:

		const PREFIX: String = (
			"user://automated_tests/settings_full_"
		)

		if not test_path.begins_with(PREFIX):
			return false

		if not test_path.ends_with("/settings.cfg"):
			return false

		var unique_id: String = (
			test_path
			.trim_prefix(PREFIX)
			.trim_suffix("/settings.cfg")
		)

		if unique_id.length() != 32:
			return false

		for character: String in unique_id:

			if not "0123456789abcdef".contains(character):
				return false

		return _persistence.is_valid_settings_path(
			test_path
		)


# ============================================================
# STATE
# ============================================================

var _passed: int = 0
var _failed: int = 0

var _failed_names: Array[String] = []

var _directory: String = ""
var _path: String = ""

var _defaults: Dictionary = {}

var _persistence: SettingsPersistence = (
	SettingsPersistence.new()
)

var _storage: SettingsStorage = (
	SettingsStorage.new()
)

var _saved_signals: int = 0
var _dirty_signals: int = 0
var _load_failed_signals: int = 0
var _save_failed_signals: int = 0


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	call_deferred("_run_tests")


func _run_tests() -> void:

	print("")
	print("================================================")
	print("     SETTINGS PERSISTENCE AUTOMATED TESTS")
	print("================================================")

	var unique_id: String = (
		Crypto.new()
		.generate_random_bytes(16)
		.hex_encode()
	)

	_directory = (
		"user://automated_tests/settings_full_"
		+ unique_id
	)

	_path = _directory + "/settings.cfg"

	_defaults = SettingsManager.get_default_settings()

	var production_snapshot: Dictionary = (
		SettingsManager.get_all_settings()
	)

	var production_file: Dictionary = (
		_capture_file("user://settings.cfg")
	)

	var production_backup: Dictionary = (
		_capture_file("user://settings.cfg.bak")
	)

	var production_temporary: Dictionary = (
		_capture_file("user://settings.cfg.tmp")
	)

	var records_file: Dictionary = (
		_capture_file("user://track_records.json")
	)

	var records_backup: Dictionary = (
		_capture_file("user://track_records.json.bak")
	)

	_test_validation()
	_test_transactions()
	_test_recovery()
	_test_version_protection()

	await _test_runtime_integration()

	await _test_runtime_failure()

	_test_isolation(
		production_snapshot,
		production_file,
		production_backup,
		production_temporary,
		records_file,
		records_backup
	)

	_test_cleanup()

	_print_results()


# ============================================================
# HELPERS
# ============================================================

func _check(
	condition: bool,
	test_name: String
) -> void:

	if condition:

		_passed += 1

		print("[PASS] ", test_name)

	else:

		_failed += 1

		_failed_names.append(test_name)

		printerr("[FAIL] ", test_name)


func _section(section_name: String) -> void:

	print("")
	print("------------------------------------------------")
	print(section_name)
	print("------------------------------------------------")


func _make_settings(volume: float) -> Dictionary:

	var settings: Dictionary = _defaults.duplicate(true)

	settings["audio"]["master_volume"] = volume

	return settings


func _backup_path() -> String:

	return _persistence.get_backup_path(_path)


func _temporary_path() -> String:

	return _persistence.get_temporary_path(_path)


func _remove_file(path: String) -> bool:

	if not FileAccess.file_exists(path):
		return true

	return DirAccess.remove_absolute(
		ProjectSettings.globalize_path(path)
	) == OK


func _clear_working_files() -> bool:

	var success: bool = true

	for path: String in [
		_path,
		_backup_path(),
		_temporary_path()
	]:

		if not _remove_file(path):
			success = false

	return success


func _write_config(
	path: String,
	settings: Dictionary
) -> bool:

	return _storage.write_config(
		path,
		_persistence.create_config_data(settings)
	)


func _write_corrupted_config(path: String) -> bool:

	return _storage.write_config(
		path,
		{
			"metadata": {
				"settings_version": 1
			}
		}
	)


func _write_incompatible_config(path: String) -> bool:

	var data: Dictionary = (
		_persistence.create_config_data(_defaults)
	)

	data["metadata"]["settings_version"] = 999

	return _storage.write_config(path, data)


func _capture_file(path: String) -> Dictionary:

	var exists: bool = FileAccess.file_exists(path)

	if not exists:

		return {
			"exists": false,
			"readable": true,
			"hash": ""
		}

	var file_hash: String = FileAccess.get_sha256(path)

	return {
		"exists": true,
		"readable": not file_hash.is_empty(),
		"hash": file_hash
	}

func _file_unchanged(
	path: String,
	snapshot: Dictionary
) -> bool:

	var current: Dictionary = _capture_file(path)

	return (
		bool(snapshot["readable"])
		and bool(current["readable"])
		and current == snapshot
	)


# ============================================================
# 01 - CONFIGURATION VALIDATION
# ============================================================

func _test_validation() -> void:

	_section("01 - CONFIGURATION VALIDATION")

	var valid: Dictionary = (
		_persistence.create_config_data(_defaults)
	)

	_check(
		_persistence.validate_config_data(valid),
		"Complete default configuration accepted"
	)

	_check(
		_persistence.extract_settings(valid) == _defaults,
		"Metadata correctly separated from settings"
	)

	_check(
		not _persistence.validate_config_data({}),
		"Empty configuration rejected"
	)

	var invalid: Dictionary = valid.duplicate(true)

	invalid.erase("metadata")

	_check(
		not _persistence.validate_config_data(invalid),
		"Missing metadata rejected"
	)

	invalid = valid.duplicate(true)
	invalid["metadata"] = "invalid"

	_check(
		not _persistence.validate_config_data(invalid),
		"Invalid metadata type rejected"
	)

	for version: Variant in [0, -1, 1.0, "1", 999]:

		invalid = valid.duplicate(true)

		invalid["metadata"]["settings_version"] = version

		_check(
			not _persistence.validate_config_data(invalid),
			"Invalid or incompatible version: " + str(version)
		)

	invalid = valid.duplicate(true)
	invalid.erase("audio")

	_check(
		not _persistence.validate_config_data(invalid),
		"Missing category rejected"
	)

	invalid = valid.duplicate(true)
	invalid["unknown"] = {"value": true}

	_check(
		not _persistence.validate_config_data(invalid),
		"Unknown category rejected"
	)

	invalid = valid.duplicate(true)
	invalid["audio"] = 1

	_check(
		not _persistence.validate_config_data(invalid),
		"Invalid category type rejected"
	)

	invalid = valid.duplicate(true)
	invalid["audio"].erase("master_volume")

	_check(
		not _persistence.validate_config_data(invalid),
		"Missing setting rejected"
	)

	invalid = valid.duplicate(true)
	invalid["audio"]["unknown"] = 1.0

	_check(
		not _persistence.validate_config_data(invalid),
		"Unknown setting rejected"
	)

	for value: Variant in [
		-0.1, 1.1, INF, NAN, 1, "0.5"
	]:

		invalid = valid.duplicate(true)

		invalid["audio"]["master_volume"] = value

		_check(
			not _persistence.validate_config_data(invalid),
			"Invalid master volume rejected: " + str(value)
		)

	invalid = valid.duplicate(true)
	invalid["display"]["max_fps"] = 75

	_check(
		not _persistence.validate_config_data(invalid),
		"Unsupported FPS limit rejected"
	)

	invalid = valid.duplicate(true)
	invalid["controls"]["controller_deadzone"] = 1.0

	_check(
		not _persistence.validate_config_data(invalid),
		"Invalid controller deadzone rejected"
	)

	var extracted: Dictionary = (
		_persistence.extract_settings(valid)
	)

	extracted["audio"]["master_volume"] = 0.0

	_check(
		valid["audio"]["master_volume"] == 1.0,
		"Extracted settings are independent copies"
	)

	var source: Dictionary = _defaults.duplicate(true)

	var created: Dictionary = (
		_persistence.create_config_data(source)
	)

	created["audio"]["master_volume"] = 0.0

	_check(
		source["audio"]["master_volume"] == 1.0,
		"Configuration creation preserves source data"
	)


# ============================================================
# 02 - SAVE TRANSACTIONS
# ============================================================

func _test_transactions() -> void:

	_section("02 - SAVE TRANSACTIONS")

	_check(
		_clear_working_files(),
		"Transaction test starts with clean paths"
	)

	var first: Dictionary = _make_settings(0.25)
	var second: Dictionary = _make_settings(0.5)
	var third: Dictionary = _make_settings(0.75)

	_check(
		_persistence.load_settings(_path).is_empty()
		and _persistence.last_status
		== SettingsPersistence.Status.FILE_NOT_FOUND,
		"Missing configuration correctly reported"
	)

	_check(
		_persistence.save(_path, first),
		"First transaction succeeds"
	)

	_check(
		_persistence.load_settings(_path) == first,
		"First transaction preserves settings"
	)

	_check(
		not _storage.file_exists(_backup_path()),
		"No backup after first transaction"
	)

	_check(
		_persistence.save(_path, second),
		"Second transaction succeeds"
	)

	_check(
		_persistence.save(_path, third),
		"Third transaction succeeds"
	)

	_check(
		_persistence.load_settings(_path) == third,
		"Primary contains latest configuration"
	)

	_check(
		_persistence.extract_settings(
			_storage.read_config(_backup_path())
		) == second,
		"Backup contains previous configuration"
	)

	_check(
		not _storage.file_exists(_temporary_path()),
		"No temporary file after successful commit"
	)

	var primary_snapshot: Dictionary = (
		_capture_file(_path)
	)

	var backup_snapshot: Dictionary = (
		_capture_file(_backup_path())
	)

	var invalid: Dictionary = _make_settings(2.0)

	_check(
		not _persistence.save(_path, invalid),
		"Invalid transaction rejected"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INVALID_DATA,
		"Invalid transaction status correct"
	)

	_check(
		_file_unchanged(_path, primary_snapshot),
		"Invalid transaction preserves primary bytes"
	)

	_check(
		_file_unchanged(_backup_path(), backup_snapshot),
		"Invalid transaction preserves backup bytes"
	)

	_check(
		not _persistence.save(_temporary_path(), first),
		"Temporary path rejected as primary destination"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INVALID_PATH,
		"Invalid destination status correct"
	)


# ============================================================
# 03 - RECOVERY
# ============================================================

func _test_recovery() -> void:

	_section("03 - RECOVERY")

	var first: Dictionary = _make_settings(0.25)
	var second: Dictionary = _make_settings(0.5)
	var third: Dictionary = _make_settings(0.75)

	# Valid primary takes priority.

	_check(
		_write_config(_temporary_path(), first),
		"Stale temporary configuration created"
	)

	_check(
		_persistence.load_settings(_path) == third,
		"Valid primary takes priority over temporary"
	)

	_check(
		not _persistence.was_recovered(),
		"Normal load is not reported as recovery"
	)

	# Missing primary with valid backup and temporary.

	_check(
		_remove_file(_path),
		"Interrupted commit simulated"
	)

	_check(
		_persistence.load_settings(_path) == first,
		"Temporary preferred when primary is missing"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.RECOVERED_TEMPORARY,
		"Temporary recovery status correct"
	)

	_check(
		_persistence.last_source_path == _temporary_path(),
		"Temporary recovery source recorded"
	)

	_check(
		_persistence.load_settings(_path) == first,
		"Recovered primary readable"
	)

	# Corrupted primary with valid backup.

	_check(
		_write_corrupted_config(_path),
		"Corrupted primary simulated"
	)

	_check(
		_persistence.load_settings(_path) == second,
		"Backup preferred for corrupted primary"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.RECOVERED_BACKUP,
		"Backup recovery status correct"
	)

	_check(
		_persistence.last_source_path == _backup_path(),
		"Backup recovery source recorded"
	)

	# Corrupted primary without backup.

	_check(
		_remove_file(_backup_path()),
		"Backup removed from isolated test"
	)

	_check(
		_write_corrupted_config(_path),
		"Second corrupted primary simulated"
	)

	_check(
		_persistence.load_settings(_path) == first,
		"Temporary used when no valid backup exists"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.RECOVERED_TEMPORARY,
		"Fallback recovery status correct"
	)

	# Missing primary with backup only.

	_check(
		_clear_working_files(),
		"Recovery paths cleared"
	)

	_check(
		_write_config(_backup_path(), second),
		"Standalone backup created"
	)

	_check(
		_persistence.load_settings(_path) == second,
		"Missing primary recovered from backup"
	)

	_check(
		_persistence.was_recovered(),
		"Standalone backup recovery reported"
	)

	# No valid recovery source.

	_check(
		_clear_working_files(),
		"Unrecoverable test paths cleared"
	)

	_check(
		_write_corrupted_config(_path),
		"Unrecoverable primary created"
	)

	_check(
		_write_corrupted_config(_backup_path()),
		"Unrecoverable backup created"
	)

	var primary_snapshot: Dictionary = (
		_capture_file(_path)
	)

	_check(
		_persistence.load_settings(_path).is_empty(),
		"No invalid settings returned after failed recovery"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.RECOVERY_FAILED,
		"Unrecoverable configuration status correct"
	)

	_check(
		not _persistence.save(_path, first),
		"Save blocked until recovery is possible"
	)

	_check(
		_file_unchanged(_path, primary_snapshot),
		"Unrecoverable primary preserved"
	)

	# Repair using a valid backup.

	_check(
		_write_config(_backup_path(), third),
		"Valid recovery source restored"
	)

	_check(
		_persistence.load_settings(_path) == third,
		"Recovery succeeds after repair"
	)

	_check(
		_persistence.save(_path, first),
		"Saving works after successful recovery"
	)


# ============================================================
# 04 - VERSION PROTECTION
# ============================================================

func _test_version_protection() -> void:

	_section("04 - VERSION PROTECTION")

	_check(
		_clear_working_files(),
		"Version test paths cleared"
	)

	_check(
		_write_incompatible_config(_path),
		"Incompatible primary created"
	)

	_check(
		_write_config(_backup_path(), _defaults),
		"Compatible backup created"
	)

	var primary_snapshot: Dictionary = (
		_capture_file(_path)
	)

	_check(
		_persistence.load_settings(_path).is_empty(),
		"Incompatible primary is not loaded"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INCOMPATIBLE_VERSION,
		"Incompatible primary status correct"
	)

	_check(
		not _persistence.save(_path, _defaults),
		"Incompatible primary cannot be overwritten"
	)

	_check(
		_file_unchanged(_path, primary_snapshot),
		"Incompatible primary bytes preserved"
	)

	_check(
		_clear_working_files(),
		"Version test paths reset"
	)

	_check(
		_write_config(_path, _defaults),
		"Compatible primary created"
	)

	_check(
		_write_incompatible_config(_backup_path()),
		"Incompatible backup created"
	)

	_check(
		_persistence.load_settings(_path) == _defaults,
		"Valid primary remains readable"
	)

	var backup_snapshot: Dictionary = (
		_capture_file(_backup_path())
	)

	_check(
		not _persistence.save(_path, _defaults),
		"Save blocked by incompatible backup"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INCOMPATIBLE_VERSION,
		"Incompatible backup status correct"
	)

	_check(
		_file_unchanged(_backup_path(), backup_snapshot),
		"Incompatible backup preserved"
	)

	_check(
		_clear_working_files(),
		"Temporary version test paths cleared"
	)

	_check(
		_write_incompatible_config(_temporary_path()),
		"Incompatible temporary created"
	)

	_check(
		_persistence.load_settings(_path).is_empty(),
		"Incompatible temporary not recovered"
	)

	_check(
		_persistence.last_status
		== SettingsPersistence.Status.INCOMPATIBLE_VERSION,
		"Incompatible temporary status correct"
	)

	_check(
		not _persistence.save(_path, _defaults),
		"Incompatible temporary blocks saving"
	)


# ============================================================
# TEST MANAGER CREATION
# ============================================================

func _create_manager() -> TestSettingsManager:

	var manager: TestSettingsManager = (
		TestSettingsManager.new()
	)

	manager.test_path = _path

	add_child(manager)

	if not manager.is_persistence_initialized:

		await manager.persistence_initialized

	return manager


# ============================================================
# 05 - RUNTIME INTEGRATION
# ============================================================

func _test_runtime_integration() -> void:

	_section("05 - RUNTIME INTEGRATION")

	_check(
		_clear_working_files(),
		"Runtime test starts without saved settings"
	)

	var manager: TestSettingsManager = (
		await _create_manager()
	)

	_check(
		manager.is_initialized,
		"Test manager core initialized"
	)

	_check(
		manager.is_persistence_initialized,
		"Test manager persistence initialized"
	)

	_check(
		manager.persistence_enabled,
		"Isolated persistence enabled"
	)

	_check(
		manager.writes_allowed,
		"First launch allows saving"
	)

	_check(
		manager.can_save_settings(),
		"Test manager can save safely"
	)

	_check(
		not manager.has_unsaved_changes,
		"First launch has no unsaved changes"
	)

	_check(
		manager.get_all_settings() == _defaults,
		"First launch uses defaults"
	)

	_check(
		not _storage.file_exists(_path),
		"First launch does not create file automatically"
	)

	_saved_signals = 0
	_dirty_signals = 0

	manager.settings_saved.connect(
		_on_settings_saved
	)

	manager.unsaved_changes_changed.connect(
		_on_unsaved_changes_changed
	)

	_check(
		manager.set_setting(
			"audio", "master_volume", 0.5
		),
		"Runtime volume modification succeeds"
	)

	_check(
		manager.has_unsaved_changes,
		"Modification marks settings as unsaved"
	)

	_check(
		_dirty_signals == 1,
		"Dirty state signal emitted"
	)

	_check(
		manager.get_saved_settings()
		== _defaults,
		"Saved snapshot remains unchanged"
	)

	_check(
		not manager.load_settings(),
		"Reload blocked while changes are unsaved"
	)

	_check(
		not _storage.file_exists(_path),
		"Runtime modification does not autosave"
	)

	_check(
		manager.discard_unsaved_changes(),
		"Cancel operation succeeds"
	)

	_check(
		manager.get_all_settings() == _defaults,
		"Cancel restores previous settings"
	)

	_check(
		not manager.has_unsaved_changes,
		"Cancel clears dirty state"
	)

	_check(
		_dirty_signals == 2,
		"Cancel emits dirty state change"
	)

	manager.set_setting(
		"audio", "master_volume", 0.25
	)

	manager.set_setting(
		"display", "max_fps", 144
	)

	_check(
		manager.save_settings(),
		"Explicit Apply operation saves settings"
	)

	_check(
		manager.successful_save_count == 1,
		"Successful save counter incremented"
	)

	_check(
		_saved_signals == 1,
		"Settings saved signal emitted"
	)

	_check(
		not manager.has_unsaved_changes,
		"Successful save clears dirty state"
	)

	_check(
		_storage.file_exists(_path),
		"Apply creates configuration file"
	)

	var saved_settings: Dictionary = (
		manager.get_all_settings()
	)

	_check(
		manager.get_saved_settings() == saved_settings,
		"Saved snapshot updated"
	)

	var snapshot_copy: Dictionary = (
		manager.get_saved_settings()
	)

	snapshot_copy["audio"]["master_volume"] = 0.0

	_check(
		manager.get_saved_settings() == saved_settings,
		"Saved snapshot cannot be modified externally"
	)

	manager.reset_all_settings()

	_check(
		manager.has_unsaved_changes,
		"Restore defaults marks settings as unsaved"
	)

	_check(
		_persistence.load_settings(_path) == saved_settings,
		"Restore defaults does not overwrite disk"
	)

	_check(
		manager.discard_unsaved_changes(),
		"Default reset can be cancelled"
	)

	_check(
		manager.get_all_settings() == saved_settings,
		"Cancel restores saved custom preferences"
	)

	# Destroy the manager and create a fresh instance.

	manager.queue_free()
	await get_tree().process_frame


	manager = await _create_manager()

	_check(
		manager.get_all_settings() == saved_settings,
		"New manager restores saved preferences"
	)

	_check(
		manager.get_setting("display", "max_fps") == 144,
		"FPS preference survives manager recreation"
	)

	_check(
		manager.get_setting("audio", "master_volume") == 0.25,
		"Volume preference survives manager recreation"
	)

	_check(
		not manager.has_unsaved_changes,
		"Reloaded manager starts clean"
	)

	_check(
		manager.writes_allowed,
		"Reloaded manager allows saving"
	)

	manager.reset_all_settings()

	_check(
		manager.save_settings(),
		"Default preferences can be saved explicitly"
	)

	manager.queue_free()
	await get_tree().process_frame
	
	manager = await _create_manager()

	_check(
		manager.get_all_settings() == _defaults,
		"Saved defaults restored on recreation"
	)

	_check(
		not manager.has_unsaved_changes,
		"Restored defaults start clean"
	)

	manager.queue_free()
	await get_tree().process_frame


# ============================================================
# 06 - RUNTIME FAILURE AND REPAIR
# ============================================================

func _test_runtime_failure() -> void:

	_section("06 - RUNTIME FAILURE AND REPAIR")

	_check(
		_clear_working_files(),
		"Failure test paths cleared"
	)

	_check(
		_write_incompatible_config(_path),
		"Incompatible runtime configuration created"
	)

	var manager: TestSettingsManager = (
		await _create_manager()
	)

	_check(
		manager.is_persistence_initialized,
		"Initialization completes despite load failure"
	)

	_check(
		manager.persistence_enabled,
		"Persistence remains enabled"
	)

	_check(
		not manager.writes_allowed,
		"Load failure blocks writing"
	)

	_check(
		not manager.can_save_settings(),
		"Unsafe save unavailable"
	)

	_check(
		manager.get_all_settings() == _defaults,
		"Load failure preserves runtime defaults"
	)

	_check(
		not manager.last_error.is_empty(),
		"Load failure exposes error message"
	)

	_check(
		not manager.save_settings(),
		"Explicit save blocked after load failure"
	)

	_load_failed_signals = 0

	manager.settings_load_failed.connect(
		_on_load_failed
	)

	_check(
		not manager.load_settings(),
		"Repeated incompatible load rejected"
	)

	_check(
		_load_failed_signals == 1,
		"Load failure signal emitted"
	)

	# Repair the isolated configuration.

	_check(
		_write_config(_path, _make_settings(0.5)),
		"Compatible configuration restored"
	)

	_check(
		manager.load_settings(),
		"Manager can reload after repair"
	)

	_check(
		manager.writes_allowed,
		"Successful reload re-enables writing"
	)

	_check(
		manager.last_error.is_empty(),
		"Successful reload clears previous error"
	)

	_check(
		manager.get_setting("audio", "master_volume") == 0.5,
		"Repaired settings loaded correctly"
	)

	# Force a save failure with an incompatible backup.

	_check(
		_write_incompatible_config(_backup_path()),
		"Incompatible backup created for save failure"
	)

	_save_failed_signals = 0

	manager.settings_save_failed.connect(
		_on_save_failed
	)

	manager.set_setting(
		"audio", "master_volume", 0.75
	)

	_check(
		not manager.save_settings(),
		"Save fails when backup is incompatible"
	)

	_check(
		_save_failed_signals == 1,
		"Save failure signal emitted"
	)

	_check(
		not manager.writes_allowed,
		"Save failure disables further writes"
	)

	_check(
		manager.has_unsaved_changes,
		"Failed save preserves unsaved state"
	)

	_check(
		manager.successful_save_count == 0,
		"Failed save does not increment success counter"
	)

	_check(
		manager.discard_unsaved_changes(),
		"Failed changes can be discarded"
	)

	_check(
		not manager.has_unsaved_changes,
		"Discard clears failed unsaved changes"
	)

	_check(
		_remove_file(_backup_path()),
		"Blocking test backup removed"
	)

	_check(
		manager.load_settings(),
		"Reload succeeds after removing blocker"
	)

	_check(
		manager.can_save_settings(),
		"Saving available again after repair"
	)

	_check(
		manager.save_settings(),
		"Save succeeds after repair"
	)

	manager.queue_free()
	await get_tree().process_frame

# ============================================================
# 07 - DATA ISOLATION
# ============================================================

func _test_isolation(
	production_snapshot: Dictionary,
	production_file: Dictionary,
	production_backup: Dictionary,
	production_temporary: Dictionary,
	records_file: Dictionary,
	records_backup: Dictionary
) -> void:

	_section("07 - DATA ISOLATION")

	_check(
		SettingsManager.is_persistence_initialized,
		"Production manager initialization completed"
	)

	_check(
		not SettingsManager.persistence_enabled,
		"Production persistence disabled in test scene"
	)

	_check(
		not SettingsManager.can_save_settings(),
		"Production saving blocked"
	)

	_check(
		not SettingsManager.save_settings(),
		"Direct production save attempt rejected"
	)

	_check(
		SettingsManager.get_all_settings()
		== production_snapshot,
		"Production runtime preferences unchanged"
	)

	_check(
		_file_unchanged(
			"user://settings.cfg",
			production_file
		),
		"Production settings file unchanged"
	)

	_check(
		_file_unchanged(
			"user://settings.cfg.bak",
			production_backup
		),
		"Production settings backup unchanged"
	)

	_check(
		_file_unchanged(
			"user://settings.cfg.tmp",
			production_temporary
		),
		"Production temporary file unchanged"
	)

	_check(
		_file_unchanged(
			"user://track_records.json",
			records_file
		),
		"Track records file unchanged"
	)

	_check(
		_file_unchanged(
			"user://track_records.json.bak",
			records_backup
		),
		"Track records backup unchanged"
	)


# ============================================================
# 08 - CLEANUP
# ============================================================

func _test_cleanup() -> void:

	_section("08 - CLEANUP")

	const PREFIX: String = (
		"user://automated_tests/settings_full_"
	)

	var unique_id: String = (
		_directory.trim_prefix(PREFIX)
	)

	var safe: bool = (
		_directory.begins_with(PREFIX)
		and unique_id.length() == 32
	)

	for character: String in unique_id:

		if not "0123456789abcdef".contains(character):
			safe = false

	_check(
		safe,
		"Cleanup restricted to unique test directory"
	)

	if not safe:
		return

	var success: bool = true

	for file_name: String in DirAccess.get_files_at(
		_directory
	):

		if not _remove_file(
			_directory + "/" + file_name
		):

			success = false

	_check(
		success,
		"All isolated test files removed"
	)

	var result: Error = DirAccess.remove_absolute(
		ProjectSettings.globalize_path(_directory)
	)

	_check(
		result == OK,
		"Isolated test directory removed"
	)

	_check(
		not DirAccess.dir_exists_absolute(
			ProjectSettings.globalize_path(_directory)
		),
		"No residual test directory"
	)


# ============================================================
# SIGNAL CALLBACKS
# ============================================================

func _on_settings_saved() -> void:

	_saved_signals += 1


func _on_unsaved_changes_changed(
	_has_changes: bool
) -> void:

	_dirty_signals += 1


func _on_load_failed(_message: String) -> void:

	_load_failed_signals += 1


func _on_save_failed(_message: String) -> void:

	_save_failed_signals += 1


# ============================================================
# RESULTS
# ============================================================

func _print_results() -> void:

	print("")
	print("================================================")
	print("                  TEST RESULTS")
	print("================================================")

	print("Total tests: ", _passed + _failed)
	print("Passed: ", _passed)
	print("Failed: ", _failed)

	if _failed == 0:

		print("")
		print("ALL SETTINGS PERSISTENCE TESTS PASSED")

	else:

		print("")
		print("FAILED TESTS:")

		for test_name: String in _failed_names:

			printerr("- ", test_name)

	print("================================================")
	print("")

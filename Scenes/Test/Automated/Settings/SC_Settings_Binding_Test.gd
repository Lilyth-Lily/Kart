
extends Node


# ============================================================
# STATE
# ============================================================

var _binding: SettingsBinding

var _passed: int = 0
var _failed: int = 0

var _setting_signal_count: int = 0
var _dirty_signal_count: int = 0

var _last_category: String = ""
var _last_key: String = ""
var _last_value: Variant = null

var _last_dirty_state: bool = false


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	call_deferred("_run_tests")


func _run_tests() -> void:

	print("")
	print("========================================")
	print("       SETTINGS BINDING TESTS")
	print("========================================")

	if not SettingsManager.is_persistence_initialized:

		await SettingsManager.persistence_initialized

	if SettingsManager.persistence_enabled:

		printerr(
			"Test aborted: production persistence enabled."
		)

		return

	var initial_settings: Dictionary = (
		SettingsManager.get_all_settings()
	)

	_binding = SettingsBinding.new()

	add_child(_binding)

	_test_initialization()

	_test_read_access()

	_test_validation()

	_test_modification()

	_test_signals()

	_test_restoration(initial_settings)

	_test_isolation()

	_binding.queue_free()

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

		printerr("[FAIL] ", test_name)


func _section(section_name: String) -> void:

	print("")
	print("----------------------------------------")
	print(section_name)
	print("----------------------------------------")


# ============================================================
# 01 - INITIALIZATION
# ============================================================

func _test_initialization() -> void:

	_section("01 - INITIALIZATION")

	_check(
		not _binding.is_initialized,
		"Binding initially inactive"
	)

	_check(
		_binding.get_categories().is_empty(),
		"Inactive binding exposes no categories"
	)

	_check(
		_binding.initialize(),
		"Binding initialization succeeds"
	)

	_check(
		_binding.is_initialized,
		"Binding initialized"
	)

	_check(
		_binding.initialize(),
		"Repeated initialization succeeds safely"
	)


# ============================================================
# 02 - READ ACCESS
# ============================================================

func _test_read_access() -> void:

	_section("02 - READ ACCESS")

	_check(
		_binding.get_categories().size() == 6,
		"Six settings categories available"
	)

	_check(
		_binding.has_category("display"),
		"Display category available"
	)

	_check(
		_binding.has_category("audio"),
		"Audio category available"
	)

	_check(
		not _binding.has_category("unknown"),
		"Unknown category rejected"
	)

	_check(
		not _binding.has_category("data_management"),
		"Data management remains separate"
	)

	_check(
		_binding.has_setting(
			"audio", "master_volume"
		),
		"Known setting available"
	)

	_check(
		not _binding.has_setting(
			"audio", "unknown"
		),
		"Unknown setting rejected"
	)

	_check(
		_binding.get_value(
			"audio", "master_volume"
		) == 1.0,
		"Current volume retrieved"
	)

	_check(
		_binding.get_default_value(
			"audio", "master_volume"
		) == 1.0,
		"Default volume retrieved"
	)

	_check(
		_binding.get_value(
			"audio", "unknown", -1
		) == -1,
		"Fallback value returned"
	)

	_check(
		_binding.get_category_settings(
			"unknown"
		).is_empty(),
		"Unknown category returns empty data"
	)

	_check(
		_binding.get_current_settings()
		== SettingsManager.get_all_settings(),
		"Current snapshot matches manager"
	)

	_check(
		_binding.get_default_settings()
		== SettingsManager.get_default_settings(),
		"Default snapshot matches manager"
	)

	_check(
		_binding.get_saved_settings()
		== SettingsManager.get_saved_settings(),
		"Saved snapshot matches manager"
	)

	var snapshot: Dictionary = (
		_binding.get_current_settings()
	)

	snapshot["audio"]["master_volume"] = 0.0

	_check(
		_binding.get_value(
			"audio", "master_volume"
		) == 1.0,
		"Snapshot modification cannot alter manager"
	)


# ============================================================
# 03 - VALIDATION
# ============================================================

func _test_validation() -> void:

	_section("03 - VALIDATION")

	_check(
		_binding.validate_value(
			"audio", "master_volume", 0.5
		),
		"Valid volume accepted"
	)

	_check(
		not _binding.validate_value(
			"audio", "master_volume", 5.0
		),
		"Out-of-range volume rejected"
	)

	_check(
		not _binding.validate_value(
			"audio", "master_volume", "0.5"
		),
		"Invalid volume type rejected"
	)

	_check(
		not _binding.validate_value(
			"unknown", "value", true
		),
		"Unknown category modification rejected"
	)

	_check(
		not _binding.validate_value(
			"audio", "unknown", 0.5
		),
		"Unknown setting modification rejected"
	)

	_check(
		_binding.validate_value(
			"display", "max_fps", 144
		),
		"Valid FPS limit accepted"
	)

	_check(
		not _binding.validate_value(
			"display", "max_fps", 75
		),
		"Unsupported FPS limit rejected"
	)


# ============================================================
# 04 - MODIFICATION
# ============================================================

func _test_modification() -> void:

	_section("04 - MODIFICATION")

	_check(
		_binding.is_default_value(
			"audio", "master_volume"
		),
		"Initial volume matches default"
	)

	_check(
		_binding.set_value(
			"audio", "master_volume", 0.5
		),
		"Volume modification succeeds"
	)

	_check(
		SettingsManager.get_setting(
			"audio", "master_volume"
		) == 0.5,
		"Binding updates actual manager"
	)

	_check(
		_binding.get_value(
			"audio", "master_volume"
		) == 0.5,
		"Binding reads updated value"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Modification detected as unsaved"
	)

	_check(
		not _binding.is_default_value(
			"audio", "master_volume"
		),
		"Modified value differs from default"
	)

	_check(
		not _binding.set_value(
			"audio", "master_volume", 2.0
		),
		"Invalid modification rejected"
	)

	_check(
		_binding.get_value(
			"audio", "master_volume"
		) == 0.5,
		"Rejected modification preserves value"
	)


# ============================================================
# 05 - SIGNAL SYNCHRONIZATION
# ============================================================

func _test_signals() -> void:

	_section("05 - SIGNAL SYNCHRONIZATION")

	_binding.setting_updated.connect(
		_on_setting_updated
	)

	_binding.dirty_state_changed.connect(
		_on_dirty_state_changed
	)

	_binding.set_value(
		"audio", "master_volume", 0.25
	)

	_check(
		_setting_signal_count == 1,
		"Setting update signal emitted once"
	)

	_check(
		_last_category == "audio",
		"Signal category correct"
	)

	_check(
		_last_key == "master_volume",
		"Signal key correct"
	)

	_check(
		_last_value == 0.25,
		"Signal value correct"
	)

	_binding.set_value(
		"audio", "master_volume", 0.25
	)

	_check(
		_setting_signal_count == 1,
		"Unchanged value emits no duplicate signal"
	)

	SettingsManager.set_setting(
		"audio", "master_volume", 0.75
	)

	_check(
		_setting_signal_count == 2,
		"External manager change forwarded"
	)

	_check(
		_binding.get_value(
			"audio", "master_volume"
		) == 0.75,
		"External modification synchronized"
	)

	_binding.set_value(
		"audio", "master_volume", 1.0
	)

	_check(
		_dirty_signal_count == 1,
		"Dirty state change forwarded"
	)

	_check(
		not _last_dirty_state,
		"Dirty signal reports clean state"
	)

	_check(
		not _binding.has_unsaved_changes(),
		"Restoring original value clears dirty state"
	)


# ============================================================
# 06 - RESTORATION
# ============================================================

func _test_restoration(
	initial_settings: Dictionary
) -> void:

	_section("06 - RESTORATION")

	for category: String in initial_settings.keys():

		var category_data: Dictionary = (
			initial_settings[category]
		)

		for key: String in category_data.keys():

			SettingsManager.set_setting(
				category,
				key,
				category_data[key]
			)

	_check(
		SettingsManager.get_all_settings()
		== initial_settings,
		"Initial runtime settings restored"
	)

	_check(
		not _binding.has_unsaved_changes(),
		"No remaining unsaved changes"
	)


# ============================================================
# 07 - ISOLATION
# ============================================================

func _test_isolation() -> void:

	_section("07 - ISOLATION")

	_check(
		not SettingsManager.persistence_enabled,
		"Production persistence disabled"
	)

	_check(
		not _binding.can_save_settings(),
		"Production saving unavailable"
	)

	_check(
		SettingsManager.successful_save_count == 0,
		"No successful save during test"
	)


# ============================================================
# SIGNAL CALLBACKS
# ============================================================

func _on_setting_updated(
	category: String,
	key: String,
	value: Variant
) -> void:

	_setting_signal_count += 1

	_last_category = category
	_last_key = key
	_last_value = value


func _on_dirty_state_changed(
	has_changes: bool
) -> void:

	_dirty_signal_count += 1

	_last_dirty_state = has_changes


# ============================================================
# RESULTS
# ============================================================

func _print_results() -> void:

	print("")
	print("========================================")
	print("              TEST RESULTS")
	print("========================================")

	print("Total tests: ", _passed + _failed)
	print("Passed: ", _passed)
	print("Failed: ", _failed)

	print("")

	if _failed == 0:

		print("ALL SETTINGS BINDING TESTS PASSED")

	else:

		printerr("SETTINGS BINDING TESTS FAILED")

	print("========================================")


extends Node

# ============================================================
# SETTINGS MANAGER AUTOMATED TESTS
# ============================================================

const SETTINGS_MANAGER_SCRIPT = preload(
	"res://Scripts/Managers/SC_Settings_Manager.gd"
)

# ============================================================
# STATE
# ============================================================

var _manager: Node

var _passed_tests: int = 0
var _failed_tests: int = 0

var _failed_test_names: Array[String] = []

# ============================================================
# SIGNAL TRACKING
# ============================================================

var _initialized_count: int = 0
var _setting_changed_count: int = 0
var _category_reset_count: int = 0
var _settings_reset_count: int = 0

var _last_changed_category: String = ""
var _last_changed_key: String = ""
var _last_changed_value: Variant = null
var _last_reset_category: String = ""

# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("")
	print("================================================")
	print("       SETTINGS MANAGER AUTOMATED TESTS")
	print("================================================")

	_manager = SETTINGS_MANAGER_SCRIPT.new()

	_manager.settings_initialized.connect(
		_on_settings_initialized
	)

	_manager.setting_changed.connect(
		_on_setting_changed
	)

	_manager.category_reset.connect(
		_on_category_reset
	)

	_manager.settings_reset.connect(
		_on_settings_reset
	)

	_test_initialization()

	_test_default_values()

	_test_settings_access()

	_test_settings_modification()

	_test_display_validation()

	_test_graphics_validation()

	_test_audio_validation()

	_test_controls_validation()

	_test_gameplay_accessibility_validation()

	_test_data_isolation()

	_test_signals()

	_test_reset()

	_test_autoload_isolation()

	_manager.free()

	_print_results()

# ============================================================
# TEST HELPERS
# ============================================================

func _check(
	condition: bool,
	test_name: String
) -> void:
	if condition:
		_passed_tests += 1
		print("[PASS] ", test_name)
	else:
		_failed_tests += 1
		_failed_test_names.append(test_name)
		printerr("[FAIL] ", test_name)


func _section(section_name: String) -> void:
	print("")
	print("------------------------------------------------")
	print(section_name)
	print("------------------------------------------------")


func _reset_signal_tracking() -> void:
	_initialized_count = 0
	_setting_changed_count = 0
	_category_reset_count = 0
	_settings_reset_count = 0

	_last_changed_category = ""
	_last_changed_key = ""
	_last_changed_value = null
	_last_reset_category = ""


func _prepare_defaults() -> void:
	_manager.reset_all_settings()
	_reset_signal_tracking()


func _check_rejected(
	category: String,
	key: String,
	value: Variant,
	test_name: String
) -> void:
	var previous_value: Variant = _manager.get_setting(
		category,
		key
	)

	var previous_signal_count: int = _setting_changed_count

	var accepted: bool = _manager.set_setting(
		category,
		key,
		value
	)

	var current_value: Variant = _manager.get_setting(
		category,
		key
	)

	_check(
		not accepted
		and current_value == previous_value
		and _setting_changed_count == previous_signal_count,
		test_name
	)

# ============================================================
# 01 - INITIALIZATION
# ============================================================

func _test_initialization() -> void:
	_section("01 - INITIALIZATION")

	_check(
		not _manager.is_initialized,
		"Manager starts uninitialized"
	)

	_check(
		_manager.get_all_settings().is_empty(),
		"Runtime settings initially empty"
	)

	_check(
		not _manager.set_setting(
			"audio",
			"master_volume",
			0.5
		),
		"Modification rejected before initialization"
	)

	_manager.initialize_settings()

	_check(
		_manager.is_initialized,
		"Manager initialized successfully"
	)

	_check(
		_initialized_count == 1,
		"Initialization signal emitted once"
	)

	_check(
		_manager.get_categories().size() == 6,
		"Six settings categories available"
	)

	_check(
		_manager.SETTINGS_VERSION == 1,
		"Settings version is correct"
	)

	_manager.set_setting(
		"audio",
		"master_volume",
		0.4
	)

	_manager.initialize_settings()

	_check(
		_initialized_count == 1,
		"Repeated initialization emits no signal"
	)

	_check(
		_manager.get_setting(
			"audio",
			"master_volume"
		) == 0.4,
		"Repeated initialization preserves settings"
	)

# ============================================================
# 02 - DEFAULT VALUES
# ============================================================

func _test_default_values() -> void:
	_section("02 - DEFAULT VALUES")

	_prepare_defaults()

	var expected: Dictionary = {
		"display": {
			"window_mode": 0,
			"resolution_width": 1920,
			"resolution_height": 1080,
			"vsync_enabled": true,
			"max_fps": 60
		},
		"graphics": {
			"render_scale": 1.0,
			"msaa_level": 0,
			"shadow_quality": 2
		},
		"audio": {
			"master_volume": 1.0,
			"music_volume": 1.0,
			"sfx_volume": 1.0,
			"ui_volume": 1.0
		},
		"controls": {
			"controller_deadzone": 0.2,
			"vibration_enabled": true
		},
		"gameplay": {
			"camera_shake_enabled": true
		},
		"accessibility": {
			"reduced_motion": false
		}
	}

	for category: String in expected.keys():
		_check(
			_manager.has_category(category),
			"Category exists: " + category
		)

		var category_data: Dictionary = expected[category]

		for key: String in category_data.keys():
			var expected_value: Variant = category_data[key]

			_check(
				_manager.get_setting(
					category,
					key
				) == expected_value,
				"Default value: %s/%s" % [
					category,
					key
				]
			)

	_check(
		_manager.get_all_settings() == expected,
		"Complete default settings structure"
	)

# ============================================================
# 03 - SETTINGS ACCESS
# ============================================================

func _test_settings_access() -> void:
	_section("03 - SETTINGS ACCESS")

	_prepare_defaults()

	_check(
		_manager.has_setting(
			"display",
			"window_mode"
		),
		"Existing setting detected"
	)

	_check(
		not _manager.has_category("unknown"),
		"Unknown category rejected"
	)

	_check(
		not _manager.has_setting(
			"audio",
			"unknown"
		),
		"Unknown setting rejected"
	)

	_check(
		not _manager.has_setting(
			"unknown",
			"master_volume"
		),
		"Setting in unknown category rejected"
	)

	_check(
		_manager.get_setting(
			"audio",
			"unknown"
		) == null,
		"Missing setting returns null"
	)

	_check(
		_manager.get_setting(
			"unknown",
			"unknown",
			123
		) == 123,
		"Missing setting returns custom fallback"
	)

	_check(
		_manager.get_default_setting(
			"audio",
			"unknown",
			-1
		) == -1,
		"Missing default returns fallback"
	)

	_check(
		_manager.get_category_settings(
			"unknown"
		).is_empty(),
		"Unknown category returns empty dictionary"
	)

	_check(
		_manager.get_category_settings(
			"audio"
		).size() == 4,
		"Audio category contains four settings"
	)

	_check(
		_manager.get_default_setting(
			"audio",
			"master_volume"
		) == 1.0,
		"Default setting accessible"
	)

# ============================================================
# 04 - SETTINGS MODIFICATION
# ============================================================

func _test_settings_modification() -> void:
	_section("04 - SETTINGS MODIFICATION")

	_prepare_defaults()

	_check(
		_manager.set_setting(
			"audio",
			"master_volume",
			0.5
		),
		"Valid audio modification accepted"
	)

	_check(
		_manager.get_setting(
			"audio",
			"master_volume"
		) == 0.5,
		"Modified audio value stored"
	)

	_check(
		_manager.set_setting(
			"display",
			"max_fps",
			144
		),
		"Valid FPS modification accepted"
	)

	_check(
		_manager.get_setting(
			"display",
			"max_fps"
		) == 144,
		"Modified FPS value stored"
	)

	_check(
		_manager.set_setting(
			"display",
			"vsync_enabled",
			false
		),
		"Boolean modification accepted"
	)

	_check(
		not _manager.get_setting(
			"display",
			"vsync_enabled"
		),
		"Modified boolean value stored"
	)

	_check(
		not _manager.set_setting(
			"unknown",
			"unknown",
			1
		),
		"Unknown category modification rejected"
	)

	_check(
		not _manager.set_setting(
			"audio",
			"unknown",
			1.0
		),
		"Unknown key modification rejected"
	)

	_check(
		_manager.get_default_setting(
			"audio",
			"master_volume"
		) == 1.0,
		"Modification preserves default value"
	)

# ============================================================
# 05 - DISPLAY VALIDATION
# ============================================================

func _test_display_validation() -> void:
	_section("05 - DISPLAY VALIDATION")

	_prepare_defaults()

	for mode: int in [0, 1, 2]:
		_check(
			_manager.set_setting(
				"display",
				"window_mode",
				mode
			),
			"Valid window mode: %d" % mode
		)

	_check_rejected(
		"display", "window_mode", -1,
		"Negative window mode rejected"
	)

	_check_rejected(
		"display", "window_mode", 3,
		"Unknown window mode rejected"
	)

	_check_rejected(
		"display", "window_mode", 1.0,
		"Float window mode rejected"
	)

	_check(
		_manager.set_setting(
			"display", "resolution_width", 640
		),
		"Minimum resolution width accepted"
	)

	_check(
		_manager.set_setting(
			"display", "resolution_width", 7680
		),
		"Maximum resolution width accepted"
	)

	_check_rejected(
		"display", "resolution_width", 639,
		"Resolution width below minimum rejected"
	)

	_check_rejected(
		"display", "resolution_width", 7681,
		"Resolution width above maximum rejected"
	)

	_check(
		_manager.set_setting(
			"display", "resolution_height", 480
		),
		"Minimum resolution height accepted"
	)

	_check(
		_manager.set_setting(
			"display", "resolution_height", 4320
		),
		"Maximum resolution height accepted"
	)

	_check_rejected(
		"display", "resolution_height", 479,
		"Resolution height below minimum rejected"
	)

	_check_rejected(
		"display", "resolution_height", 4321,
		"Resolution height above maximum rejected"
	)

	for fps: int in [
		0, 30, 60, 90, 120, 144, 165, 240
	]:
		_check(
			_manager.set_setting(
				"display", "max_fps", fps
			),
			"Valid FPS limit: %d" % fps
		)

	_check_rejected(
		"display", "max_fps", -1,
		"Negative FPS limit rejected"
	)

	_check_rejected(
		"display", "max_fps", 75,
		"Unsupported FPS limit rejected"
	)

	_check_rejected(
		"display", "max_fps", "60",
		"String FPS limit rejected"
	)

	_check_rejected(
		"display", "vsync_enabled", 1,
		"Integer VSync value rejected"
	)

# ============================================================
# 06 - GRAPHICS VALIDATION
# ============================================================

func _test_graphics_validation() -> void:
	_section("06 - GRAPHICS VALIDATION")

	_prepare_defaults()

	for scale: float in [0.5, 1.0, 1.5, 2.0]:
		_check(
			_manager.set_setting(
				"graphics", "render_scale", scale
			),
			"Valid render scale: %s" % str(scale)
		)

	_check_rejected(
		"graphics", "render_scale", 0.49,
		"Render scale below minimum rejected"
	)

	_check_rejected(
		"graphics", "render_scale", 2.01,
		"Render scale above maximum rejected"
	)

	_check_rejected(
		"graphics", "render_scale", INF,
		"Infinite render scale rejected"
	)

	_check_rejected(
		"graphics", "render_scale", NAN,
		"NaN render scale rejected"
	)

	for level: int in [0, 1, 2, 3]:
		_check(
			_manager.set_setting(
				"graphics", "msaa_level", level
			),
			"Valid MSAA level: %d" % level
		)

	_check_rejected(
		"graphics", "msaa_level", -1,
		"Negative MSAA level rejected"
	)

	_check_rejected(
		"graphics", "msaa_level", 4,
		"Unsupported MSAA level rejected"
	)

	for quality: int in [0, 1, 2, 3]:
		_check(
			_manager.set_setting(
				"graphics", "shadow_quality", quality
			),
			"Valid shadow quality: %d" % quality
		)

	_check_rejected(
		"graphics", "shadow_quality", -1,
		"Negative shadow quality rejected"
	)

	_check_rejected(
		"graphics", "shadow_quality", 4,
		"Unsupported shadow quality rejected"
	)

# ============================================================
# 07 - AUDIO VALIDATION
# ============================================================

func _test_audio_validation() -> void:
	_section("07 - AUDIO VALIDATION")

	_prepare_defaults()

	var audio_keys: Array[String] = [
		"master_volume",
		"music_volume",
		"sfx_volume",
		"ui_volume"
	]

	for key: String in audio_keys:
		for volume: float in [0.0, 0.5, 1.0]:
			_check(
				_manager.set_setting(
					"audio", key, volume
				),
				"Valid %s: %s" % [
					key,
					str(volume)
				]
			)

		_check_rejected(
			"audio", key, -0.01,
			"Negative volume rejected: " + key
		)

		_check_rejected(
			"audio", key, 1.01,
			"Volume above maximum rejected: " + key
		)

		_check_rejected(
			"audio", key, 1,
			"Integer volume rejected: " + key
		)

		_check_rejected(
			"audio", key, INF,
			"Infinite volume rejected: " + key
		)

		_check_rejected(
			"audio", key, NAN,
			"NaN volume rejected: " + key
		)

# ============================================================
# 08 - CONTROLS VALIDATION
# ============================================================

func _test_controls_validation() -> void:
	_section("08 - CONTROLS VALIDATION")

	_prepare_defaults()

	for deadzone: float in [0.0, 0.2, 0.5, 0.95]:
		_check(
			_manager.set_setting(
				"controls",
				"controller_deadzone",
				deadzone
			),
			"Valid deadzone: %s" % str(deadzone)
		)

	_check_rejected(
		"controls", "controller_deadzone", -0.01,
		"Negative deadzone rejected"
	)

	_check_rejected(
		"controls", "controller_deadzone", 0.96,
		"Deadzone above maximum rejected"
	)

	_check_rejected(
		"controls", "controller_deadzone", INF,
		"Infinite deadzone rejected"
	)

	_check_rejected(
		"controls", "controller_deadzone", NAN,
		"NaN deadzone rejected"
	)

	_check(
		_manager.set_setting(
			"controls",
			"vibration_enabled",
			false
		),
		"Vibration can be disabled"
	)

	_check(
		_manager.set_setting(
			"controls",
			"vibration_enabled",
			true
		),
		"Vibration can be enabled"
	)

	_check_rejected(
		"controls", "vibration_enabled", "false",
		"Invalid vibration type rejected"
	)

# ============================================================
# 09 - GAMEPLAY AND ACCESSIBILITY
# ============================================================

func _test_gameplay_accessibility_validation() -> void:
	_section("09 - GAMEPLAY AND ACCESSIBILITY")

	_prepare_defaults()

	_check(
		_manager.set_setting(
			"gameplay",
			"camera_shake_enabled",
			false
		),
		"Camera shake can be disabled"
	)

	_check(
		_manager.set_setting(
			"gameplay",
			"camera_shake_enabled",
			true
		),
		"Camera shake can be enabled"
	)

	_check_rejected(
		"gameplay", "camera_shake_enabled", 0,
		"Invalid camera shake type rejected"
	)

	_check(
		_manager.set_setting(
			"accessibility",
			"reduced_motion",
			true
		),
		"Reduced motion can be enabled"
	)

	_check(
		_manager.set_setting(
			"accessibility",
			"reduced_motion",
			false
		),
		"Reduced motion can be disabled"
	)

	_check_rejected(
		"accessibility", "reduced_motion", 1,
		"Invalid reduced motion type rejected"
	)

# ============================================================
# 10 - DATA ISOLATION
# ============================================================

func _test_data_isolation() -> void:
	_section("10 - DATA ISOLATION")

	_prepare_defaults()

	var all_settings: Dictionary = (
		_manager.get_all_settings()
	)

	all_settings["audio"]["master_volume"] = 0.0

	_check(
		_manager.get_setting(
			"audio", "master_volume"
		) == 1.0,
		"All-settings copy protects nested values"
	)

	all_settings.erase("display")

	_check(
		_manager.has_category("display"),
		"All-settings copy protects categories"
	)

	var category_data: Dictionary = (
		_manager.get_category_settings("audio")
	)

	category_data["music_volume"] = 0.0

	_check(
		_manager.get_setting(
			"audio", "music_volume"
		) == 1.0,
		"Category copy protects runtime values"
	)

	category_data.erase("sfx_volume")

	_check(
		_manager.has_setting(
			"audio", "sfx_volume"
		),
		"Category copy protects setting keys"
	)

	var defaults: Dictionary = (
		_manager.get_default_settings()
	)

	defaults["audio"]["master_volume"] = 0.0

	_check(
		_manager.get_default_setting(
			"audio", "master_volume"
		) == 1.0,
		"Default settings copy protects values"
	)

	defaults.erase("graphics")

	_check(
		_manager.get_default_settings().has(
			"graphics"
		),
		"Default settings copy protects categories"
	)

# ============================================================
# 11 - SIGNALS
# ============================================================

func _test_signals() -> void:
	_section("11 - SIGNALS")

	_prepare_defaults()

	_manager.set_setting(
		"audio",
		"master_volume",
		0.5
	)

	_check(
		_setting_changed_count == 1,
		"Setting modification emits one signal"
	)

	_check(
		_last_changed_category == "audio",
		"Signal contains correct category"
	)

	_check(
		_last_changed_key == "master_volume",
		"Signal contains correct key"
	)

	_check(
		_last_changed_value == 0.5,
		"Signal contains correct value"
	)

	_check(
		_manager.set_setting(
			"audio", "master_volume", 0.5
		),
		"Unchanged value accepted"
	)

	_check(
		_setting_changed_count == 1,
		"Unchanged value emits no additional signal"
	)

	_check_rejected(
		"audio", "master_volume", -1.0,
		"Invalid modification emits no signal"
	)

	_manager.reset_setting(
		"audio", "master_volume"
	)

	_check(
		_setting_changed_count == 2,
		"Single reset emits setting changed signal"
	)

	_manager.reset_category("audio")

	_check(
		_category_reset_count == 1,
		"Category reset emits one signal"
	)

	_check(
		_last_reset_category == "audio",
		"Category reset signal contains correct name"
	)

	_reset_signal_tracking()

	_manager.reset_all_settings()

	_check(
		_category_reset_count == 6,
		"Full reset emits six category signals"
	)

	_check(
		_settings_reset_count == 1,
		"Full reset emits one settings reset signal"
	)

# ============================================================
# 12 - RESET
# ============================================================

func _test_reset() -> void:
	_section("12 - RESET")

	_prepare_defaults()

	_manager.set_setting(
		"audio", "master_volume", 0.3
	)

	_manager.set_setting(
		"audio", "music_volume", 0.4
	)

	_manager.set_setting(
		"display", "max_fps", 144
	)

	_check(
		_manager.reset_setting(
			"audio", "master_volume"
		),
		"Single setting reset succeeds"
	)

	_check(
		_manager.get_setting(
			"audio", "master_volume"
		) == 1.0,
		"Single setting restored to default"
	)

	_check(
		_manager.get_setting(
			"audio", "music_volume"
		) == 0.4,
		"Single reset preserves other settings"
	)

	_check(
		_manager.reset_category("audio"),
		"Category reset succeeds"
	)

	_check(
		_manager.get_setting(
			"audio", "music_volume"
		) == 1.0,
		"Category reset restores defaults"
	)

	_check(
		_manager.get_setting(
			"display", "max_fps"
		) == 144,
		"Category reset preserves other categories"
	)

	_check(
		not _manager.reset_setting(
			"audio", "unknown"
		),
		"Unknown setting reset rejected"
	)

	_check(
		not _manager.reset_category("unknown"),
		"Unknown category reset rejected"
	)

	_manager.set_setting(
		"graphics", "render_scale", 0.75
	)

	_manager.set_setting(
		"controls", "controller_deadzone", 0.5
	)

	_manager.set_setting(
		"gameplay", "camera_shake_enabled", false
	)

	_manager.set_setting(
		"accessibility", "reduced_motion", true
	)

	_manager.reset_all_settings()

	_check(
		_manager.get_all_settings()
		== _manager.get_default_settings(),
		"Full reset restores every default"
	)

	_check(
		_manager.is_initialized,
		"Full reset preserves initialized state"
	)

	_manager.reset_all_settings()

	_check(
		_manager.get_all_settings()
		== _manager.get_default_settings(),
		"Repeated reset preserves default settings"
	)

# ============================================================
# 13 - AUTOLOAD ISOLATION
# ============================================================

func _test_autoload_isolation() -> void:
	_section("13 - AUTOLOAD ISOLATION")

	_prepare_defaults()

	_check(
		SettingsManager.is_initialized,
		"Production autoload initialized"
	)

	_check(
		_manager != SettingsManager,
		"Test manager is a separate instance"
	)

	var production_snapshot: Dictionary = (
		SettingsManager.get_all_settings()
	)

	_manager.set_setting(
		"audio", "master_volume", 0.13
	)

	_manager.set_setting(
		"display", "max_fps", 240
	)

	_check(
		SettingsManager.get_all_settings()
		== production_snapshot,
		"Test modifications do not affect autoload"
	)

	_manager.reset_all_settings()

	_check(
		SettingsManager.get_all_settings()
		== production_snapshot,
		"Test reset does not affect autoload"
	)

# ============================================================
# SIGNAL CALLBACKS
# ============================================================

func _on_settings_initialized() -> void:
	_initialized_count += 1


func _on_setting_changed(
	category: String,
	key: String,
	value: Variant
) -> void:
	_setting_changed_count += 1

	_last_changed_category = category
	_last_changed_key = key
	_last_changed_value = value


func _on_category_reset(category: String) -> void:
	_category_reset_count += 1
	_last_reset_category = category


func _on_settings_reset() -> void:
	_settings_reset_count += 1

# ============================================================
# RESULTS
# ============================================================

func _print_results() -> void:
	var total_tests: int = (
		_passed_tests + _failed_tests
	)

	print("")
	print("================================================")
	print("                  TEST RESULTS")
	print("================================================")

	print("Total tests: ", total_tests)
	print("Passed: ", _passed_tests)
	print("Failed: ", _failed_tests)

	if _failed_tests == 0:
		print("")
		print("ALL SETTINGS MANAGER TESTS PASSED")
	else:
		print("")
		print("FAILED TESTS:")

		for test_name: String in _failed_test_names:
			printerr("- ", test_name)

	print("================================================")
	print("")

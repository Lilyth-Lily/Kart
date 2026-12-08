
extends Node


# ============================================================
# CONSTANTS
# ============================================================

const OPTIONS_SCENE: PackedScene = preload(
	"res://Scenes/UI/Options/SCN_Options.tscn"
)

const OPTIONS_SCRIPT = preload(
	"res://Scenes/UI/Options/SC_Options.gd"
)

const CATEGORY_IDS: Array[String] = [
	"display",
	"graphics",
	"audio",
	"controls",
	"gameplay",
	"accessibility",
	"data_management"
]

const CATEGORY_TITLES: Array[String] = [
	"Display",
	"Graphics",
	"Audio",
	"Controls",
	"Gameplay",
	"Accessibility",
	"Data Management"
]

const PROTECTED_FILES: Array[String] = [
	"user://settings.cfg",
	"user://settings.cfg.bak",
	"user://settings.cfg.tmp",
	"user://track_records.json",
	"user://track_records.json.bak",
	"user://track_records.json.tmp",
	"user://track_records.json.reset"
]


# ============================================================
# STATE
# ============================================================

var _options: OPTIONS_SCRIPT
var _binding: SettingsBinding

var _passed: int = 0
var _failed: int = 0

var _category_signal_count: int = 0
var _setting_signal_count: int = 0

var _last_category: String = ""

var _initial_settings: Dictionary = {}
var _initial_saved_settings: Dictionary = {}

var _initial_files: Dictionary = {}

var _initial_save_count: int = 0


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	call_deferred("_run_tests")


func _run_tests() -> void:

	print("")
	print("========================================")
	print("       OPTIONS INTEGRATION TESTS")
	print("========================================")

	if not SettingsManager.is_persistence_initialized:

		await SettingsManager.persistence_initialized

	if SettingsManager.persistence_enabled:

		printerr(
			"Test aborted: production persistence enabled."
		)

		return

	if SettingsManager.has_unsaved_changes:

		printerr(
			"Test aborted: unexpected initial dirty state."
		)

		return

	_initial_settings = (
		SettingsManager.get_all_settings()
	)

	_initial_saved_settings = (
		SettingsManager.get_saved_settings()
	)

	_initial_save_count = (
		SettingsManager.successful_save_count
	)

	_initial_files = _capture_protected_files()

	await _create_options()

	_test_initialization()

	_test_category_navigation()

	_test_slider_synchronization()

	_test_footer_states()

	_test_category_defaults()

	_test_cancel()

	_test_apply_protection()

	await _test_exit_confirmation()

	await _test_lifecycle()

	_test_restoration()

	await _destroy_options()

	_test_isolation()

	_print_results()


# ============================================================
# TEST HELPERS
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


func _capture_protected_files() -> Dictionary:

	var snapshot: Dictionary = {}

	for path: String in PROTECTED_FILES:

		if FileAccess.file_exists(path):

			snapshot[path] = (
				FileAccess.get_sha256(path)
			)

		else:

			snapshot[path] = "MISSING"

	return snapshot


func _get_volume() -> float:

	return float(
		SettingsManager.get_setting(
			"audio",
			"master_volume"
		)
	)


func _set_volume(value: float) -> void:

	SettingsManager.set_setting(
		"audio",
		"master_volume",
		value
	)


func _get_initial_volume() -> float:

	return float(
		_initial_settings["audio"]["master_volume"]
	)


func _restore_initial_settings() -> void:

	for category: String in _initial_settings.keys():

		var values: Dictionary = (
			_initial_settings[category]
		)

		for key: String in values.keys():

			SettingsManager.set_setting(
				category,
				key,
				values[key]
			)


# ============================================================
# OPTIONS LIFECYCLE
# ============================================================

func _create_options() -> void:

	_options = OPTIONS_SCENE.instantiate() as OPTIONS_SCRIPT

	add_child(_options)

	await get_tree().process_frame

	_binding = _options.get_settings_binding()


func _destroy_options() -> void:

	if is_instance_valid(_options):

		_options.queue_free()

		await get_tree().process_frame

	_options = null
	_binding = null


# ============================================================
# 01 - INITIALIZATION
# ============================================================

func _test_initialization() -> void:

	_section("01 - INITIALIZATION")

	_check(
		is_instance_valid(_options),
		"Real Options scene instantiated"
	)

	_check(
		is_instance_valid(_binding),
		"Settings binding created automatically"
	)

	_check(
		_binding.is_initialized,
		"Settings binding initialized"
	)

	_check(
		_binding.get_parent() == _options,
		"Binding belongs to Options scene"
	)

	_check(
		_options.get_current_category() == "display",
		"Display selected initially"
	)

	_check(
		_options.category_title.text == "Display",
		"Initial category title correct"
	)

	_check(
		not _options.master_volume_slider.visible,
		"Audio slider initially hidden"
	)

	_check(
		not _options.back_button.disabled,
		"Back initially available"
	)

	_check(
		_options.cancel_button.disabled,
		"Cancel initially disabled"
	)

	_check(
		_options.apply_button.disabled,
		"Apply initially disabled"
	)

	_check(
		_options.display_button.has_focus(),
		"Display receives initial focus"
	)

	_check(
		_options.placeholder_label.text.contains(
			"Read-only preview"
		),
		"Settings preview initialized"
	)


# ============================================================
# 02 - CATEGORY NAVIGATION
# ============================================================

func _test_category_navigation() -> void:

	_section("02 - CATEGORY NAVIGATION")

	for index: int in range(CATEGORY_IDS.size()):

		var category: String = CATEGORY_IDS[index]

		var title: String = CATEGORY_TITLES[index]

		_check(
			_options.select_category(category),
			"Category selectable: " + category
		)

		_check(
			_options.category_title.text == title,
			"Correct title: " + title
		)

		_check(
			_options.master_volume_slider.visible
			== (category == "audio"),
			"Correct slider visibility: " + category
		)

		var pressed_count: int = 0

		for button_node: Node in (
			_options.category_list.get_children()
		):

			if button_node is Button:

				var button: Button = (
					button_node as Button
				)

				if button.button_pressed:

					pressed_count += 1

		_check(
			pressed_count == 1,
			"Exclusive selection: " + category
		)

	_check(
		not _options.select_category("unknown"),
		"Unknown category rejected"
	)

	_check(
		_options.get_current_category()
		== "data_management",
		"Invalid selection preserves category"
	)

	_check(
		_options.placeholder_label.text.contains(
			"Data management coming soon."
		),
		"Data management remains independent"
	)

	_check(
		_options.defaults_button.disabled,
		"Data management defaults disabled"
	)

	_options.category_changed.connect(
		_on_category_changed
	)

	_category_signal_count = 0

	_options.select_category("audio")

	_check(
		_category_signal_count == 1,
		"Category change emits one signal"
	)

	_check(
		_last_category == "audio",
		"Category signal payload correct"
	)

	_options.select_category("audio")

	_check(
		_category_signal_count == 1,
		"Repeated selection emits no duplicate"
	)


# ============================================================
# 03 - SLIDER SYNCHRONIZATION
# ============================================================

func _test_slider_synchronization() -> void:

	_section("03 - SLIDER SYNCHRONIZATION")

	_options.select_category("audio")

	_check(
		_options.master_volume_slider.visible,
		"Audio slider visible"
	)

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			_get_volume() * 100.0
		),
		"Slider reflects manager value"
	)

	_binding.setting_updated.connect(
		_on_setting_updated
	)

	_setting_signal_count = 0

	_options.master_volume_slider.value = 50.0

	_check(
		is_equal_approx(_get_volume(), 0.5),
		"Slider updates actual settings manager"
	)

	_check(
		_options.master_volume_label.text
		== "Master Volume: 50%",
		"Volume label synchronized"
	)

	_check(
		_setting_signal_count == 1,
		"Slider emits exactly one setting update"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Slider modification detected"
	)

	_check(
		_options.placeholder_label.text.contains(
			"Unsaved changes: Yes"
		),
		"Preview reflects dirty state"
	)

	_setting_signal_count = 0

	_set_volume(0.25)

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			25.0
		),
		"External manager change updates slider"
	)

	_check(
		_options.master_volume_label.text
		== "Master Volume: 25%",
		"External change updates volume label"
	)

	_check(
		_setting_signal_count == 1,
		"No recursive slider signal"
	)

	_options.select_category("graphics")

	_check(
		not _options.master_volume_slider.visible,
		"Slider hidden outside Audio"
	)

	_check(
		_options.master_volume_slider.focus_mode
		== Control.FOCUS_NONE,
		"Hidden slider excluded from navigation"
	)

	_options.select_category("audio")

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			25.0
		),
		"Value preserved between categories"
	)


# ============================================================
# 04 - FOOTER STATES
# ============================================================

func _test_footer_states() -> void:

	_section("04 - FOOTER STATES")

	_options.select_category("audio")

	_check(
		not _options.defaults_button.disabled,
		"Defaults available for modified category"
	)

	_check(
		not _options.cancel_button.disabled,
		"Cancel available for dirty settings"
	)

	_check(
		_options.apply_button.disabled,
		"Apply protected during isolated tests"
	)

	_check(
		_options.apply_button.focus_mode
		== Control.FOCUS_NONE,
		"Unavailable Apply excluded from focus"
	)

	_check(
		_options.cancel_button.focus_mode
		== Control.FOCUS_ALL,
		"Available Cancel accepts focus"
	)

	_options.select_category("graphics")

	_check(
		_options.defaults_button.disabled,
		"Defaults disabled for default category"
	)

	_check(
		not _options.cancel_button.disabled,
		"Cancel remains available across categories"
	)

	_options.select_category("data_management")

	_check(
		_options.defaults_button.disabled,
		"Data management cannot reset settings"
	)

	_check(
		not _options.cancel_button.disabled,
		"Global Cancel available in Data Management"
	)


# ============================================================
# 05 - CATEGORY DEFAULTS
# ============================================================

func _test_category_defaults() -> void:

	_section("05 - CATEGORY DEFAULTS")

	_set_volume(0.5)

	SettingsManager.set_setting(
		"graphics",
		"render_scale",
		0.75
	)

	_options.select_category("audio")

	_options.defaults_button.pressed.emit()

	_check(
		is_equal_approx(_get_volume(), 1.0),
		"Defaults button restores Audio"
	)

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			100.0
		),
		"Defaults updates slider"
	)

	_check(
		_options.defaults_button.disabled,
		"Defaults disabled after category reset"
	)

	_check(
		SettingsManager.get_setting(
			"graphics",
			"render_scale"
		) == 0.75,
		"Audio reset preserves Graphics"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Other category changes remain dirty"
	)

	_check(
		_options.status_label.text
		== "Category defaults restored.",
		"Defaults feedback displayed"
	)

	_check(
		SettingsManager.successful_save_count
		== _initial_save_count,
		"Defaults performs no disk save"
	)

	_options.select_category("graphics")

	_check(
		not _options.defaults_button.disabled,
		"Modified Graphics can be reset"
	)

	_options.defaults_button.pressed.emit()

	_check(
		SettingsManager.get_setting(
			"graphics",
			"render_scale"
		) == 1.0,
		"Graphics defaults restored"
	)

	_check(
		not _binding.has_unsaved_changes(),
		"All initial values restored"
	)

	_check(
		not _binding.restore_category_defaults(
			"data_management"
		),
		"Invalid defaults operation rejected"
	)


# ============================================================
# 06 - CANCEL
# ============================================================

func _test_cancel() -> void:

	_section("06 - CANCEL")

	_set_volume(0.5)

	SettingsManager.set_setting(
		"display",
		"max_fps",
		144
	)

	_options.select_category("audio")

	_check(
		not _options.cancel_button.disabled,
		"Cancel available for multiple changes"
	)

	_options.cancel_button.pressed.emit()

	_check(
		is_equal_approx(
			_get_volume(),
			_get_initial_volume()
		),
		"Cancel restores saved Audio"
	)

	_check(
		SettingsManager.get_setting(
			"display",
			"max_fps"
		) == _initial_settings["display"]["max_fps"],
		"Cancel restores other categories"
	)

	_check(
		not _binding.has_unsaved_changes(),
		"Cancel clears dirty state"
	)

	_check(
		_options.cancel_button.disabled,
		"Cancel disabled after restoration"
	)

	_check(
		_options.placeholder_label.text.contains(
			"Unsaved changes: No"
		),
		"Preview synchronized after Cancel"
	)

	_check(
		_options.status_label.text
		== "Unsaved changes discarded.",
		"Cancel feedback displayed"
	)

	_check(
		SettingsManager.successful_save_count
		== _initial_save_count,
		"Cancel performs no disk save"
	)

	_check(
		_binding.cancel_changes(),
		"Repeated Cancel safely succeeds"
	)


# ============================================================
# 07 - APPLY PROTECTION
# ============================================================

func _test_apply_protection() -> void:

	_section("07 - APPLY PROTECTION")

	_set_volume(0.5)

	_check(
		not _binding.can_save_settings(),
		"Production saving unavailable"
	)

	_check(
		_options.apply_button.disabled,
		"Apply button remains disabled"
	)

	_check(
		not _binding.apply_changes(),
		"Unsafe Apply request rejected"
	)

	_check(
		not _binding.last_error.is_empty(),
		"Apply failure exposes error message"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Rejected Apply preserves pending changes"
	)

	_check(
		is_equal_approx(_get_volume(), 0.5),
		"Rejected Apply preserves current value"
	)

	_check(
		_binding.get_saved_settings()
		== _initial_saved_settings,
		"Rejected Apply preserves saved snapshot"
	)

	_options._on_apply_pressed()

	_check(
		_options.status_label.text.begins_with(
			"Save failed:"
		),
		"Apply failure displayed in menu"
	)

	_check(
		not _options.cancel_button.disabled,
		"Cancel remains available after failure"
	)

	_binding.cancel_changes()


# ============================================================
# 08 - EXIT CONFIRMATION
# ============================================================

func _test_exit_confirmation() -> void:

	_section("08 - EXIT CONFIRMATION")

	_options.select_category("audio")

	_set_volume(0.5)

	_options.audio_button.grab_focus()

	_options.back_button.pressed.emit()

	await get_tree().process_frame

	_check(
		_options.exit_confirmation.visible,
		"Back opens unsaved changes confirmation"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Opening confirmation preserves changes"
	)

	_check(
		is_equal_approx(_get_volume(), 0.5),
		"Opening confirmation preserves value"
	)

	_options.exit_confirmation.canceled.emit()

	await get_tree().process_frame

	_check(
		not _options.exit_confirmation.visible,
		"Stay closes confirmation"
	)

	_check(
		_binding.has_unsaved_changes(),
		"Stay preserves pending changes"
	)

	_check(
		is_equal_approx(_get_volume(), 0.5),
		"Stay preserves modified value"
	)

	_check(
		_options.audio_button.has_focus(),
		"Previous focus restored after Stay"
	)

	_options.back_button.pressed.emit()

	await get_tree().process_frame

	_check(
		_options.exit_confirmation.visible,
		"Confirmation can be reopened"
	)

	_options.exit_confirmation.canceled.emit()

	await get_tree().process_frame

	_binding.cancel_changes()

	_check(
		not _binding.has_unsaved_changes(),
		"Pending changes safely restored"
	)


# ============================================================
# 09 - LIFECYCLE
# ============================================================

func _test_lifecycle() -> void:

	_section("09 - LIFECYCLE")

	_set_volume(0.75)

	var old_options_ref: WeakRef = (
		weakref(_options)
	)

	var old_binding_ref: WeakRef = (
		weakref(_binding)
	)

	await _destroy_options()

	_check(
		old_options_ref.get_ref() == null,
		"Previous Options instance destroyed"
	)

	_check(
		old_binding_ref.get_ref() == null,
		"Previous binding instance destroyed"
	)

	_check(
		is_equal_approx(_get_volume(), 0.75),
		"Manager state survives scene destruction"
	)

	await _create_options()

	_check(
		is_instance_valid(_options),
		"Options successfully recreated"
	)

	_check(
		_binding.is_initialized,
		"New binding initialized"
	)

	_check(
		_options.get_current_category() == "display",
		"Recreated menu selects Display"
	)

	_options.select_category("audio")

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			75.0
		),
		"Recreated slider reads current manager state"
	)

	_check(
		not _options.cancel_button.disabled,
		"Recreated menu detects pending changes"
	)

	_setting_signal_count = 0

	_binding.setting_updated.connect(
		_on_setting_updated
	)

	_set_volume(0.25)

	_check(
		_setting_signal_count == 1,
		"Recreated binding forwards one signal"
	)

	_check(
		is_equal_approx(
			_options.master_volume_slider.value,
			25.0
		),
		"Recreated menu synchronizes correctly"
	)

	_options.cancel_button.pressed.emit()

	_check(
		not _binding.has_unsaved_changes(),
		"Cancel works after menu recreation"
	)


# ============================================================
# 10 - RESTORATION
# ============================================================

func _test_restoration() -> void:

	_section("10 - RESTORATION")

	_restore_initial_settings()

	_check(
		SettingsManager.get_all_settings()
		== _initial_settings,
		"Initial runtime settings restored"
	)

	_check(
		SettingsManager.get_saved_settings()
		== _initial_saved_settings,
		"Saved snapshot remains unchanged"
	)

	_check(
		not SettingsManager.has_unsaved_changes,
		"No remaining unsaved changes"
	)

	_check(
		_options.cancel_button.disabled,
		"Cancel disabled after restoration"
	)

	_check(
		_options.apply_button.disabled,
		"Apply disabled after restoration"
	)


# ============================================================
# 11 - ISOLATION
# ============================================================

func _test_isolation() -> void:

	_section("11 - ISOLATION")

	_check(
		not SettingsManager.persistence_enabled,
		"Production persistence remains disabled"
	)

	_check(
		SettingsManager.successful_save_count
		== _initial_save_count,
		"No successful save during integration tests"
	)

	var final_files: Dictionary = (
		_capture_protected_files()
	)

	for path: String in PROTECTED_FILES:

		_check(
			final_files[path] == _initial_files[path],
			"Protected file unchanged: " + path
		)

	_check(
		not is_instance_valid(_options),
		"Options instance cleaned up"
	)

	_check(
		not is_instance_valid(_binding),
		"Binding instance cleaned up"
	)


# ============================================================
# SIGNAL CALLBACKS
# ============================================================

func _on_category_changed(
	category_id: String
) -> void:

	_category_signal_count += 1

	_last_category = category_id


func _on_setting_updated(
	_category: String,
	_key: String,
	_value: Variant
) -> void:

	_setting_signal_count += 1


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

		print("ALL OPTIONS INTEGRATION TESTS PASSED")

	else:

		printerr("OPTIONS INTEGRATION TESTS FAILED")

	print("========================================")

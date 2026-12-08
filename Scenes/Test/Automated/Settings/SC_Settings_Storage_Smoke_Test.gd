
extends Node


# ============================================================
# SETTINGS STORAGE SMOKE TEST
# ============================================================

var _passed_tests: int = 0
var _failed_tests: int = 0


func _ready() -> void:

	call_deferred("_run_tests")


func _run_tests() -> void:

	print("")
	print("========================================")
	print("     SETTINGS STORAGE SMOKE TEST")
	print("========================================")

	var storage: SettingsStorage = (
		SettingsStorage.new()
	)

	var unique_id: String = (
		Crypto.new()
		.generate_random_bytes(16)
		.hex_encode()
	)

	var test_path: String = (
		"user://automated_tests/"
		+ "settings_storage_"
		+ unique_id
		+ ".cfg"
	)

	var expected_data: Dictionary = {
		"metadata": {
			"settings_version": 1
		},
		"display": {
			"max_fps": 144,
			"vsync_enabled": false
		},
		"audio": {
			"master_volume": 0.75
		},
		"controls": {
			"bindings": [
				{
					"event_type": "joypad_button",
					"button_index": 0
				}
			]
		}
	}

	# --------------------------------------------------------
	# PATH VALIDATION
	# --------------------------------------------------------

	_check(
		storage.is_valid_path(test_path),
		"Test path accepted"
	)

	_check(
		storage.is_valid_path("user://settings.cfg"),
		"Production settings path accepted"
	)

	_check(
		not storage.is_valid_path(
			"res://settings.cfg"
		),
		"Resource path rejected"
	)

	_check(
		not storage.is_valid_path(
			"user://../settings.cfg"
		),
		"Path traversal rejected"
	)

	_check(
		not storage.is_valid_path(
			"user://track_records.json"
		),
		"Records path rejected"
	)

	# --------------------------------------------------------
	# MISSING FILE
	# --------------------------------------------------------

	var missing_data: Dictionary = (
		storage.read_config(test_path)
	)

	_check(
		missing_data.is_empty(),
		"Missing file returns empty dictionary"
	)

	_check(
		storage.last_status
		== SettingsStorage.Status.FILE_NOT_FOUND,
		"Missing file status reported"
	)

	# --------------------------------------------------------
	# WRITE
	# --------------------------------------------------------

	_check(
		storage.write_config(
			test_path,
			expected_data
		),
		"Configuration written successfully"
	)

	_check(
		storage.was_successful(),
		"Write success status reported"
	)

	_check(
		storage.file_exists(test_path),
		"Configuration file exists"
	)

	# --------------------------------------------------------
	# READ
	# --------------------------------------------------------

	var loaded_data: Dictionary = (
		storage.read_config(test_path)
	)

	_check(
		storage.was_successful(),
		"Configuration read successfully"
	)

	_check(
		loaded_data == expected_data,
		"Configuration round-trip preserves data"
	)

	var display_data: Dictionary = (
		loaded_data.get("display", {})
	)

	var audio_data: Dictionary = (
		loaded_data.get("audio", {})
	)

	_check(
		typeof(display_data.get("max_fps"))
		== TYPE_INT,
		"Integer type preserved"
	)

	_check(
		typeof(display_data.get("vsync_enabled"))
		== TYPE_BOOL,
		"Boolean type preserved"
	)

	_check(
		typeof(audio_data.get("master_volume"))
		== TYPE_FLOAT,
		"Float type preserved"
	)

	# --------------------------------------------------------
	# INVALID DATA
	# --------------------------------------------------------

	_check(
		not storage.write_config(
			test_path,
			{}
		),
		"Empty configuration rejected"
	)

	_check(
		storage.last_status
		== SettingsStorage.Status.INVALID_DATA,
		"Invalid data status reported"
	)

	_check(
		not storage.write_config(
			test_path,
			{
				"audio": {
					"master_volume": INF
				}
			}
		),
		"Infinite value rejected"
	)

	_check(
		not storage.write_config(
			test_path,
			{
				"audio": {
					"master_volume": null
				}
			}
		),
		"Null value rejected"
	)

	_check(
		storage.read_config(test_path)
		== expected_data
		and storage.was_successful(),
		"Invalid writes preserve existing file"
	)

	# --------------------------------------------------------
	# CLEANUP
	# --------------------------------------------------------

	var cleanup_result: Error = (
		DirAccess.remove_absolute(
			ProjectSettings.globalize_path(
				test_path
			)
		)
	)

	_check(
		cleanup_result == OK,
		"Temporary test file removed"
	)

	_check(
		not storage.file_exists(test_path),
		"No residual test file"
	)

	# --------------------------------------------------------
	# RESULTS
	# --------------------------------------------------------

	_print_results()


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
		print("ALL SETTINGS STORAGE SMOKE TESTS PASSED")

	else:

		print("")
		printerr("SETTINGS STORAGE SMOKE TESTS FAILED")

	print("========================================")
	print("")

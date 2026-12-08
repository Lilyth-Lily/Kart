
extends RefCounted
class_name SettingsPersistence


# ============================================================
# CONSTANTS
# ============================================================

const MANAGER_SCRIPT = preload(
	"res://Scripts/Managers/SC_Settings_Manager.gd"
)

const SETTINGS_VERSION: int = 1


# ============================================================
# STATUS
# ============================================================

enum Status {
	SUCCESS,
	FILE_NOT_FOUND,
	RECOVERED_BACKUP,
	RECOVERED_TEMPORARY,
	INVALID_PATH,
	INVALID_DATA,
	INCOMPATIBLE_VERSION,
	STORAGE_ERROR,
	VERIFICATION_FAILED,
	BACKUP_FAILED,
	COMMIT_FAILED,
	RECOVERY_FAILED
}

enum FileState {
	MISSING,
	VALID,
	CORRUPTED,
	INCOMPATIBLE,
	UNREADABLE
}


# ============================================================
# STATE
# ============================================================

var last_status: Status = Status.SUCCESS
var last_error: String = ""
var last_source_path: String = ""

var _storage: SettingsStorage = SettingsStorage.new()


# ============================================================
# PATHS
# ============================================================

func is_valid_settings_path(path: String) -> bool:

	return (
		_storage.is_valid_path(path)
		and path.ends_with(".cfg")
	)


func get_temporary_path(path: String) -> String:

	return path + ".tmp"


func get_backup_path(path: String) -> String:

	return path + ".bak"


# ============================================================
# DATA CONVERSION
# ============================================================

func create_config_data(settings: Dictionary) -> Dictionary:

	var data: Dictionary = settings.duplicate(true)

	data["metadata"] = {
		"settings_version": SETTINGS_VERSION
	}

	return data


func extract_settings(data: Dictionary) -> Dictionary:

	var settings: Dictionary = data.duplicate(true)

	settings.erase("metadata")

	return settings


# ============================================================
# DATA VALIDATION
# ============================================================

func validate_config_data(data: Dictionary) -> bool:

	return _get_data_state(data) == FileState.VALID


func _get_data_state(data: Dictionary) -> FileState:

	var metadata_value: Variant = data.get(
		"metadata",
		null
	)

	if not metadata_value is Dictionary:
		return FileState.CORRUPTED

	var metadata: Dictionary = metadata_value

	var version: Variant = metadata.get(
		"settings_version",
		null
	)

	if not version is int:
		return FileState.CORRUPTED

	if int(version) <= 0:
		return FileState.CORRUPTED

	if int(version) != SETTINGS_VERSION:
		return FileState.INCOMPATIBLE

	var validator = MANAGER_SCRIPT.new()

	validator.initialize_settings()

	var valid: bool = _validate_settings(
		extract_settings(data),
		validator
	)

	validator.free()

	if not valid:
		return FileState.CORRUPTED

	return FileState.VALID


func _validate_settings(
	settings: Dictionary,
	validator: Node
) -> bool:

	var defaults: Dictionary = (
		validator.get_default_settings()
	)

	if settings.size() != defaults.size():
		return false

	for category: Variant in defaults.keys():

		if not settings.has(category):
			return false

		var category_value: Variant = settings[category]

		if not category_value is Dictionary:
			return false

		var category_data: Dictionary = category_value
		var default_category: Dictionary = defaults[category]

		if category_data.size() != default_category.size():
			return false

		for key: Variant in default_category.keys():

			if not category_data.has(key):
				return false

			if not validator.validate_setting(
				str(category),
				str(key),
				category_data[key]
			):
				return false

	return true


# ============================================================
# FILE INSPECTION
# ============================================================

func _inspect_file(path: String) -> Dictionary:

	var data: Dictionary = _storage.read_config(path)

	if not _storage.was_successful():

		match _storage.last_status:

			SettingsStorage.Status.FILE_NOT_FOUND:

				return {
					"state": FileState.MISSING,
					"data": {}
				}

			SettingsStorage.Status.INVALID_CONFIG, \
			SettingsStorage.Status.INVALID_DATA, \
			SettingsStorage.Status.FILE_TOO_LARGE:

				return {
					"state": FileState.CORRUPTED,
					"data": {}
				}

			_:

				return {
					"state": FileState.UNREADABLE,
					"data": {}
				}

	return {
		"state": _get_data_state(data),
		"data": data
	}


func _get_blocking_status(
	inspection: Dictionary
) -> Status:

	var state: int = int(inspection["state"])

	if state == FileState.INCOMPATIBLE:
		return Status.INCOMPATIBLE_VERSION

	if state == FileState.UNREADABLE:
		return Status.STORAGE_ERROR

	return Status.SUCCESS


# ============================================================
# SAVE TRANSACTION
# ============================================================

func save(
	path: String,
	settings: Dictionary
) -> bool:

	_clear_status()

	if not is_valid_settings_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid settings path: " + path
		)

	var data: Dictionary = create_config_data(settings)

	if not validate_config_data(data):

		return _fail(
			Status.INVALID_DATA,
			"Settings failed validation."
		)

	var temporary_path: String = get_temporary_path(path)
	var backup_path: String = get_backup_path(path)

	var primary: Dictionary = _inspect_file(path)
	var backup: Dictionary = _inspect_file(backup_path)
	var temporary: Dictionary = _inspect_file(temporary_path)

	for inspection: Dictionary in [
		primary,
		backup,
		temporary
	]:

		var blocking_status: Status = (
			_get_blocking_status(inspection)
		)

		if blocking_status != Status.SUCCESS:

			return _fail(
				blocking_status,
				"Existing configuration blocks saving."
			)

	var primary_state: int = int(primary["state"])

	# Existing damaged configurations must be recovered
	# before a new transaction can overwrite them.

	if primary_state != FileState.VALID:

		if (
			primary_state != FileState.MISSING
			or int(backup["state"]) != FileState.MISSING
			or int(temporary["state"]) != FileState.MISSING
		):

			return _fail(
				Status.RECOVERY_FAILED,
				"Existing files require recovery first."
			)

	# Stage the new configuration.

	if not _storage.write_config(
		temporary_path,
		data
	):

		return _fail(
			Status.STORAGE_ERROR,
			_storage.last_error
		)

	if not _verify_file(temporary_path, data):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Temporary configuration verification failed."
		)

	# Preserve the previous valid primary.

	if primary_state == FileState.VALID:

		if not _rename_file(path, backup_path):

			return _fail(
				Status.BACKUP_FAILED,
				"Unable to rotate primary into backup."
			)

	# Commit the new primary.

	if not _rename_file(temporary_path, path):

		return _fail(
			Status.COMMIT_FAILED,
			"Unable to commit temporary configuration."
		)

	if not _verify_file(path, data):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Committed configuration verification failed."
		)

	last_source_path = path

	return true


# ============================================================
# LOADING
# ============================================================

func load_settings(path: String) -> Dictionary:

	_clear_status()

	if not is_valid_settings_path(path):

		_fail(
			Status.INVALID_PATH,
			"Invalid settings path: " + path
		)

		return {}

	var backup_path: String = get_backup_path(path)
	var temporary_path: String = get_temporary_path(path)

	var primary: Dictionary = _inspect_file(path)

	var primary_state: int = int(primary["state"])

	# A valid primary is always authoritative.

	if primary_state == FileState.VALID:

		last_source_path = path

		return extract_settings(primary["data"])

	var primary_block: Status = (
		_get_blocking_status(primary)
	)

	if primary_block != Status.SUCCESS:

		_fail(
			primary_block,
			"Primary configuration cannot be loaded safely."
		)

		return {}

	var backup: Dictionary = _inspect_file(backup_path)
	var temporary: Dictionary = _inspect_file(temporary_path)

	for inspection: Dictionary in [backup, temporary]:

		var blocking_status: Status = (
			_get_blocking_status(inspection)
		)

		if blocking_status != Status.SUCCESS:

			_fail(
				blocking_status,
				"Recovery blocked by an existing file."
			)

			return {}

	var backup_state: int = int(backup["state"])
	var temporary_state: int = int(temporary["state"])

	# Interrupted commit: prefer a verified temporary
	# configuration when the primary is missing.

	if (
		primary_state == FileState.MISSING
		and temporary_state == FileState.VALID
	):

		return _recover(
			path,
			temporary_path,
			temporary["data"],
			Status.RECOVERED_TEMPORARY
		)

	# Damaged primary: prefer the previous valid backup.

	if backup_state == FileState.VALID:

		return _recover(
			path,
			backup_path,
			backup["data"],
			Status.RECOVERED_BACKUP
		)

	if temporary_state == FileState.VALID:

		return _recover(
			path,
			temporary_path,
			temporary["data"],
			Status.RECOVERED_TEMPORARY
		)

	if (
		primary_state == FileState.MISSING
		and backup_state == FileState.MISSING
		and temporary_state == FileState.MISSING
	):

		_fail(
			Status.FILE_NOT_FOUND,
			"No saved settings found."
		)

		return {}

	_fail(
		Status.RECOVERY_FAILED,
		"No valid configuration could be recovered."
	)

	return {}


# ============================================================
# RECOVERY
# ============================================================

func _recover(
	path: String,
	source_path: String,
	data: Dictionary,
	recovery_status: Status
) -> Dictionary:

	# Use an independent staging file so the recovery
	# source remains untouched until verification.

	var recovery_path: String = _create_unique_path(
		path,
		"recovery"
	)

	if not _storage.write_config(recovery_path, data):

		_fail(
			Status.RECOVERY_FAILED,
			"Unable to stage recovered configuration."
		)

		return {}

	if not _verify_file(recovery_path, data):

		_fail(
			Status.RECOVERY_FAILED,
			"Recovery staging verification failed."
		)

		return {}

	# Preserve a damaged primary for diagnostics.

	if _storage.file_exists(path):

		var archive_path: String = _create_unique_path(
			path,
			"corrupted"
		)

		if not _rename_file(path, archive_path):

			_fail(
				Status.RECOVERY_FAILED,
				"Unable to archive damaged configuration."
			)

			return {}

	if not _rename_file(recovery_path, path):

		_fail(
			Status.RECOVERY_FAILED,
			"Unable to commit recovered configuration."
		)

		return {}

	if not _verify_file(path, data):

		_fail(
			Status.RECOVERY_FAILED,
			"Recovered configuration verification failed."
		)

		return {}

	last_status = recovery_status
	last_error = ""
	last_source_path = source_path

	return extract_settings(data)


func _create_unique_path(
	path: String,
	label: String
) -> String:

	var unique_id: String = (
		Crypto.new()
		.generate_random_bytes(16)
		.hex_encode()
	)

	return (
		path.trim_suffix(".cfg")
		+ "_"
		+ label
		+ "_"
		+ unique_id
		+ ".cfg"
	)


# ============================================================
# FILE OPERATIONS
# ============================================================

func _verify_file(
	path: String,
	expected_data: Dictionary
) -> bool:

	var inspection: Dictionary = _inspect_file(path)

	if int(inspection["state"]) != FileState.VALID:
		return false

	return inspection["data"] == expected_data


func _rename_file(
	source_path: String,
	destination_path: String
) -> bool:

	if not _storage.is_valid_path(source_path):
		return false

	if not _storage.is_valid_path(destination_path):
		return false

	var result: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(source_path),
		ProjectSettings.globalize_path(destination_path)
	)

	return result == OK


# ============================================================
# STATUS
# ============================================================

func was_successful() -> bool:

	return last_status in [
		Status.SUCCESS,
		Status.RECOVERED_BACKUP,
		Status.RECOVERED_TEMPORARY
	]


func was_recovered() -> bool:

	return last_status in [
		Status.RECOVERED_BACKUP,
		Status.RECOVERED_TEMPORARY
	]


func get_status_name() -> String:

	return str(Status.keys()[int(last_status)])


func _clear_status() -> void:

	last_status = Status.SUCCESS
	last_error = ""
	last_source_path = ""


func _fail(
	status: Status,
	message: String
) -> bool:

	last_status = status
	last_error = message

	return false

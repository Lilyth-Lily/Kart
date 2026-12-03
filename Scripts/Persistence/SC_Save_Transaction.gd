
extends RefCounted
class_name SaveTransaction


# ============================================================
# STATUS
# ============================================================

enum Status {
	SUCCESS,
	RECOVERED_BACKUP,
	RECOVERED_TEMPORARY,
	FILE_NOT_FOUND,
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
# DEPENDENCIES
# ============================================================

var storage: SaveStorage = SaveStorage.new()


# ============================================================
# OPERATION STATE
# ============================================================

var last_status: Status = Status.SUCCESS
var last_error: String = ""
var last_source_path: String = ""


# ============================================================
# PATH HELPERS
# ============================================================

func get_temporary_path(path: String) -> String:

	return path + ".tmp"


func get_backup_path(path: String) -> String:

	return path + ".bak"


func is_valid_save_path(path: String) -> bool:

	if not storage.is_valid_path(path):
		return false

	if not path.ends_with(".json"):
		return false

	return true


# ============================================================
# SAVE
# ============================================================

func save(
	path: String,
	data: Dictionary,
	expected_version: int,
	validator: Callable
) -> bool:

	_clear_status()

	if not is_valid_save_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid save path: " + path
		)

	if expected_version <= 0 or not validator.is_valid():

		return _fail(
			Status.INVALID_DATA,
			"Invalid save configuration."
		)

	var data_state: FileState = _validate_data(
		data,
		expected_version,
		validator
	)

	if data_state == FileState.INCOMPATIBLE:

		return _fail(
			Status.INCOMPATIBLE_VERSION,
			"New save data has an incompatible version."
		)

	if data_state != FileState.VALID:

		return _fail(
			Status.INVALID_DATA,
			"New save data failed validation."
		)

	var temporary_path: String = get_temporary_path(path)
	var backup_path: String = get_backup_path(path)

	var primary_info: Dictionary = _inspect_file(
		path,
		expected_version,
		validator
	)

	var backup_info: Dictionary = _inspect_file(
		backup_path,
		expected_version,
		validator
	)

	var temporary_info: Dictionary = _inspect_file(
		temporary_path,
		expected_version,
		validator
	)

	var primary_state: FileState = primary_info["state"]
	var backup_state: FileState = backup_info["state"]
	var temporary_state: FileState = temporary_info["state"]

	# Never overwrite incompatible or unreadable files.

	for state: FileState in [
		primary_state,
		backup_state,
		temporary_state
	]:

		if state == FileState.INCOMPATIBLE:

			return _fail(
				Status.INCOMPATIBLE_VERSION,
				"An existing save has an incompatible version."
			)

		if state == FileState.UNREADABLE:

			return _fail(
				Status.STORAGE_ERROR,
				"An existing save file cannot be read."
			)

	# Require recovery before saving when the primary
	# file is not valid but other files still exist.

	if primary_state != FileState.VALID:

		var existing_files: bool = (
			primary_state != FileState.MISSING
			or backup_state != FileState.MISSING
			or temporary_state != FileState.MISSING
		)

		if existing_files:

			return _fail(
				Status.RECOVERY_FAILED,
				"Existing save files require recovery first."
			)

	# Write new data without touching the primary save.

	if not storage.write_json(temporary_path, data):

		return _fail(
			Status.STORAGE_ERROR,
			storage.last_error
		)

	# Read and validate the temporary file.

	var verification: Dictionary = _inspect_file(
		temporary_path,
		expected_version,
		validator
	)

	if verification["state"] != FileState.VALID:

		return _fail(
			Status.VERIFICATION_FAILED,
			"Temporary save failed validation."
		)

	if not _data_matches(data, verification["data"]):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Temporary save differs from source data."
		)

	# Move the previous valid primary to the backup.

	if primary_state == FileState.VALID:

		if not _rename_file(path, backup_path):

			return _fail(
				Status.BACKUP_FAILED,
				"Unable to preserve previous save."
			)

	# Install the verified temporary file.

	if not _rename_file(temporary_path, path):

		return _fail(
			Status.COMMIT_FAILED,
			"Unable to install new save. Recovery files preserved."
		)

	# Verify the installed primary file.

	var committed_info: Dictionary = _inspect_file(
		path,
		expected_version,
		validator
	)

	if committed_info["state"] != FileState.VALID:

		return _fail(
			Status.VERIFICATION_FAILED,
			"Installed save failed validation."
		)

	if not _data_matches(data, committed_info["data"]):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Installed save differs from source data."
		)

	last_source_path = path

	return true


# ============================================================
# LOAD AND RECOVERY
# ============================================================

func load(
	path: String,
	expected_version: int,
	validator: Callable
) -> Dictionary:

	_clear_status()

	if not is_valid_save_path(path):

		_fail(
			Status.INVALID_PATH,
			"Invalid save path: " + path
		)

		return {}

	if expected_version <= 0 or not validator.is_valid():

		_fail(
			Status.INVALID_DATA,
			"Invalid load configuration."
		)

		return {}

	var temporary_path: String = get_temporary_path(path)
	var backup_path: String = get_backup_path(path)

	var primary_info: Dictionary = _inspect_file(
		path,
		expected_version,
		validator
	)

	var primary_state: FileState = primary_info["state"]

	# A valid primary is always preferred.

	if primary_state == FileState.VALID:

		last_source_path = path

		return primary_info["data"]

	# Do not silently downgrade an incompatible save.

	if primary_state == FileState.INCOMPATIBLE:

		_fail(
			Status.INCOMPATIBLE_VERSION,
			"Primary save has an incompatible version."
		)

		return {}

	if primary_state == FileState.UNREADABLE:

		_fail(
			Status.STORAGE_ERROR,
			"Primary save cannot be read."
		)

		return {}

	# Inspect recovery candidates.

	var backup_info: Dictionary = _inspect_file(
		backup_path,
		expected_version,
		validator
	)

	var temporary_info: Dictionary = _inspect_file(
		temporary_path,
		expected_version,
		validator
	)

	var backup_state: FileState = backup_info["state"]
	var temporary_state: FileState = temporary_info["state"]

	for state: FileState in [
		backup_state,
		temporary_state
	]:

		if state == FileState.INCOMPATIBLE:

			_fail(
				Status.INCOMPATIBLE_VERSION,
				"A recovery file has an incompatible version."
			)

			return {}

		if state == FileState.UNREADABLE:

			_fail(
				Status.STORAGE_ERROR,
				"A recovery file cannot be read."
			)

			return {}

	# A missing primary may indicate an interrupted commit.
	# In that case, prefer the fully validated temporary file.

	if primary_state == FileState.MISSING:

		if temporary_state == FileState.VALID:

			return _recover(
				path,
				temporary_path,
				temporary_info["data"],
				expected_version,
				validator,
				Status.RECOVERED_TEMPORARY
			)

	# Prefer the last committed backup when the primary
	# exists but is corrupted.

	if backup_state == FileState.VALID:

		return _recover(
			path,
			backup_path,
			backup_info["data"],
			expected_version,
			validator,
			Status.RECOVERED_BACKUP
		)

	# Use the temporary file as a last recovery candidate.

	if temporary_state == FileState.VALID:

		return _recover(
			path,
			temporary_path,
			temporary_info["data"],
			expected_version,
			validator,
			Status.RECOVERED_TEMPORARY
		)

	# No save files: normal first launch.

	if (
		primary_state == FileState.MISSING
		and backup_state == FileState.MISSING
		and temporary_state == FileState.MISSING
	):

		_fail(
			Status.FILE_NOT_FOUND,
			"No save files found."
		)

		return {}

	# Preserve all files if recovery is impossible.

	_fail(
		Status.RECOVERY_FAILED,
		"No valid recovery file found."
	)

	return {}


# ============================================================
# RECOVERY
# ============================================================

func _recover(
	path: String,
	source_path: String,
	data: Dictionary,
	expected_version: int,
	validator: Callable,
	recovery_status: Status
) -> Dictionary:

	# Keep the recovery source intact.
	# Use a unique staging file for restoration.

	var recovery_path: String = (
		path
		+ ".recovery."
		+ Crypto.new().generate_random_bytes(16).hex_encode()
	)

	if not storage.write_json(recovery_path, data):

		_fail(
			Status.RECOVERY_FAILED,
			storage.last_error
		)

		return {}

	var recovery_info: Dictionary = _inspect_file(
		recovery_path,
		expected_version,
		validator
	)

	if recovery_info["state"] != FileState.VALID:

		_fail(
			Status.RECOVERY_FAILED,
			"Recovery staging file failed validation."
		)

		return {}

	if not _data_matches(data, recovery_info["data"]):

		_fail(
			Status.RECOVERY_FAILED,
			"Recovery staging file differs from source."
		)

		return {}

	# Preserve a corrupted primary for diagnostics.

	if storage.file_exists(path):

		var corrupted_path: String = (
			path
			+ ".corrupted."
			+ Crypto.new().generate_random_bytes(16).hex_encode()
		)

		if not _rename_file(path, corrupted_path):

			_fail(
				Status.RECOVERY_FAILED,
				"Unable to preserve corrupted primary."
			)

			return {}

	# Install the restored primary.

	if not _rename_file(recovery_path, path):

		_fail(
			Status.RECOVERY_FAILED,
			"Unable to restore primary save."
		)

		return {}

	var restored_info: Dictionary = _inspect_file(
		path,
		expected_version,
		validator
	)

	if restored_info["state"] != FileState.VALID:

		_fail(
			Status.RECOVERY_FAILED,
			"Restored primary failed validation."
		)

		return {}

	if not _data_matches(data, restored_info["data"]):

		_fail(
			Status.RECOVERY_FAILED,
			"Restored primary differs from recovery source."
		)

		return {}

	last_status = recovery_status
	last_source_path = source_path

	return restored_info["data"]


# ============================================================
# FILE INSPECTION
# ============================================================

func _inspect_file(
	path: String,
	expected_version: int,
	validator: Callable
) -> Dictionary:

	var data: Dictionary = storage.read_json(path)

	if not storage.was_successful():

		match storage.last_status:

			SaveStorage.Status.FILE_NOT_FOUND:

				return {
					"state": FileState.MISSING,
					"data": {}
				}

			SaveStorage.Status.INVALID_JSON, \
			SaveStorage.Status.INVALID_DATA:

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
		"state": _validate_data(
			data,
			expected_version,
			validator
		),
		"data": data
	}


# ============================================================
# DATA VALIDATION
# ============================================================

func _validate_data(
	data: Dictionary,
	expected_version: int,
	validator: Callable
) -> FileState:

	if not data.has("data_version"):
		return FileState.CORRUPTED

	var version: Variant = data["data_version"]

	if not (version is int or version is float):
		return FileState.CORRUPTED

	var numeric_version: float = float(version)

	if not is_finite(numeric_version):
		return FileState.CORRUPTED

	if numeric_version != floorf(numeric_version):
		return FileState.CORRUPTED

	if numeric_version <= 0.0:
		return FileState.CORRUPTED

	if numeric_version != float(expected_version):
		return FileState.INCOMPATIBLE

	if not validator.is_valid():
		return FileState.CORRUPTED

	var validation_result: Variant = validator.call(data)

	if not validation_result is bool:
		return FileState.CORRUPTED

	if not bool(validation_result):
		return FileState.CORRUPTED

	return FileState.VALID


# ============================================================
# DATA COMPARISON
# ============================================================

func _data_matches(
	expected: Dictionary,
	actual: Dictionary
) -> bool:

	# Normalize the expected data through JSON so that
	# integer and floating-point representations match.

	var parser: JSON = JSON.new()

	var normalized_json: String = JSON.stringify(
		expected,
		"",
		true,
		true
	)

	if parser.parse(normalized_json) != OK:
		return false

	var normalized_data: Variant = parser.data

	if not normalized_data is Dictionary:
		return false

	return (
		JSON.stringify(normalized_data, "", true, true)
		== JSON.stringify(actual, "", true, true)
	)


# ============================================================
# FILE OPERATIONS
# ============================================================

func _rename_file(
	source_path: String,
	destination_path: String
) -> bool:

	if not storage.is_valid_path(source_path):
		return false

	if not storage.is_valid_path(destination_path):
		return false

	var absolute_source: String = (
		ProjectSettings.globalize_path(source_path)
	)

	var absolute_destination: String = (
		ProjectSettings.globalize_path(destination_path)
	)

	var result: Error = DirAccess.rename_absolute(
		absolute_source,
		absolute_destination
	)

	return result == OK


# ============================================================
# STATUS MANAGEMENT
# ============================================================

func was_successful() -> bool:

	return (
		last_status == Status.SUCCESS
		or last_status == Status.RECOVERED_BACKUP
		or last_status == Status.RECOVERED_TEMPORARY
	)


func was_recovered() -> bool:

	return (
		last_status == Status.RECOVERED_BACKUP
		or last_status == Status.RECOVERED_TEMPORARY
	)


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

extends RefCounted
class_name SaveReset


# ============================================================
# STATUS
# ============================================================

enum Status {
	SUCCESS,
	INVALID_PATH,
	INVALID_DATA,
	DIRECTORY_FAILED,
	STAGING_FAILED,
	VERIFICATION_FAILED,
	CLEANUP_FAILED,
	COMMIT_FAILED,
	RESET_PENDING,
	INCOMPATIBLE_VERSION,
	STORAGE_ERROR
}


# ============================================================
# DEPENDENCIES
# ============================================================

var storage: SaveStorage = SaveStorage.new()

var transaction: SaveTransaction = SaveTransaction.new()


# ============================================================
# OPERATION STATE
# ============================================================

var last_status: Status = Status.SUCCESS

var last_error: String = ""

var removed_file_count: int = 0


# ============================================================
# PATH HELPERS
# ============================================================

func get_reset_path(path: String) -> String:

	return path + ".reset"


func is_valid_reset_path(path: String) -> bool:

	return transaction.is_valid_save_path(path)


func has_pending_reset(path: String) -> bool:

	if not is_valid_reset_path(path):
		return false

	return storage.file_exists(
		get_reset_path(path)
	)


# ============================================================
# RESET OPERATION
# ============================================================

func reset(
	path: String,
	replacement_data: Dictionary,
	expected_version: int,
	validator: Callable
) -> bool:

	_clear_status()

	if not is_valid_reset_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid reset path: " + path
		)

	if has_pending_reset(path):

		return _fail(
			Status.RESET_PENDING,
			"A previous reset must be completed first."
		)

	if not _validate_data(
		replacement_data,
		expected_version,
		validator
	):

		return _fail(
			Status.INVALID_DATA,
			"Invalid replacement data."
		)

	if not _check_existing_versions(
		path,
		expected_version
	):
		return false

	if not storage.ensure_directory(path):

		return _fail(
			Status.DIRECTORY_FAILED,
			storage.last_error
		)

	var reset_path: String = get_reset_path(path)

	# Prepare the replacement before deleting anything.

	if not storage.write_json(
		reset_path,
		replacement_data
	):

		return _fail(
			Status.STAGING_FAILED,
			storage.last_error
		)

	var staged_data: Dictionary = (
		storage.read_json(reset_path)
	)

	if not storage.was_successful():

		return _fail(
			Status.VERIFICATION_FAILED,
			storage.last_error
		)

	if not _validate_data(
		staged_data,
		expected_version,
		validator
	):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Staged reset data is invalid."
		)

	if not _data_matches(
		replacement_data,
		staged_data
	):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Staged reset data does not match."
		)

	return _commit_reset(
		path,
		staged_data,
		expected_version,
		validator
	)


# ============================================================
# PENDING RESET RECOVERY
# ============================================================

func resume_pending_reset(
	path: String,
	expected_version: int,
	validator: Callable
) -> bool:

	_clear_status()

	if not is_valid_reset_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid reset path: " + path
		)

	if not has_pending_reset(path):
		return true

	var staged_data: Dictionary = (
		storage.read_json(
			get_reset_path(path)
		)
	)

	if not storage.was_successful():

		return _fail(
			Status.VERIFICATION_FAILED,
			storage.last_error
		)

	if not _validate_data(
		staged_data,
		expected_version,
		validator
	):

		return _fail(
			Status.INVALID_DATA,
			"Pending reset contains invalid data."
		)

	return _commit_reset(
		path,
		staged_data,
		expected_version,
		validator
	)


# ============================================================
# RESET COMMIT
# ============================================================

func _commit_reset(
	path: String,
	replacement_data: Dictionary,
	expected_version: int,
	validator: Callable
) -> bool:

	# Protect incompatible existing saves.

	if not _check_existing_versions(
		path,
		expected_version
	):
		return false

	# Remove old recovery sources first.
	# Keep the primary and reset staging files.

	if not _cleanup_recovery_files(path):
		return false

	# Install the replacement.
	# The staging file remains available until
	# the new primary has been verified.

	if not storage.write_json(
		path,
		replacement_data
	):

		return _fail(
			Status.COMMIT_FAILED,
			storage.last_error
		)

	var committed_data: Dictionary = (
		storage.read_json(path)
	)

	if not storage.was_successful():

		return _fail(
			Status.VERIFICATION_FAILED,
			storage.last_error
		)

	if not _validate_data(
		committed_data,
		expected_version,
		validator
	):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Committed reset data is invalid."
		)

	if not _data_matches(
		replacement_data,
		committed_data
	):

		return _fail(
			Status.VERIFICATION_FAILED,
			"Committed reset data does not match."
		)

	# Verify that no old recovery files remain.

	var remaining_files: PackedStringArray = (
		get_recovery_files(path)
	)

	if last_status != Status.SUCCESS:
		return false

	if not remaining_files.is_empty():

		return _fail(
			Status.CLEANUP_FAILED,
			"Old recovery files still exist."
		)

	# Remove the reset marker only after success.

	if not _remove_file(get_reset_path(path)):

		return _fail(
			Status.CLEANUP_FAILED,
			"Unable to remove reset staging file."
		)

	return true


# ============================================================
# RECOVERY FILE DISCOVERY
# ============================================================

func get_recovery_files(
	path: String
) -> PackedStringArray:

	var recovery_files: PackedStringArray = (
		PackedStringArray()
	)

	if not is_valid_reset_path(path):

		_fail(
			Status.INVALID_PATH,
			"Invalid recovery search path."
		)

		return recovery_files

	var absolute_path: String = (
		ProjectSettings.globalize_path(path)
	)

	var directory_path: String = (
		absolute_path.get_base_dir()
	)

	var file_name: String = (
		absolute_path.get_file()
	)

	if not DirAccess.dir_exists_absolute(
		directory_path
	):

		return recovery_files

	var directory: DirAccess = (
		DirAccess.open(directory_path)
	)

	if directory == null:

		_fail(
			Status.DIRECTORY_FAILED,
			"Unable to inspect save directory."
		)

		return recovery_files

	directory.include_hidden = true

	var list_error: Error = (
		directory.list_dir_begin()
	)

	if list_error != OK:

		_fail(
			Status.DIRECTORY_FAILED,
			"Unable to list save directory."
		)

		return recovery_files

	# Preserve the user:// prefix, including
	# files located directly in the user directory.

	var relative_path: String = path.trim_prefix(
		"user://"
	)

	var relative_directory: String = (
		relative_path.get_base_dir()
	)

	var entry: String = directory.get_next()

	while not entry.is_empty():

		if not directory.current_is_dir():

			if _is_recovery_file(
				entry,
				file_name
			):

				var recovery_path: String = (
					"user://" + entry
				)

				if not relative_directory.is_empty():

					recovery_path = (
						"user://"
						+ relative_directory.path_join(entry)
					)

				if not storage.is_valid_path(
					recovery_path
				):

					directory.list_dir_end()

					_fail(
						Status.INVALID_PATH,
						"Invalid recovery file path."
					)

					return PackedStringArray()

				recovery_files.append(
					recovery_path
				)

		entry = directory.get_next()

	directory.list_dir_end()

	recovery_files.sort()

	return recovery_files


func _is_recovery_file(
	entry: String,
	file_name: String
) -> bool:

	if entry == file_name + ".bak":
		return true

	if entry == file_name + ".tmp":
		return true

	if entry.begins_with(
		file_name + ".corrupted."
	):

		return true

	if entry.begins_with(
		file_name + ".recovery."
	):

		return true

	return false


# ============================================================
# FILE CLEANUP
# ============================================================

func _cleanup_recovery_files(
	path: String
) -> bool:

	var recovery_files: PackedStringArray = (
		get_recovery_files(path)
	)

	if last_status != Status.SUCCESS:
		return false

	for recovery_path: String in recovery_files:

		if not _remove_file(recovery_path):

			return _fail(
				Status.CLEANUP_FAILED,
				"Unable to remove: " + recovery_path
			)

	return true


func _remove_file(path: String) -> bool:

	if not storage.is_valid_path(path):
		return false

	if not storage.file_exists(path):
		return true

	var absolute_path: String = (
		ProjectSettings.globalize_path(path)
	)

	var result: Error = (
		DirAccess.remove_absolute(
			absolute_path
		)
	)

	if result != OK:
		return false

	if storage.file_exists(path):
		return false

	removed_file_count += 1

	return true


# ============================================================
# EXISTING VERSION PROTECTION
# ============================================================

func _check_existing_versions(
	path: String,
	expected_version: int
) -> bool:

	var paths: PackedStringArray = (
		get_recovery_files(path)
	)

	if last_status != Status.SUCCESS:
		return false

	paths.append(path)

	for existing_path: String in paths:

		if not storage.file_exists(
			existing_path
		):
			continue

		var data: Dictionary = (
			storage.read_json(existing_path)
		)

		if not storage.was_successful():

			if (
				storage.last_status
				== SaveStorage.Status.INVALID_JSON
				or storage.last_status
				== SaveStorage.Status.INVALID_DATA
			):
				continue

			return _fail(
				Status.STORAGE_ERROR,
				"Unable to inspect: "
				+ existing_path
			)

		if not data.has("data_version"):
			continue

		var version: Variant = data["data_version"]

		if not (
			version is int
			or version is float
		):
			continue

		var numeric_version: float = (
			float(version)
		)

		if not is_finite(numeric_version):
			continue

		if numeric_version <= 0.0:
			continue

		if numeric_version != floorf(
			numeric_version
		):
			continue

		if numeric_version != float(
			expected_version
		):

			return _fail(
				Status.INCOMPATIBLE_VERSION,
				"Incompatible save version: "
				+ existing_path
			)

	return true


# ============================================================
# DATA VALIDATION
# ============================================================

func _validate_data(
	data: Dictionary,
	expected_version: int,
	validator: Callable
) -> bool:

	if expected_version <= 0:
		return false

	if not validator.is_valid():
		return false

	if not data.has("data_version"):
		return false

	var version: Variant = data["data_version"]

	if not (
		version is int
		or version is float
	):

		return false

	var numeric_version: float = float(version)

	if not is_finite(numeric_version):
		return false

	if numeric_version != float(expected_version):
		return false

	var validation_result: Variant = (
		validator.call(data)
	)

	if not validation_result is bool:
		return false

	return bool(validation_result)


# ============================================================
# DATA COMPARISON
# ============================================================

func _data_matches(
	expected: Dictionary,
	actual: Dictionary
) -> bool:

	var parser: JSON = JSON.new()

	var normalized_json: String = (
		JSON.stringify(
			expected,
			"",
			true,
			true
		)
	)

	if parser.parse(normalized_json) != OK:
		return false

	var normalized_data: Variant = parser.data

	if not normalized_data is Dictionary:
		return false

	return (
		JSON.stringify(
			normalized_data,
			"",
			true,
			true
		)
		==
		JSON.stringify(
			actual,
			"",
			true,
			true
		)
	)


# ============================================================
# STATUS MANAGEMENT
# ============================================================

func was_successful() -> bool:

	return last_status == Status.SUCCESS


func get_status_name() -> String:

	return str(
		Status.keys()[int(last_status)]
	)


func _clear_status() -> void:

	last_status = Status.SUCCESS

	last_error = ""

	removed_file_count = 0


func _fail(
	status: Status,
	message: String
) -> bool:

	last_status = status

	last_error = message

	return false

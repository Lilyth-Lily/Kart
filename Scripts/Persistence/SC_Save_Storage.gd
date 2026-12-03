
extends RefCounted
class_name SaveStorage


# ============================================================
# CONSTANTS
# ============================================================

const MAX_FILE_SIZE: int = 16 * 1024 * 1024


# ============================================================
# STATUS
# ============================================================

enum Status {
	SUCCESS,
	FILE_NOT_FOUND,
	INVALID_PATH,
	OPEN_FAILED,
	READ_FAILED,
	WRITE_FAILED,
	INVALID_JSON,
	INVALID_DATA,
	FILE_TOO_LARGE,
	DIRECTORY_FAILED
}


# ============================================================
# OPERATION STATE
# ============================================================

var last_status: Status = Status.SUCCESS
var last_error: String = ""


# ============================================================
# PATH VALIDATION
# ============================================================

func is_valid_path(path: String) -> bool:

	if not path.begins_with("user://"):
		return false

	var relative_path: String = path.trim_prefix("user://")

	if relative_path.strip_edges().is_empty():
		return false

	if relative_path.contains("\\"):
		return false

	if relative_path.contains(":"):
		return false

	for component: String in relative_path.split("/"):

		if component.is_empty():
			return false

		if component == "." or component == "..":
			return false

	return true


# ============================================================
# FILE INFORMATION
# ============================================================

func file_exists(path: String) -> bool:

	if not is_valid_path(path):
		return false

	return FileAccess.file_exists(path)


# ============================================================
# DIRECTORY MANAGEMENT
# ============================================================

func ensure_directory(path: String) -> bool:

	_clear_status()

	if not is_valid_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid save path: " + path
		)

	var directory: String = (
		ProjectSettings.globalize_path(path).get_base_dir()
	)

	if DirAccess.dir_exists_absolute(directory):
		return true

	var result: Error = (
		DirAccess.make_dir_recursive_absolute(directory)
	)

	if result != OK:

		return _fail(
			Status.DIRECTORY_FAILED,
			"Unable to create directory: " + directory
		)

	return true


# ============================================================
# JSON WRITING
# ============================================================

func write_json(
	path: String,
	data: Dictionary
) -> bool:

	_clear_status()

	if not is_valid_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid save path: " + path
		)

	if not _is_json_compatible(data):

		return _fail(
			Status.INVALID_DATA,
			"Data contains unsupported JSON values."
		)

	var json_text: String = JSON.stringify(
		data,
		"\t",
		true,
		true
	)

	if json_text.to_utf8_buffer().size() > MAX_FILE_SIZE:

		return _fail(
			Status.FILE_TOO_LARGE,
			"Save data exceeds the maximum file size."
		)

	if not ensure_directory(path):
		return false

	var file: FileAccess = FileAccess.open(
		path,
		FileAccess.WRITE
	)

	if file == null:

		return _fail(
			Status.OPEN_FAILED,
			"Unable to open file for writing: " + path
		)

	file.store_string(json_text)
	file.flush()

	var write_error: Error = file.get_error()

	file.close()

	if write_error != OK:

		return _fail(
			Status.WRITE_FAILED,
			"Unable to write file: " + path
		)

	return true


# ============================================================
# JSON READING
# ============================================================

func read_json(path: String) -> Dictionary:

	_clear_status()

	if not is_valid_path(path):

		_fail(
			Status.INVALID_PATH,
			"Invalid save path: " + path
		)

		return {}

	if not FileAccess.file_exists(path):

		_fail(
			Status.FILE_NOT_FOUND,
			"Save file not found: " + path
		)

		return {}

	var file: FileAccess = FileAccess.open(
		path,
		FileAccess.READ
	)

	if file == null:

		_fail(
			Status.OPEN_FAILED,
			"Unable to open file for reading: " + path
		)

		return {}

	var file_size: int = file.get_length()

	if file_size > MAX_FILE_SIZE:

		file.close()

		_fail(
			Status.FILE_TOO_LARGE,
			"Save file exceeds the maximum file size."
		)

		return {}

	var file_content: PackedByteArray = (
		file.get_buffer(file_size)
	)

	file.close()

	if file_content.size() != file_size:

		_fail(
			Status.READ_FAILED,
			"Unable to read complete file: " + path
		)

		return {}

	var json_text: String = (
		file_content.get_string_from_utf8()
	)

	var parser: JSON = JSON.new()

	var parse_result: Error = parser.parse(json_text)

	if parse_result != OK:

		_fail(
			Status.INVALID_JSON,
			"Invalid JSON at line %d: %s" % [
				parser.get_error_line(),
				parser.get_error_message()
			]
		)

		return {}

	var parsed_data: Variant = parser.data

	if not parsed_data is Dictionary:

		_fail(
			Status.INVALID_DATA,
			"Save file root must be a Dictionary."
		)

		return {}

	if not _is_json_compatible(parsed_data):

		_fail(
			Status.INVALID_DATA,
			"Save file contains unsupported values."
		)

		return {}

	return parsed_data


# ============================================================
# JSON DATA VALIDATION
# ============================================================

func _is_json_compatible(
	value: Variant,
	depth: int = 0
) -> bool:

	if depth > 64:
		return false

	match typeof(value):

		TYPE_NIL:
			return true

		TYPE_BOOL:
			return true

		TYPE_INT:
			return true

		TYPE_FLOAT:
			return is_finite(float(value))

		TYPE_STRING:
			return true

		TYPE_ARRAY:

			for item: Variant in value:

				if not _is_json_compatible(
					item,
					depth + 1
				):
					return false

			return true

		TYPE_DICTIONARY:

			for key: Variant in value.keys():

				if not key is String:
					return false

				if not _is_json_compatible(
					value[key],
					depth + 1
				):
					return false

			return true

		_:
			return false


# ============================================================
# STATUS MANAGEMENT
# ============================================================

func was_successful() -> bool:

	return last_status == Status.SUCCESS


func get_status_name() -> String:

	return str(Status.keys()[int(last_status)])


func _clear_status() -> void:

	last_status = Status.SUCCESS
	last_error = ""


func _fail(
	status: Status,
	message: String
) -> bool:

	last_status = status
	last_error = message

	return false

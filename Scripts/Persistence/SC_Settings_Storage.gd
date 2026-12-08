
extends RefCounted
class_name SettingsStorage


# ============================================================
# CONSTANTS
# ============================================================

const MAX_FILE_SIZE: int = 1024 * 1024
const MAX_DATA_DEPTH: int = 32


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
	INVALID_CONFIG,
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

	var relative_path: String = (
		path.trim_prefix("user://")
	)

	if relative_path.strip_edges().is_empty():
		return false

	if relative_path.contains("\\"):
		return false

	if relative_path.contains(":"):
		return false

	for component: String in relative_path.split("/"):

		if component.strip_edges().is_empty():
			return false

		if component == "." or component == "..":
			return false

		if component != component.strip_edges():
			return false

		if component.ends_with("."):
			return false

		for character: String in [
			"<", ">", "\"", "|", "?", "*"
		]:
			if component.contains(character):
				return false

		for index: int in range(component.length()):
			if component.unicode_at(index) < 32:
				return false

	return (
		path.ends_with(".cfg")
		or path.ends_with(".cfg.tmp")
		or path.ends_with(".cfg.bak")
	)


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
			"Invalid settings path: " + path
		)

	var directory: String = (
		ProjectSettings.globalize_path(path)
		.get_base_dir()
	)

	if DirAccess.dir_exists_absolute(directory):
		return true

	var result: Error = (
		DirAccess.make_dir_recursive_absolute(
			directory
		)
	)

	if result != OK:

		return _fail(
			Status.DIRECTORY_FAILED,
			"Unable to create directory: " + directory
		)

	return true


# ============================================================
# CONFIG WRITING
# ============================================================

func write_config(
	path: String,
	data: Dictionary
) -> bool:

	_clear_status()

	if not is_valid_path(path):

		return _fail(
			Status.INVALID_PATH,
			"Invalid settings path: " + path
		)

	if not _is_valid_config_data(data):

		return _fail(
			Status.INVALID_DATA,
			"Invalid configuration data."
		)

	var config: ConfigFile = ConfigFile.new()

	for section: String in data.keys():

		var section_data: Dictionary = data[section]

		for key: String in section_data.keys():

			config.set_value(
				section,
				key,
				section_data[key]
			)

	var config_text: String = (
		config.encode_to_text()
	)

	var config_bytes: PackedByteArray = (
		config_text.to_utf8_buffer()
	)

	if config_bytes.size() > MAX_FILE_SIZE:

		return _fail(
			Status.FILE_TOO_LARGE,
			"Configuration exceeds maximum file size."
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
			"Unable to open configuration for writing: "
			+ path
		)

	file.store_buffer(config_bytes)
	file.flush()

	var write_error: Error = file.get_error()

	file.close()

	if write_error != OK:

		return _fail(
			Status.WRITE_FAILED,
			"Unable to write configuration: " + path
		)

	return true


# ============================================================
# CONFIG READING
# ============================================================

func read_config(path: String) -> Dictionary:

	_clear_status()

	if not is_valid_path(path):

		_fail(
			Status.INVALID_PATH,
			"Invalid settings path: " + path
		)

		return {}

	if not FileAccess.file_exists(path):

		_fail(
			Status.FILE_NOT_FOUND,
			"Configuration file not found: " + path
		)

		return {}

	var file: FileAccess = FileAccess.open(
		path,
		FileAccess.READ
	)

	if file == null:

		_fail(
			Status.OPEN_FAILED,
			"Unable to open configuration for reading: "
			+ path
		)

		return {}

	var file_size: int = file.get_length()

	if file_size > MAX_FILE_SIZE:

		file.close()

		_fail(
			Status.FILE_TOO_LARGE,
			"Configuration exceeds maximum file size."
		)

		return {}

	var file_content: PackedByteArray = (
		file.get_buffer(file_size)
	)

	file.close()

	if file_content.size() != file_size:

		_fail(
			Status.READ_FAILED,
			"Unable to read complete configuration: "
			+ path
		)

		return {}

	var config_text: String = (
		file_content.get_string_from_utf8()
	)

	var config: ConfigFile = ConfigFile.new()

	var parse_result: Error = config.parse(
		config_text
	)

	if parse_result != OK:

		_fail(
			Status.INVALID_CONFIG,
			"Unable to parse configuration: " + path
		)

		return {}

	var data: Dictionary = {}

	for section: String in config.get_sections():

		var section_data: Dictionary = {}

		for key: String in config.get_section_keys(
			section
		):

			section_data[key] = config.get_value(
				section,
				key
			)

		data[section] = section_data

	if not _is_valid_config_data(data):

		_fail(
			Status.INVALID_DATA,
			"Configuration contains unsupported data."
		)

		return {}

	return data


# ============================================================
# CONFIG STRUCTURE VALIDATION
# ============================================================

func _is_valid_config_data(
	data: Dictionary
) -> bool:

	if data.is_empty():
		return false

	for section: Variant in data.keys():

		if not section is String:
			return false

		if not _is_valid_identifier(
			String(section)
		):
			return false

		var section_value: Variant = data[section]

		if not section_value is Dictionary:
			return false

		var section_data: Dictionary = section_value

		if section_data.is_empty():
			return false

		for key: Variant in section_data.keys():

			if not key is String:
				return false

			if not _is_valid_identifier(
				String(key)
			):
				return false

			if not _is_supported_value(
				section_data[key]
			):
				return false

	return true


# ============================================================
# IDENTIFIER VALIDATION
# ============================================================

func _is_valid_identifier(
	identifier: String
) -> bool:

	if identifier.is_empty():
		return false

	const ALLOWED_CHARACTERS: String = (
		"abcdefghijklmnopqrstuvwxyz"
		+ "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
		+ "0123456789_"
	)

	for character: String in identifier:

		if not ALLOWED_CHARACTERS.contains(character):
			return false

	return true


# ============================================================
# VALUE VALIDATION
# ============================================================

func _is_supported_value(
	value: Variant,
	depth: int = 0
) -> bool:

	if depth > MAX_DATA_DEPTH:
		return false

	match typeof(value):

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

				if not _is_supported_value(
					item,
					depth + 1
				):
					return false

			return true

		TYPE_DICTIONARY:

			for key: Variant in value.keys():

				if not key is String:
					return false

				if not _is_supported_value(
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

	return str(
		Status.keys()[int(last_status)]
	)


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

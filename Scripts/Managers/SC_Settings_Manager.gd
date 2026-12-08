
extends Node

# ============================================================
# SETTINGS MANAGER
# ============================================================

signal settings_initialized
signal setting_changed(
	category: String,
	key: String,
	value: Variant
)
signal category_reset(category: String)
signal settings_reset

# ============================================================
# CONSTANTS
# ============================================================

const SETTINGS_VERSION: int = 1

const CATEGORY_DISPLAY: String = "display"
const CATEGORY_GRAPHICS: String = "graphics"
const CATEGORY_AUDIO: String = "audio"
const CATEGORY_CONTROLS: String = "controls"
const CATEGORY_GAMEPLAY: String = "gameplay"
const CATEGORY_ACCESSIBILITY: String = "accessibility"

const DEFAULT_SETTINGS: Dictionary = {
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

# ============================================================
# STATE
# ============================================================

var is_initialized: bool = false
var debug_output_enabled: bool = false

var _settings: Dictionary = {}

# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	initialize_settings()


func initialize_settings() -> void:
	if is_initialized:
		return

	_settings = DEFAULT_SETTINGS.duplicate(true)

	is_initialized = true

	_debug_print("Settings initialized.")

	settings_initialized.emit()

# ============================================================
# SETTINGS ACCESS
# ============================================================

func has_category(category: String) -> bool:
	return _settings.has(category)


func has_setting(
	category: String,
	key: String
) -> bool:
	if not has_category(category):
		return false

	var category_data: Dictionary = _settings[category]

	return category_data.has(key)


func get_setting(
	category: String,
	key: String,
	fallback: Variant = null
) -> Variant:
	if not has_setting(category, key):
		return fallback

	var category_data: Dictionary = _settings[category]

	return category_data[key]


func get_default_setting(
	category: String,
	key: String,
	fallback: Variant = null
) -> Variant:
	if not DEFAULT_SETTINGS.has(category):
		return fallback

	var category_data: Dictionary = DEFAULT_SETTINGS[category]

	return category_data.get(key, fallback)


func get_category_settings(category: String) -> Dictionary:
	if not has_category(category):
		return {}

	var category_data: Dictionary = _settings[category]

	return category_data.duplicate(true)


func get_all_settings() -> Dictionary:
	return _settings.duplicate(true)


func get_default_settings() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func get_categories() -> PackedStringArray:
	var categories: PackedStringArray = PackedStringArray()

	for category: Variant in DEFAULT_SETTINGS.keys():
		categories.append(str(category))

	return categories

# ============================================================
# SETTINGS MODIFICATION
# ============================================================

func set_setting(
	category: String,
	key: String,
	value: Variant
) -> bool:
	if not is_initialized:
		return false

	if not has_setting(category, key):
		return false

	if not validate_setting(category, key, value):
		_debug_print(
			"Invalid setting: %s/%s" % [category, key]
		)
		return false

	var category_data: Dictionary = _settings[category]

	if category_data[key] == value:
		return true

	category_data[key] = value

	_debug_print(
		"Setting changed: %s/%s = %s" %
		[category, key, str(value)]
	)

	setting_changed.emit(category, key, value)

	return true

# ============================================================
# VALIDATION
# ============================================================

func validate_setting(
	category: String,
	key: String,
	value: Variant
) -> bool:
	if not DEFAULT_SETTINGS.has(category):
		return false

	var defaults: Dictionary = DEFAULT_SETTINGS[category]

	if not defaults.has(key):
		return false

	var default_value: Variant = defaults[key]

	if typeof(value) != typeof(default_value):
		return false

	if value is float:
		if not is_finite(float(value)):
			return false

	match category:
		CATEGORY_DISPLAY:
			return _validate_display(key, value)

		CATEGORY_GRAPHICS:
			return _validate_graphics(key, value)

		CATEGORY_AUDIO:
			return _validate_audio(key, value)

		CATEGORY_CONTROLS:
			return _validate_controls(key, value)

		CATEGORY_GAMEPLAY:
			return value is bool

		CATEGORY_ACCESSIBILITY:
			return value is bool

	return false


func _validate_display(
	key: String,
	value: Variant
) -> bool:
	match key:
		"window_mode":
			return int(value) in [0, 1, 2]

		"resolution_width":
			return int(value) >= 640 and int(value) <= 7680

		"resolution_height":
			return int(value) >= 480 and int(value) <= 4320

		"vsync_enabled":
			return value is bool

		"max_fps":
			return int(value) in [
				0, 30, 60, 90, 120, 144, 165, 240
			]

	return false


func _validate_graphics(
	key: String,
	value: Variant
) -> bool:
	match key:
		"render_scale":
			return float(value) >= 0.5 and float(value) <= 2.0

		"msaa_level":
			return int(value) in [0, 1, 2, 3]

		"shadow_quality":
			return int(value) in [0, 1, 2, 3]

	return false


func _validate_audio(
	_key: String,
	value: Variant
) -> bool:
	return float(value) >= 0.0 and float(value) <= 1.0


func _validate_controls(
	key: String,
	value: Variant
) -> bool:
	match key:
		"controller_deadzone":
			return float(value) >= 0.0 and float(value) <= 0.95

		"vibration_enabled":
			return value is bool

	return false

# ============================================================
# RESET SETTINGS
# ============================================================

func reset_setting(
	category: String,
	key: String
) -> bool:
	if not has_setting(category, key):
		return false

	return set_setting(
		category,
		key,
		get_default_setting(category, key)
	)


func reset_category(category: String) -> bool:
	if not has_category(category):
		return false

	var defaults: Dictionary = DEFAULT_SETTINGS[category]

	for key: Variant in defaults.keys():
		set_setting(
			category,
			str(key),
			defaults[key]
		)

	category_reset.emit(category)

	_debug_print("Category reset: %s" % category)

	return true


func reset_all_settings() -> void:
	if not is_initialized:
		return

	for category: String in get_categories():
		reset_category(category)

	settings_reset.emit()

	_debug_print("All settings reset.")

# ============================================================
# DEBUG
# ============================================================

func print_settings() -> void:
	print("")
	print("========================================")
	print("           SETTINGS MANAGER")
	print("========================================")
	print("Version: ", SETTINGS_VERSION)
	print("Initialized: ", is_initialized)

	for category: String in get_categories():
		print("")
		print("[", category.to_upper(), "]")

		var category_data: Dictionary = get_category_settings(
			category
		)

		for key: Variant in category_data.keys():
			print(key, " = ", category_data[key])

	print("========================================")
	print("")


func _debug_print(message: String) -> void:
	if not debug_output_enabled:
		return

	print("[SettingsManager] ", message)

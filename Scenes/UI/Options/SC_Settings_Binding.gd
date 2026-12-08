
extends Node
class_name SettingsBinding


# ============================================================
# SIGNALS
# ============================================================

signal binding_initialized

signal setting_updated(
	category: String,
	key: String,
	value: Variant
)

signal dirty_state_changed(has_changes: bool)


# ============================================================
# STATE
# ============================================================

var is_initialized: bool = false
var last_error: String = ""


# ============================================================
# INITIALIZATION
# ============================================================

func initialize() -> bool:

	if is_initialized:
		return true

	if not SettingsManager.is_initialized:
		return false

	SettingsManager.setting_changed.connect(
		_on_setting_changed
	)

	SettingsManager.unsaved_changes_changed.connect(
		_on_unsaved_changes_changed
	)

	is_initialized = true

	binding_initialized.emit()

	return true


# ============================================================
# CATEGORY ACCESS
# ============================================================

func get_categories() -> PackedStringArray:

	if not is_initialized:
		return PackedStringArray()

	return SettingsManager.get_categories()


func has_category(category: String) -> bool:

	return (
		is_initialized
		and SettingsManager.has_category(category)
	)


func get_category_settings(
	category: String
) -> Dictionary:

	if not has_category(category):
		return {}

	return SettingsManager.get_category_settings(
		category
	)


# ============================================================
# SETTING ACCESS
# ============================================================

func has_setting(
	category: String,
	key: String
) -> bool:

	return (
		is_initialized
		and SettingsManager.has_setting(category, key)
	)


func get_value(
	category: String,
	key: String,
	fallback: Variant = null
) -> Variant:

	if not has_setting(category, key):
		return fallback

	return SettingsManager.get_setting(
		category,
		key,
		fallback
	)


func get_default_value(
	category: String,
	key: String
) -> Variant:

	if not has_setting(category, key):
		return null

	return SettingsManager.get_default_setting(
		category,
		key
	)


# ============================================================
# VALIDATION
# ============================================================

func validate_value(
	category: String,
	key: String,
	value: Variant
) -> bool:

	if not has_setting(category, key):
		return false

	return SettingsManager.validate_setting(
		category,
		key,
		value
	)


# ============================================================
# MODIFICATION
# ============================================================

func set_value(
	category: String,
	key: String,
	value: Variant
) -> bool:

	if not validate_value(category, key, value):
		return false

	return SettingsManager.set_setting(
		category,
		key,
		value
	)


# ============================================================
# STATE ACCESS
# ============================================================

func get_current_settings() -> Dictionary:

	if not is_initialized:
		return {}

	return SettingsManager.get_all_settings()


func get_default_settings() -> Dictionary:

	if not is_initialized:
		return {}

	return SettingsManager.get_default_settings()


func get_saved_settings() -> Dictionary:

	if not is_initialized:
		return {}

	return SettingsManager.get_saved_settings()


func has_unsaved_changes() -> bool:

	return (
		is_initialized
		and SettingsManager.has_unsaved_changes
	)


func can_save_settings() -> bool:

	return (
		is_initialized
		and SettingsManager.can_save_settings()
	)


func is_default_value(
	category: String,
	key: String
) -> bool:

	if not has_setting(category, key):
		return false

	return (
		get_value(category, key)
		== get_default_value(category, key)
	)


func is_category_default(
	category: String
) -> bool:

	if not has_category(category):
		return false

	var values: Dictionary = (
		get_category_settings(category)
	)

	for key: String in values.keys():

		if not is_default_value(category, key):
			return false

	return true


# ============================================================
# APPLY
# ============================================================

func apply_changes() -> bool:

	last_error = ""

	if not is_initialized:

		last_error = "Settings binding unavailable."

		return false

	if not has_unsaved_changes():
		return true

	if not can_save_settings():

		last_error = "Settings saving unavailable."

		return false

	if not SettingsManager.save_settings():

		last_error = SettingsManager.last_error

		if last_error.is_empty():

			last_error = "Settings could not be saved."

		return false

	return true


# ============================================================
# CANCEL
# ============================================================

func cancel_changes() -> bool:

	last_error = ""

	if not is_initialized:

		last_error = "Settings binding unavailable."

		return false

	if not has_unsaved_changes():
		return true

	if not SettingsManager.discard_unsaved_changes():

		last_error = "Settings could not be restored."

		return false

	return true


# ============================================================
# DEFAULTS
# ============================================================

func restore_category_defaults(
	category: String
) -> bool:

	last_error = ""

	if not has_category(category):

		last_error = "Unknown settings category."

		return false

	if not SettingsManager.reset_category(category):

		last_error = "Category reset failed."

		return false

	return true


# ============================================================
# SIGNAL CALLBACKS
# ============================================================

func _on_setting_changed(
	category: String,
	key: String,
	value: Variant
) -> void:

	setting_updated.emit(
		category,
		key,
		value
	)


func _on_unsaved_changes_changed(
	has_changes: bool
) -> void:

	dirty_state_changed.emit(has_changes)

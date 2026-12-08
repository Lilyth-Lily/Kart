
extends Control


# ============================================================
# SIGNALS
# ============================================================

signal category_changed(category_id: String)


# ============================================================
# CONSTANTS
# ============================================================

const CATEGORY_DISPLAY: String = "display"
const CATEGORY_GRAPHICS: String = "graphics"
const CATEGORY_AUDIO: String = "audio"
const CATEGORY_CONTROLS: String = "controls"
const CATEGORY_GAMEPLAY: String = "gameplay"
const CATEGORY_ACCESSIBILITY: String = "accessibility"
const CATEGORY_DATA_MANAGEMENT: String = "data_management"

const CATEGORY_IDS: Array[String] = [
	CATEGORY_DISPLAY,
	CATEGORY_GRAPHICS,
	CATEGORY_AUDIO,
	CATEGORY_CONTROLS,
	CATEGORY_GAMEPLAY,
	CATEGORY_ACCESSIBILITY,
	CATEGORY_DATA_MANAGEMENT
]

const CATEGORY_TITLES: Dictionary = {
	CATEGORY_DISPLAY: "Display",
	CATEGORY_GRAPHICS: "Graphics",
	CATEGORY_AUDIO: "Audio",
	CATEGORY_CONTROLS: "Controls",
	CATEGORY_GAMEPLAY: "Gameplay",
	CATEGORY_ACCESSIBILITY: "Accessibility",
	CATEGORY_DATA_MANAGEMENT: "Data Management"
}


# ============================================================
# REFERENCES - CATEGORIES
# ============================================================

@onready var category_list: VBoxContainer = (
	$MarginContainer/MainLayout/Body/CategoryPanel/CategoryList
)

@onready var display_button: Button = (
	category_list.get_node("DisplayButton")
)

@onready var graphics_button: Button = (
	category_list.get_node("GraphicsButton")
)

@onready var audio_button: Button = (
	category_list.get_node("AudioButton")
)

@onready var controls_button: Button = (
	category_list.get_node("ControlsButton")
)

@onready var gameplay_button: Button = (
	category_list.get_node("GameplayButton")
)

@onready var accessibility_button: Button = (
	category_list.get_node("AccessibilityButton")
)

@onready var data_management_button: Button = (
	category_list.get_node("DataManagementButton")
)


# ============================================================
# REFERENCES - CONTENT
# ============================================================

@onready var content_layout: VBoxContainer = (
	$MarginContainer/MainLayout/Body/ContentPanel/ContentLayout
)

@onready var category_title: Label = (
	content_layout.get_node("CategoryTitle")
)

@onready var content_scroll: ScrollContainer = (
	content_layout.get_node("ContentScroll")
)

@onready var settings_container: VBoxContainer = (
	content_scroll.get_node("SettingsContainer")
)

@onready var placeholder_label: Label = (
	settings_container.get_node("PlaceholderLabel")
)

@onready var master_volume_label: Label = (
	settings_container.get_node("MasterVolumeLabel")
)

@onready var master_volume_slider: HSlider = (
	settings_container.get_node("MasterVolumeSlider")
)

@onready var status_label: Label = (
	$MarginContainer/MainLayout/StatusLabel
)


# ============================================================
# REFERENCES - FOOTER
# ============================================================

@onready var footer: HBoxContainer = (
	$MarginContainer/MainLayout/Footer
)

@onready var back_button: Button = (
	footer.get_node("BackButton")
)

@onready var defaults_button: Button = (
	footer.get_node("DefaultsButton")
)

@onready var cancel_button: Button = (
	footer.get_node("CancelButton")
)

@onready var apply_button: Button = (
	footer.get_node("ApplyButton")
)

@onready var exit_confirmation: ConfirmationDialog = (
	$ExitConfirmation
)


# ============================================================
# STATE
# ============================================================

var current_category: String = ""

var settings_binding: SettingsBinding

var _category_buttons: Dictionary = {}

var _category_group: ButtonGroup = ButtonGroup.new()

var _is_exiting: bool = false

var _dialog_previous_focus: Control


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_setup_settings_binding()

	_register_category_buttons()

	_setup_category_buttons()

	_connect_buttons()

	_setup_exit_confirmation()

	select_category(CATEGORY_DISPLAY)

	status_label.text = "Ready"

	display_button.grab_focus.call_deferred()


# ============================================================
# SETTINGS BINDING
# ============================================================

func _setup_settings_binding() -> void:

	settings_binding = SettingsBinding.new()

	settings_binding.name = "SettingsBinding"

	add_child(settings_binding)

	settings_binding.setting_updated.connect(
		_on_bound_setting_updated
	)

	settings_binding.dirty_state_changed.connect(
		_on_dirty_state_changed
	)

	if not settings_binding.initialize():

		push_warning(
			"[Options] Settings binding unavailable."
		)

	SettingsManager.persistence_initialized.connect(
		_on_persistence_initialized
	)


func get_settings_binding() -> SettingsBinding:

	return settings_binding


# ============================================================
# CATEGORY REGISTRATION
# ============================================================

func _register_category_buttons() -> void:

	_category_buttons = {
		CATEGORY_DISPLAY: display_button,
		CATEGORY_GRAPHICS: graphics_button,
		CATEGORY_AUDIO: audio_button,
		CATEGORY_CONTROLS: controls_button,
		CATEGORY_GAMEPLAY: gameplay_button,
		CATEGORY_ACCESSIBILITY: accessibility_button,
		CATEGORY_DATA_MANAGEMENT: data_management_button
	}


func _setup_category_buttons() -> void:

	_category_group.allow_unpress = false

	for category_id: String in CATEGORY_IDS:

		var button: Button = (
			_category_buttons[category_id]
		)

		button.disabled = false
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_ALL

		button.set_pressed_no_signal(false)

		button.button_group = _category_group


# ============================================================
# SIGNAL CONNECTIONS
# ============================================================

func _connect_buttons() -> void:

	for category_id: String in CATEGORY_IDS:

		var button: Button = (
			_category_buttons[category_id]
		)

		button.pressed.connect(
			_on_category_pressed.bind(category_id)
		)

	back_button.pressed.connect(
		_on_back_pressed
	)

	defaults_button.pressed.connect(
		_on_defaults_pressed
	)

	cancel_button.pressed.connect(
		_on_cancel_pressed
	)

	apply_button.pressed.connect(
		_on_apply_pressed
	)

	master_volume_slider.value_changed.connect(
		_on_master_volume_changed
	)


# ============================================================
# CATEGORY ACCESS
# ============================================================

func has_category(category_id: String) -> bool:

	return _category_buttons.has(category_id)


func get_current_category() -> String:

	return current_category


func get_category_title(category_id: String) -> String:

	return str(
		CATEGORY_TITLES.get(category_id, "")
	)


# ============================================================
# CATEGORY SELECTION
# ============================================================

func select_category(category_id: String) -> bool:

	if not has_category(category_id):
		return false

	var changed: bool = (
		current_category != category_id
	)

	current_category = category_id

	_update_category_selection()

	_update_category_content()

	_refresh_footer()

	content_scroll.scroll_vertical = 0

	if changed:

		category_changed.emit(current_category)

	return true


func _update_category_selection() -> void:

	for category_id: String in CATEGORY_IDS:

		var button: Button = (
			_category_buttons[category_id]
		)

		button.set_pressed_no_signal(
			category_id == current_category
		)


func _update_category_content() -> void:

	category_title.text = (
		get_category_title(current_category)
	)

	_refresh_settings_preview()

	_refresh_master_volume()


# ============================================================
# SETTINGS PREVIEW
# ============================================================

func _refresh_settings_preview() -> void:

	if current_category == CATEGORY_DATA_MANAGEMENT:

		placeholder_label.text = (
			"Data management coming soon."
		)

		return

	if not settings_binding.is_initialized:

		placeholder_label.text = (
			"Settings binding unavailable."
		)

		return

	if not settings_binding.has_category(
		current_category
	):

		placeholder_label.text = (
			"Unknown settings category."
		)

		return

	var category_settings: Dictionary = (
		settings_binding.get_category_settings(
			current_category
		)
	)

	var lines: PackedStringArray = (
		PackedStringArray()
	)

	if current_category == CATEGORY_AUDIO:

		lines.append("Settings preview")
		lines.append("")

		lines.append(
			"Temporary volume control below."
		)

	else:

		lines.append("Read-only preview")

	lines.append("")

	for key: String in category_settings.keys():

		var value: Variant = category_settings[key]

		var formatted_value: String = (
			_format_setting_value(
				current_category,
				key,
				value
			)
		)

		lines.append(
			key.capitalize()
			+ ": "
			+ formatted_value
		)

	lines.append("")

	if settings_binding.has_unsaved_changes():

		lines.append("Unsaved changes: Yes")

	else:

		lines.append("Unsaved changes: No")

	placeholder_label.text = "\n".join(lines)


# ============================================================
# VALUE FORMATTING
# ============================================================

func _format_setting_value(
	category: String,
	key: String,
	value: Variant
) -> String:

	if typeof(value) == TYPE_BOOL:

		return "On" if value else "Off"

	if category == CATEGORY_DISPLAY:

		if key == "window_mode":

			match int(value):

				0:
					return "Windowed"

				1:
					return "Borderless"

				2:
					return "Fullscreen"

		if key == "max_fps":

			if int(value) == 0:
				return "Unlimited"

			return str(value) + " FPS"

	if category == CATEGORY_AUDIO:

		return "%d%%" % roundi(
			float(value) * 100.0
		)

	if category == CATEGORY_CONTROLS:

		if key == "controller_deadzone":

			return "%d%%" % roundi(
				float(value) * 100.0
			)

	return str(value)


# ============================================================
# TEMPORARY AUDIO CONTROL
# ============================================================

func _refresh_master_volume() -> void:

	var show_slider: bool = (
		current_category == CATEGORY_AUDIO
		and settings_binding.has_setting(
			CATEGORY_AUDIO,
			"master_volume"
		)
	)

	if not show_slider:

		if master_volume_slider.has_focus():

			_focus_current_category()

	master_volume_label.visible = show_slider

	master_volume_slider.visible = show_slider

	master_volume_slider.focus_mode = (
		Control.FOCUS_ALL
		if show_slider
		else Control.FOCUS_NONE
	)

	if not show_slider:
		return

	var volume: float = float(
		settings_binding.get_value(
			CATEGORY_AUDIO,
			"master_volume",
			1.0
		)
	)

	master_volume_slider.set_value_no_signal(
		volume * 100.0
	)

	master_volume_label.text = (
		"Master Volume: %d%%"
		% roundi(volume * 100.0)
	)


func _on_master_volume_changed(
	value: float
) -> void:

	var volume: float = value / 100.0

	if not settings_binding.set_value(
		CATEGORY_AUDIO,
		"master_volume",
		volume
	):

		status_label.text = (
			"Invalid volume value."
		)

		_refresh_master_volume()

		return

	status_label.text = (
		"Changes pending."
		if settings_binding.has_unsaved_changes()
		else "Ready"
	)


# ============================================================
# FOOTER STATE
# ============================================================

func _refresh_footer() -> void:

	var dirty: bool = (
		settings_binding.has_unsaved_changes()
	)

	var can_apply: bool = (
		dirty
		and settings_binding.can_save_settings()
	)

	var can_restore_defaults: bool = (
		settings_binding.has_category(current_category)
		and not settings_binding.is_category_default(
			current_category
		)
	)

	_set_footer_button_enabled(
		back_button,
		true
	)

	_set_footer_button_enabled(
		defaults_button,
		can_restore_defaults
	)

	_set_footer_button_enabled(
		cancel_button,
		dirty
	)

	_set_footer_button_enabled(
		apply_button,
		can_apply
	)

	_setup_focus_navigation()


func _set_footer_button_enabled(
	button: Button,
	enabled: bool
) -> void:

	if not enabled and button.has_focus():

		_focus_current_category()

	button.disabled = not enabled

	button.focus_mode = (
		Control.FOCUS_ALL
		if enabled
		else Control.FOCUS_NONE
	)


# ============================================================
# APPLY / CANCEL / DEFAULTS
# ============================================================

func _on_apply_pressed() -> void:

	if not settings_binding.apply_changes():

		status_label.text = (
			"Save failed: "
			+ settings_binding.last_error
		)

		_refresh_footer()

		return

	status_label.text = (
		"Settings saved successfully."
	)

	_update_category_content()

	_refresh_footer()


func _on_cancel_pressed() -> void:

	if not settings_binding.cancel_changes():

		status_label.text = (
			"Cancel failed: "
			+ settings_binding.last_error
		)

		_refresh_footer()

		return

	status_label.text = (
		"Unsaved changes discarded."
	)

	_update_category_content()

	_refresh_footer()


func _on_defaults_pressed() -> void:

	if not settings_binding.restore_category_defaults(
		current_category
	):

		status_label.text = (
			"Defaults failed: "
			+ settings_binding.last_error
		)

		return

	status_label.text = (
		"Category defaults restored."
	)

	_update_category_content()

	_refresh_footer()


# ============================================================
# SETTINGS CALLBACKS
# ============================================================

func _on_bound_setting_updated(
	category: String,
	_key: String,
	_value: Variant
) -> void:

	if category == current_category:

		_refresh_settings_preview()

		_refresh_master_volume()

	_refresh_footer()


func _on_dirty_state_changed(
	_has_changes: bool
) -> void:

	_refresh_settings_preview()

	_refresh_footer()


func _on_persistence_initialized(
	_is_enabled: bool
) -> void:

	_update_category_content()

	_refresh_footer()


# ============================================================
# FOCUS HELPERS
# ============================================================

func _focus_current_category() -> void:

	if not has_category(current_category):
		return

	var button: Button = (
		_category_buttons[current_category]
	)

	button.grab_focus()


func _get_enabled_footer_buttons() -> Array[Control]:

	var buttons: Array[Control] = []

	for button: Button in [
		back_button,
		defaults_button,
		cancel_button,
		apply_button
	]:

		if not button.disabled:

			buttons.append(button)

	return buttons


# ============================================================
# FOCUS NAVIGATION
# ============================================================

func _setup_focus_navigation() -> void:

	var categories: Array[Control] = []

	for category_id: String in CATEGORY_IDS:

		categories.append(
			_category_buttons[category_id]
		)

	var footer_buttons: Array[Control] = (
		_get_enabled_footer_buttons()
	)

	var selected_button: Control = (
		_category_buttons[current_category]
	)

	var tab_order: Array[Control] = []

	tab_order.append_array(categories)

	if master_volume_slider.visible:

		tab_order.append(master_volume_slider)

	tab_order.append_array(footer_buttons)

	# Category navigation

	for index: int in range(categories.size()):

		var button: Control = categories[index]

		var previous: Control = back_button

		var next: Control = back_button

		if index > 0:

			previous = categories[index - 1]

		if index < categories.size() - 1:

			next = categories[index + 1]

		button.focus_neighbor_top = (
			button.get_path_to(previous)
		)

		button.focus_neighbor_bottom = (
			button.get_path_to(next)
		)

		button.focus_neighbor_left = NodePath(".")

		var right_target: Control = (
			footer_buttons.back()
		)

		if master_volume_slider.visible:

			right_target = master_volume_slider

		button.focus_neighbor_right = (
			button.get_path_to(right_target)
		)

	# Slider navigation

	if master_volume_slider.visible:

		master_volume_slider.focus_neighbor_top = (
			master_volume_slider.get_path_to(
				selected_button
			)
		)

		master_volume_slider.focus_neighbor_bottom = (
			master_volume_slider.get_path_to(
				footer_buttons.back()
			)
		)

		master_volume_slider.focus_neighbor_left = (
			NodePath(".")
		)

		master_volume_slider.focus_neighbor_right = (
			NodePath(".")
		)

	# Footer navigation

	for index: int in range(
		footer_buttons.size()
	):

		var button: Control = (
			footer_buttons[index]
		)

		var previous_index: int = (
			(index - 1 + footer_buttons.size())
			% footer_buttons.size()
		)

		var next_index: int = (
			(index + 1)
			% footer_buttons.size()
		)

		button.focus_neighbor_left = (
			button.get_path_to(
				footer_buttons[previous_index]
			)
		)

		button.focus_neighbor_right = (
			button.get_path_to(
				footer_buttons[next_index]
			)
		)

		var top_target: Control = (
			selected_button
		)

		if master_volume_slider.visible:
			top_target = master_volume_slider

		if button == back_button:

			top_target = categories.back()

		button.focus_neighbor_top = (
			button.get_path_to(top_target)
		)

		button.focus_neighbor_bottom = (
			button.get_path_to(categories[0])
		)

	# Tab navigation

	for index: int in range(tab_order.size()):

		var control: Control = tab_order[index]

		var previous_index: int = (
			(index - 1 + tab_order.size())
			% tab_order.size()
		)

		var next_index: int = (
			(index + 1)
			% tab_order.size()
		)

		control.focus_previous = (
			control.get_path_to(
				tab_order[previous_index]
			)
		)

		control.focus_next = (
			control.get_path_to(
				tab_order[next_index]
			)
		)


# ============================================================
# EXIT CONFIRMATION
# ============================================================

func _setup_exit_confirmation() -> void:

	exit_confirmation.confirmed.connect(
		_on_exit_confirmed
	)

	exit_confirmation.canceled.connect(
		_on_exit_canceled
	)

	exit_confirmation.close_requested.connect(
		_on_exit_canceled
	)


func _on_back_pressed() -> void:

	if _is_exiting:
		return

	if exit_confirmation.visible:
		return

	if settings_binding.has_unsaved_changes():

		_dialog_previous_focus = (
			get_viewport().gui_get_focus_owner()
		)

		exit_confirmation.popup_centered()

		exit_confirmation.get_cancel_button().grab_focus()

		return

	_leave_options()


func _on_exit_confirmed() -> void:

	if not settings_binding.cancel_changes():

		status_label.text = (
			"Could not discard changes."
		)

		_refresh_footer()

		_focus_current_category()

		return

	_leave_options()


func _on_exit_canceled() -> void:

	exit_confirmation.hide()

	if is_instance_valid(_dialog_previous_focus):

		if (
			_dialog_previous_focus.is_visible_in_tree()
			and _dialog_previous_focus.focus_mode
				!= Control.FOCUS_NONE
		):

			_dialog_previous_focus.grab_focus.call_deferred()

			return

	_focus_current_category()


func _leave_options() -> void:

	if _is_exiting:
		return

	_is_exiting = true

	SceneManager.go_to_main_menu()


# ============================================================
# CATEGORY CALLBACK
# ============================================================

func _on_category_pressed(
	category_id: String
) -> void:

	select_category(category_id)


# ============================================================
# INPUT
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("ui_cancel"):

		get_viewport().set_input_as_handled()

		if exit_confirmation.visible:

			_on_exit_canceled()

			return

		_on_back_pressed()

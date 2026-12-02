
extends CanvasLayer


# ============================================================
# REFERENCES
# ============================================================

@onready var resume_button: Button = \
	$Root/CenterContainer/VBoxContainer/ResumeButton

@onready var garage_button: Button = \
	$Root/CenterContainer/VBoxContainer/GarageButton

@onready var main_menu_button: Button = \
	$Root/CenterContainer/VBoxContainer/MainMenuButton


# ============================================================
# RUNTIME
# ============================================================

var previous_focus: Control = null


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	connect_buttons()

	PauseManager.pause_changed.connect(_on_pause_changed)

	hide()


func connect_buttons() -> void:

	resume_button.pressed.connect(_on_resume_pressed)

	garage_button.pressed.connect(_on_garage_pressed)

	main_menu_button.pressed.connect(_on_main_menu_pressed)


# ============================================================
# VISIBILITY
# ============================================================

func _on_pause_changed(is_paused: bool) -> void:

	if is_paused:
		open_menu()

	else:
		close_menu()


func open_menu() -> void:

	previous_focus = get_viewport().gui_get_focus_owner()

	garage_button.visible = SceneManager.is_in_race()

	show()

	setup_focus()

	resume_button.grab_focus()


func close_menu() -> void:

	hide()

	if is_instance_valid(previous_focus):

		if previous_focus.is_visible_in_tree():
			previous_focus.grab_focus()

	previous_focus = null


# ============================================================
# KEYBOARD / GAMEPAD NAVIGATION
# ============================================================

func setup_focus() -> void:

	var buttons: Array[Button] = []

	buttons.append(resume_button)

	if garage_button.visible:
		buttons.append(garage_button)

	buttons.append(main_menu_button)

	for i in range(buttons.size()):

		var current: Button = buttons[i]

		var previous: Button = \
			buttons[posmod(i - 1, buttons.size())]

		var next: Button = \
			buttons[posmod(i + 1, buttons.size())]

		current.focus_mode = Control.FOCUS_ALL

		current.focus_neighbor_top = \
			current.get_path_to(previous)

		current.focus_neighbor_bottom = \
			current.get_path_to(next)

		current.focus_previous = \
			current.get_path_to(previous)

		current.focus_next = \
			current.get_path_to(next)

		current.focus_neighbor_left = NodePath(".")

		current.focus_neighbor_right = NodePath(".")


# ============================================================
# BUTTON CALLBACKS
# ============================================================

func _on_resume_pressed() -> void:

	PauseManager.resume_game()


func _on_garage_pressed() -> void:

	PauseManager.return_to_garage()


func _on_main_menu_pressed() -> void:

	PauseManager.return_to_main_menu()

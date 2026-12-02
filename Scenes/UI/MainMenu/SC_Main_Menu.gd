
extends Control


# ============================================================
# NODE REFERENCES
# ============================================================

@onready var play_button: Button = \
	$CenterContainer/VBoxContainer/PlayButton

@onready var garage_button: Button = \
	$CenterContainer/VBoxContainer/GarageButton

@onready var options_button: Button = \
	$CenterContainer/VBoxContainer/OptionsButton

@onready var quit_button: Button = \
	$CenterContainer/VBoxContainer/QuitButton


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	connect_buttons()
	setup_focus()

	play_button.grab_focus.call_deferred()


# ============================================================
# BUTTON CONNECTIONS
# ============================================================

func connect_buttons() -> void:

	play_button.pressed.connect(_on_play_pressed)

	garage_button.pressed.connect(_on_garage_pressed)

	options_button.pressed.connect(_on_options_pressed)

	quit_button.pressed.connect(_on_quit_pressed)


# ============================================================
# MENU NAVIGATION
# ============================================================

func setup_focus() -> void:

	var buttons: Array[Button] = [
		play_button,
		garage_button,
		options_button,
		quit_button
	]

	for i in range(buttons.size()):

		var current: Button = buttons[i]

		var previous: Button = buttons[
			posmod(i - 1, buttons.size())
		]

		var next: Button = buttons[
			posmod(i + 1, buttons.size())
		]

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
# BUTTON ACTIONS
# ============================================================

func _on_play_pressed() -> void:

	SceneManager.go_to_race()


func _on_garage_pressed() -> void:

	SceneManager.go_to_garage()


func _on_options_pressed() -> void:

	if not ResourceLoader.exists(SceneManager.OPTIONS):

		print("MainMenu: Options coming soon.")
		return

	SceneManager.go_to_options()


func _on_quit_pressed() -> void:

	SceneManager.quit_game()


# ============================================================
# BACK NAVIGATION
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("ui_cancel"):

		get_viewport().set_input_as_handled()

		SceneManager.go_to_title_screen()

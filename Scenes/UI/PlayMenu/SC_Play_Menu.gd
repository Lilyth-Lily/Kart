
extends Control


# ============================================================
# REFERENCES
# ============================================================

@onready var grand_prix_button: Button = \
	$CenterContainer/VBoxContainer/GrandPrixButton

@onready var time_trial_button: Button = \
	$CenterContainer/VBoxContainer/TimeTrialButton

@onready var versus_button: Button = \
	$CenterContainer/VBoxContainer/VersusButton

@onready var online_button: Button = \
	$CenterContainer/VBoxContainer/OnlineButton

@onready var back_button: Button = \
	$CenterContainer/VBoxContainer/BackButton


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	setup_available_modes()

	connect_buttons()

	setup_focus()

	grand_prix_button.grab_focus.call_deferred()


# ============================================================
# GAME MODE AVAILABILITY
# ============================================================

func setup_available_modes() -> void:

	grand_prix_button.disabled = false

	time_trial_button.disabled = true

	versus_button.disabled = true

	online_button.disabled = true

	back_button.disabled = false


# ============================================================
# SIGNALS
# ============================================================

func connect_buttons() -> void:

	grand_prix_button.pressed.connect(
		_on_grand_prix_pressed
	)

	back_button.pressed.connect(
		_on_back_pressed
	)


# ============================================================
# FOCUS NAVIGATION
# ============================================================

func setup_focus() -> void:

	var all_buttons: Array[Button] = [
		grand_prix_button,
		time_trial_button,
		versus_button,
		online_button,
		back_button
	]

	var available_buttons: Array[Button] = []

	for button in all_buttons:

		if button.disabled:

			button.focus_mode = Control.FOCUS_NONE

		else:

			button.focus_mode = Control.FOCUS_ALL

			available_buttons.append(button)

	for i in range(available_buttons.size()):

		var current: Button = available_buttons[i]

		var previous: Button = available_buttons[
			posmod(i - 1, available_buttons.size())
		]

		var next: Button = available_buttons[
			posmod(i + 1, available_buttons.size())
		]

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

func _on_grand_prix_pressed() -> void:

	# Temporary until Grand Prix setup is implemented.
	SceneManager.go_to_race()


func _on_back_pressed() -> void:

	SceneManager.go_to_main_menu()


# ============================================================
# INPUT
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("ui_cancel"):

		get_viewport().set_input_as_handled()

		SceneManager.go_to_main_menu()

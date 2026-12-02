
extends Control


# ============================================================
# NODE REFERENCES
# ============================================================

@onready var press_any_button: Label = \
	$CenterContainer/VBoxContainer/PressAnyButton


# ============================================================
# RUNTIME
# ============================================================

var has_started: bool = false
var blink_time: float = 0.0


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ============================================================
# VISUAL ANIMATION
# ============================================================

func _process(delta: float) -> void:

	blink_time += delta

	press_any_button.modulate.a = \
		0.65 + sin(blink_time * 3.0) * 0.35


# ============================================================
# INPUT DETECTION
# ============================================================

func _input(event: InputEvent) -> void:

	if has_started:
		return

	if SceneManager.is_transitioning:
		return

	if event is InputEventKey:

		if event.pressed and not event.echo:
			start_game()

	elif event is InputEventJoypadButton:

		if event.pressed:
			start_game()


# ============================================================
# START GAME
# ============================================================

func start_game() -> void:

	if not ResourceLoader.exists(SceneManager.MAIN_MENU):
		push_warning("TitleScreen: Main Menu not created yet.")
		return

	has_started = true

	get_viewport().set_input_as_handled()

	SceneManager.go_to_main_menu()

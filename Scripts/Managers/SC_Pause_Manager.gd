
extends Node


# ============================================================
# SIGNALS
# ============================================================

signal pause_changed(is_paused: bool)


# ============================================================
# RESOURCES
# ============================================================

const PAUSE_MENU_SCENE: PackedScene = preload(
	"res://Scenes/UI/PauseMenu/PF_Pause_Menu.tscn"
)


# ============================================================
# RUNTIME
# ============================================================

var previous_mouse_mode: Input.MouseMode = \
	Input.MOUSE_MODE_VISIBLE

var pause_menu: CanvasLayer = null


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	get_tree().scene_changed.connect(_on_scene_changed)

	create_pause_menu()


func create_pause_menu() -> void:

	pause_menu = PAUSE_MENU_SCENE.instantiate() as CanvasLayer

	add_child(pause_menu)


# ============================================================
# INPUT
# ============================================================

func _input(event: InputEvent) -> void:

	if SceneManager.is_transitioning:
		return

	if SceneManager.is_in_garage():

		if event.is_action_pressed("ui_cancel") \
		or event.is_action_pressed("pause"):

			get_viewport().set_input_as_handled()

			SceneManager.go_to_main_menu()

		return

	if not can_pause():
		return

	if event.is_action_pressed("pause"):

		get_viewport().set_input_as_handled()

		toggle_pause()


# ============================================================
# PAUSE CONDITIONS
# ============================================================

func can_pause() -> bool:

	return SceneManager.is_in_race()


func is_paused() -> bool:

	return get_tree().paused


# ============================================================
# PAUSE MANAGEMENT
# ============================================================

func toggle_pause() -> void:

	if is_paused():
		resume_game()

	else:
		pause_game()


func pause_game() -> void:

	if not can_pause():
		return

	if is_paused():
		return

	if SceneManager.is_transitioning:
		return

	previous_mouse_mode = Input.mouse_mode

	get_tree().paused = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	pause_changed.emit(true)


func resume_game() -> void:

	if not is_paused():
		return

	get_tree().paused = false

	Input.mouse_mode = previous_mouse_mode

	pause_changed.emit(false)


# ============================================================
# SCENE NAVIGATION
# ============================================================

func return_to_garage() -> void:

	if SceneManager.is_transitioning:
		return

	SceneManager.go_to_garage()


func return_to_main_menu() -> void:

	if SceneManager.is_transitioning:
		return

	SceneManager.go_to_main_menu()


# ============================================================
# SCENE RESET
# ============================================================

func _on_scene_changed() -> void:

	get_tree().paused = false

	pause_changed.emit(false)

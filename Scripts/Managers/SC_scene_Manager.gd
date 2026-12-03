
extends Node


# ============================================================
# SCENE PATHS
# ============================================================

const TITLE_SCREEN: String = \
	"res://Scenes/UI/TitleScreen/SCN_Title_Screen.tscn"

const MAIN_MENU: String = \
	"res://Scenes/UI/MainMenu/SCN_Main_Menu.tscn"

const PLAY_MENU: String = \
	"res://Scenes/UI/PlayMenu/SCN_Play_Menu.tscn"

const OPTIONS: String = \
	"res://Scenes/UI/Options/SCN_Options.tscn"

const GARAGE: String = \
	"res://Scenes/Test/Prototypes/Garage/SCN_garage_test.tscn"

const RACE: String = \
	"res://Scenes/Test/Prototypes/Race/SCN_Kart_Test.tscn"


# ============================================================
# RUNTIME
# ============================================================

var is_transitioning: bool = false


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS


# ============================================================
# NAVIGATION
# ============================================================

func go_to_title_screen() -> void:

	change_scene(TITLE_SCREEN)


func go_to_main_menu() -> void:

	change_scene(MAIN_MENU)


func go_to_play_menu() -> void:

	change_scene(PLAY_MENU)


func go_to_garage() -> void:

	change_scene(GARAGE)


func go_to_race() -> void:

	change_scene(RACE)


func go_to_options() -> void:

	change_scene(OPTIONS)


func quit_game() -> void:

	get_tree().quit()


# ============================================================
# SCENE TRANSITIONS
# ============================================================

func change_scene(scene_path: String) -> void:

	if is_transitioning:
		return

	if not ResourceLoader.exists(scene_path):

		push_error(
			"SceneManager: Scene not found: " + scene_path
		)

		return

	is_transitioning = true

	_perform_scene_change.call_deferred(scene_path)


func _perform_scene_change(scene_path: String) -> void:

	var tree: SceneTree = get_tree()

	tree.paused = false

	var result: Error = tree.change_scene_to_file(scene_path)

	if result != OK:

		push_error(
			"SceneManager: Scene transition failed: " + scene_path
		)

		is_transitioning = false

		return

	await tree.scene_changed

	is_transitioning = false


# ============================================================
# SCENE IDENTIFICATION
# ============================================================

func get_current_scene_path() -> String:

	var current_scene: Node = get_tree().current_scene

	if current_scene == null:
		return ""

	return current_scene.scene_file_path


func is_in_garage() -> bool:

	return get_current_scene_path() == GARAGE


func is_in_race() -> bool:

	return get_current_scene_path() == RACE


func is_in_main_menu() -> bool:

	return get_current_scene_path() == MAIN_MENU


func is_in_play_menu() -> bool:

	return get_current_scene_path() == PLAY_MENU

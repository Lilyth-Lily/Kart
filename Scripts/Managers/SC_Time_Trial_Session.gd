
extends Node


signal results_updated


var manager: TimeTrialManager = null


func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	GameSession.session_ended.connect(_on_session_ended)

	get_tree().scene_changed.connect(_on_scene_changed)


# ============================================================
# SESSION
# ============================================================

func start_session(track_id: String) -> bool:

	if SceneManager.is_transitioning:
		return false

	if not GameSession.start_session(
		GameTypes.GameMode.TIME_TRIAL
	):
		return false

	if not GameSession.select_track(track_id):

		GameSession.end_session()

		return false

	if not GameSession.is_ready_for_race():

		GameSession.end_session()

		return false

	manager = TimeTrialManager.new()

	add_child(manager)

	if not manager.initialize(GameSession.race_rules):

		GameSession.end_session()

		return false

	if not manager.start_mode():

		GameSession.end_session()

		return false

	SceneManager.go_to_race()

	return true


func is_active() -> bool:

	return (
		is_instance_valid(manager)
		and manager.is_active
		and GameSession.is_active
		and GameSession.game_mode == GameTypes.GameMode.TIME_TRIAL
	)


# ============================================================
# ATTEMPTS
# ============================================================

func start_attempt() -> bool:

	if not is_active():
		return false

	return manager.start_attempt()


func complete_attempt(
	race_time: float,
	best_lap_time: float
) -> bool:

	if not is_active():
		return false

	if not manager.complete_attempt(
		race_time,
		best_lap_time
	):
		return false

	print_session_results()

	results_updated.emit()

	return true


func retry_attempt() -> bool:

	if not is_active():
		return false

	if SceneManager.is_transitioning:
		return false

	if not SceneManager.is_in_race():
		return false

	if not GameSession.race_rules.allow_restart:
		return false

	manager.cancel_attempt()

	SceneManager.go_to_race()

	return true


# ============================================================
# RESULTS
# ============================================================

func print_session_results() -> void:

	if not is_active():
		return

	print("")
	print("========== TIME TRIAL RESULTS ==========")

	print(
		"Track: ",
		GameSession.get_current_track_id()
	)

	print(
		"Completed attempts: ",
		manager.completed_attempt_count
	)

	print(
		"Last race: ",
		manager.last_race_time
	)

	print(
		"Last best lap: ",
		manager.last_best_lap_time
	)

	print(
		"Session best race: ",
		manager.session_best_race_time
	)

	print(
		"Session best lap: ",
		manager.session_best_lap_time
	)

	print("========================================")


# ============================================================
# CLEANUP
# ============================================================

func end_session() -> void:

	if is_active():

		GameSession.end_session()

	else:

		_on_session_ended()


func _on_session_ended() -> void:

	if is_instance_valid(manager):

		manager.finish_mode()

		manager.queue_free()

	manager = null


func _on_scene_changed() -> void:

	if not is_active():
		return

	if not SceneManager.is_in_race():

		end_session()

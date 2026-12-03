
extends Node


@export var race_manager: Node


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	if not TimeTrialSession.is_active():
		return

	if race_manager == null:

		push_error(
			"TimeTrialBridge: RaceManager is missing."
		)

		return

	if not race_manager.has_signal("race_completed"):

		push_error(
			"TimeTrialBridge: Invalid RaceManager."
		)

		return

	race_manager.connect(
		"race_completed",
		_on_race_completed
	)

	if not TimeTrialSession.start_attempt():

		push_error(
			"TimeTrialBridge: Attempt could not start."
		)

		return

	print("Time Trial attempt started.")


# ============================================================
# RACE COMPLETION
# ============================================================

func _on_race_completed(
	final_time: float
) -> void:

	var best_lap_time: float = \
		race_manager.get("best_lap_time")

	var success: bool = \
		TimeTrialSession.complete_attempt(
			final_time,
			best_lap_time
		)

	if not success:

		push_error(
			"TimeTrialBridge: Invalid race result."
		)


# ============================================================
# RETRY
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if not TimeTrialSession.is_active():
		return

	if get_tree().paused:
		return

	if event.is_action_pressed("race_restart"):

		get_viewport().set_input_as_handled()

		TimeTrialSession.retry_attempt()
	

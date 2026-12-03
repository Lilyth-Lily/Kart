
extends Node


# ============================================================
# REFERENCES
# ============================================================

@export var race_manager: Node


# ============================================================
# CURRENT RESULT
# ============================================================

var current_result: RaceResult = null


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
			"TimeTrialBridge: Missing race_completed signal."
		)

		return

	if not race_manager.has_signal("lap_completed"):

		push_error(
			"TimeTrialBridge: Missing lap_completed signal."
		)

		return

	if not create_race_result():
		return

	race_manager.connect(
		"lap_completed",
		_on_lap_completed
	)

	race_manager.connect(
		"race_completed",
		_on_race_completed
	)

	if not TimeTrialSession.start_attempt():

		current_result = null

		push_error(
			"TimeTrialBridge: Attempt could not start."
		)

		return

	print("Time Trial attempt started.")
	print("Session ID: ", current_result.session_id)
	print("Attempt result ID: ", current_result.result_id)


# ============================================================
# RESULT CREATION
# ============================================================

func create_race_result() -> bool:

	var track: TrackData = (
		GameSession.get_current_track()
	)

	if track == null:

		push_error(
			"TimeTrialBridge: No selected track."
		)

		return false

	var session_id: String = (
		TimeTrialSession.get_session_id()
	)

	if session_id.is_empty():

		push_error(
			"TimeTrialBridge: Missing session ID."
		)

		return false

	var expected_laps: int = int(
		race_manager.get("total_laps")
	)

	if expected_laps <= 0:

		push_error(
			"TimeTrialBridge: Invalid lap count."
		)

		return false

	current_result = RaceResult.new()

	current_result.session_id = session_id

	current_result.track_id = track.track_id
	current_result.track_version = track.track_version

	current_result.game_mode = (
		GameTypes.GameMode.TIME_TRIAL
	)

	current_result.participant_id = "local_player_01"

	current_result.expected_laps = expected_laps

	# --------------------------------------------------------
	# TEMPORARY PROTOTYPE VEHICLE
	# --------------------------------------------------------

	current_result.set_vehicle_build({
		"build_id": "prototype_fixed_kart",
		"is_prototype": true
	})

	return true


# ============================================================
# LAP COMPLETION
# ============================================================

func _on_lap_completed(
	lap_number: int,
	lap_time: float,
	_is_new_best: bool,
	_had_reference: bool,
	_lap_delta: float
) -> void:

	if current_result == null:
		return

	if current_result.is_completed:
		return

	var expected_lap_number: int = (
		current_result.completed_laps + 1
	)

	if lap_number != expected_lap_number:

		push_error(
			"TimeTrialBridge: Unexpected lap number."
		)

		return

	if not current_result.add_lap_time(lap_time):

		push_error(
			"TimeTrialBridge: Invalid lap time."
		)

		return

	print(
		"RaceResult: Lap ",
		lap_number,
		" registered: ",
		lap_time
	)


# ============================================================
# RACE COMPLETION
# ============================================================

func _on_race_completed(
	final_time: float
) -> void:

	if current_result == null:
		return

	if current_result.is_completed:
		return

	if not current_result.complete_result(final_time):

		push_error(
			"TimeTrialBridge: RaceResult validation failed."
		)

		print(current_result.validate_result())

		return

	var success: bool = (
		TimeTrialSession.complete_attempt_with_result(
			current_result
		)
	)

	if not success:

		push_error(
			"TimeTrialBridge: Result registration failed."
		)

		return

	print("RaceResult successfully registered.")


# ============================================================
# RETRY
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if not TimeTrialSession.is_active():
		return

	if get_tree().paused:
		return

	if not InputMap.has_action("race_restart"):
		return

	if event.is_action_pressed("race_restart"):

		get_viewport().set_input_as_handled()

		TimeTrialSession.retry_attempt()


extends GameModeManager
class_name TimeTrialManager


# ============================================================
# SIGNALS
# ============================================================

signal attempt_started
signal attempt_cancelled

signal attempt_completed(
	race_time: float,
	best_lap_time: float
)

signal session_best_updated(
	best_race_time: float,
	best_lap_time: float
)

signal race_result_registered(result: RaceResult)


# ============================================================
# SESSION IDENTIFICATION
# ============================================================

var session_id: String = ""


# ============================================================
# SESSION RESULTS
# ============================================================

var completed_attempt_count: int = 0

var session_best_race_time: float = -1.0
var session_best_lap_time: float = -1.0

var last_race_time: float = -1.0
var last_best_lap_time: float = -1.0


# ============================================================
# STRUCTURED RESULTS
# ============================================================

var last_result: RaceResult = null

var session_best_race_result: RaceResult = null
var session_best_lap_result: RaceResult = null


# ============================================================
# ATTEMPT STATE
# ============================================================

var attempt_active: bool = false


# ============================================================
# GAME MODE COMPATIBILITY
# ============================================================

func supports_game_mode(
	game_mode: GameTypes.GameMode
) -> bool:

	return game_mode == GameTypes.GameMode.TIME_TRIAL


# ============================================================
# MODE LIFECYCLE
# ============================================================

func start_mode() -> bool:

	if is_active:
		return false

	if race_rules == null:
		return false

	if not race_rules.is_valid():
		return false

	if not supports_game_mode(race_rules.game_mode):
		return false

	reset_session_results()

	session_id = RaceResult.generate_unique_id()

	return super.start_mode()


func finish_mode() -> void:

	cancel_attempt()

	super.finish_mode()


func cancel_mode() -> void:

	cancel_attempt()

	super.cancel_mode()


# ============================================================
# ATTEMPT LIFECYCLE
# ============================================================

func start_attempt() -> bool:

	if not is_active:
		return false

	if attempt_active:
		return false

	attempt_active = true

	attempt_started.emit()

	return true


func cancel_attempt() -> void:

	if not attempt_active:
		return

	attempt_active = false

	attempt_cancelled.emit()


# ============================================================
# STRUCTURED RESULT COMPLETION
# ============================================================

func complete_attempt_with_result(
	result: RaceResult
) -> bool:

	if result == null:
		return false

	if not result.is_valid():
		return false

	if result.session_id != session_id:
		return false

	if result.game_mode != GameTypes.GameMode.TIME_TRIAL:
		return false

	return _register_attempt(
		result.total_time,
		result.best_lap_time,
		result
	)


# ============================================================
# LEGACY COMPLETION
# ============================================================

func complete_attempt(
	final_race_time: float,
	final_best_lap_time: float
) -> bool:

	return _register_attempt(
		final_race_time,
		final_best_lap_time,
		null
	)


# ============================================================
# RESULT REGISTRATION
# ============================================================

func _register_attempt(
	final_race_time: float,
	final_best_lap_time: float,
	result: RaceResult
) -> bool:

	if not is_active:
		return false

	if not attempt_active:
		return false

	if not is_finite(final_race_time):
		return false

	if not is_finite(final_best_lap_time):
		return false

	if final_race_time <= 0.0:
		return false

	if final_best_lap_time <= 0.0:
		return false

	if final_best_lap_time > final_race_time:
		return false

	# --------------------------------------------------------
	# COMPLETE ATTEMPT
	# --------------------------------------------------------

	attempt_active = false

	completed_attempt_count += 1

	last_race_time = final_race_time
	last_best_lap_time = final_best_lap_time

	last_result = result

	var best_updated: bool = false

	# --------------------------------------------------------
	# BEST TOTAL TIME
	# --------------------------------------------------------

	if (
		session_best_race_time < 0.0
		or final_race_time < session_best_race_time
	):

		session_best_race_time = final_race_time

		session_best_race_result = result

		best_updated = true

	# --------------------------------------------------------
	# BEST LAP TIME
	# --------------------------------------------------------

	if (
		session_best_lap_time < 0.0
		or final_best_lap_time < session_best_lap_time
	):

		session_best_lap_time = final_best_lap_time

		session_best_lap_result = result

		best_updated = true

	# --------------------------------------------------------
	# SIGNALS
	# --------------------------------------------------------

	if best_updated:

		session_best_updated.emit(
			session_best_race_time,
			session_best_lap_time
		)

	attempt_completed.emit(
		final_race_time,
		final_best_lap_time
	)

	if result != null:

		race_result_registered.emit(result)

	return true


# ============================================================
# SESSION RESULTS
# ============================================================

func has_session_results() -> bool:

	return completed_attempt_count > 0


func has_structured_results() -> bool:

	return last_result != null


func reset_session_results() -> void:

	session_id = ""

	completed_attempt_count = 0

	session_best_race_time = -1.0
	session_best_lap_time = -1.0

	last_race_time = -1.0
	last_best_lap_time = -1.0

	last_result = null

	session_best_race_result = null
	session_best_lap_result = null

	attempt_active = false


func reset_mode() -> void:

	super.reset_mode()

	reset_session_results()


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


# ============================================================
# SESSION RESULTS
# ============================================================

var completed_attempt_count: int = 0

var session_best_race_time: float = -1.0

var session_best_lap_time: float = -1.0

var last_race_time: float = -1.0

var last_best_lap_time: float = -1.0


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


func complete_attempt(
	final_race_time: float,
	final_best_lap_time: float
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

	attempt_active = false

	completed_attempt_count += 1

	last_race_time = final_race_time

	last_best_lap_time = final_best_lap_time

	var best_updated: bool = false

	if (
		session_best_race_time < 0.0
		or final_race_time < session_best_race_time
	):

		session_best_race_time = final_race_time

		best_updated = true

	if (
		session_best_lap_time < 0.0
		or final_best_lap_time < session_best_lap_time
	):

		session_best_lap_time = final_best_lap_time

		best_updated = true

	if best_updated:

		session_best_updated.emit(
			session_best_race_time,
			session_best_lap_time
		)

	attempt_completed.emit(
		final_race_time,
		final_best_lap_time
	)

	return true


# ============================================================
# SESSION RESULTS
# ============================================================

func has_session_results() -> bool:

	return completed_attempt_count > 0


func reset_session_results() -> void:

	completed_attempt_count = 0

	session_best_race_time = -1.0

	session_best_lap_time = -1.0

	last_race_time = -1.0

	last_best_lap_time = -1.0

	attempt_active = false


func reset_mode() -> void:

	super.reset_mode()

	reset_session_results()

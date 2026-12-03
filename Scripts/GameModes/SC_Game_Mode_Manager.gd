
extends Node
class_name GameModeManager


# ============================================================
# SIGNALS
# ============================================================

signal mode_started
signal mode_finished
signal mode_cancelled


# ============================================================
# RUNTIME
# ============================================================

var is_active: bool = false

var race_rules: RaceRules = null


# ============================================================
# INITIALIZATION
# ============================================================

func initialize(rules: RaceRules) -> bool:

	if is_active:
		return false

	if rules == null:
		return false

	if not rules.is_valid():
		return false

	if not supports_game_mode(rules.game_mode):
		return false

	race_rules = rules

	return true


# ============================================================
# GAME MODE COMPATIBILITY
# ============================================================

func supports_game_mode(
	_game_mode: GameTypes.GameMode
) -> bool:

	return false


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

	is_active = true

	mode_started.emit()

	return true


func finish_mode() -> void:

	if not is_active:
		return

	is_active = false

	mode_finished.emit()


func cancel_mode() -> void:

	if not is_active:
		return

	is_active = false

	mode_cancelled.emit()


# ============================================================
# RESET
# ============================================================

func reset_mode() -> void:

	if is_active:

		cancel_mode()

	race_rules = null

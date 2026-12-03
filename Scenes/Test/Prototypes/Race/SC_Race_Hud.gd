extends CanvasLayer


# ============================================================
# REFERENCES
# ============================================================

@export_category("References")

@export var race_manager: Node

@export var lap_label: Label
@export var checkpoint_label: Label

@export var lap_time_label: Label
@export var total_time_label: Label
@export var best_lap_label: Label

@export var finish_label: Label


# ------------------------------------------------------------
# LAP RESULT
# ------------------------------------------------------------

@export var last_lap_label: Label
@export var delta_label: Label
@export var new_best_label: Label


# ============================================================
# LAP RESULT
# ============================================================

@export_category("Lap Result")

# Durée pendant laquelle le résultat du tour reste affiché.
@export var lap_result_duration: float = 2.5


# ============================================================
# RUNTIME
# ============================================================

var lap_result_timer: float = 0.0


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	if race_manager == null:

		push_error(
			"RaceHUD: RaceManager manquant."
		)

		return


	# --------------------------------------------------------
	# FINISH
	# --------------------------------------------------------

	if finish_label != null:

		finish_label.visible = false


	# --------------------------------------------------------
	# LAP RESULT
	# --------------------------------------------------------

	_hide_lap_result()


	# --------------------------------------------------------
	# CONNECT SIGNAL
	# --------------------------------------------------------

	if race_manager.has_signal(
		"lap_completed"
	):

		race_manager.lap_completed.connect(
			_on_lap_completed
		)


# ============================================================
# PROCESS
# ============================================================

func _process(
	delta: float
) -> void:

	if race_manager == null:
		return


	_update_lap()

	_update_checkpoint()

	_update_timers()

	_update_finish()

	_update_lap_result(delta)


# ============================================================
# LAP
# ============================================================

func _update_lap() -> void:

	if lap_label == null:
		return


	lap_label.text = (
		"LAP "
		+ str(
			race_manager.current_lap
		)
		+ " / "
		+ str(
			race_manager.total_laps
		)
	)


# ============================================================
# CHECKPOINT
# ============================================================

func _update_checkpoint() -> void:

	if checkpoint_label == null:
		return


	var total_checkpoints: int = (
		race_manager.checkpoints.size()
	)


	var next_cp: int = (
		race_manager.next_checkpoint_index
	)


	checkpoint_label.text = (
		"NEXT CP "
		+ str(next_cp)
		+ " / "
		+ str(
			maxi(
				total_checkpoints - 1,
				0
			)
		)
	)


# ============================================================
# TIMERS
# ============================================================

func _update_timers() -> void:

	if lap_time_label != null:

		lap_time_label.text = (
			"LAP TIME   "
			+ _format_time(
				race_manager.current_lap_time
			)
		)


	if total_time_label != null:

		total_time_label.text = (
			"TOTAL      "
			+ _format_time(
				race_manager.race_time
			)
		)


	if best_lap_label != null:

		if race_manager.best_lap_time < 0.0:

			best_lap_label.text = (
				"BEST       --:--.---"
			)

		else:

			best_lap_label.text = (
				"BEST       "
				+ _format_time(
					race_manager.best_lap_time
				)
			)


# ============================================================
# FINISH
# ============================================================

func _update_finish() -> void:

	if finish_label == null:
		return


	finish_label.visible = (
		race_manager.race_finished
	)


# ============================================================
# LAP COMPLETED
# ============================================================

func _on_lap_completed(
	completed_lap: int,
	lap_time: float,
	is_new_best: bool,
	has_reference: bool,
	delta_to_best: float
) -> void:

	lap_result_timer = (
		lap_result_duration
	)


	# --------------------------------------------------------
	# LAST LAP
	# --------------------------------------------------------

	if last_lap_label != null:

		last_lap_label.visible = true

		last_lap_label.text = (
			"LAP "
			+ str(completed_lap)
			+ "   "
			+ _format_time(
				lap_time
			)
		)


	# --------------------------------------------------------
	# NEW BEST
	# --------------------------------------------------------

	if new_best_label != null:

		new_best_label.visible = (
			is_new_best
		)

		if is_new_best:

			new_best_label.text = (
				"NEW BEST!"
			)


	# --------------------------------------------------------
	# DELTA
	# --------------------------------------------------------

	if delta_label != null:

		if not has_reference:

			delta_label.visible = false

		else:

			delta_label.visible = true

			delta_label.text = (
				_format_delta(
					delta_to_best
				)
			)


# ============================================================
# LAP RESULT TIMER
# ============================================================

func _update_lap_result(
	delta: float
) -> void:

	if lap_result_timer <= 0.0:
		return


	lap_result_timer = maxf(
		lap_result_timer - delta,
		0.0
	)


	if lap_result_timer <= 0.0:

		_hide_lap_result()


# ============================================================
# HIDE LAP RESULT
# ============================================================

func _hide_lap_result() -> void:

	if last_lap_label != null:

		last_lap_label.visible = false


	if delta_label != null:

		delta_label.visible = false


	if new_best_label != null:

		new_best_label.visible = false


# ============================================================
# TIME FORMAT
# ============================================================

func _format_time(
	time_seconds: float
) -> String:

	var total_milliseconds: int = floori(
		time_seconds * 1000.0
	)


	var minutes: int = floori(
		float(total_milliseconds)
		/ 60000.0
	)


	var remaining_milliseconds: int = (
		total_milliseconds
		% 60000
	)


	var seconds: int = floori(
		float(remaining_milliseconds)
		/ 1000.0
	)


	var milliseconds: int = (
		remaining_milliseconds
		% 1000
	)


	return (
		"%02d:%02d.%03d"
		% [
			minutes,
			seconds,
			milliseconds
		]
	)


# ============================================================
# DELTA FORMAT
# ============================================================

func _format_delta(
	delta_seconds: float
) -> String:

	var sign_text: String = "+"


	if delta_seconds < 0.0:

		sign_text = "-"


	var absolute_delta: float = absf(
		delta_seconds
	)


	return (
		sign_text
		+ "%.3f"
		% absolute_delta
	)

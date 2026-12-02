extends Node


# ============================================================
# REFERENCES
# ============================================================

@export_category("References")

@export var kart: CharacterBody3D
@export var checkpoints_root: Node
@export var starting_respawn: Node3D


# ============================================================
# RACE
# ============================================================

@export_category("Race")

@export var total_laps: int = 3


# ============================================================
# AUTO RESPAWN
# ============================================================

@export_category("Auto Respawn")

@export var min_respawn_height: float = -10.0
@export var checkpoint_respawn_protection: float = 1.0
@export var respawn_vertical_offset: float = 1.0


# ------------------------------------------------------------
# STUCK
# ------------------------------------------------------------

@export var stuck_speed_threshold: float = 0.75
@export var stuck_throttle_threshold: float = 0.50
@export var stuck_time_before_respawn: float = 2.5


# ------------------------------------------------------------
# OVERTURNED
# ------------------------------------------------------------

@export var overturned_up_threshold: float = 0.25
@export var overturned_time_before_respawn: float = 1.5


# ============================================================
# RUNTIME - RACE
# ============================================================

var checkpoints: Array[RaceCheckpoint] = []

var current_lap: int = 1

# CP00 = ligne départ / arrivée.
# Au départ on attend CP01.
var next_checkpoint_index: int = 1

var race_finished: bool = false


# ============================================================
# RUNTIME - TIMING
# ============================================================

var race_time: float = 0.0
var current_lap_time: float = 0.0

var best_lap_time: float = -1.0
var last_lap_time: float = 0.0

# Delta du dernier tour par rapport
# au meilleur temps AVANT ce tour.
var last_lap_delta: float = 0.0

var last_lap_was_best: bool = false
var last_lap_had_reference: bool = false

var race_started: bool = true


# ============================================================
# RUNTIME - RESPAWN
# ============================================================

var last_valid_checkpoint: RaceCheckpoint = null
var last_valid_checkpoint_index: int = 0

var saved_respawn_direction: Vector3 = Vector3.FORWARD

var stuck_timer: float = 0.0
var overturned_timer: float = 0.0
var respawn_protection_timer: float = 0.0


# ============================================================
# SIGNALS
# ============================================================

signal checkpoint_validated(
	checkpoint_index: int
)


signal lap_completed(
	completed_lap: int,
	lap_time: float,
	is_new_best: bool,
	has_reference: bool,
	delta_to_best: float
)


signal lap_started(
	new_lap: int
)


signal race_completed(
	final_time: float
)


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	_collect_checkpoints()

	_setup_initial_respawn_direction()

	_reset_race_timers()


# ============================================================
# TIMER RESET
# ============================================================

func _reset_race_timers() -> void:

	race_time = 0.0
	current_lap_time = 0.0

	best_lap_time = -1.0
	last_lap_time = 0.0

	last_lap_delta = 0.0

	last_lap_was_best = false
	last_lap_had_reference = false

	race_started = true


# ============================================================
# INITIAL RESPAWN DIRECTION
# ============================================================

func _setup_initial_respawn_direction() -> void:

	if kart == null:
		return


	var forward: Vector3 = (
		-kart.global_transform.basis.z
	)

	forward.y = 0.0


	if forward.length() > 0.01:

		saved_respawn_direction = (
			forward.normalized()
		)


# ============================================================
# PHYSICS PROCESS
# ============================================================

func _physics_process(
	delta: float
) -> void:

	if kart == null:
		return


	# --------------------------------------------------------
	# RACE TIMER
	# --------------------------------------------------------

	if (
		race_started
		and not race_finished
	):

		race_time += delta
		current_lap_time += delta


	# --------------------------------------------------------
	# RESPAWN PROTECTION
	# --------------------------------------------------------

	if respawn_protection_timer > 0.0:

		respawn_protection_timer = maxf(
			respawn_protection_timer - delta,
			0.0
		)


	_check_auto_respawn(delta)


# ============================================================
# CHECKPOINT SETUP
# ============================================================

func _collect_checkpoints() -> void:

	if checkpoints_root == null:

		push_error(
			"RaceManager: checkpoints_root manquant."
		)

		return


	checkpoints.clear()


	for child: Node in checkpoints_root.get_children():

		if child is RaceCheckpoint:

			var checkpoint: RaceCheckpoint = (
				child as RaceCheckpoint
			)

			checkpoints.append(
				checkpoint
			)


	checkpoints.sort_custom(
		_sort_checkpoints
	)


	if checkpoints.is_empty():

		push_error(
			"RaceManager: aucun checkpoint trouvé."
		)

		return


	for i: int in range(
		checkpoints.size()
	):

		var checkpoint: RaceCheckpoint = (
			checkpoints[i]
		)


		if checkpoint.checkpoint_index != i:

			push_warning(
				"Index checkpoints incorrect : attendu "
				+ str(i)
				+ ", trouvé "
				+ str(
					checkpoint.checkpoint_index
				)
			)


	for checkpoint: RaceCheckpoint in checkpoints:

		checkpoint.kart_entered.connect(
			_on_checkpoint_entered
		)


	print(
		"RaceManager: ",
		checkpoints.size(),
		" checkpoints chargés."
	)


	print(
		"Premier checkpoint attendu : ",
		next_checkpoint_index
	)


# ============================================================
# SORT
# ============================================================

func _sort_checkpoints(
	a: RaceCheckpoint,
	b: RaceCheckpoint
) -> bool:

	return (
		a.checkpoint_index
		< b.checkpoint_index
	)


# ============================================================
# CHECKPOINT ENTERED
# ============================================================

func _on_checkpoint_entered(
	checkpoint: RaceCheckpoint
) -> void:

	if race_finished:
		return


	var checkpoint_index: int = (
		checkpoint.checkpoint_index
	)


	# --------------------------------------------------------
	# WRONG CHECKPOINT
	# --------------------------------------------------------

	if checkpoint_index != next_checkpoint_index:
		return


	# --------------------------------------------------------
	# SAVE CHECKPOINT
	# --------------------------------------------------------

	last_valid_checkpoint = checkpoint

	last_valid_checkpoint_index = (
		checkpoint_index
	)


	# --------------------------------------------------------
	# SAVE RESPAWN DIRECTION
	# --------------------------------------------------------

	var horizontal_velocity: Vector3 = Vector3(
		kart.velocity.x,
		0.0,
		kart.velocity.z
	)


	if horizontal_velocity.length() > 1.0:

		saved_respawn_direction = (
			horizontal_velocity.normalized()
		)


	else:

		var kart_forward: Vector3 = (
			-kart.global_transform.basis.z
		)

		kart_forward.y = 0.0


		if kart_forward.length() > 0.01:

			saved_respawn_direction = (
				kart_forward.normalized()
			)


	# --------------------------------------------------------
	# RESET AUTO RESPAWN
	# --------------------------------------------------------

	stuck_timer = 0.0
	overturned_timer = 0.0

	respawn_protection_timer = (
		checkpoint_respawn_protection
	)


	checkpoint_validated.emit(
		checkpoint_index
	)


	# --------------------------------------------------------
	# FINISH LINE
	# --------------------------------------------------------

	if checkpoint_index == 0:

		_complete_lap()

		return


	# --------------------------------------------------------
	# NEXT CHECKPOINT
	# --------------------------------------------------------

	next_checkpoint_index += 1


	if next_checkpoint_index >= checkpoints.size():

		next_checkpoint_index = 0


# ============================================================
# LAP
# ============================================================

func _complete_lap() -> void:

	last_lap_time = current_lap_time


	# --------------------------------------------------------
	# PREVIOUS BEST
	# --------------------------------------------------------

	var previous_best: float = best_lap_time


	# Il existe déjà un temps de référence.
	last_lap_had_reference = (
		previous_best >= 0.0
	)


	# --------------------------------------------------------
	# DELTA
	# --------------------------------------------------------

	if last_lap_had_reference:

		last_lap_delta = (
			last_lap_time
			- previous_best
		)

	else:

		last_lap_delta = 0.0


	# --------------------------------------------------------
	# NEW BEST
	# --------------------------------------------------------

	last_lap_was_best = (
		not last_lap_had_reference
		or last_lap_time < previous_best
	)


	if last_lap_was_best:

		best_lap_time = (
			last_lap_time
		)


	# --------------------------------------------------------
	# SIGNAL
	# --------------------------------------------------------

	lap_completed.emit(
		current_lap,
		last_lap_time,
		last_lap_was_best,
		last_lap_had_reference,
		last_lap_delta
	)


	print(
		"Tour ",
		current_lap,
		" terminé en ",
		last_lap_time,
		" s"
	)


	# --------------------------------------------------------
	# FINISH
	# --------------------------------------------------------

	if current_lap >= total_laps:

		_finish_race()

		return


	# --------------------------------------------------------
	# NEXT LAP
	# --------------------------------------------------------

	current_lap += 1

	current_lap_time = 0.0

	next_checkpoint_index = 1


	lap_started.emit(
		current_lap
	)


# ============================================================
# FINISH
# ============================================================

func _finish_race() -> void:

	race_finished = true


	race_completed.emit(
		race_time
	)


	print(
		"RACE FINISHED | Final time: ",
		race_time
	)


# ============================================================
# AUTO RESPAWN
# ============================================================

func _check_auto_respawn(
	delta: float
) -> void:

	# --------------------------------------------------------
	# FALL
	# --------------------------------------------------------

	if kart.global_position.y < min_respawn_height:

		respawn_kart()

		return


	# --------------------------------------------------------
	# PROTECTION
	# --------------------------------------------------------

	if respawn_protection_timer > 0.0:

		stuck_timer = 0.0
		overturned_timer = 0.0

		return


	# --------------------------------------------------------
	# SPEED
	# --------------------------------------------------------

	var horizontal_velocity: Vector3 = Vector3(
		kart.velocity.x,
		0.0,
		kart.velocity.z
	)


	var horizontal_speed: float = (
		horizontal_velocity.length()
	)


	# --------------------------------------------------------
	# STUCK
	# --------------------------------------------------------

	var throttle: float = Input.get_action_strength(
		"kart_accelerate"
	)


	var player_is_trying_to_move: bool = (
		throttle >= stuck_throttle_threshold
	)


	var kart_is_almost_stopped: bool = (
		horizontal_speed
		<= stuck_speed_threshold
	)


	if (
		player_is_trying_to_move
		and kart_is_almost_stopped
		and kart.is_on_floor()
	):

		stuck_timer += delta


	else:

		stuck_timer = 0.0


	if stuck_timer >= stuck_time_before_respawn:

		respawn_kart()

		return


	# --------------------------------------------------------
	# OVERTURNED
	# --------------------------------------------------------

	var kart_up: Vector3 = (
		kart.global_transform.basis.y
	).normalized()


	var up_alignment: float = kart_up.dot(
		Vector3.UP
	)


	var kart_is_overturned: bool = (
		up_alignment
		< overturned_up_threshold
	)


	if (
		kart_is_overturned
		and kart.is_on_floor()
	):

		overturned_timer += delta


	else:

		overturned_timer = 0.0


	if overturned_timer >= overturned_time_before_respawn:

		respawn_kart()


# ============================================================
# RESPAWN
# ============================================================

func respawn_kart() -> void:

	if kart == null:
		return


	stuck_timer = 0.0
	overturned_timer = 0.0

	respawn_protection_timer = (
		checkpoint_respawn_protection
	)


	# --------------------------------------------------------
	# POSITION
	# --------------------------------------------------------

	var target_position: Vector3 = (
		kart.global_position
	)


	if last_valid_checkpoint != null:

		target_position = (
			last_valid_checkpoint
			.get_respawn_transform()
			.origin
		)


	elif starting_respawn != null:

		target_position = (
			starting_respawn.global_position
		)


	# --------------------------------------------------------
	# SAFETY HEIGHT
	# --------------------------------------------------------

	target_position.y += (
		respawn_vertical_offset
	)


	# --------------------------------------------------------
	# ROTATION
	# --------------------------------------------------------

	var flat_direction: Vector3 = (
		saved_respawn_direction
	)

	flat_direction.y = 0.0


	if flat_direction.length() <= 0.01:

		flat_direction = Vector3.FORWARD


	flat_direction = (
		flat_direction.normalized()
	)


	var respawn_basis: Basis = Basis.looking_at(
		flat_direction,
		Vector3.UP
	).orthonormalized()


	var target_transform: Transform3D = Transform3D(
		respawn_basis,
		target_position
	)


	kart.global_transform = (
		target_transform
	)


	# --------------------------------------------------------
	# RESET MOVEMENT
	# --------------------------------------------------------

	kart.velocity = Vector3.ZERO
	kart.current_speed = 0.0
	kart.current_steering = 0.0


	# --------------------------------------------------------
	# RESET DRIFT
	# --------------------------------------------------------

	kart.driving_state = (
		kart.DrivingState.NORMAL
	)


	kart.drift_direction = (
		kart.DriftDirection.NONE
	)


	kart.drift_requested = false
	kart.drift_hop_timer = 0.0
	kart.drift_exiting = false

	kart.drift_velocity_direction = (
		Vector3.ZERO
	)


	# --------------------------------------------------------
	# RESET BOOST
	# --------------------------------------------------------

	kart.boost_timer = 0.0

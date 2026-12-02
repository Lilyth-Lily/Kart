extends CharacterBody3D


# ============================================================
# DRIVING
# ============================================================

@export_category("Driving")
@export var max_speed: float = 50.0
@export var reverse_speed: float = 20.0
@export var acceleration: float = 16.0
@export var braking: float = 25.0
@export var rolling_friction: float = 8.0


# ============================================================
# STEERING
# ============================================================

@export_category("Steering")
@export var max_steering_angle: float = 2.5
@export var steering_speed: float = 5.0
@export var min_steering_factor: float = 0.25


# ============================================================
# PHYSICS
# ============================================================

@export_category("Physics")
@export var gravity: float = 25.0
@export var ground_alignment_speed: float = 8.0
@export var ground_stick_force: float = 35.0
@export var max_ground_stick_speed: float = 20.0


# ============================================================
# NORMAL GRIP
# ============================================================

@export_category("Grip")
@export var lateral_grip: float = 30.0
@export var high_speed_grip: float = 25.0


# ============================================================
# NORMAL TRACTION
# ============================================================

@export_category("Normal Traction")

# Hors drift intentionnel, le kart ne peut pas dépasser
# cet angle entre son orientation et sa trajectoire.
@export var normal_max_slip_angle: float = 8.0

# Vitesse à laquelle un excès de dérive est récupéré.
@export var normal_slip_recovery: float = 45.0

# Évite une limite de vitesse latérale quasiment nulle
# lorsque le kart roule très lentement.
@export var normal_min_lateral_allowance: float = 0.50


# ============================================================
# DRIFT V3
# ============================================================

@export_category("Drift")

@export var drift_min_speed: float = 25.0
@export var drift_steering_threshold: float = 0.20

# Rotation du châssis.
@export var drift_base_turn_speed: float = 0.75
@export var drift_inner_turn_bonus: float = 1.25
@export var drift_outer_turn_reduction: float = 0.65


# ============================================================
# DRIFT TRAJECTORY
# ============================================================

@export_subgroup("Trajectory")

@export var drift_trajectory_turn_speed: float = 0.55
@export var drift_inner_trajectory_bonus: float = 0.65
@export var drift_outer_trajectory_reduction: float = 0.75

# Angle maximum entre le nez du kart
# et sa direction réelle de déplacement.
@export var drift_max_slip_angle: float = 32.0


# ============================================================
# DRIFT HOP
# ============================================================

@export_subgroup("Hop")

@export var drift_hop_force: float = 7.0
@export var drift_hop_duration: float = 0.12


# ============================================================
# DRIFT EXIT
# ============================================================

@export_subgroup("Exit")

@export var drift_exit_response: float = 7.0


# ============================================================
# STORED BOOST
# ============================================================

@export_category("Stored Boost")

@export var boost_level_1_time: float = 0.65
@export var boost_level_2_time: float = 1.35
@export var boost_level_3_time: float = 2.20

@export var boost_level_1_duration: float = 0.45
@export var boost_level_2_duration: float = 0.85
@export var boost_level_3_duration: float = 1.30

@export var boost_speed: float = 60.0
@export var boost_acceleration: float = 40.0


# ============================================================
# STATES
# ============================================================

enum DrivingState {
	NORMAL,
	DRIFTING
}


enum DriftDirection {
	NONE,
	LEFT,
	RIGHT
}


var driving_state: DrivingState = DrivingState.NORMAL
var drift_direction: DriftDirection = DriftDirection.NONE


# ============================================================
# RUNTIME
# ============================================================

var current_speed: float = 0.0
var current_steering: float = 0.0
var current_steering_input: float = 0.0

var drift_requested: bool = false
var drift_hop_timer: float = 0.0

var drift_charge: float = 0.0
var drift_boost_level: int = 0

var stored_boost_level: int = 0
var boost_timer: float = 0.0

var drift_velocity_direction: Vector3 = Vector3.ZERO

var drift_exiting: bool = false


# ============================================================
# PHYSICS PROCESS
# ============================================================

func _physics_process(delta: float) -> void:

	var throttle: float = Input.get_action_strength(
		"kart_accelerate"
	)

	var brake: float = Input.get_action_strength(
		"kart_brake"
	)

	var steering_input: float = Input.get_axis(
		"kart_left",
		"kart_right"
	)

	current_steering_input = steering_input

	_update_active_boost(delta)
	_check_boost_input()

	_update_speed(
		throttle,
		brake,
		delta
	)

	_update_drift(
		steering_input,
		delta
	)

	_update_steering(
		steering_input,
		delta
	)

	_apply_movement(delta)

	move_and_slide()

	_align_to_ground(delta)


# ============================================================
# SPEED
# ============================================================

func _update_speed(
	throttle: float,
	brake: float,
	delta: float
) -> void:

	if boost_timer > 0.0:

		current_speed = move_toward(
			current_speed,
			boost_speed,
			boost_acceleration * delta
		)

		return


	if throttle > 0.0:

		current_speed = move_toward(
			current_speed,
			max_speed * throttle,
			acceleration * delta
		)

	elif brake > 0.0:

		if current_speed > 0.5:

			current_speed = move_toward(
				current_speed,
				0.0,
				braking * brake * delta
			)

		else:

			current_speed = move_toward(
				current_speed,
				-reverse_speed * brake,
				acceleration * delta
			)

	else:

		current_speed = move_toward(
			current_speed,
			0.0,
			rolling_friction * delta
		)


# ============================================================
# DRIFT
# ============================================================

func _update_drift(
	steering_input: float,
	delta: float
) -> void:

	var drift_just_pressed: bool = Input.is_action_just_pressed(
		"kart_drift"
	)

	var drift_pressed: bool = Input.is_action_pressed(
		"kart_drift"
	)


	if (
		drift_just_pressed
		and absf(current_speed) >= drift_min_speed
		and absf(steering_input) >= drift_steering_threshold
		and is_on_floor()
	):

		_start_drift_hop(
			steering_input
		)


	if drift_hop_timer > 0.0:

		drift_hop_timer = maxf(
			drift_hop_timer - delta,
			0.0
		)


	if (
		drift_requested
		and drift_pressed
		and drift_hop_timer <= 0.0
		and driving_state != DrivingState.DRIFTING
	):

		_start_actual_drift()


	if driving_state == DrivingState.DRIFTING:

		_update_drift_charge(delta)


	if (
		not drift_pressed
		and drift_requested
	):

		_release_drift()


func _start_drift_hop(
	steering_input: float
) -> void:

	drift_requested = true
	drift_hop_timer = drift_hop_duration

	drift_charge = 0.0
	drift_boost_level = 0

	drift_exiting = false


	if steering_input < 0.0:

		drift_direction = DriftDirection.LEFT

	else:

		drift_direction = DriftDirection.RIGHT


	velocity.y = drift_hop_force


# ============================================================
# ACTUAL DRIFT START
# ============================================================

func _start_actual_drift() -> void:

	driving_state = DrivingState.DRIFTING

	var horizontal_velocity: Vector3 = Vector3(
		velocity.x,
		0.0,
		velocity.z
	)

	if horizontal_velocity.length() > 0.01:

		drift_velocity_direction = (
			horizontal_velocity.normalized()
		)

	else:

		drift_velocity_direction = (
			-global_transform.basis.z
		).normalized()


func _release_drift() -> void:

	if drift_boost_level > stored_boost_level:

		stored_boost_level = drift_boost_level


	drift_exiting = true

	_stop_drift()


func _stop_drift() -> void:

	driving_state = DrivingState.NORMAL

	drift_requested = false
	drift_hop_timer = 0.0

	drift_direction = DriftDirection.NONE

	drift_charge = 0.0
	drift_boost_level = 0


# ============================================================
# DRIFT CHARGE
# ============================================================

func _update_drift_charge(
	delta: float
) -> void:

	drift_charge += delta


	if drift_charge >= boost_level_3_time:

		drift_boost_level = 3

	elif drift_charge >= boost_level_2_time:

		drift_boost_level = 2

	elif drift_charge >= boost_level_1_time:

		drift_boost_level = 1

	else:

		drift_boost_level = 0


# ============================================================
# STORED BOOST
# ============================================================

func _check_boost_input() -> void:

	if not Input.is_action_just_pressed("kart_boost"):
		return

	if stored_boost_level <= 0:
		return


	_use_stored_boost()


func _use_stored_boost() -> void:

	var level_to_use: int = stored_boost_level

	stored_boost_level = 0

	_start_boost(
		level_to_use
	)


func _start_boost(
	level: int
) -> void:

	if level == 1:

		boost_timer = boost_level_1_duration

	elif level == 2:

		boost_timer = boost_level_2_duration

	elif level >= 3:

		boost_timer = boost_level_3_duration


# ============================================================
# ACTIVE BOOST
# ============================================================

func _update_active_boost(
	delta: float
) -> void:

	if boost_timer <= 0.0:
		return


	boost_timer = maxf(
		boost_timer - delta,
		0.0
	)


# ============================================================
# STEERING
# ============================================================

func _update_steering(
	steering_input: float,
	delta: float
) -> void:

	current_steering = move_toward(
		current_steering,
		steering_input,
		steering_speed * delta
	)


	if driving_state == DrivingState.DRIFTING:

		_update_drift_steering(
			steering_input,
			delta
		)

		return


	var speed_ratio: float = clampf(
		absf(current_speed) / max_speed,
		0.0,
		1.0
	)

	var steering_factor: float = lerpf(
		1.0,
		min_steering_factor,
		speed_ratio
	)


	if absf(current_speed) > 0.1:

		var direction_sign: float = signf(
			current_speed
		)

		rotate_y(
			-current_steering
			* max_steering_angle
			* steering_factor
			* direction_sign
			* delta
		)


# ============================================================
# DRIFT STEERING
# ============================================================

func _update_drift_steering(
	steering_input: float,
	delta: float
) -> void:

	if drift_direction == DriftDirection.NONE:
		return

	if absf(current_speed) <= 0.1:
		return


	var drift_sign: float = _get_drift_sign()

	var relative_steering: float = (
		steering_input
		* drift_sign
	)

	var turn_speed: float = drift_base_turn_speed


	if relative_steering > 0.0:

		turn_speed += (
			relative_steering
			* drift_inner_turn_bonus
		)


	elif relative_steering < 0.0:

		turn_speed *= (
			1.0
			- absf(relative_steering)
			* drift_outer_turn_reduction
		)


	rotate_y(
		-drift_sign
		* turn_speed
		* delta
	)


# ============================================================
# MOVEMENT
# ============================================================

func _apply_movement(
	delta: float
) -> void:

	var forward: Vector3 = -global_transform.basis.z
	var right: Vector3 = global_transform.basis.x


	if driving_state == DrivingState.DRIFTING:

		_apply_drift_movement(
			forward,
			delta
		)


	elif drift_exiting:

		_apply_drift_exit_movement(
			forward,
			delta
		)


	else:

		_apply_normal_movement(
			forward,
			right,
			delta
		)


	# --------------------------------------------------------
	# VERTICAL
	# --------------------------------------------------------

	if drift_hop_timer > 0.0:

		velocity.y -= gravity * delta

	elif is_on_floor():

		velocity.y = -ground_stick_force

	else:

		velocity.y -= gravity * delta

		velocity.y = maxf(
			velocity.y,
			-max_ground_stick_speed
		)


# ============================================================
# NORMAL MOVEMENT
# ============================================================

func _apply_normal_movement(
	forward: Vector3,
	right: Vector3,
	delta: float
) -> void:

	var horizontal_velocity: Vector3 = Vector3(
		velocity.x,
		0.0,
		velocity.z
	)

	var forward_velocity: float = horizontal_velocity.dot(
		forward
	)

	var lateral_velocity: float = horizontal_velocity.dot(
		right
	)


	# --------------------------------------------------------
	# NORMAL GRIP
	# --------------------------------------------------------

	var speed_ratio: float = clampf(
		absf(current_speed) / max_speed,
		0.0,
		1.0
	)

	var current_grip: float = lerpf(
		lateral_grip,
		high_speed_grip,
		speed_ratio
	)

	lateral_velocity = move_toward(
		lateral_velocity,
		0.0,
		current_grip * delta
	)


	# --------------------------------------------------------
	# NORMAL SLIP LIMITER
	# --------------------------------------------------------

	# Exemple :
	# avec 8° autorisés, la composante latérale
	# ne peut représenter qu'environ 14 % de la vitesse avant.
	var max_slip_radians: float = deg_to_rad(
		normal_max_slip_angle
	)

	var max_lateral_velocity: float = (
		absf(current_speed)
		* tan(max_slip_radians)
	)

	max_lateral_velocity = maxf(
		max_lateral_velocity,
		normal_min_lateral_allowance
	)


	# Si une grosse rotation du kart a généré trop
	# de vitesse latérale, on la récupère progressivement.
	if absf(lateral_velocity) > max_lateral_velocity:

		var target_lateral_velocity: float = clampf(
			lateral_velocity,
			-max_lateral_velocity,
			max_lateral_velocity
		)

		lateral_velocity = move_toward(
			lateral_velocity,
			target_lateral_velocity,
			normal_slip_recovery * delta
		)


	# --------------------------------------------------------
	# FORWARD MOVEMENT
	# --------------------------------------------------------

	forward_velocity = current_speed

	var normal_velocity: Vector3 = (
		forward * forward_velocity
		+ right * lateral_velocity
	)

	velocity.x = normal_velocity.x
	velocity.z = normal_velocity.z


# ============================================================
# DRIFT MOVEMENT
# ============================================================

func _apply_drift_movement(
	forward: Vector3,
	delta: float
) -> void:

	var drift_sign: float = _get_drift_sign()

	if drift_sign == 0.0:
		return


	var relative_steering: float = (
		current_steering_input
		* drift_sign
	)


	# --------------------------------------------------------
	# TRAJECTORY TURN RATE
	# --------------------------------------------------------

	var trajectory_turn_speed: float = (
		drift_trajectory_turn_speed
	)


	if relative_steering > 0.0:

		trajectory_turn_speed += (
			relative_steering
			* drift_inner_trajectory_bonus
		)


	elif relative_steering < 0.0:

		trajectory_turn_speed *= (
			1.0
			- absf(relative_steering)
			* drift_outer_trajectory_reduction
		)


	# --------------------------------------------------------
	# TURN TRAJECTORY
	# --------------------------------------------------------

	drift_velocity_direction = drift_velocity_direction.rotated(
		Vector3.UP,
		-drift_sign
		* trajectory_turn_speed
		* delta
	).normalized()


	# --------------------------------------------------------
	# LIMIT SLIP ANGLE
	# --------------------------------------------------------

	var kart_angle: float = atan2(
		forward.x,
		forward.z
	)

	var velocity_angle: float = atan2(
		drift_velocity_direction.x,
		drift_velocity_direction.z
	)

	var slip_angle: float = wrapf(
		velocity_angle - kart_angle,
		-PI,
		PI
	)

	var max_slip_radians: float = deg_to_rad(
		drift_max_slip_angle
	)


	if absf(slip_angle) > max_slip_radians:

		var limited_slip: float = clampf(
			slip_angle,
			-max_slip_radians,
			max_slip_radians
		)

		drift_velocity_direction = forward.rotated(
			Vector3.UP,
			limited_slip
		).normalized()


	# --------------------------------------------------------
	# APPLY VELOCITY
	# --------------------------------------------------------

	var drift_velocity: Vector3 = (
		drift_velocity_direction
		* current_speed
	)

	velocity.x = drift_velocity.x
	velocity.z = drift_velocity.z


# ============================================================
# DRIFT EXIT
# ============================================================

func _apply_drift_exit_movement(
	forward: Vector3,
	delta: float
) -> void:

	if drift_velocity_direction.length() <= 0.01:

		drift_velocity_direction = forward.normalized()


	var exit_weight: float = clampf(
		drift_exit_response * delta,
		0.0,
		1.0
	)


	drift_velocity_direction = drift_velocity_direction.lerp(
		forward.normalized(),
		exit_weight
	).normalized()


	var alignment: float = drift_velocity_direction.dot(
		forward.normalized()
	)


	if alignment > 0.999:

		drift_velocity_direction = forward.normalized()
		drift_exiting = false


	var exit_velocity: Vector3 = (
		drift_velocity_direction
		* current_speed
	)

	velocity.x = exit_velocity.x
	velocity.z = exit_velocity.z


# ============================================================
# HELPERS
# ============================================================

func _get_drift_sign() -> float:

	if drift_direction == DriftDirection.LEFT:
		return -1.0

	if drift_direction == DriftDirection.RIGHT:
		return 1.0

	return 0.0


# ============================================================
# GROUND ALIGNMENT
# ============================================================

func _align_to_ground(
	delta: float
) -> void:

	if not is_on_floor():
		return


	var floor_normal: Vector3 = get_floor_normal()

	var forward: Vector3 = -global_transform.basis.z


	forward = forward.slide(
		floor_normal
	).normalized()


	var target_basis: Basis = Basis.looking_at(
		forward,
		floor_normal
	)


	global_transform.basis = global_transform.basis.slerp(
		target_basis,
		ground_alignment_speed * delta
	).orthonormalized()

extends Node3D


# ============================================================
# REFERENCES
# ============================================================

@export_category("References")

@export var kart: CharacterBody3D

@export var front_left_wheel: Node3D
@export var front_right_wheel: Node3D
@export var back_left_wheel: Node3D
@export var back_right_wheel: Node3D


# ============================================================
# WHEEL STEERING
# ============================================================

@export_category("Wheel Steering")

@export var max_visual_steering_angle: float = 28.0
@export var steering_visual_speed: float = 10.0

# Confirmé pour ton modèle.
@export var steering_visual_direction: float = -1.0


# ============================================================
# DRIFT WHEEL STEERING
# ============================================================

@export_category("Drift Wheel Steering")

@export var drift_input_steering_strength: float = 0.85
@export var drift_slip_countersteer_strength: float = 0.55

@export var max_drift_wheel_angle: float = 38.0

@export var drift_countersteer_direction: float = -1.0


# ============================================================
# WHEEL SPIN
# ============================================================

@export_category("Wheel Spin")

@export var wheel_radius: float = 0.32
@export var wheel_spin_direction: float = 1.0


# ============================================================
# BODY ROLL
# ============================================================

@export_category("Body Roll")

# Inclinaison maximum en conduite normale.
@export var normal_roll_angle: float = 5.0

# Inclinaison maximum pendant un drift.
@export var drift_roll_angle: float = 9.0

# Rapidité avec laquelle le châssis prend son inclinaison.
@export var body_roll_response: float = 6.0

# Permet d'inverser le sens si nécessaire.
@export var body_roll_direction: float = 1.0


# ============================================================
# VISUAL SUSPENSION
# ============================================================

@export_category("Visual Suspension")

# Compression lors du déclenchement du hop.
@export var hop_compression: float = 0.045

# Compression maximale à l'atterrissage.
@export var landing_compression: float = 0.10

# Rapidité du retour à la position normale.
@export var suspension_recovery_speed: float = 8.0

# Force minimum d'une chute pour voir une compression.
@export var landing_min_speed: float = 3.0

# Vitesse verticale considérée comme un gros impact.
@export var landing_max_speed: float = 20.0


# ============================================================
# RUNTIME
# ============================================================

var current_visual_steering: float = 0.0

var front_left_base_rotation: Vector3
var front_right_base_rotation: Vector3

var wheel_spin_angle: float = 0.0


# ------------------------------------------------------------
# BODY
# ------------------------------------------------------------

var visual_base_position: Vector3
var visual_base_rotation: Vector3

var current_body_roll: float = 0.0
var current_suspension_offset: float = 0.0


# ------------------------------------------------------------
# STATE MEMORY
# ------------------------------------------------------------

var was_on_floor: bool = true
var was_drift_requested: bool = false

var previous_vertical_velocity: float = 0.0


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	visual_base_position = position
	visual_base_rotation = rotation

	if front_left_wheel != null:
		front_left_base_rotation = front_left_wheel.rotation

	if front_right_wheel != null:
		front_right_base_rotation = front_right_wheel.rotation

	if kart != null:

		was_on_floor = kart.is_on_floor()

		previous_vertical_velocity = kart.velocity.y


# ============================================================
# PROCESS
# ============================================================

func _process(delta: float) -> void:

	if kart == null:
		return

	_update_wheel_spin(delta)

	_update_front_wheel_steering(delta)

	_update_body_roll(delta)

	_update_visual_suspension(delta)

	_update_state_memory()


# ============================================================
# WHEEL SPIN
# ============================================================

func _update_wheel_spin(
	delta: float
) -> void:

	if wheel_radius <= 0.01:
		return

	var speed: float = kart.current_speed

	var angular_speed: float = (
		speed / wheel_radius
	)

	wheel_spin_angle += (
		angular_speed
		* delta
		* wheel_spin_direction
	)

	_apply_wheel_spin(front_left_wheel)
	_apply_wheel_spin(front_right_wheel)
	_apply_wheel_spin(back_left_wheel)
	_apply_wheel_spin(back_right_wheel)


func _apply_wheel_spin(
	wheel: Node3D
) -> void:

	if wheel == null:
		return

	wheel.rotation.x = wheel_spin_angle


# ============================================================
# FRONT WHEEL STEERING
# ============================================================

func _update_front_wheel_steering(
	delta: float
) -> void:

	if (
		front_left_wheel == null
		or front_right_wheel == null
	):
		return

	var steering_input: float = Input.get_axis(
		"kart_left",
		"kart_right"
	)

	var target_steering: float = 0.0


	# --------------------------------------------------------
	# DRIFT
	# --------------------------------------------------------

	if kart.driving_state == kart.DrivingState.DRIFTING:

		target_steering = _get_drift_wheel_steering(
			steering_input
		)


	# --------------------------------------------------------
	# NORMAL
	# --------------------------------------------------------

	else:

		target_steering = (
			steering_input
			* steering_visual_direction
			* deg_to_rad(
				max_visual_steering_angle
			)
		)


	# --------------------------------------------------------
	# SMOOTH
	# --------------------------------------------------------

	current_visual_steering = lerp_angle(
		current_visual_steering,
		target_steering,
		clampf(
			steering_visual_speed * delta,
			0.0,
			1.0
		)
	)

	_apply_front_wheel_steering()


# ============================================================
# DRIFT WHEEL STEERING
# ============================================================

func _get_drift_wheel_steering(
	steering_input: float
) -> float:

	# --------------------------------------------------------
	# PLAYER INPUT
	# --------------------------------------------------------

	var input_angle: float = (
		steering_input
		* steering_visual_direction
		* deg_to_rad(
			max_visual_steering_angle
		)
		* drift_input_steering_strength
	)


	# --------------------------------------------------------
	# SLIP COUNTERSTEER
	# --------------------------------------------------------

	var slip_angle: float = _get_current_slip_angle()

	var slip_compensation: float = (
		slip_angle
		* drift_slip_countersteer_strength
		* drift_countersteer_direction
	)


	# --------------------------------------------------------
	# FINAL ANGLE
	# --------------------------------------------------------

	var final_angle: float = (
		input_angle
		+ slip_compensation
	)

	var maximum_angle: float = deg_to_rad(
		max_drift_wheel_angle
	)

	return clampf(
		final_angle,
		-maximum_angle,
		maximum_angle
	)


# ============================================================
# CURRENT SLIP ANGLE
# ============================================================

func _get_current_slip_angle() -> float:

	if kart.drift_velocity_direction.length() <= 0.01:
		return 0.0

	var forward: Vector3 = (
		-kart.global_transform.basis.z
	)

	forward.y = 0.0

	if forward.length() <= 0.01:
		return 0.0

	forward = forward.normalized()


	var velocity_direction: Vector3 = (
		kart.drift_velocity_direction
	)

	velocity_direction.y = 0.0

	if velocity_direction.length() <= 0.01:
		return 0.0

	velocity_direction = velocity_direction.normalized()


	var cross_y: float = forward.cross(
		velocity_direction
	).y

	var dot_value: float = clampf(
		forward.dot(
			velocity_direction
		),
		-1.0,
		1.0
	)

	return atan2(
		cross_y,
		dot_value
	)


# ============================================================
# APPLY FRONT WHEEL STEERING
# ============================================================

func _apply_front_wheel_steering() -> void:

	front_left_wheel.rotation.y = (
		front_left_base_rotation.y
		+ current_visual_steering
	)

	front_right_wheel.rotation.y = (
		front_right_base_rotation.y
		+ current_visual_steering
	)


# ============================================================
# BODY ROLL
# ============================================================

func _update_body_roll(
	delta: float
) -> void:

	var steering_input: float = Input.get_axis(
		"kart_left",
		"kart_right"
	)

	var speed_ratio: float = clampf(
		absf(kart.current_speed)
		/ kart.max_speed,
		0.0,
		1.0
	)

	var roll_angle: float = normal_roll_angle


	if kart.driving_state == kart.DrivingState.DRIFTING:

		roll_angle = drift_roll_angle


	var target_roll: float = (
		steering_input
		* deg_to_rad(roll_angle)
		* speed_ratio
		* body_roll_direction
	)


	current_body_roll = lerp_angle(
		current_body_roll,
		target_roll,
		clampf(
			body_roll_response * delta,
			0.0,
			1.0
		)
	)


	rotation.z = (
		visual_base_rotation.z
		+ current_body_roll
	)


# ============================================================
# VISUAL SUSPENSION
# ============================================================

func _update_visual_suspension(
	delta: float
) -> void:

	# --------------------------------------------------------
	# DRIFT HOP SQUASH
	# --------------------------------------------------------

	var drift_started: bool = (
		kart.drift_requested
		and not was_drift_requested
	)

	if drift_started:

		current_suspension_offset = (
			-hop_compression
		)


	# --------------------------------------------------------
	# LANDING
	# --------------------------------------------------------

	var landed_this_frame: bool = (
		kart.is_on_floor()
		and not was_on_floor
	)

	if landed_this_frame:

		var impact_speed: float = absf(
			previous_vertical_velocity
		)

		if impact_speed >= landing_min_speed:

			var impact_ratio: float = inverse_lerp(
				landing_min_speed,
				landing_max_speed,
				impact_speed
			)

			impact_ratio = clampf(
				impact_ratio,
				0.0,
				1.0
			)

			var impact_compression: float = (
				landing_compression
				* impact_ratio
			)

			current_suspension_offset = minf(
				current_suspension_offset,
				-impact_compression
			)


	# --------------------------------------------------------
	# RETURN TO REST
	# --------------------------------------------------------

	current_suspension_offset = move_toward(
		current_suspension_offset,
		0.0,
		suspension_recovery_speed * delta
	)


	position.y = (
		visual_base_position.y
		+ current_suspension_offset
	)


# ============================================================
# STATE MEMORY
# ============================================================

func _update_state_memory() -> void:

	was_on_floor = kart.is_on_floor()

	was_drift_requested = kart.drift_requested

	previous_vertical_velocity = kart.velocity.y

extends CharacterBody3D

# --- Driving ---
@export_category("Driving")
@export var max_speed: float = 20.0
@export var reverse_speed: float = 7.0
@export var acceleration: float = 16.0
@export var braking: float = 25.0
@export var rolling_friction: float = 8.0

# --- Steering ---
@export_category("Steering")
@export var max_steering_angle: float = 2.2
@export var steering_speed: float = 5.0
@export var min_steering_factor: float = 0.25

# --- Physics ---
@export_category("Physics")
@export var gravity: float = 25.0
@export var ground_alignment_speed: float = 8.0
@export var ground_stick_force: float = 35.0
@export var max_ground_stick_speed: float = 20.0

var current_speed: float = 0.0
var current_steering: float = 0.0


func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength("kart_accelerate")
	var brake := Input.get_action_strength("kart_brake")

	var steering_input := Input.get_axis("kart_left", "kart_right")

	_update_speed(throttle, brake, delta)
	_update_steering(steering_input, delta)
	_apply_movement(delta)

	move_and_slide()

	_align_to_ground(delta)

func _update_speed(throttle: float, brake: float, delta: float) -> void:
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


func _update_steering(steering_input: float, delta: float) -> void:
	current_steering = move_toward(
		current_steering,
		steering_input,
		steering_speed * delta
	)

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
		var direction_sign: float = signf(current_speed)

		rotate_y(
			-current_steering
			* max_steering_angle
			* steering_factor
			* direction_sign
			* delta
		)

func _apply_movement(delta: float) -> void:
	var forward: Vector3 = -global_transform.basis.z

	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed

	if is_on_floor():
		# Maintient le kart contre la route.
		velocity.y = -ground_stick_force
	else:
		velocity.y -= gravity * delta
		velocity.y = maxf(velocity.y, -max_ground_stick_speed)


func _align_to_ground(delta: float) -> void:
	if not is_on_floor():
		return

	var floor_normal: Vector3 = get_floor_normal()

	var forward: Vector3 = -global_transform.basis.z

	# Projette notre direction vers l'avant sur le plan de la route
	forward = forward.slide(floor_normal).normalized()

	var target_basis: Basis = Basis.looking_at(
		forward,
		floor_normal
	)

	global_transform.basis = global_transform.basis.slerp(
		target_basis,
		ground_alignment_speed * delta
	).orthonormalized()

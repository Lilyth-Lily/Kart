extends Node3D


# ============================================================
# REFERENCES
# ============================================================

@export_category("References")

@export var kart: CharacterBody3D
@export var camera: Camera3D


# ============================================================
# POSITION
# ============================================================

@export_category("Position")

@export var follow_height: float = 2.2
@export var follow_distance: float = 6.5

@export var position_follow_speed: float = 12.0

@export var lateral_lag_strength: float = 0.15
@export var lateral_lag_speed: float = 10.0


# ============================================================
# ROTATION
# ============================================================

@export_category("Rotation")

@export var rotation_follow_speed: float = 10.0

@export var steering_look_ahead: float = 2.0
@export var drift_look_ahead: float = 3.5

@export var vertical_rotation_follow: float = 0.35


# ============================================================
# FOV
# ============================================================

@export_category("FOV")

@export var base_fov: float = 70.0
@export var max_speed_fov: float = 78.0
@export var boost_fov: float = 84.0

@export var fov_response: float = 6.0


# ============================================================
# DRIFT CAMERA
# ============================================================

@export_category("Drift")

@export var drift_camera_offset: float = 0.15
@export var drift_offset_response: float = 10.0


# ============================================================
# BOOST CAMERA
# ============================================================

@export_category("Boost Camera")

# Recul supplémentaire de la caméra pendant le boost.
@export var boost_recoil_distance: float = 0.45

# Rapidité avec laquelle elle recule.
@export var boost_recoil_in_speed: float = 12.0

# Retour un peu plus doux après le boost.
@export var boost_recoil_out_speed: float = 7.0


# ============================================================
# RUNTIME
# ============================================================

var current_lateral_offset: float = 0.0
var current_drift_offset: float = 0.0
var current_boost_recoil: float = 0.0

var current_yaw: float = 0.0
var current_pitch: float = 0.0


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	if camera != null:
		camera.fov = base_fov

	if kart != null:

		var kart_forward: Vector3 = (
			-kart.global_transform.basis.z
		)

		current_yaw = atan2(
			kart_forward.x,
			kart_forward.z
		)

		current_pitch = 0.0


# ============================================================
# PROCESS
# ============================================================

func _process(delta: float) -> void:

	if kart == null:
		return

	if camera == null:
		return

	_update_boost_recoil(delta)

	_update_position(delta)

	_update_rotation(delta)

	_update_fov(delta)


# ============================================================
# BOOST RECOIL
# ============================================================

func _update_boost_recoil(
	delta: float
) -> void:

	var target_recoil: float = 0.0
	var response: float = boost_recoil_out_speed


	if kart.boost_timer > 0.0:

		target_recoil = boost_recoil_distance
		response = boost_recoil_in_speed


	current_boost_recoil = lerpf(
		current_boost_recoil,
		target_recoil,
		clampf(
			response * delta,
			0.0,
			1.0
		)
	)


# ============================================================
# POSITION
# ============================================================

func _update_position(
	delta: float
) -> void:

	var steering_input: float = Input.get_axis(
		"kart_left",
		"kart_right"
	)


	# --------------------------------------------------------
	# NORMAL LATERAL LAG
	# --------------------------------------------------------

	var target_lateral_offset: float = (
		-steering_input
		* lateral_lag_strength
	)


	current_lateral_offset = lerpf(
		current_lateral_offset,
		target_lateral_offset,
		clampf(
			lateral_lag_speed * delta,
			0.0,
			1.0
		)
	)


	# --------------------------------------------------------
	# DRIFT OFFSET
	# --------------------------------------------------------

	var target_drift_offset: float = 0.0


	if kart.driving_state == kart.DrivingState.DRIFTING:

		if kart.drift_direction == kart.DriftDirection.LEFT:

			target_drift_offset = drift_camera_offset

		elif kart.drift_direction == kart.DriftDirection.RIGHT:

			target_drift_offset = -drift_camera_offset


	current_drift_offset = lerpf(
		current_drift_offset,
		target_drift_offset,
		clampf(
			drift_offset_response * delta,
			0.0,
			1.0
		)
	)


	# --------------------------------------------------------
	# FINAL POSITION
	# --------------------------------------------------------

	var target_position: Vector3 = Vector3(
		current_lateral_offset + current_drift_offset,
		follow_height,
		follow_distance + current_boost_recoil
	)


	position = position.lerp(
		target_position,
		clampf(
			position_follow_speed * delta,
			0.0,
			1.0
		)
	)


# ============================================================
# ROTATION
# ============================================================

func _update_rotation(
	delta: float
) -> void:

	var kart_forward: Vector3 = (
		-kart.global_transform.basis.z
	)


	var flat_forward: Vector3 = Vector3(
		kart_forward.x,
		0.0,
		kart_forward.z
	)


	if flat_forward.length() <= 0.01:
		return


	flat_forward = flat_forward.normalized()


	# --------------------------------------------------------
	# YAW
	# --------------------------------------------------------

	var target_yaw: float = atan2(
		flat_forward.x,
		flat_forward.z
	)


	var steering_input: float = Input.get_axis(
		"kart_left",
		"kart_right"
	)


	var look_ahead_degrees: float = steering_look_ahead


	if kart.driving_state == kart.DrivingState.DRIFTING:

		look_ahead_degrees = drift_look_ahead


	target_yaw += deg_to_rad(
		steering_input
		* look_ahead_degrees
	)


	current_yaw = lerp_angle(
		current_yaw,
		target_yaw,
		clampf(
			rotation_follow_speed * delta,
			0.0,
			1.0
		)
	)


	# --------------------------------------------------------
	# PITCH
	# --------------------------------------------------------

	var horizontal_length: float = Vector2(
		kart_forward.x,
		kart_forward.z
	).length()


	var kart_pitch: float = atan2(
		kart_forward.y,
		horizontal_length
	)


	var target_pitch: float = (
		kart_pitch
		* vertical_rotation_follow
	)


	current_pitch = lerp_angle(
		current_pitch,
		target_pitch,
		clampf(
			rotation_follow_speed * delta,
			0.0,
			1.0
		)
	)


	# --------------------------------------------------------
	# APPLY
	# --------------------------------------------------------

	global_rotation.y = current_yaw
	global_rotation.x = current_pitch
	global_rotation.z = 0.0


# ============================================================
# FOV
# ============================================================

func _update_fov(
	delta: float
) -> void:

	var speed_ratio: float = clampf(
		absf(kart.current_speed)
		/ kart.max_speed,
		0.0,
		1.0
	)


	var target_fov: float = lerpf(
		base_fov,
		max_speed_fov,
		speed_ratio
	)


	if kart.boost_timer > 0.0:

		target_fov = boost_fov


	camera.fov = lerpf(
		camera.fov,
		target_fov,
		clampf(
			fov_response * delta,
			0.0,
			1.0
		)
	)

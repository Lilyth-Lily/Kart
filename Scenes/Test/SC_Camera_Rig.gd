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

# Position locale de base du CameraRig
@export var follow_height: float = 2.2
@export var follow_distance: float = 6.5

# Réactivité générale de la position
@export var position_follow_speed: float = 7.0

# Décalage latéral dans les virages
@export var lateral_lag_strength: float = 0.45
@export var lateral_lag_speed: float = 5.0


# ============================================================
# ROTATION
# ============================================================

@export_category("Rotation")

# Réactivité de la rotation du rig
@export var rotation_follow_speed: float = 6.0

# Anticipation légère dans la direction du stick
@export var steering_look_ahead: float = 4.0

# Effet supplémentaire en drift
@export var drift_look_ahead: float = 7.0

# Évite que la caméra copie trop brutalement
# l'inclinaison du kart sur les pentes.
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

# Petit décalage latéral supplémentaire pendant le drift.
@export var drift_camera_offset: float = 0.35

# Réactivité spécifique du décalage de drift.
@export var drift_offset_response: float = 6.0


# ============================================================
# RUNTIME
# ============================================================

var current_lateral_offset: float = 0.0
var current_drift_offset: float = 0.0

var current_yaw: float = 0.0
var current_pitch: float = 0.0

var base_camera_position: Vector3


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	if camera != null:

		base_camera_position = camera.position
		camera.fov = base_fov

	if kart != null:

		var kart_forward: Vector3 = -kart.global_transform.basis.z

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

	_update_position(delta)
	_update_rotation(delta)
	_update_fov(delta)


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
	# FINAL LOCAL POSITION
	# --------------------------------------------------------

	var target_position: Vector3 = Vector3(
		current_lateral_offset + current_drift_offset,
		follow_height,
		follow_distance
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
	# BASE YAW
	# --------------------------------------------------------

	var target_yaw: float = atan2(
		flat_forward.x,
		flat_forward.z
	)


	# --------------------------------------------------------
	# STEERING LOOK AHEAD
	# --------------------------------------------------------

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


	# --------------------------------------------------------
	# SMOOTH YAW
	# --------------------------------------------------------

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

	# On garde la caméra droite :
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


	# --------------------------------------------------------
	# BOOST
	# --------------------------------------------------------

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

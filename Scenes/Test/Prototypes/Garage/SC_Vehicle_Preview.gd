extends Node3D


# ============================================================
# ROTATION
# ============================================================

@export_category("Rotation")

@export var mouse_sensitivity: float = 0.01

@export var controller_rotation_speed: float = 2.0

@export var enable_mouse_drag: bool = true

@export var enable_controller: bool = true


# ============================================================
# INPUT ACTIONS
# ============================================================

@export_category("Input Actions")

@export var rotate_left_action: StringName = &"garage_rotate_left"

@export var rotate_right_action: StringName = &"garage_rotate_right"


# ============================================================
# RUNTIME
# ============================================================

var is_dragging: bool = false


# ============================================================
# PROCESS
# ============================================================

func _process(delta: float) -> void:

	if not enable_controller:
		return


	var rotation_input: float = Input.get_axis(
		rotate_left_action,
		rotate_right_action
	)


	if absf(rotation_input) > 0.01:

		rotate_y(
			-rotation_input
			* controller_rotation_speed
			* delta
		)


# ============================================================
# INPUT
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	if not enable_mouse_drag:
		return


	if event is InputEventMouseButton:

		var mouse_button: InputEventMouseButton = (
			event as InputEventMouseButton
		)


		if mouse_button.button_index == MOUSE_BUTTON_LEFT:

			is_dragging = mouse_button.pressed


			if is_dragging:

				get_viewport().set_input_as_handled()


	if event is InputEventMouseMotion:

		if not is_dragging:
			return


		var mouse_motion: InputEventMouseMotion = (
			event as InputEventMouseMotion
		)


		rotate_y(
			-mouse_motion.relative.x
			* mouse_sensitivity
		)


		get_viewport().set_input_as_handled()

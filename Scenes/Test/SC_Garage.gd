extends Node3D


# ============================================================
# VEHICLE PREVIEW
# ============================================================

@export_category("Vehicle Preview")

@export var vehicle_preview: Node3D

@export var vehicle_root_scene: PackedScene


# ============================================================
# CATALOGS
# ============================================================

@export_category("Catalogs")

@export var chassis_catalog: ChassisCatalog

@export var wheel_catalog: WheelCatalog


# ============================================================
# WHEEL UI
# ============================================================

@export_category("Wheel UI")

@export var prev_wheel_button: Button

@export var wheel_name_label: Label

@export var next_wheel_button: Button


# ============================================================
# CHASSIS UI
# ============================================================

@export_category("Chassis UI")

@export var prev_chassis_button: Button

@export var chassis_name_label: Label

@export var next_chassis_button: Button


# ============================================================
# RUNTIME
# ============================================================

var vehicle_root_instance: Node3D = null


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	setup_vehicle_preview()

	connect_buttons()

	update_labels()


# ============================================================
# VEHICLE PREVIEW
# ============================================================

func setup_vehicle_preview() -> void:

	if vehicle_preview == null:

		push_error(
			"GarageTest: VehiclePreview non assigné."
		)

		return


	if vehicle_root_scene == null:

		push_error(
			"GarageTest: VehicleRootScene non assignée."
		)

		return


	if vehicle_root_instance != null:

		if is_instance_valid(
			vehicle_root_instance
		):

			vehicle_root_instance.free()


		vehicle_root_instance = null


	var instance: Node = (
		vehicle_root_scene.instantiate()
	)


	if not instance is Node3D:

		instance.free()

		push_error(
			"GarageTest: VehicleRoot doit avoir un Node3D comme root."
		)

		return


	vehicle_root_instance = (
		instance as Node3D
	)


	vehicle_preview.add_child(
		vehicle_root_instance
	)


	vehicle_root_instance.transform = (
		Transform3D.IDENTITY
	)


# ============================================================
# BUTTON CONNECTIONS
# ============================================================

func connect_buttons() -> void:

	if prev_wheel_button != null:

		if not prev_wheel_button.pressed.is_connected(
			_on_prev_wheel_pressed
		):

			prev_wheel_button.pressed.connect(
				_on_prev_wheel_pressed
			)


	if next_wheel_button != null:

		if not next_wheel_button.pressed.is_connected(
			_on_next_wheel_pressed
		):

			next_wheel_button.pressed.connect(
				_on_next_wheel_pressed
			)


	if prev_chassis_button != null:

		if not prev_chassis_button.pressed.is_connected(
			_on_prev_chassis_pressed
		):

			prev_chassis_button.pressed.connect(
				_on_prev_chassis_pressed
			)


	if next_chassis_button != null:

		if not next_chassis_button.pressed.is_connected(
			_on_next_chassis_pressed
		):

			next_chassis_button.pressed.connect(
				_on_next_chassis_pressed
			)


# ============================================================
# WHEEL BUTTONS
# ============================================================

func _on_prev_wheel_pressed() -> void:

	change_wheels(
		-1
	)


func _on_next_wheel_pressed() -> void:

	change_wheels(
		1
	)


func change_wheels(
	direction: int
) -> void:

	if wheel_catalog == null:

		push_error(
			"GarageTest: WheelCatalog non assigné."
		)

		return


	var new_id: StringName = (
		wheel_catalog.get_next_id(
			CurrentVehicleBuild.wheel_id,
			direction
		)
	)


	CurrentVehicleBuild.set_wheels(
		new_id
	)


	update_wheel_label()


# ============================================================
# CHASSIS BUTTONS
# ============================================================

func _on_prev_chassis_pressed() -> void:

	change_chassis(
		-1
	)


func _on_next_chassis_pressed() -> void:

	change_chassis(
		1
	)


func change_chassis(
	direction: int
) -> void:

	if chassis_catalog == null:

		push_error(
			"GarageTest: ChassisCatalog non assigné."
		)

		return


	var new_id: StringName = (
		chassis_catalog.get_next_id(
			CurrentVehicleBuild.chassis_id,
			direction
		)
	)


	CurrentVehicleBuild.set_chassis(
		new_id
	)


	update_chassis_label()


# ============================================================
# LABELS
# ============================================================

func update_labels() -> void:

	update_wheel_label()

	update_chassis_label()


func update_wheel_label() -> void:

	if wheel_name_label == null:
		return


	if wheel_catalog == null:

		wheel_name_label.text = "No Wheel Catalog"

		return


	var data: WheelData = (
		wheel_catalog.get_wheel_by_id(
			CurrentVehicleBuild.wheel_id
		)
	)


	if data == null:

		wheel_name_label.text = "Unknown Wheels"

		return


	wheel_name_label.text = (
		data.display_name
	)


func update_chassis_label() -> void:

	if chassis_name_label == null:
		return


	if chassis_catalog == null:

		chassis_name_label.text = "No Chassis Catalog"

		return


	var data: ChassisData = (
		chassis_catalog.get_chassis_by_id(
			CurrentVehicleBuild.chassis_id
		)
	)


	if data == null:

		chassis_name_label.text = "Unknown Chassis"

		return


	chassis_name_label.text = (
		data.display_name
	)

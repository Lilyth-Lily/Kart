class_name VehicleAssembler
extends Node3D


# ============================================================
# CATALOGS
# ============================================================

@export_category("Catalogs")

@export var chassis_catalog: ChassisCatalog

@export var wheel_catalog: WheelCatalog


# ============================================================
# REFERENCES
# ============================================================

@export_category("References")

@export var chassis_container: Node3D


# ============================================================
# OPTIONS
# ============================================================

@export_category("Options")

@export var build_on_ready: bool = true

@export var rebuild_on_build_change: bool = true


# ============================================================
# RUNTIME
# ============================================================

var active_chassis: CharacterBody3D = null

var active_chassis_data: ChassisData = null

var active_wheel_data: WheelData = null


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	if rebuild_on_build_change:

		if not CurrentVehicleBuild.build_changed.is_connected(
			_on_build_changed
		):

			CurrentVehicleBuild.build_changed.connect(
				_on_build_changed
			)


	if build_on_ready:

		build_vehicle()


# ============================================================
# BUILD CHANGE
# ============================================================

func _on_build_changed() -> void:

	build_vehicle()


# ============================================================
# BUILD VEHICLE
# ============================================================

func build_vehicle() -> void:

	clear_vehicle()


	# --------------------------------------------------------
	# CHECK CATALOGS
	# --------------------------------------------------------

	if chassis_catalog == null:

		push_error(
			"VehicleAssembler: ChassisCatalog non assigné."
		)

		return


	if wheel_catalog == null:

		push_error(
			"VehicleAssembler: WheelCatalog non assigné."
		)

		return


	# --------------------------------------------------------
	# GET CHASSIS DATA
	# --------------------------------------------------------

	active_chassis_data = (
		chassis_catalog.get_chassis_by_id(
			CurrentVehicleBuild.chassis_id
		)
	)


	if active_chassis_data == null:

		push_error(
			"VehicleAssembler: chassis introuvable : "
			+ str(
				CurrentVehicleBuild.chassis_id
			)
		)

		return


	# --------------------------------------------------------
	# CHECK CHASSIS TYPE
	# --------------------------------------------------------

	if (
		active_chassis_data.vehicle_type
		!= CurrentVehicleBuild.vehicle_type
	):

		push_error(
			"VehicleAssembler: le chassis "
			+ str(
				active_chassis_data.chassis_id
			)
			+ " n'est pas compatible avec le type de véhicule actuel."
		)

		return


	# --------------------------------------------------------
	# GET WHEEL DATA
	# --------------------------------------------------------

	active_wheel_data = (
		wheel_catalog.get_wheel_by_id(
			CurrentVehicleBuild.wheel_id
		)
	)


	if active_wheel_data == null:

		push_error(
			"VehicleAssembler: wheel set introuvable : "
			+ str(
				CurrentVehicleBuild.wheel_id
			)
		)

		return


	# --------------------------------------------------------
	# CHECK WHEEL COMPATIBILITY
	# --------------------------------------------------------

	if not active_wheel_data.is_compatible_with(
		CurrentVehicleBuild.vehicle_type
	):

		push_error(
			"VehicleAssembler: le wheel set "
			+ str(
				active_wheel_data.wheel_id
			)
			+ " n'est pas compatible avec le type de véhicule actuel."
		)

		return


	# --------------------------------------------------------
	# BUILD
	# --------------------------------------------------------

	build_chassis()


	if active_chassis == null:

		return


	build_wheels()


# ============================================================
# CLEAR VEHICLE
# ============================================================

func clear_vehicle() -> void:

	active_chassis = null

	active_chassis_data = null

	active_wheel_data = null


	if chassis_container == null:

		return


	var children: Array[Node] = (
		chassis_container.get_children()
	)


	for child: Node in children:

		child.free()


# ============================================================
# BUILD CHASSIS
# ============================================================

func build_chassis() -> void:

	if chassis_container == null:

		push_error(
			"VehicleAssembler: ChassisContainer non assigné."
		)

		return


	if active_chassis_data == null:

		return


	if active_chassis_data.chassis_scene == null:

		push_error(
			"VehicleAssembler: aucune scène définie pour "
			+ str(
				active_chassis_data.chassis_id
			)
		)

		return


	var instance: Node = (
		active_chassis_data
		.chassis_scene
		.instantiate()
	)


	if not instance is CharacterBody3D:

		instance.free()

		push_error(
			"VehicleAssembler: le root d'un chassis doit être un CharacterBody3D."
		)

		return


	active_chassis = (
		instance as CharacterBody3D
	)


	chassis_container.add_child(
		active_chassis
	)


	active_chassis.transform = (
		Transform3D.IDENTITY
	)


# ============================================================
# BUILD WHEELS
# ============================================================

func build_wheels() -> void:

	if active_wheel_data == null:

		return


	if active_wheel_data.wheel_set_scene == null:

		push_error(
			"VehicleAssembler: WheelSetScene manquant pour "
			+ str(
				active_wheel_data.wheel_id
			)
		)

		return


	var wheel_set_instance: Node = (
		active_wheel_data
		.wheel_set_scene
		.instantiate()
	)


	if not wheel_set_instance is Node3D:

		wheel_set_instance.free()

		push_error(
			"VehicleAssembler: WheelSet doit avoir un Node3D comme root."
		)

		return


	var wheel_set: Node3D = (
		wheel_set_instance as Node3D
	)


	# --------------------------------------------------------
	# CHOOSE VEHICLE TYPE
	# --------------------------------------------------------

	match active_chassis_data.vehicle_type:

		VehicleTypes.Type.KART:

			build_kart_wheels(
				wheel_set
			)


		VehicleTypes.Type.BIKE:

			build_bike_wheels(
				wheel_set
			)


		_:

			push_error(
				"VehicleAssembler: type de véhicule non supporté."
			)


	wheel_set.free()


# ============================================================
# BUILD KART WHEELS
# ============================================================

func build_kart_wheels(
	wheel_set: Node3D
) -> void:

	move_wheel_to_mount(
		wheel_set,
		"K_Wheel_FL",
		"Wheel_FL_Mount"
	)


	move_wheel_to_mount(
		wheel_set,
		"K_Wheel_FR",
		"Wheel_FR_Mount"
	)


	move_wheel_to_mount(
		wheel_set,
		"K_Wheel_BL",
		"Wheel_BL_Mount"
	)


	move_wheel_to_mount(
		wheel_set,
		"K_Wheel_BR",
		"Wheel_BR_Mount"
	)


# ============================================================
# BUILD BIKE WHEELS
# ============================================================

func build_bike_wheels(
	wheel_set: Node3D
) -> void:

	move_wheel_to_mount(
		wheel_set,
		"B_Wheel_F",
		"Wheel_F_Mount"
	)


	move_wheel_to_mount(
		wheel_set,
		"B_Wheel_R",
		"Wheel_R_Mount"
	)


# ============================================================
# MOVE WHEEL TO MOUNT
# ============================================================

func move_wheel_to_mount(
	wheel_set: Node3D,
	wheel_name: String,
	mount_name: String
) -> void:

	if active_chassis == null:

		return


	# --------------------------------------------------------
	# FIND WHEEL
	# --------------------------------------------------------

	var wheel_node: Node = (
		wheel_set.find_child(
			wheel_name,
			true,
			false
		)
	)


	if wheel_node == null:

		push_warning(
			"VehicleAssembler: roue introuvable dans WheelSet : "
			+ wheel_name
		)

		return


	if not wheel_node is Node3D:

		push_warning(
			"VehicleAssembler: "
			+ wheel_name
			+ " doit être un Node3D."
		)

		return


	# --------------------------------------------------------
	# FIND MOUNT
	# --------------------------------------------------------

	var mount_node: Node = (
		active_chassis.find_child(
			mount_name,
			true,
			false
		)
	)


	if mount_node == null:

		push_warning(
			"VehicleAssembler: mount introuvable : "
			+ mount_name
		)

		return


	if not mount_node is Marker3D:

		push_warning(
			"VehicleAssembler: "
			+ mount_name
			+ " doit être un Marker3D."
		)

		return


	var wheel: Node3D = (
		wheel_node as Node3D
	)


	var mount: Marker3D = (
		mount_node as Marker3D
	)


	# --------------------------------------------------------
	# DETACH FROM WHEEL SET
	# --------------------------------------------------------

	wheel.owner = null

	wheel_set.remove_child(
		wheel
	)


	# --------------------------------------------------------
	# ATTACH TO CHASSIS
	# --------------------------------------------------------

	mount.add_child(
		wheel
	)


	# --------------------------------------------------------
	# ALIGN WITH MOUNT
	# --------------------------------------------------------

	wheel.transform = (
		Transform3D.IDENTITY
	)


# ============================================================
# GET ACTIVE CHASSIS
# ============================================================

func get_active_chassis() -> CharacterBody3D:

	return active_chassis


# ============================================================
# GET ACTIVE CHASSIS DATA
# ============================================================

func get_active_chassis_data() -> ChassisData:

	return active_chassis_data


# ============================================================
# GET ACTIVE WHEEL DATA
# ============================================================

func get_active_wheel_data() -> WheelData:

	return active_wheel_data

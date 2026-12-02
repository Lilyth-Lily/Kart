extends Node


# ============================================================
# SIGNALS
# ============================================================

signal build_changed

signal vehicle_type_changed(
	new_type: VehicleTypes.Type
)


# ============================================================
# CURRENT BUILD
# ============================================================

var vehicle_type: VehicleTypes.Type = (
	VehicleTypes.Type.KART
)


var chassis_id: StringName = (
	&"kart_chassis_a"
)


var wheel_id: StringName = (
	&"wheel_set_a"
)


var engine_id: StringName = (
	&"engine_a"
)


var driver_id: StringName = (
	&"driver_default"
)


# ============================================================
# VEHICLE TYPE
# ============================================================

func set_vehicle_type(
	new_type: VehicleTypes.Type
) -> void:

	if vehicle_type == new_type:
		return


	vehicle_type = new_type


	vehicle_type_changed.emit(
		vehicle_type
	)


	build_changed.emit()


# ============================================================
# CHASSIS
# ============================================================

func set_chassis(
	new_id: StringName
) -> void:

	if chassis_id == new_id:
		return


	chassis_id = new_id

	build_changed.emit()


# ============================================================
# WHEELS
# ============================================================

func set_wheels(
	new_id: StringName
) -> void:

	if wheel_id == new_id:
		return


	wheel_id = new_id

	build_changed.emit()


# ============================================================
# ENGINE
# ============================================================

func set_engine(
	new_id: StringName
) -> void:

	if engine_id == new_id:
		return


	engine_id = new_id

	build_changed.emit()


# ============================================================
# DRIVER
# ============================================================

func set_driver(
	new_id: StringName
) -> void:

	if driver_id == new_id:
		return


	driver_id = new_id

	build_changed.emit()

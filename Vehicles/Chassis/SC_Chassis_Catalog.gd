class_name ChassisCatalog
extends Resource


# ============================================================
# CATALOG
# ============================================================

@export_category("Catalog")

@export var chassis: Array[ChassisData] = []


# ============================================================
# GET BY ID
# ============================================================

func get_chassis_by_id(
	chassis_id: StringName
) -> ChassisData:

	for data: ChassisData in chassis:

		if data == null:
			continue


		if data.chassis_id == chassis_id:
			return data


	return null


# ============================================================
# GET COMPATIBLE
# ============================================================

func get_compatible_chassis(
	vehicle_type: VehicleTypes.Type
) -> Array[ChassisData]:

	var compatible: Array[ChassisData] = []


	for data: ChassisData in chassis:

		if data == null:
			continue


		if data.vehicle_type != vehicle_type:
			continue


		compatible.append(
			data
		)


	return compatible


# ============================================================
# GET NEXT COMPATIBLE ID
# ============================================================

func get_next_compatible_id(
	current_id: StringName,
	vehicle_type: VehicleTypes.Type,
	direction: int
) -> StringName:

	var compatible: Array[ChassisData] = (
		get_compatible_chassis(
			vehicle_type
		)
	)


	if compatible.is_empty():
		return current_id


	var current_index: int = -1


	for index: int in range(
		compatible.size()
	):

		var data: ChassisData = (
			compatible[index]
		)


		if data.chassis_id == current_id:

			current_index = index

			break


	if current_index < 0:

		return compatible[0].chassis_id


	var next_index: int = posmod(
		current_index + direction,
		compatible.size()
	)


	return compatible[
		next_index
	].chassis_id


# ============================================================
# GET FIRST COMPATIBLE
# ============================================================

func get_first_compatible(
	vehicle_type: VehicleTypes.Type
) -> ChassisData:

	var compatible: Array[ChassisData] = (
		get_compatible_chassis(
			vehicle_type
		)
	)


	if compatible.is_empty():
		return null


	return compatible[0]

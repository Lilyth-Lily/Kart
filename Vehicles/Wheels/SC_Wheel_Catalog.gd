class_name WheelCatalog
extends Resource


# ============================================================
# CATALOG
# ============================================================

@export_category("Catalog")

@export var wheels: Array[WheelData] = []


# ============================================================
# GET BY ID
# ============================================================

func get_wheel_by_id(
	wheel_id: StringName
) -> WheelData:

	for data: WheelData in wheels:

		if data == null:
			continue


		if data.wheel_id == wheel_id:
			return data


	return null


# ============================================================
# GET COMPATIBLE
# ============================================================

func get_compatible_wheels(
	vehicle_type: VehicleTypes.Type
) -> Array[WheelData]:

	var compatible: Array[WheelData] = []


	for data: WheelData in wheels:

		if data == null:
			continue


		if not data.is_compatible_with(
			vehicle_type
		):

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

	var compatible: Array[WheelData] = (
		get_compatible_wheels(
			vehicle_type
		)
	)


	if compatible.is_empty():
		return current_id


	var current_index: int = -1


	for index: int in range(
		compatible.size()
	):

		var data: WheelData = (
			compatible[index]
		)


		if data.wheel_id == current_id:

			current_index = index

			break


	if current_index < 0:

		return compatible[0].wheel_id


	var next_index: int = posmod(
		current_index + direction,
		compatible.size()
	)


	return compatible[
		next_index
	].wheel_id


# ============================================================
# GET FIRST COMPATIBLE
# ============================================================

func get_first_compatible(
	vehicle_type: VehicleTypes.Type
) -> WheelData:

	var compatible: Array[WheelData] = (
		get_compatible_wheels(
			vehicle_type
		)
	)


	if compatible.is_empty():
		return null


	return compatible[0]

class_name VehicleTypes
extends RefCounted


enum Type {
	KART,
	BIKE
}


static func get_display_name(
	vehicle_type: Type
) -> String:

	match vehicle_type:

		Type.KART:
			return "Kart"

		Type.BIKE:
			return "Moto"


	return "Unknown"

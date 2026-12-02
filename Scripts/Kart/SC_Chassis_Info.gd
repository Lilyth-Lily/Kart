class_name ChassisInfo
extends CharacterBody3D


enum VehicleType {
	KART,
	BIKE
}


@export_category("Vehicle")

@export var vehicle_type: VehicleType = VehicleType.KART

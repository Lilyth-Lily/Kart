class_name WheelData
extends Resource


# ============================================================
# IDENTITY
# ============================================================

@export_category("Identity")

@export var wheel_id: StringName = (
	&"wheel_set_default"
)


@export var display_name: String = (
	"Default Wheel Set"
)


# ============================================================
# COMPATIBILITY
# ============================================================

@export_category("Compatibility")

@export_flags(
	"Kart",
	"Bike"
)
var compatible_vehicle_types: int = 3


# ============================================================
# VISUAL
# ============================================================

@export_category("Visual")

@export var wheel_set_scene: PackedScene


# ============================================================
# GAMEPLAY
# ============================================================

@export_category("Gameplay")

@export var weight: float = 1.0

@export var grip: float = 1.0

@export var drift: float = 1.0


# ============================================================
# COMPATIBILITY CHECK
# ============================================================

func is_compatible_with(
	vehicle_type: VehicleTypes.Type
) -> bool:

	var type_bit: int = (
		1 << int(vehicle_type)
	)


	return (
		compatible_vehicle_types
		& type_bit
	) != 0

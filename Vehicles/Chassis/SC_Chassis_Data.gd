class_name ChassisData
extends Resource


# ============================================================
# IDENTITY
# ============================================================

@export_category("Identity")

@export var chassis_id: StringName = (
	&"chassis_default"
)


@export var display_name: String = (
	"Default Chassis"
)


# ============================================================
# VEHICLE TYPE
# ============================================================

@export_category("Vehicle")

@export var vehicle_type: VehicleTypes.Type = (
	VehicleTypes.Type.KART
)


# ============================================================
# SCENE
# ============================================================

@export_category("Scene")

@export var chassis_scene: PackedScene


# ============================================================
# GAMEPLAY
# ============================================================

@export_category("Gameplay")

@export var mass: float = 1.0

@export var stability: float = 1.0

@export var momentum_retention: float = 1.0

class_name WheelMount
extends Marker3D


enum WheelSide {
	LEFT,
	RIGHT,
	CENTER
}


enum WheelAxle {
	FRONT,
	REAR,
	OTHER
}


@export_category("Wheel Mount")

@export var side: WheelSide = WheelSide.LEFT

@export var axle: WheelAxle = WheelAxle.FRONT

@export var steering: bool = false

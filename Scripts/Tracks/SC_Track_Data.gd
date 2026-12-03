
extends Resource
class_name TrackData


# ============================================================
# IDENTITY
# ============================================================

@export_group("Identity")

@export var track_id: String = ""

@export var display_name: String = ""

@export_multiline var description: String = ""

@export_range(1, 999, 1)
var track_version: int = 1


# ============================================================
# ASSETS
# ============================================================

@export_group("Assets")

@export var track_scene: PackedScene

@export var preview_image: Texture2D


# ============================================================
# RACE CONFIGURATION
# ============================================================

@export_group("Race Configuration")

@export_range(1, 99, 1)
var default_laps: int = 3

@export_range(1, 5, 1)
var difficulty: int = 1


# ============================================================
# AVAILABILITY
# ============================================================

@export_group("Availability")

@export var is_available: bool = true


# ============================================================
# VALIDATION
# ============================================================

func is_valid() -> bool:

	if track_id.strip_edges().is_empty():
		return false

	if display_name.strip_edges().is_empty():
		return false

	if track_scene == null:
		return false

	if track_version < 1:
		return false

	if default_laps < 1:
		return false

	return true


# ============================================================
# RECORDS
# ============================================================

func get_record_key() -> String:

	return "%s_v%d" % [track_id, track_version]

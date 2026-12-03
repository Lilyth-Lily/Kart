
extends Resource
class_name CupData


# ============================================================
# IDENTITY
# ============================================================

@export_group("Identity")

@export var cup_id: String = ""

@export var display_name: String = ""

@export_multiline var description: String = ""


# ============================================================
# ASSETS
# ============================================================

@export_group("Assets")

@export var cup_icon: Texture2D


# ============================================================
# TRACK CONFIGURATION
# ============================================================

@export_group("Tracks")

@export var track_ids: Array[String] = []


# ============================================================
# AVAILABILITY
# ============================================================

@export_group("Availability")

@export var is_available: bool = true

@export var is_development: bool = true


# ============================================================
# CUP INFORMATION
# ============================================================

func get_race_count() -> int:

	return track_ids.size()


func get_track_id_at(race_index: int) -> String:

	if race_index < 0:
		return ""

	if race_index >= track_ids.size():
		return ""

	return track_ids[race_index]


func contains_track(track_id: String) -> bool:

	return track_ids.has(track_id)


func is_complete() -> bool:

	return track_ids.size() == GameConstants.TRACKS_PER_CUP


# ============================================================
# VALIDATION
# ============================================================

func is_valid() -> bool:

	if cup_id.strip_edges().is_empty():
		return false

	if display_name.strip_edges().is_empty():
		return false

	if track_ids.is_empty():
		return false

	if track_ids.size() > GameConstants.TRACKS_PER_CUP:
		return false

	if not is_development and not is_complete():
		return false

	var registered_ids: Array[String] = []

	for track_id in track_ids:

		if track_id.strip_edges().is_empty():
			return false

		if registered_ids.has(track_id):
			return false

		registered_ids.append(track_id)

	return true


func validate_tracks(
	track_catalog: TrackCatalog
) -> PackedStringArray:

	var errors: PackedStringArray = []

	if track_catalog == null:

		errors.append("Track catalog is missing.")

		return errors

	for track_id in track_ids:

		var track: TrackData = \
			track_catalog.get_track_by_id(track_id)

		if track == null:

			errors.append(
				"Unknown track ID: %s" % track_id
			)

			continue

		if not track.is_valid():

			errors.append(
				"Invalid track: %s" % track_id
			)

	return errors

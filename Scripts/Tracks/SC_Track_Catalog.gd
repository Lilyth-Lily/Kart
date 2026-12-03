
extends Resource
class_name TrackCatalog


# ============================================================
# CATALOG DATA
# ============================================================

@export var tracks: Array[TrackData] = []


# ============================================================
# TRACK LOOKUP
# ============================================================

func get_track_by_id(track_id: String) -> TrackData:

	for track in tracks:

		if track == null:
			continue

		if track.track_id == track_id:
			return track

	return null


func has_track(track_id: String) -> bool:

	return get_track_by_id(track_id) != null


# ============================================================
# TRACK LISTS
# ============================================================

func get_all_tracks() -> Array[TrackData]:

	var result: Array[TrackData] = []

	for track in tracks:

		if track == null:
			continue

		result.append(track)

	return result


func get_available_tracks() -> Array[TrackData]:

	var result: Array[TrackData] = []

	for track in tracks:

		if track == null:
			continue

		if not track.is_valid():
			continue

		if not track.is_available:
			continue

		result.append(track)

	return result


func get_compatible_tracks(
	racer_count: int
) -> Array[TrackData]:

	var result: Array[TrackData] = []

	for track in get_available_tracks():

		if track.supports_racer_count(racer_count):

			result.append(track)

	return result


# ============================================================
# CATALOG INFORMATION
# ============================================================

func get_track_count() -> int:

	return get_all_tracks().size()


func get_available_track_count() -> int:

	return get_available_tracks().size()


# ============================================================
# VALIDATION
# ============================================================

func validate_catalog() -> PackedStringArray:

	var errors: PackedStringArray = []

	var registered_ids: Array[String] = []

	for i in range(tracks.size()):

		var track: TrackData = tracks[i]

		if track == null:

			errors.append(
				"Empty track entry at index %d." % i
			)

			continue

		if not track.is_valid():

			errors.append(
				"Invalid track at index %d: %s"
				% [i, track.track_id]
			)

		if registered_ids.has(track.track_id):

			errors.append(
				"Duplicate track ID: %s"
				% track.track_id
			)

		else:

			registered_ids.append(track.track_id)

	return errors

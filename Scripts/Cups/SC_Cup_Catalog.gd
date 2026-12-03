
extends Resource
class_name CupCatalog


# ============================================================
# CATALOG DATA
# ============================================================

@export var track_catalog: TrackCatalog

@export var cups: Array[CupData] = []


# ============================================================
# CUP LOOKUP
# ============================================================

func get_cup_by_id(cup_id: String) -> CupData:

	for cup in cups:

		if cup == null:
			continue

		if cup.cup_id == cup_id:
			return cup

	return null


func has_cup(cup_id: String) -> bool:

	return get_cup_by_id(cup_id) != null


func get_cup_for_track(track_id: String) -> CupData:

	for cup in cups:

		if cup == null:
			continue

		if cup.contains_track(track_id):
			return cup

	return null


# ============================================================
# CUP LISTS
# ============================================================

func get_all_cups() -> Array[CupData]:

	var result: Array[CupData] = []

	for cup in cups:

		if cup == null:
			continue

		result.append(cup)

	return result


func get_available_cups(
	include_development: bool = false
) -> Array[CupData]:

	var result: Array[CupData] = []

	for cup in get_all_cups():

		if not cup.is_valid():
			continue

		if not cup.is_available:
			continue

		if cup.is_development and not include_development:
			continue

		if not cup.validate_tracks(track_catalog).is_empty():
			continue

		var tracks_available: bool = true

		for track_id in cup.track_ids:

			var track: TrackData = \
				track_catalog.get_track_by_id(track_id)

			if not track.is_available:

				tracks_available = false

				break

		if tracks_available:

			result.append(cup)

	return result


# ============================================================
# TRACK LOOKUP
# ============================================================

func get_tracks_for_cup(
	cup_id: String
) -> Array[TrackData]:

	var result: Array[TrackData] = []

	if track_catalog == null:
		return result

	var cup: CupData = get_cup_by_id(cup_id)

	if cup == null:
		return result

	for track_id in cup.track_ids:

		var track: TrackData = \
			track_catalog.get_track_by_id(track_id)

		if track != null:

			result.append(track)

	return result


# ============================================================
# CATALOG INFORMATION
# ============================================================

func get_cup_count() -> int:

	return get_all_cups().size()


func get_available_cup_count(
	include_development: bool = false
) -> int:

	return get_available_cups(include_development).size()


# ============================================================
# VALIDATION
# ============================================================

func validate_catalog() -> PackedStringArray:

	var errors: PackedStringArray = []

	if track_catalog == null:

		errors.append("Track catalog is missing.")

		return errors

	errors.append_array(
		track_catalog.validate_catalog()
	)

	var registered_cup_ids: Array[String] = []

	var track_ownership: Dictionary[String, String] = {}

	for i in range(cups.size()):

		var cup: CupData = cups[i]

		if cup == null:

			errors.append(
				"Empty cup entry at index %d." % i
			)

			continue

		if not cup.is_valid():

			errors.append(
				"Invalid cup: %s" % cup.cup_id
			)

		if registered_cup_ids.has(cup.cup_id):

			errors.append(
				"Duplicate cup ID: %s" % cup.cup_id
			)

		else:

			registered_cup_ids.append(cup.cup_id)

		for error in cup.validate_tracks(track_catalog):

			errors.append(
				"Cup %s: %s" % [cup.cup_id, error]
			)

		for track_id in cup.track_ids:

			if track_ownership.has(track_id):

				errors.append(
					"Track %s is already assigned to cup %s."
					% [
						track_id,
						track_ownership[track_id]
					]
				)

			else:

				track_ownership[track_id] = cup.cup_id

	for track in track_catalog.get_all_tracks():

		if not track_ownership.has(track.track_id):

			errors.append(
				"Track %s does not belong to any cup."
				% track.track_id
			)

	return errors

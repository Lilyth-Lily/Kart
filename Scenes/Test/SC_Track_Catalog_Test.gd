
extends Node


const TRACK_CATALOG: TrackCatalog = preload(
	"res://Data/Tracks/CAT_Tracks.tres"
)


func _ready() -> void:

	print("")
	print("========== TRACK CATALOG TEST ==========")

	var errors: PackedStringArray = \
		TRACK_CATALOG.validate_catalog()

	print("Catalog errors: ", errors.size())

	for error in errors:

		push_error(error)

	print(
		"Total tracks: ",
		TRACK_CATALOG.get_track_count()
	)

	print(
		"Available tracks: ",
		TRACK_CATALOG.get_available_track_count()
	)

	var track: TrackData = \
		TRACK_CATALOG.get_track_by_id("track_test_01")

	if track == null:

		push_error("Test track not found.")

		return

	print("Track ID: ", track.track_id)
	print("Track name: ", track.display_name)
	print("Track version: ", track.track_version)
	print("Track scene: ", track.track_scene.resource_path)
	print("Default laps: ", track.default_laps)
	print("Max racers: ", track.max_racers)
	print("Record key: ", track.get_record_key())

	print(
		"Compatible with 1 racer: ",
		TRACK_CATALOG.get_compatible_tracks(1).size()
	)

	print(
		"Compatible with 12 racers: ",
		TRACK_CATALOG.get_compatible_tracks(12).size()
	)

	print(
		"Unknown track found: ",
		TRACK_CATALOG.has_track("unknown_track")
	)

	print("========================================")
	print("")

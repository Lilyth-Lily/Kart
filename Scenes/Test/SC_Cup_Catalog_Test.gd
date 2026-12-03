
extends Node


const CUP_CATALOG: CupCatalog = preload(
	"res://Data/Cups/CAT_Cups.tres"
)


func _ready() -> void:

	print("========== CUP CATALOG TEST ==========")

	var errors: PackedStringArray = \
		CUP_CATALOG.validate_catalog()

	print("Catalog errors: ", errors.size())

	for error in errors:

		push_error(error)

	print("Total cups: ", CUP_CATALOG.get_cup_count())

	print(
		"Official available cups: ",
		CUP_CATALOG.get_available_cup_count()
	)

	print(
		"Available cups including development: ",
		CUP_CATALOG.get_available_cup_count(true)
	)

	var cup: CupData = \
		CUP_CATALOG.get_cup_by_id("cup_test_01")

	if cup == null:

		push_error("Test cup not found.")

		return

	print("Cup ID: ", cup.cup_id)
	print("Cup name: ", cup.display_name)
	print("Race count: ", cup.get_race_count())
	print("Cup complete: ", cup.is_complete())

	var owner_cup: CupData = \
		CUP_CATALOG.get_cup_for_track("track_test_01")

	if owner_cup != null:

		print("Track owner: ", owner_cup.cup_id)

	else:

		push_error("Track has no cup.")

	print(
		"Tracks in cup: ",
		CUP_CATALOG.get_tracks_for_cup(cup.cup_id).size()
	)

	print(
		"Unknown cup found: ",
		CUP_CATALOG.has_cup("unknown_cup")
	)

	print(
		"Unknown track has no cup: ",
		CUP_CATALOG.get_cup_for_track("unknown_track") == null
	)

	print("======================================")


extends Node


func _ready() -> void:

	GameSession.end_session()

	print("========== GAME SESSION TEST ==========")

	test_time_trial()
	test_grand_prix()
	test_versus()
	test_rules_isolation()
	test_session_reset()

	print("=======================================")


# ============================================================
# TIME TRIAL
# ============================================================

func test_time_trial() -> void:

	print("")
	print("========== TIME TRIAL ==========")

	print(
		"Session started: ",
		GameSession.start_session(
			GameTypes.GameMode.TIME_TRIAL
		)
	)

	print(
		"Ready before selection: ",
		GameSession.is_ready_for_race()
	)

	print(
		"Unknown track rejected: ",
		not GameSession.select_track("unknown_track")
	)

	print(
		"Track selected: ",
		GameSession.select_track("track_test_01")
	)

	print(
		"Current track: ",
		GameSession.get_current_track_id()
	)

	print(
		"Current race: ",
		GameSession.get_current_race_number()
	)

	print(
		"Race count: ",
		GameSession.get_race_count()
	)

	print(
		"Ready for race: ",
		GameSession.is_ready_for_race()
	)

	print(
		"Has next race: ",
		GameSession.has_next_race()
	)

	print(
		"Next race rejected: ",
		not GameSession.advance_to_next_race()
	)

	print(
		"Online Time Trial rejected: ",
		not GameSession.start_session(
			GameTypes.GameMode.TIME_TRIAL,
			GameTypes.SessionType.ONLINE_MULTIPLAYER
		)
	)

	print(
		"Previous session preserved: ",
		GameSession.is_ready_for_race()
	)

	GameSession.end_session()


# ============================================================
# GRAND PRIX
# ============================================================

func test_grand_prix() -> void:

	print("")
	print("========== GRAND PRIX ==========")

	print(
		"Session started: ",
		GameSession.start_session(
			GameTypes.GameMode.GRAND_PRIX
		)
	)

	print(
		"Racer count: ",
		GameSession.race_rules.racer_count
	)

	print(
		"Expected races: ",
		GameSession.race_rules.race_count
	)

	print(
		"Development cup rejected: ",
		not GameSession.select_cup("cup_test_01")
	)

	print(
		"Individual track rejected: ",
		not GameSession.select_track("track_test_01")
	)

	print(
		"Ready for race: ",
		GameSession.is_ready_for_race()
	)

	GameSession.end_session()


# ============================================================
# VERSUS
# ============================================================

func test_versus() -> void:

	print("")
	print("========== VERSUS ==========")

	print(
		"Session started: ",
		GameSession.start_session(
			GameTypes.GameMode.VERSUS
		)
	)

	GameSession.race_rules.race_count = 2

	var track_ids: Array[String] = [
		"track_test_01",
		"track_test_01"
	]

	print(
		"Tracks selected: ",
		GameSession.select_versus_tracks(track_ids)
	)

	print(
		"Race count: ",
		GameSession.get_race_count()
	)

	print(
		"Configuration ready: ",
		GameSession.is_ready_for_race()
	)

	print(
		"Has next race: ",
		GameSession.has_next_race()
	)

	print(
		"Advanced to next race: ",
		GameSession.advance_to_next_race()
	)

	print(
		"Current race: ",
		GameSession.get_current_race_number()
	)

	print(
		"Has next race: ",
		GameSession.has_next_race()
	)

	GameSession.end_session()


# ============================================================
# RULES ISOLATION
# ============================================================

func test_rules_isolation() -> void:

	print("")
	print("========== RULES ISOLATION ==========")

	GameSession.start_session(
		GameTypes.GameMode.VERSUS
	)

	GameSession.race_rules.racer_count = 6

	print(
		"Modified racer count: ",
		GameSession.race_rules.racer_count
	)

	GameSession.end_session()

	GameSession.start_session(
		GameTypes.GameMode.VERSUS
	)

	print(
		"Original racer count preserved: ",
		GameSession.race_rules.racer_count == 12
	)

	GameSession.end_session()


# ============================================================
# RESET
# ============================================================

func test_session_reset() -> void:

	print("")
	print("========== SESSION RESET ==========")

	GameSession.start_session(
		GameTypes.GameMode.TIME_TRIAL
	)

	GameSession.select_track("track_test_01")

	GameSession.end_session()

	print(
		"Session inactive: ",
		not GameSession.is_active
	)

	print(
		"Rules cleared: ",
		GameSession.race_rules == null
	)

	print(
		"Tracks cleared: ",
		GameSession.selected_track_ids.is_empty()
	)

	print(
		"Cup cleared: ",
		GameSession.selected_cup_id.is_empty()
	)

	print(
		"Race index reset: ",
		GameSession.current_race_index == 0
	)

	print(
		"Ready for race: ",
		GameSession.is_ready_for_race()
	)

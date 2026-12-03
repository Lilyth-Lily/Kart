
extends Node


# ============================================================
# SIGNALS
# ============================================================

signal session_started
signal session_changed
signal session_ended


# ============================================================
# CATALOGS
# ============================================================

const TRACK_CATALOG: TrackCatalog = preload(
	"res://Data/Tracks/CAT_Tracks.tres"
)

const CUP_CATALOG: CupCatalog = preload(
	"res://Data/Cups/CAT_Cups.tres"
)


# ============================================================
# DEFAULT RULES
# ============================================================

const TIME_TRIAL_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_TimeTrial.tres"
)

const GRAND_PRIX_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_GrandPrix.tres"
)

const VERSUS_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_Versus.tres"
)


# ============================================================
# SESSION DATA
# ============================================================

var is_active: bool = false

var game_mode: GameTypes.GameMode = \
	GameTypes.GameMode.TIME_TRIAL

var session_type: GameTypes.SessionType = \
	GameTypes.SessionType.SOLO

var race_rules: RaceRules = null

var selected_cup_id: String = ""

var selected_track_ids: Array[String] = []

var current_race_index: int = 0


# ============================================================
# SESSION CREATION
# ============================================================

func start_session(
	mode: GameTypes.GameMode,
	type: GameTypes.SessionType = GameTypes.SessionType.SOLO
) -> bool:

	var default_rules: RaceRules = \
		get_default_rules(mode)

	if default_rules == null:
		return false

	if not default_rules.is_valid():
		return false

	if not default_rules.supports_session_type(type):
		return false

	var new_rules: RaceRules = \
		default_rules.duplicate(true) as RaceRules

	if new_rules == null:
		return false

	if is_active:
		end_session()

	game_mode = mode
	session_type = type
	race_rules = new_rules

	selected_cup_id = ""
	selected_track_ids.clear()
	current_race_index = 0

	is_active = true

	session_started.emit()
	session_changed.emit()

	return true


func get_default_rules(
	mode: GameTypes.GameMode
) -> RaceRules:

	match mode:

		GameTypes.GameMode.TIME_TRIAL:
			return TIME_TRIAL_RULES

		GameTypes.GameMode.GRAND_PRIX:
			return GRAND_PRIX_RULES

		GameTypes.GameMode.VERSUS:
			return VERSUS_RULES

	return null


# ============================================================
# TRACK SELECTION
# ============================================================

func select_track(track_id: String) -> bool:

	if not is_active:
		return false

	if game_mode != GameTypes.GameMode.TIME_TRIAL:
		return false

	var track: TrackData = \
		TRACK_CATALOG.get_track_by_id(track_id)

	if track == null:
		return false

	if not track.is_valid():
		return false

	if not track.is_available:
		return false

	selected_cup_id = ""
	selected_track_ids.clear()
	selected_track_ids.append(track_id)

	current_race_index = 0

	session_changed.emit()

	return true


# ============================================================
# CUP SELECTION
# ============================================================

func select_cup(cup_id: String) -> bool:

	if not is_active:
		return false

	if game_mode != GameTypes.GameMode.GRAND_PRIX:
		return false

	var cup: CupData = \
		CUP_CATALOG.get_cup_by_id(cup_id)

	if cup == null:
		return false

	if not CUP_CATALOG.get_available_cups().has(cup):
		return false

	if not cup.is_complete():
		return false

	selected_cup_id = cup_id

	selected_track_ids.clear()
	selected_track_ids.append_array(cup.track_ids)

	current_race_index = 0

	session_changed.emit()

	return true


# ============================================================
# VERSUS TRACK SELECTION
# ============================================================

func select_versus_tracks(
	track_ids: Array[String]
) -> bool:

	if not is_active:
		return false

	if game_mode != GameTypes.GameMode.VERSUS:
		return false

	if race_rules == null:
		return false

	if track_ids.size() != race_rules.race_count:
		return false

	for track_id in track_ids:

		var track: TrackData = \
			TRACK_CATALOG.get_track_by_id(track_id)

		if track == null:
			return false

		if not track.is_valid():
			return false

		if not track.is_available:
			return false

	var new_track_ids: Array[String] = []

	new_track_ids.append_array(track_ids)

	selected_cup_id = ""
	selected_track_ids = new_track_ids

	current_race_index = 0

	session_changed.emit()

	return true


# ============================================================
# CURRENT RACE
# ============================================================

func get_current_track_id() -> String:

	if not is_active:
		return ""

	if current_race_index < 0:
		return ""

	if current_race_index >= selected_track_ids.size():
		return ""

	return selected_track_ids[current_race_index]


func get_current_track() -> TrackData:

	return TRACK_CATALOG.get_track_by_id(
		get_current_track_id()
	)


func get_current_race_number() -> int:

	if get_current_track_id().is_empty():
		return 0

	return current_race_index + 1


func get_race_count() -> int:

	return selected_track_ids.size()


func has_next_race() -> bool:

	if not is_active:
		return false

	return current_race_index + 1 < \
		selected_track_ids.size()


func advance_to_next_race() -> bool:

	if not has_next_race():
		return false

	current_race_index += 1

	session_changed.emit()

	return true


# ============================================================
# SESSION VALIDATION
# ============================================================

func is_ready_for_race() -> bool:

	if not is_active:
		return false

	if race_rules == null:
		return false

	if not race_rules.is_valid():
		return false

	if race_rules.game_mode != game_mode:
		return false

	if not race_rules.supports_session_type(session_type):
		return false

	if selected_track_ids.size() != race_rules.race_count:
		return false

	if game_mode == GameTypes.GameMode.GRAND_PRIX:

		var cup: CupData = \
			CUP_CATALOG.get_cup_by_id(selected_cup_id)

		if cup == null:
			return false

		if not CUP_CATALOG.get_available_cups().has(cup):
			return false

		if selected_track_ids != cup.track_ids:
			return false

	for track_id in selected_track_ids:

		var track: TrackData = \
			TRACK_CATALOG.get_track_by_id(track_id)

		if track == null:
			return false

		if not track.is_valid():
			return false

		if not track.is_available:
			return false

	return get_current_track() != null


# ============================================================
# SESSION RESET
# ============================================================

func end_session() -> void:

	var was_active: bool = is_active

	is_active = false

	game_mode = GameTypes.GameMode.TIME_TRIAL
	session_type = GameTypes.SessionType.SOLO

	race_rules = null

	selected_cup_id = ""
	selected_track_ids.clear()

	current_race_index = 0

	if was_active:

		session_ended.emit()
		session_changed.emit()


extends Resource
class_name RaceRules


# ============================================================
# IDENTITY
# ============================================================

@export_group("Identity")

@export var rules_id: String = ""

@export var display_name: String = ""

@export var game_mode: GameTypes.GameMode = \
	GameTypes.GameMode.TIME_TRIAL


# ============================================================
# PARTICIPANTS
# ============================================================

@export_group("Participants")

@export_range(1, 12, 1)
var racer_count: int = 1

@export var allow_ai: bool = false

@export var allow_local_multiplayer: bool = false

@export var allow_online_multiplayer: bool = false


# ============================================================
# RACE CONFIGURATION
# ============================================================

@export_group("Race Configuration")

@export_range(1, 99, 1)
var race_count: int = 1

@export_range(0.0, 10.0, 0.5)
var countdown_duration: float = 3.0

@export var enable_items: bool = false

@export var enable_ranking: bool = false

@export var allow_restart: bool = false


# ============================================================
# CHAMPIONSHIP
# ============================================================

@export_group("Championship")

@export var enable_championship_points: bool = false

@export var points_table: Array[int] = [
	15,
	12,
	10,
	9,
	8,
	7,
	6,
	5,
	4,
	3,
	2,
	1
]


# ============================================================
# RECORDS
# ============================================================

@export_group("Records")

@export var enable_personal_records: bool = false

@export var enable_ghosts: bool = false


# ============================================================
# POINTS
# ============================================================

func get_points_for_position(position: int) -> int:

	if not enable_championship_points:
		return 0

	if position < 1:
		return 0

	if position > racer_count:
		return 0

	if position > points_table.size():
		return 0

	return points_table[position - 1]


# ============================================================
# SESSION COMPATIBILITY
# ============================================================

func supports_session_type(
	session_type: GameTypes.SessionType
) -> bool:

	match session_type:

		GameTypes.SessionType.SOLO:
			return true

		GameTypes.SessionType.LOCAL_MULTIPLAYER:
			return allow_local_multiplayer

		GameTypes.SessionType.ONLINE_MULTIPLAYER:
			return allow_online_multiplayer

	return false


# ============================================================
# VALIDATION
# ============================================================

func validate_rules() -> PackedStringArray:

	var errors: PackedStringArray = []

	if rules_id.strip_edges().is_empty():

		errors.append("Rules ID is missing.")

	if display_name.strip_edges().is_empty():

		errors.append("Display name is missing.")

	if racer_count < 1:

		errors.append("Invalid racer count.")

	if racer_count > GameConstants.MAX_RACERS:

		errors.append("Maximum racer count exceeded.")

	if race_count < 1:

		errors.append("Invalid race count.")

	if countdown_duration < 0.0:

		errors.append("Invalid countdown duration.")

	if enable_championship_points:

		if not enable_ranking:

			errors.append(
				"Championship points require ranking."
			)

		if points_table.size() < racer_count:

			errors.append(
				"Points table is incomplete."
			)

		for points in points_table:

			if points < 0:

				errors.append(
					"Negative championship points."
				)

				break

	match game_mode:

		GameTypes.GameMode.TIME_TRIAL:

			if racer_count != 1:

				errors.append(
					"Time Trial requires one racer."
				)

			if race_count != 1:

				errors.append(
					"Time Trial requires one race."
				)

			if allow_ai:

				errors.append(
					"Time Trial cannot use AI."
				)

			if enable_items:

				errors.append(
					"Time Trial cannot use items."
				)

			if enable_ranking:

				errors.append(
					"Time Trial cannot use race ranking."
				)

			if enable_championship_points:

				errors.append(
					"Time Trial cannot award points."
				)

			if allow_local_multiplayer \
			or allow_online_multiplayer:

				errors.append(
					"Time Trial must be solo."
				)

		GameTypes.GameMode.GRAND_PRIX:

			if racer_count != GameConstants.MAX_RACERS:

				errors.append(
					"Grand Prix requires a full grid."
				)

			if race_count != GameConstants.TRACKS_PER_CUP:

				errors.append(
					"Invalid Grand Prix race count."
				)

			if not enable_ranking:

				errors.append(
					"Grand Prix requires ranking."
				)

			if not enable_championship_points:

				errors.append(
					"Grand Prix requires points."
				)

		GameTypes.GameMode.VERSUS:

			if racer_count < 2:

				errors.append(
					"Versus requires at least two racers."
				)

	return errors


func is_valid() -> bool:

	return validate_rules().is_empty()

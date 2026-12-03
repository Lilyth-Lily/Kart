
extends RefCounted
class_name SaveValidator


# ============================================================
# CONSTANTS
# ============================================================

const MAX_SAFE_INTEGER: float = 9007199254740991.0

const RESULT_STRING_FIELDS: Array[String] = [
	"result_id",
	"session_id",
	"track_id",
	"participant_id"
]

const RESULT_INTEGER_FIELDS: Array[String] = [
	"track_version",
	"game_mode",
	"timestamp",
	"completed_laps",
	"expected_laps",
	"finish_position"
]

const RESULT_TIME_FIELDS: Array[String] = [
	"total_time",
	"best_lap_time"
]


# ============================================================
# VALIDATION STATE
# ============================================================

var last_error: String = ""


# ============================================================
# PLAYER RECORDS VALIDATION
# ============================================================

func validate_player_records(data: Dictionary) -> bool:

	last_error = ""

	if not _is_json_value(data):

		return _fail(
			"Save contains unsupported JSON values."
		)

	if not _is_integer(data.get("data_version")):

		return _fail(
			"Invalid player records data version."
		)

	if int(data["data_version"]) != PlayerRecords.DATA_VERSION:

		return _fail(
			"Incompatible player records data version."
		)

	var tracks_value: Variant = data.get("tracks")

	if not tracks_value is Dictionary:

		return _fail(
			"Tracks must be a Dictionary."
		)

	var tracks: Dictionary = tracks_value

	# A result may appear in both leaderboards,
	# but its content must remain identical.

	var known_results: Dictionary = {}

	for key: Variant in tracks.keys():

		if not _is_non_empty_string(key):

			return _fail(
				"Invalid track record key."
			)

		var record_key: String = key

		var track_value: Variant = tracks[record_key]

		if not track_value is Dictionary:

			return _fail(
				"Invalid track data: " + record_key
			)

		var track_data: Dictionary = track_value

		var races_value: Variant = track_data.get(
			PlayerRecords.RACE_RECORDS
		)

		var laps_value: Variant = track_data.get(
			PlayerRecords.LAP_RECORDS
		)

		if not races_value is Array:

			return _fail(
				"Race records must be an Array: "
				+ record_key
			)

		if not laps_value is Array:

			return _fail(
				"Lap records must be an Array: "
				+ record_key
			)

		var race_records: Array = races_value
		var lap_records: Array = laps_value

		if not _validate_leaderboard(
			race_records,
			record_key,
			false,
			known_results
		):
			return false

		if not _validate_leaderboard(
			lap_records,
			record_key,
			true,
			known_results
		):
			return false

	# Perform the existing business validation
	# using an independent PlayerRecords instance.

	var temporary_records: PlayerRecords = (
		PlayerRecords.new()
	)

	if not temporary_records.load_from_dictionary(data):

		return _fail(
			"PlayerRecords reconstruction failed."
		)

	return true


# ============================================================
# LEADERBOARD VALIDATION
# ============================================================

func _validate_leaderboard(
	records: Array,
	record_key: String,
	use_lap_time: bool,
	known_results: Dictionary
) -> bool:

	var category: String = (
		PlayerRecords.LAP_RECORDS
		if use_lap_time
		else PlayerRecords.RACE_RECORDS
	)

	var context: String = (
		record_key + "/" + category
	)

	if records.size() > GameConstants.MAX_RECORDS_PER_TRACK:

		return _fail(
			"Too many leaderboard entries: "
			+ context
		)

	var session_ids: Dictionary = {}
	var result_ids: Dictionary = {}

	var previous_result: RaceResult = null

	for index: int in range(records.size()):

		var entry: Variant = records[index]

		var entry_context: String = (
			context + "/" + str(index)
		)

		if not entry is Dictionary:

			return _fail(
				"Invalid result structure: "
				+ entry_context
			)

		var result_data: Dictionary = entry

		if not _validate_result_data(result_data):

			last_error = (
				entry_context + ": " + last_error
			)

			return false

		var result: RaceResult = (
			RaceResult.from_dictionary(result_data)
		)

		if result == null:

			return _fail(
				"RaceResult reconstruction failed: "
				+ entry_context
			)

		if result.game_mode != GameTypes.GameMode.TIME_TRIAL:

			return _fail(
				"Non-Time-Trial result in leaderboard: "
				+ entry_context
			)

		if result.get_record_key() != record_key:

			return _fail(
				"Track record key mismatch: "
				+ entry_context
			)

		if session_ids.has(result.session_id):

			return _fail(
				"Duplicate session ID: "
				+ entry_context
			)

		if result_ids.has(result.result_id):

			return _fail(
				"Duplicate result ID: "
				+ entry_context
			)

		session_ids[result.session_id] = true
		result_ids[result.result_id] = true

		# Compare the same result across leaderboards.

		var fingerprint: String = JSON.stringify(
			result_data,
			"",
			true,
			true
		)

		if known_results.has(result.result_id):

			if known_results[result.result_id] != fingerprint:

				return _fail(
					"Conflicting result data: "
					+ entry_context
				)

		else:

			known_results[result.result_id] = fingerprint

		# Ensure the saved leaderboard is already sorted.

		if previous_result != null:

			if _comes_before(
				result,
				previous_result,
				use_lap_time
			):

				return _fail(
					"Incorrect leaderboard order: "
					+ entry_context
				)

		previous_result = result

	return true


# ============================================================
# PUBLIC RACE RESULT VALIDATION
# ============================================================

func validate_race_result(data: Dictionary) -> bool:

	last_error = ""

	if not _is_json_value(data):

		return _fail(
			"Race result contains unsupported JSON values."
		)

	if not _validate_result_data(data):
		return false

	var result: RaceResult = (
		RaceResult.from_dictionary(data)
	)

	if result == null:

		return _fail(
			"RaceResult reconstruction failed."
		)

	return true


# ============================================================
# STRICT RESULT STRUCTURE
# ============================================================

func _validate_result_data(data: Dictionary) -> bool:

	for field: String in RESULT_STRING_FIELDS:

		if not _is_non_empty_string(data.get(field)):

			return _fail(
				"Invalid string field: " + field
			)

	for field: String in RESULT_INTEGER_FIELDS:

		if not _is_integer(data.get(field)):

			return _fail(
				"Invalid integer field: " + field
			)

	for field: String in RESULT_TIME_FIELDS:

		if not _is_positive_number(data.get(field)):

			return _fail(
				"Invalid time field: " + field
			)

	if int(data["track_version"]) <= 0:

		return _fail(
			"Track version must be positive."
		)

	if int(data["timestamp"]) <= 0:

		return _fail(
			"Timestamp must be positive."
		)

	var mode: int = int(data["game_mode"])

	if not mode in [
		GameTypes.GameMode.TIME_TRIAL,
		GameTypes.GameMode.GRAND_PRIX,
		GameTypes.GameMode.VERSUS
	]:

		return _fail(
			"Unknown game mode."
		)

	var completed_laps: int = int(
		data["completed_laps"]
	)

	var expected_laps: int = int(
		data["expected_laps"]
	)

	if expected_laps <= 0:

		return _fail(
			"Expected lap count must be positive."
		)

	if completed_laps != expected_laps:

		return _fail(
			"Completed lap count mismatch."
		)

	var completed_value: Variant = data.get(
		"is_completed"
	)

	if not completed_value is bool:

		return _fail(
			"Completion flag must be a Boolean."
		)

	if not bool(completed_value):

		return _fail(
			"Race result is incomplete."
		)

	var build_value: Variant = data.get(
		"vehicle_build"
	)

	if not build_value is Dictionary:

		return _fail(
			"Vehicle build must be a Dictionary."
		)

	var lap_values: Variant = data.get(
		"lap_times"
	)

	if not lap_values is Array:

		return _fail(
			"Lap times must be an Array."
		)

	var laps: Array = lap_values

	if laps.size() != completed_laps:

		return _fail(
			"Lap history size mismatch."
		)

	var calculated_total: float = 0.0
	var calculated_best: float = INF

	for lap: Variant in laps:

		if not _is_positive_number(lap):

			return _fail(
				"Invalid lap time."
			)

		var lap_time: float = float(lap)

		calculated_total += lap_time

		calculated_best = minf(
			calculated_best,
			lap_time
		)

	if not is_finite(calculated_total):

		return _fail(
			"Accumulated lap time is not finite."
		)

	if not is_equal_approx(
		float(data["best_lap_time"]),
		calculated_best
	):

		return _fail(
			"Best lap does not match lap history."
		)

	if absf(
		float(data["total_time"]) - calculated_total
	) > 0.01:

		return _fail(
			"Total time does not match lap history."
		)

	var finish_position: int = int(
		data["finish_position"]
	)

	if mode == GameTypes.GameMode.TIME_TRIAL:

		if finish_position != 0:

			return _fail(
				"Time Trial cannot have a finish position."
			)

	else:

		if (
			finish_position < 1
			or finish_position > GameConstants.MAX_RACERS
		):

			return _fail(
				"Invalid finish position."
			)

	return true


# ============================================================
# LEADERBOARD SORTING RULES
# ============================================================

func _comes_before(
	a: RaceResult,
	b: RaceResult,
	use_lap_time: bool
) -> bool:

	var time_a: float = (
		a.best_lap_time
		if use_lap_time
		else a.total_time
	)

	var time_b: float = (
		b.best_lap_time
		if use_lap_time
		else b.total_time
	)

	if time_a != time_b:
		return time_a < time_b

	if a.timestamp != b.timestamp:
		return a.timestamp < b.timestamp

	return a.result_id < b.result_id


# ============================================================
# TYPE VALIDATION
# ============================================================

func _is_non_empty_string(value: Variant) -> bool:

	if not value is String:
		return false

	var text: String = value

	return not text.strip_edges().is_empty()


func _is_integer(value: Variant) -> bool:

	if not (value is int or value is float):
		return false

	var number: float = float(value)

	if not is_finite(number):
		return false

	if absf(number) > MAX_SAFE_INTEGER:
		return false

	return number == floorf(number)


func _is_positive_number(value: Variant) -> bool:

	if not (value is int or value is float):
		return false

	var number: float = float(value)

	return (
		is_finite(number)
		and number > 0.0
	)


func _is_json_value(
	value: Variant,
	depth: int = 0
) -> bool:

	if depth > 64:
		return false

	match typeof(value):

		TYPE_NIL, TYPE_BOOL, TYPE_STRING:

			return true

		TYPE_INT:

			return _is_integer(value)

		TYPE_FLOAT:

			return is_finite(float(value))

		TYPE_ARRAY:

			for item: Variant in value:

				if not _is_json_value(
					item,
					depth + 1
				):
					return false

			return true

		TYPE_DICTIONARY:

			for key: Variant in value.keys():

				if not key is String:
					return false

				if not _is_json_value(
					value[key],
					depth + 1
				):
					return false

			return true

		_:

			return false


# ============================================================
# ERROR MANAGEMENT
# ============================================================

func _fail(message: String) -> bool:

	last_error = message

	return false

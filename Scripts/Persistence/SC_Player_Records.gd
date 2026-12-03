
extends RefCounted
class_name PlayerRecords


# ============================================================
# SIGNALS
# ============================================================

signal records_changed(record_key: String)
signal records_reset


# ============================================================
# CONSTANTS
# ============================================================

const MAX_RECORDS: int = GameConstants.MAX_RECORDS_PER_TRACK
const DATA_VERSION: int = 1

const RACE_RECORDS: String = "race_records"
const LAP_RECORDS: String = "lap_records"


# ============================================================
# STORAGE
# ============================================================

var _track_records: Dictionary = {}


# ============================================================
# RESULT REGISTRATION
# ============================================================

func register_result(result: RaceResult) -> bool:

	if result == null:
		return false

	if not result.is_valid():
		return false

	if result.game_mode != GameTypes.GameMode.TIME_TRIAL:
		return false

	# Store an independent copy of the result.

	var stored_result: RaceResult = (
		RaceResult.from_dictionary(
			result.to_dictionary()
		)
	)

	if stored_result == null:
		return false

	var record_key: String = stored_result.get_record_key()

	_ensure_track_exists(record_key)

	var track_data: Dictionary = _track_records[record_key]

	var race_records: Array = track_data[RACE_RECORDS]
	var lap_records: Array = track_data[LAP_RECORDS]

	var race_changed: bool = _insert_record(
		race_records,
		stored_result,
		false
	)

	var lap_changed: bool = _insert_record(
		lap_records,
		stored_result,
		true
	)

	if race_changed or lap_changed:

		records_changed.emit(record_key)

		return true

	return false


# ============================================================
# TRACK STORAGE
# ============================================================

func _ensure_track_exists(record_key: String) -> void:

	if _track_records.has(record_key):
		return

	_track_records[record_key] = {
		RACE_RECORDS: [],
		LAP_RECORDS: []
	}


# ============================================================
# RECORD INSERTION
# ============================================================

func _insert_record(
	records: Array,
	result: RaceResult,
	use_lap_time: bool
) -> bool:

	var new_time: float = _get_result_time(
		result,
		use_lap_time
	)

	# --------------------------------------------------------
	# FIND AN EXISTING RESULT FROM THE SAME SESSION
	# --------------------------------------------------------

	for index: int in range(records.size()):

		var existing: RaceResult = records[index]

		if existing.session_id != result.session_id:
			continue

		var existing_time: float = _get_result_time(
			existing,
			use_lap_time
		)

		# Keep the existing result if the new one
		# is slower or equal.

		if new_time >= existing_time:
			return false

		# Replace the previous session record.

		records[index] = result

		_sort_records(records, use_lap_time)

		return true

	# --------------------------------------------------------
	# NEW SESSION
	# --------------------------------------------------------

	if records.size() >= MAX_RECORDS:

		var worst_result: RaceResult = records.back()

		if not _comes_before(
			result,
			worst_result,
			use_lap_time
		):
			return false

	records.append(result)

	_sort_records(records, use_lap_time)

	while records.size() > MAX_RECORDS:

		records.pop_back()

	return true


# ============================================================
# SORTING
# ============================================================

func _get_result_time(
	result: RaceResult,
	use_lap_time: bool
) -> float:

	if use_lap_time:
		return result.best_lap_time

	return result.total_time


func _comes_before(
	a: RaceResult,
	b: RaceResult,
	use_lap_time: bool
) -> bool:

	var time_a: float = _get_result_time(
		a,
		use_lap_time
	)

	var time_b: float = _get_result_time(
		b,
		use_lap_time
	)

	if time_a != time_b:
		return time_a < time_b

	if a.timestamp != b.timestamp:
		return a.timestamp < b.timestamp

	return a.result_id < b.result_id


func _sort_records(
	records: Array,
	use_lap_time: bool
) -> void:

	records.sort_custom(
		func(a: RaceResult, b: RaceResult) -> bool:
			return _comes_before(
				a,
				b,
				use_lap_time
			)
	)


# ============================================================
# RECORD ACCESS
# ============================================================

func get_race_records(
	record_key: String
) -> Array[RaceResult]:

	return _get_records_copy(
		record_key,
		RACE_RECORDS
	)


func get_lap_records(
	record_key: String
) -> Array[RaceResult]:

	return _get_records_copy(
		record_key,
		LAP_RECORDS
	)


func _get_records_copy(
	record_key: String,
	category: String
) -> Array[RaceResult]:

	var output: Array[RaceResult] = []

	if not _track_records.has(record_key):
		return output

	var track_data: Dictionary = _track_records[record_key]

	var records: Array = track_data[category]

	for result: RaceResult in records:

		var result_copy: RaceResult = (
			RaceResult.from_dictionary(
				result.to_dictionary()
			)
		)

		if result_copy != null:

			output.append(result_copy)

	return output


# ============================================================
# PERSONAL BESTS
# ============================================================

func get_best_race_result(
	record_key: String
) -> RaceResult:

	var records: Array[RaceResult] = (
		get_race_records(record_key)
	)

	if records.is_empty():
		return null

	return records[0]


func get_best_lap_result(
	record_key: String
) -> RaceResult:

	var records: Array[RaceResult] = (
		get_lap_records(record_key)
	)

	if records.is_empty():
		return null

	return records[0]


func get_best_race_time(record_key: String) -> float:

	var result: RaceResult = (
		get_best_race_result(record_key)
	)

	if result == null:
		return -1.0

	return result.total_time


func get_best_lap_time(record_key: String) -> float:

	var result: RaceResult = (
		get_best_lap_result(record_key)
	)

	if result == null:
		return -1.0

	return result.best_lap_time


# ============================================================
# RECORD INFORMATION
# ============================================================

func get_race_record_count(record_key: String) -> int:

	return get_race_records(record_key).size()


func get_lap_record_count(record_key: String) -> int:

	return get_lap_records(record_key).size()


func has_track_records(record_key: String) -> bool:

	return (
		get_race_record_count(record_key) > 0
		or get_lap_record_count(record_key) > 0
	)


func get_record_keys() -> Array[String]:

	var keys: Array[String] = []

	for key: Variant in _track_records.keys():

		keys.append(str(key))

	keys.sort()

	return keys


func get_tracked_circuit_count() -> int:

	return _track_records.size()


# ============================================================
# RESET
# ============================================================

func reset_track_records(record_key: String) -> bool:

	if not _track_records.has(record_key):
		return false

	_track_records.erase(record_key)

	records_changed.emit(record_key)

	return true


func reset_all_records() -> void:

	_track_records.clear()

	records_reset.emit()


# ============================================================
# SERIALIZATION
# ============================================================

func to_dictionary() -> Dictionary:

	var serialized_tracks: Dictionary = {}

	for record_key: String in get_record_keys():

		var race_records: Array = []
		var lap_records: Array = []

		for result: RaceResult in get_race_records(record_key):

			race_records.append(
				result.to_dictionary()
			)

		for result: RaceResult in get_lap_records(record_key):

			lap_records.append(
				result.to_dictionary()
			)

		serialized_tracks[record_key] = {
			RACE_RECORDS: race_records,
			LAP_RECORDS: lap_records
		}

	return {
		"data_version": DATA_VERSION,
		"tracks": serialized_tracks
	}


# ============================================================
# DESERIALIZATION
# ============================================================

func load_from_dictionary(data: Dictionary) -> bool:

	var version: Variant = data.get(
		"data_version",
		-1
	)

	if not (version is int or version is float):
		return false

	if version != DATA_VERSION:
		return false

	var saved_tracks: Variant = data.get(
		"tracks",
		null
	)

	if not saved_tracks is Dictionary:
		return false

	# Build temporary storage first.
	# Existing records are preserved if loading fails.

	var restored_records: Dictionary = {}

	for key: Variant in saved_tracks.keys():

		if not key is String:
			return false

		var record_key: String = key

		if record_key.strip_edges().is_empty():
			return false

		var saved_track: Variant = saved_tracks[key]

		if not saved_track is Dictionary:
			return false

		var saved_races: Variant = saved_track.get(
			RACE_RECORDS,
			null
		)

		var saved_laps: Variant = saved_track.get(
			LAP_RECORDS,
			null
		)

		if not saved_races is Array:
			return false

		if not saved_laps is Array:
			return false

		var restored_races: Array = []
		var restored_laps: Array = []

		if not _restore_category(
			saved_races,
			restored_races,
			record_key,
			false
		):
			return false

		if not _restore_category(
			saved_laps,
			restored_laps,
			record_key,
			true
		):
			return false

		if restored_races.is_empty() and restored_laps.is_empty():
			continue

		restored_records[record_key] = {
			RACE_RECORDS: restored_races,
			LAP_RECORDS: restored_laps
		}

	# Commit only after successful validation.

	_track_records = restored_records

	records_reset.emit()

	for record_key: String in get_record_keys():

		records_changed.emit(record_key)

	return true


func _restore_category(
	saved_records: Array,
	output: Array,
	record_key: String,
	use_lap_time: bool
) -> bool:

	for saved_result: Variant in saved_records:

		if not saved_result is Dictionary:
			return false

		var result: RaceResult = (
			RaceResult.from_dictionary(saved_result)
		)

		if result == null:
			return false

		if result.game_mode != GameTypes.GameMode.TIME_TRIAL:
			return false

		if result.get_record_key() != record_key:
			return false

		_insert_record(
			output,
			result,
			use_lap_time
		)

	return true


extends Node


# ============================================================
# SIGNALS
# ============================================================

signal records_changed(record_key: String)

signal records_reset

signal player_data_changed


# ============================================================
# PLAYER DATA
# ============================================================

var records: PlayerRecords = PlayerRecords.new()

var debug_output_enabled: bool = true


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	records.records_changed.connect(
		_on_records_changed
	)

	records.records_reset.connect(
		_on_records_reset
	)

	TimeTrialSession.race_result_registered.connect(
		_on_race_result_registered
	)

	if debug_output_enabled:

		print("[PlayerData] Initialized")


# ============================================================
# RESULT REGISTRATION
# ============================================================

func register_race_result(result: RaceResult) -> bool:

	if result == null:
		return false

	if not result.is_valid():
		return false

	if result.game_mode != GameTypes.GameMode.TIME_TRIAL:
		return false

	var changed: bool = records.register_result(result)

	if debug_output_enabled:

		print("")
		print("========== PLAYER RECORDS ==========")

		print("Track: ", result.get_record_key())
		print("Session ID: ", result.session_id)
		print("Result ID: ", result.result_id)
		print("Records updated: ", changed)

		print_track_records(
			result.get_record_key()
		)

		print("====================================")

	return changed


func _on_race_result_registered(
	result: RaceResult
) -> void:

	register_race_result(result)


# ============================================================
# RECORD ACCESS
# ============================================================

func get_race_records(
	record_key: String
) -> Array[RaceResult]:

	return records.get_race_records(record_key)


func get_lap_records(
	record_key: String
) -> Array[RaceResult]:

	return records.get_lap_records(record_key)


func get_best_race_result(
	record_key: String
) -> RaceResult:

	return records.get_best_race_result(record_key)


func get_best_lap_result(
	record_key: String
) -> RaceResult:

	return records.get_best_lap_result(record_key)


func get_best_race_time(
	record_key: String
) -> float:

	return records.get_best_race_time(record_key)


func get_best_lap_time(
	record_key: String
) -> float:

	return records.get_best_lap_time(record_key)


func get_race_record_count(
	record_key: String
) -> int:

	return records.get_race_record_count(record_key)


func get_lap_record_count(
	record_key: String
) -> int:

	return records.get_lap_record_count(record_key)


func has_track_records(
	record_key: String
) -> bool:

	return records.has_track_records(record_key)


func get_record_keys() -> Array[String]:

	return records.get_record_keys()


# ============================================================
# RESET
# ============================================================

func reset_track_records(
	record_key: String
) -> bool:

	return records.reset_track_records(record_key)


func reset_all_records() -> void:

	records.reset_all_records()


# ============================================================
# SERIALIZATION
# ============================================================

func export_records() -> Dictionary:

	return records.to_dictionary()


func import_records(data: Dictionary) -> bool:

	return records.load_from_dictionary(data)


# ============================================================
# SIGNAL FORWARDING
# ============================================================

func _on_records_changed(
	record_key: String
) -> void:

	records_changed.emit(record_key)

	player_data_changed.emit()


func _on_records_reset() -> void:

	records_reset.emit()

	player_data_changed.emit()


# ============================================================
# DEBUG OUTPUT
# ============================================================

func print_track_records(
	record_key: String
) -> void:

	var race_results: Array[RaceResult] = (
		get_race_records(record_key)
	)

	var lap_results: Array[RaceResult] = (
		get_lap_records(record_key)
	)

	print("")
	print("---------- TOP 10 RACES ----------")

	for index: int in range(race_results.size()):

		var result: RaceResult = race_results[index]

		print(
			"%02d. %s | Session: %s" % [
				index + 1,
				format_time(result.total_time),
				result.session_id
			]
		)

	if race_results.is_empty():

		print("No race records")

	print("")
	print("---------- TOP 10 LAPS -----------")

	for index: int in range(lap_results.size()):

		var result: RaceResult = lap_results[index]

		print(
			"%02d. %s | Session: %s" % [
				index + 1,
				format_time(result.best_lap_time),
				result.session_id
			]
		)

	if lap_results.is_empty():

		print("No lap records")

	print("")
	print("Race record count: ", race_results.size())
	print("Lap record count: ", lap_results.size())


func print_all_records() -> void:

	print("")
	print("========== ALL PLAYER RECORDS ==========")

	for record_key: String in get_record_keys():

		print("")
		print("Track: ", record_key)

		print_track_records(record_key)

	print("========================================")


# ============================================================
# TIME FORMATTING
# ============================================================

func format_time(time_seconds: float) -> String:

	if not is_finite(time_seconds):
		return "--:--.---"

	if time_seconds < 0.0:
		return "--:--.---"

	var total_ms: int = roundi(
		time_seconds * 1000.0
	)

	@warning_ignore("integer_division")
	var minutes: int = total_ms / 60000

	@warning_ignore("integer_division")
	var seconds: int = (total_ms % 60000) / 1000

	var milliseconds: int = total_ms % 1000

	return "%02d:%02d.%03d" % [
		minutes,
		seconds,
		milliseconds
	]

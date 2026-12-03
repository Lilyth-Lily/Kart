
extends RefCounted
class_name RaceResult


# ==================================================
# IDENTIFICATION
# ==================================================

var result_id: String = ""
var session_id: String = ""

var track_id: String = ""
var track_version: int = 1

var game_mode: GameTypes.GameMode = GameTypes.GameMode.TIME_TRIAL
var participant_id: String = ""

var timestamp: int = 0


# ==================================================
# VEHICLE BUILD
# ==================================================

var vehicle_build: Dictionary = {}


# ==================================================
# RACE PERFORMANCE
# ==================================================

var total_time: float = -1.0
var best_lap_time: float = -1.0

var lap_times: Array[float] = []

var completed_laps: int = 0
var expected_laps: int = 0

var finish_position: int = 0
var is_completed: bool = false


# ==================================================
# INITIALIZATION
# ==================================================

func _init() -> void:
	result_id = generate_unique_id()
	timestamp = int(Time.get_unix_time_from_system())


static func generate_unique_id() -> String:
	var crypto: Crypto = Crypto.new()
	return crypto.generate_random_bytes(16).hex_encode()


# ==================================================
# VEHICLE BUILD
# ==================================================

func set_vehicle_build(build_data: Dictionary) -> void:
	vehicle_build = build_data.duplicate(true)


func get_vehicle_build() -> Dictionary:
	return vehicle_build.duplicate(true)


# ==================================================
# LAP MANAGEMENT
# ==================================================

func add_lap_time(lap_time: float) -> bool:
	if is_completed:
		return false

	if not is_finite(lap_time) or lap_time <= 0.0:
		return false

	if expected_laps > 0:
		if lap_times.size() >= expected_laps:
			return false

	lap_times.append(lap_time)
	completed_laps = lap_times.size()

	if best_lap_time < 0.0:
		best_lap_time = lap_time
	else:
		best_lap_time = minf(best_lap_time, lap_time)

	return true


func get_average_lap_time() -> float:
	if lap_times.is_empty():
		return -1.0

	var accumulated_time: float = 0.0

	for lap_time: float in lap_times:
		accumulated_time += lap_time

	return accumulated_time / float(lap_times.size())


func get_accumulated_lap_time() -> float:
	var accumulated_time: float = 0.0

	for lap_time: float in lap_times:
		accumulated_time += lap_time

	return accumulated_time


# ==================================================
# RESULT COMPLETION
# ==================================================

func complete_result(
	final_time: float,
	final_position: int = 0
) -> bool:

	if is_completed:
		return false

	if not is_finite(final_time) or final_time <= 0.0:
		return false

	if expected_laps <= 0:
		return false

	if completed_laps != expected_laps:
		return false

	if final_position < 0:
		return false

	if final_position > GameConstants.MAX_RACERS:
		return false

	if game_mode == GameTypes.GameMode.TIME_TRIAL:
		if final_position != 0:
			return false
	else:
		if final_position < 1:
			return false

	total_time = final_time
	finish_position = final_position
	is_completed = true

	if not is_valid():
		total_time = -1.0
		finish_position = 0
		is_completed = false
		return false

	timestamp = int(Time.get_unix_time_from_system())

	return true


# ==================================================
# VALIDATION
# ==================================================

func validate_result() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()

	if result_id.strip_edges().is_empty():
		errors.append("Missing result ID.")

	if session_id.strip_edges().is_empty():
		errors.append("Missing session ID.")

	if track_id.strip_edges().is_empty():
		errors.append("Missing track ID.")

	if track_version < 1:
		errors.append("Invalid track version.")

	if participant_id.strip_edges().is_empty():
		errors.append("Missing participant ID.")

	if not is_completed:
		errors.append("Race is not completed.")

	if not is_finite(total_time) or total_time <= 0.0:
		errors.append("Invalid total time.")

	if not is_finite(best_lap_time) or best_lap_time <= 0.0:
		errors.append("Invalid best lap time.")

	if expected_laps <= 0:
		errors.append("Invalid expected lap count.")

	if completed_laps != expected_laps:
		errors.append("Incorrect completed lap count.")

	if lap_times.size() != completed_laps:
		errors.append("Lap count does not match lap history.")

	var calculated_best_lap: float = INF

	for lap_time: float in lap_times:
		if not is_finite(lap_time) or lap_time <= 0.0:
			errors.append("Invalid lap time.")
		else:
			calculated_best_lap = minf(
				calculated_best_lap,
				lap_time
			)

	if not lap_times.is_empty():
		if not is_equal_approx(
			best_lap_time,
			calculated_best_lap
		):
			errors.append("Best lap does not match lap history.")

	if absf(total_time - get_accumulated_lap_time()) > 0.01:
		errors.append("Total time does not match lap history.")

	if game_mode == GameTypes.GameMode.TIME_TRIAL:
		if finish_position != 0:
			errors.append("Time Trial cannot have a ranking position.")
	elif game_mode == GameTypes.GameMode.GRAND_PRIX \
	or game_mode == GameTypes.GameMode.VERSUS:
		if finish_position < 1:
			errors.append("Missing finish position.")

		if finish_position > GameConstants.MAX_RACERS:
			errors.append("Invalid finish position.")
	else:
		errors.append("Invalid game mode.")

	if timestamp <= 0:
		errors.append("Invalid timestamp.")

	return errors


func is_valid() -> bool:
	return validate_result().is_empty()


# ==================================================
# RECORD IDENTIFICATION
# ==================================================

func get_record_key() -> String:
	return "%s_v%d" % [
		track_id,
		track_version
	]


# ==================================================
# SERIALIZATION
# ==================================================

func to_dictionary() -> Dictionary:
	return {
		"result_id": result_id,
		"session_id": session_id,
		"track_id": track_id,
		"track_version": track_version,
		"game_mode": int(game_mode),
		"participant_id": participant_id,
		"timestamp": timestamp,
		"vehicle_build": vehicle_build.duplicate(true),
		"total_time": total_time,
		"best_lap_time": best_lap_time,
		"lap_times": lap_times.duplicate(),
		"completed_laps": completed_laps,
		"expected_laps": expected_laps,
		"finish_position": finish_position,
		"is_completed": is_completed
	}


# ==================================================
# DESERIALIZATION
# ==================================================

static func from_dictionary(data: Dictionary) -> RaceResult:
	var result: RaceResult = RaceResult.new()

	result.result_id = str(data.get("result_id", ""))
	result.session_id = str(data.get("session_id", ""))

	result.track_id = str(data.get("track_id", ""))
	result.track_version = int(data.get("track_version", 1))

	var mode_value: int = int(data.get("game_mode", -1))

	match mode_value:
		GameTypes.GameMode.TIME_TRIAL:
			result.game_mode = GameTypes.GameMode.TIME_TRIAL

		GameTypes.GameMode.GRAND_PRIX:
			result.game_mode = GameTypes.GameMode.GRAND_PRIX

		GameTypes.GameMode.VERSUS:
			result.game_mode = GameTypes.GameMode.VERSUS

		_:
			return null

	result.participant_id = str(data.get("participant_id", ""))
	result.timestamp = int(data.get("timestamp", 0))

	var build_data: Variant = data.get("vehicle_build", {})

	if not build_data is Dictionary:
		return null

	result.set_vehicle_build(build_data)

	result.total_time = float(data.get("total_time", -1.0))
	result.best_lap_time = float(data.get("best_lap_time", -1.0))

	var saved_lap_times: Variant = data.get("lap_times", [])

	if not saved_lap_times is Array:
		return null

	for lap_time: Variant in saved_lap_times:
		if not (lap_time is float or lap_time is int):
			return null

		result.lap_times.append(float(lap_time))

	result.completed_laps = int(data.get("completed_laps", 0))
	result.expected_laps = int(data.get("expected_laps", 0))

	result.finish_position = int(data.get("finish_position", 0))
	result.is_completed = bool(data.get("is_completed", false))

	if not result.is_valid():
		return null

	return result

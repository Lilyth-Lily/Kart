
extends Node


const TIME_TRIAL_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_TimeTrial.tres"
)

const GRAND_PRIX_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_GrandPrix.tres"
)


func _ready() -> void:

	print("========== GAME MODE TEST ==========")

	var manager: TimeTrialManager = \
		TimeTrialManager.new()

	add_child(manager)

	print(
		"Grand Prix rules rejected: ",
		not manager.initialize(GRAND_PRIX_RULES)
	)

	print(
		"Time Trial rules accepted: ",
		manager.initialize(TIME_TRIAL_RULES)
	)

	print(
		"Mode started: ",
		manager.start_mode()
	)

	print(
		"Duplicate start rejected: ",
		not manager.start_mode()
	)

	print(
		"Results before attempts: ",
		manager.has_session_results()
	)

	print("")
	print("========== ATTEMPTS ==========")

	run_attempt(manager, 105.0, 34.0)
	run_attempt(manager, 102.0, 33.5)
	run_attempt(manager, 103.0, 32.8)
	run_attempt(manager, 104.0, 33.9)
	run_attempt(manager, 101.0, 33.2)

	print("")
	print("========== SESSION RESULTS ==========")

	print(
		"Completed attempts: ",
		manager.completed_attempt_count
	)

	print(
		"Session best race: ",
		manager.session_best_race_time
	)

	print(
		"Session best lap: ",
		manager.session_best_lap_time
	)

	print(
		"Last race: ",
		manager.last_race_time
	)

	print(
		"Last best lap: ",
		manager.last_best_lap_time
	)

	print("")
	print("========== VALIDATION ==========")

	print(
		"Duplicate completion rejected: ",
		not manager.complete_attempt(100.0, 32.0)
	)

	manager.start_attempt()

	print(
		"Invalid time rejected: ",
		not manager.complete_attempt(-1.0, 32.0)
	)

	manager.cancel_attempt()

	print(
		"Attempt cancelled: ",
		not manager.attempt_active
	)

	print(
		"Completed attempts preserved: ",
		manager.completed_attempt_count == 5
	)

	manager.finish_mode()

	print(
		"Mode finished: ",
		not manager.is_active
	)

	print(
		"Results preserved: ",
		manager.has_session_results()
	)

	manager.reset_mode()

	print(
		"Results cleared: ",
		not manager.has_session_results()
	)

	print(
		"Rules cleared: ",
		manager.race_rules == null
	)

	print("====================================")

	manager.queue_free()


func run_attempt(
	manager: TimeTrialManager,
	race_time: float,
	lap_time: float
) -> void:

	if not manager.start_attempt():

		push_error("Attempt could not start.")

		return

	var success: bool = manager.complete_attempt(
		race_time,
		lap_time
	)

	print(
		"Attempt ",
		manager.completed_attempt_count,
		": ",
		success
	)

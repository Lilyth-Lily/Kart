
extends Node


const TIME_TRIAL_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_TimeTrial.tres"
)

const GRAND_PRIX_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_GrandPrix.tres"
)

const VERSUS_RULES: RaceRules = preload(
	"res://Data/RaceRules/RULES_Versus.tres"
)


func _ready() -> void:

	print("========== RACE RULES TEST ==========")

	test_rules(TIME_TRIAL_RULES)

	test_rules(GRAND_PRIX_RULES)

	test_rules(VERSUS_RULES)

	print("")
	print("========== GRAND PRIX POINTS ==========")

	for position in range(
		1,
		GameConstants.MAX_RACERS + 1
	):

		print(
			"Position %d: %d points"
			% [
				position,
				GRAND_PRIX_RULES.get_points_for_position(
					position
				)
			]
		)

	print(
		"Invalid position points: ",
		GRAND_PRIX_RULES.get_points_for_position(13)
	)

	print(
		"Time Trial points: ",
		TIME_TRIAL_RULES.get_points_for_position(1)
	)

	test_invalid_rules()

	print("=======================================")


func test_rules(rules: RaceRules) -> void:

	print("")
	print("Mode: ", rules.display_name)

	var errors: PackedStringArray = \
		rules.validate_rules()

	print("Errors: ", errors.size())

	for error in errors:

		push_error(error)

	print("Racers: ", rules.racer_count)
	print("Races: ", rules.race_count)
	print("AI: ", rules.allow_ai)
	print("Items: ", rules.enable_items)
	print("Ranking: ", rules.enable_ranking)
	print("Records: ", rules.enable_personal_records)

	print(
		"Local multiplayer: ",
		rules.supports_session_type(
			GameTypes.SessionType.LOCAL_MULTIPLAYER
		)
	)

	print(
		"Online multiplayer: ",
		rules.supports_session_type(
			GameTypes.SessionType.ONLINE_MULTIPLAYER
		)
	)


func test_invalid_rules() -> void:

	print("")
	print("========== INVALID RULES TEST ==========")

	var invalid_rules: RaceRules = \
		TIME_TRIAL_RULES.duplicate(true) as RaceRules

	invalid_rules.racer_count = 12

	print(
		"Invalid Time Trial rejected: ",
		not invalid_rules.is_valid()
	)

	invalid_rules = \
		GRAND_PRIX_RULES.duplicate(true) as RaceRules

	invalid_rules.race_count = 1

	print(
		"Invalid Grand Prix rejected: ",
		not invalid_rules.is_valid()
	)

	invalid_rules = \
		VERSUS_RULES.duplicate(true) as RaceRules

	invalid_rules.racer_count = 1

	print(
		"Invalid Versus rejected: ",
		not invalid_rules.is_valid()
	)

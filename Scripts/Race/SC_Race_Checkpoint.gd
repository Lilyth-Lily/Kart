class_name RaceCheckpoint
extends Area3D


# ============================================================
# CHECKPOINT
# ============================================================

@export_category("Checkpoint")

@export var checkpoint_index: int = 0


# ============================================================
# REFERENCES
# ============================================================

var respawn_point: Node3D = null


# ============================================================
# SIGNALS
# ============================================================

signal kart_entered(
	checkpoint: RaceCheckpoint
)


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	monitoring = true

	body_entered.connect(
		_on_body_entered
	)

	_find_respawn_point()


# ============================================================
# FIND RESPAWN POINT
# ============================================================

func _find_respawn_point() -> void:

	var found_node: Node = find_child(
		"RespawnPoint*",
		true,
		false
	)

	if found_node is Node3D:

		respawn_point = found_node as Node3D

		print(
			name,
			" | RespawnPoint trouvé : ",
			respawn_point.name
		)

	else:

		push_warning(
			name
			+ ": aucun RespawnPoint trouvé."
		)


# ============================================================
# BODY ENTERED
# ============================================================

func _on_body_entered(
	body: Node3D
) -> void:

	if not body is CharacterBody3D:
		return

	if not body.is_in_group("kart"):
		return

	kart_entered.emit(
		self
	)


# ============================================================
# RESPAWN TRANSFORM
# ============================================================

func get_respawn_transform() -> Transform3D:

	if respawn_point != null:

		return (
			respawn_point.global_transform
		)

	return global_transform

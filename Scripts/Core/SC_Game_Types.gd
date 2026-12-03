
extends RefCounted
class_name GameTypes


# ============================================================
# GAME MODES
# ============================================================

enum GameMode {
	TIME_TRIAL,
	GRAND_PRIX,
	VERSUS
}


# ============================================================
# SESSION TYPES
# ============================================================

enum SessionType {
	SOLO,
	LOCAL_MULTIPLAYER,
	ONLINE_MULTIPLAYER
}


# ============================================================
# PARTICIPANT TYPES
# ============================================================

enum ParticipantType {
	LOCAL_PLAYER,
	REMOTE_PLAYER,
	AI
}


# ============================================================
# RACE STATES
# ============================================================

enum RaceState {
	WAITING,
	COUNTDOWN,
	RACING,
	FINISHED
}

extends Camera3D
## A chase camera for one split screen half: rides behind its ship and swings
## round as it turns, so "forward" is up the screen. When its player sails
## a new ship in (game_mode.gd), it moves on to that one; while they have
## none, it follows the other player's ship.
##
## HOW TO USE
##   split_screen.gd makes one per half and sets `player`. Nothing to set up.

## How far behind the ship the camera sits.
@export var follow_distance := 6.0
## How high above the water the camera sits.
@export var follow_height := 3.5
## The camera aims this high above the ship, about mid-mast.
@export var look_height := 1.0
## How quickly the camera catches up. Higher = tighter, lower = floatier.
@export var follow_smoothness := 3.0

## Whose ship to follow (1 or 2). Set by split_screen.gd.
var player := 1
# The ship being followed.
var ship: Node3D
# False until the first tick, which jumps straight into place.
var placed := false


# Moves into place straight away, so the first frame doesn't show the world
# from the origin (inside a ship or an island) before the first physics tick.
func _ready() -> void:
	_physics_process(0.0)


# On the physics tick, like the ships, so they don't jitter on screen.
func _physics_process(delta: float) -> void:
	var target := ship_to_follow()
	if target == null:
		return
	# Ships sail toward -Z, so +Z is behind. Flattened so the camera stays
	# level when the ship tilts as it sinks.
	var behind := target.global_basis.z
	behind.y = 0.0
	behind = behind.normalized()
	var spot := target.global_position + behind * follow_distance + Vector3.UP * follow_height

	if not placed:
		global_position = spot
		# Just in from another seascape: carry on from where it was behind
		# the ship (game_mode.gd's camera_offsets).
		if target.player == player and GameMode.camera_offsets.has(player):
			global_position = target.global_position + GameMode.camera_offsets[player]
			GameMode.camera_offsets.erase(player)
		placed = true
	else:
		# 1 - exp(-k * delta) makes the glide the same at any frame rate.
		global_position = global_position.lerp(spot, 1.0 - exp(-follow_smoothness * delta))
	look_at(target.global_position + Vector3.UP * look_height)


# Its player's ship afloat, else the one it had while still visible (even
# sinking), else any player's ship.
func ship_to_follow() -> Node3D:
	var any_player: Node3D = null
	for other in Sea.nodes(self, "ships"):
		if other.player == player and not other.sinking:
			ship = other
			return ship
		if any_player == null and other.player > 0:  # not the French ship
			any_player = other
	if is_instance_valid(ship) and ship.visible:
		return ship
	return any_player

extends Camera3D
## A chase camera for one ship, used by split screen (split_screen.gd): it
## rides behind its ship and swings round as the ship turns, so "forward"
## is always up the screen for that player.
##
## When its ship has sunk and gone, it follows the other ship instead.
##
## split_screen.gd makes one of these for each half of the screen and sets
## `ship`; there's nothing to set up by hand.

## How far behind the ship the camera sits.
@export var follow_distance := 6.0
## How high above the water the camera sits.
@export var follow_height := 3.5
## The camera aims this high above the ship, about mid-mast.
@export var look_height := 1.0
## How quickly the camera catches up. Higher = tighter, lower = floatier.
@export var follow_smoothness := 3.0

## The ship to follow. Set by split_screen.gd.
var ship: Node3D
# False until the first frame, when the camera jumps straight into place
# instead of gliding in from the middle of the sea.
var placed := false


# Runs on the physics tick, the same tick the ships move on, so the ship
# doesn't jitter on screen.
func _physics_process(delta: float) -> void:
	var target := ship_to_follow()
	if target == null:
		return
	# Behind the ship: a ship sails toward its -Z, so its +Z points out
	# behind it. Flattened (y = 0) so the camera stays level even when the
	# ship tilts as it sinks.
	var behind := target.global_basis.z
	behind.y = 0.0
	behind = behind.normalized()
	var spot := target.global_position + behind * follow_distance + Vector3.UP * follow_height

	if not placed:
		global_position = spot
		placed = true
	else:
		# Move part of the way there each tick. 1 - exp(-k * delta) makes the
		# glide feel the same at any frame rate.
		global_position = global_position.lerp(spot, 1.0 - exp(-follow_smoothness * delta))
	look_at(target.global_position + Vector3.UP * look_height)


# This camera's own ship while it's still there (including while it sinks),
# otherwise any player's ship still in the battle.
func ship_to_follow() -> Node3D:
	if is_instance_valid(ship) and ship.visible:
		return ship
	for other in get_tree().get_nodes_in_group("ships"):
		if other.player > 0:  # not the computer's French ship
			return other
	return null

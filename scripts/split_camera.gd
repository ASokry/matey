extends Camera3D
## A chase camera for one split screen half: rides behind its ship and swings
## round as it turns, so "forward" is up the screen. Once its ship has sunk
## and gone, it follows the other player's ship.
##
## HOW TO USE
##   split_screen.gd makes one per half and sets `ship`. Nothing to set up.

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
# False until the first tick, which jumps straight into place.
var placed := false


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
		placed = true
	else:
		# 1 - exp(-k * delta) makes the glide the same at any frame rate.
		global_position = global_position.lerp(spot, 1.0 - exp(-follow_smoothness * delta))
	look_at(target.global_position + Vector3.UP * look_height)


# Its own ship while still visible (including sinking), else any player's ship.
func ship_to_follow() -> Node3D:
	if is_instance_valid(ship) and ship.visible:
		return ship
	for other in get_tree().get_nodes_in_group("ships"):
		if other.player > 0:  # not the computer's French ship
			return other
	return null

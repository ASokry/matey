extends Camera3D
## The game camera. It follows both ships; in a 1 player game, yours.
##
## 1 PLAYER (game_mode.gd)
##   It chases Player 1's ship alone, riding behind it and swinging round as
##   it turns, so "forward" is always up the screen, like a split screen
##   half. The computer's ship isn't kept in view.
##
## FOLLOWING (2 players)
##   The camera follows every node in the "ships" group (each ship adds itself
##   in boat.gd), except the computer's French ship (french_ship.gd) while
##   it's peaceful: it may be off across the sea. Once it hoists the Jolly
##   Roger it's in the fight, and the camera keeps it in view too.
##     One ship  : rides behind it like a chase camera, swinging round as it turns.
##     Two or more: looks at the middle of the group from a fixed direction
##                  (from +Z, the side the scene starts viewed from), pulling
##                  back and up as the ships spread apart so all stay on screen.
##   It glides toward where it should be rather than jumping, so the motion
##   is smooth. "Follow Smoothness" sets how tightly it keeps up.
##



@export_group("Following")
## How far behind the ship (or the middle of the group) the camera sits.
@export var follow_distance := 7.0
## How high above the water the camera sits.
@export var follow_height := 4.0
## The camera aims this high above the ships, about mid-mast.
@export var look_height := 1.0
## How quickly the camera catches up. Higher = tighter, lower = floatier.
@export var follow_smoothness := 3.0
## With several ships: how much further back and up the camera goes for each
## unit the ships are spread apart.
@export var spread_zoom := 0.9
@export_group("")

# False until the first frame, when the camera jumps straight into place
# instead of gliding in from wherever it was put in the editor.
var placed := false


# Runs on the physics tick, the same tick the ships move on. Following at a
# different rate would make the ships jitter on screen.
func _physics_process(delta: float) -> void:
	var ships := get_tree().get_nodes_in_group("ships").filter(is_in_the_fight)
	if GameMode.players == 1:
		var yours := ships.filter(func(ship): return ship.player == 1)
		if not yours.is_empty():
			ships = yours  # chase only your ship
	if ships.is_empty():
		return

	# The middle of all the ships: what the camera looks at.
	var focus := Vector3.ZERO
	for ship: Node3D in ships:
		focus += ship.global_position
	focus /= ships.size()

	# Where the camera should be.
	var target: Vector3
	if ships.size() == 1:
		target = chase_position(ships[0])
	else:
		target = group_position(ships, focus)

	if not placed:
		global_position = target
		placed = true
	else:
		# Move part of the way there each tick. Using 1 - exp(-k * delta)
		# makes the glide feel the same at any frame rate.
		global_position = global_position.lerp(target, 1.0 - exp(-follow_smoothness * delta))
	look_at(focus + Vector3.UP * look_height)


# A player's ship, or the French ship once it has turned pirate.
func is_in_the_fight(ship: Node3D) -> bool:
	return ship.player > 0 or ship.get("hostile") == true


# The spot behind and above one ship, based on which way it's facing.
func chase_position(ship: Node3D) -> Vector3:
	# A ship drives toward its -Z, so its +Z points out behind it. Flattened
	# (y = 0) so the camera stays level even when the ship tilts as it sinks.
	var behind := ship.global_transform.basis.z
	behind.y = 0.0
	behind = behind.normalized()
	return ship.global_position + behind * follow_distance + Vector3.UP * follow_height


# A spot that keeps every ship in view: behind and above their middle, further
# away the more spread out they are.
func group_position(ships: Array[Node], focus: Vector3) -> Vector3:
	# How far the furthest ship is from the middle, measured flat on the water.
	var spread := 0.0
	for ship: Node3D in ships:
		var offset := ship.global_position - focus
		spread = maxf(spread, Vector2(offset.x, offset.z).length())
	var back_off := spread * spread_zoom
	return focus + Vector3(0.0, follow_height + back_off, follow_distance + back_off)

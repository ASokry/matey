extends Camera3D
## The main game camera (split screen uses split_camera.gd instead).
##
## It follows the ships in the "ships" group, skipping the computer's French
## ship until it turns hostile.
##   1 player   : chases your ship only, swinging round as it turns, so
##                "forward" is always up the screen.
##   Nobody     : watches every ship there is (French and Royal ones too),
##                or looks over the middle of the sea if there are none.
##   One ship   : the same chase view.
##   Two or more: looks at their middle from the +Z side, pulling back and
##                up as they spread apart so all stay on screen.
## It glides into place rather than jumping ("Follow Smoothness").
##
## HOW TO USE
##   On the main scene's Camera3D. Nothing else to set up.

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
## With no ships at all: how high above the middle of the sea to look down from.
@export var empty_sea_height := 30.0
@export_group("")

# False until the first tick, which jumps straight into place instead of
# gliding in from the editor position.
var placed := false


# On the physics tick, like the ships, so they don't jitter on screen.
func _physics_process(delta: float) -> void:
	var ships := Sea.nodes(self, "ships")
	var players := GameMode.player_count()
	if players > 0:
		ships = ships.filter(is_in_the_fight)
	if players == 1:
		var yours := ships.filter(func(ship): return GameMode.is_person(ship.player))
		if not yours.is_empty():
			ships = yours  # chase only your ship

	# `focus` is what the camera looks at: the middle of the ships.
	var focus := Vector3.ZERO
	var target: Vector3
	if ships.is_empty():
		# Nothing to follow: look down over the middle of the sea.
		target = Vector3(0.0, empty_sea_height, empty_sea_height * 0.6)
	elif ships.size() == 1:
		focus = ships[0].global_position
		target = chase_position(ships[0])
	else:
		for ship: Node3D in ships:
			focus += ship.global_position
		focus /= ships.size()
		target = group_position(ships, focus)

	if not placed:
		global_position = target
		# A ship just in from another seascape: the camera carries on from
		# where it was behind it (game_mode.gd's camera_offsets).
		if ships.size() == 1 and GameMode.camera_offsets.has(ships[0].player):
			global_position = ships[0].global_position + GameMode.camera_offsets[ships[0].player]
			GameMode.camera_offsets.erase(ships[0].player)
		placed = true
	else:
		# 1 - exp(-k * delta) makes the glide the same at any frame rate.
		global_position = global_position.lerp(target, 1.0 - exp(-follow_smoothness * delta))
	look_at(focus + Vector3.UP * look_height)


# A player's ship, or the French ship once it has turned pirate. Not the
# pirate fleet (pirate_fleet.gd): several ships spread over the sea would
# pull the camera too far out.
func is_in_the_fight(ship: Node3D) -> bool:
	if ship.is_in_group("pirate_fleet"):
		return false
	return ship.player > 0 or ship.get("hostile") == true


# The spot behind and above one ship, based on which way it's facing.
func chase_position(ship: Node3D) -> Vector3:
	# Ships sail toward -Z, so +Z is behind. Flattened so the camera stays
	# level when the ship tilts as it sinks.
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

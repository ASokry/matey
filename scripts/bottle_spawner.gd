extends Node3D
## Drops a message in a bottle into the sea partway through the battle.
##
## ON AND OFF
##   `enabled` starts off (the debug panel's Bottles switch turns it on).
##   Off: no new bottles drop; any already in the sea stay until picked up.
##   On: the clock starts from zero.
##
## WHEN AND WHERE
##   While on, a bottle drops in every `bottle_time` seconds (30 by default),
##   whether or not the others have been picked up, until there are
##   `max_bottles` (3) in the sea. Then the clock waits; once a ship picks
##   one up, it carries on and another drops in `bottle_time` seconds later.
##   Each lands with a splash at a random spot of open water: deep enough
##   (not on a beach or the island) and not right next to a ship, so someone
##   has to go and get it. Restart starts everything again.
##
## The debug panel (debug.gd) can change enabled, bottle_time, max_bottles
## and beacon while the game runs.
##
## HOW TO USE
##   Add a Node3D to the main scene and put this script on it.

## What gets dropped.
@export var bottle_scene: PackedScene = preload("res://scenes/bottle.tscn")
## Drop bottles or not. Starts off; the debug panel switches it.
@export var enabled := false:
	set(on):
		if on and not enabled:
			waited = 0.0  # a fresh count each time it's switched on
		enabled = on
## Seconds between one bottle and the next (and before the first).
@export var bottle_time := 30.0
## The most bottles that can be in the sea at once.
@export_range(1, 10) var max_bottles := 3
## Give bottles their beam of light and glow, so they're easy to spot.
## Starts off.
@export var beacon := false:
	set(on):
		beacon = on
		if is_inside_tree():
			for bottle in get_tree().get_nodes_in_group("pickups"):
				bottle.set_beacon(on)
## Bottles land somewhere within this distance of the middle of the sea
## (the sea is 60 x 60, so 24 keeps them off the very edge).
@export var spread := 24.0
## Never closer than this to a ship.
@export var min_distance_from_ships := 6.0
## How high above the water it's dropped from (high enough to splash).
@export var drop_height := 2.0

# How many random spots to try before giving up.
const TRIES := 100

# Seconds the clock has been running toward the next bottle.
var waited := 0.0


func _ready() -> void:
	add_to_group("bottle_spawner")  # so the debug panel can find it


# Runs the clock toward the next bottle while switched on and there's room
# for another (fewer than max_bottles in the sea). Counting up instead of
# using a timer means a change to bottle_time takes effect straight away.
func _process(delta: float) -> void:
	if not enabled:
		return
	if get_tree().get_nodes_in_group("pickups").size() >= max_bottles:
		return  # full: wait until one is picked up
	waited += delta
	if waited >= bottle_time:
		waited = 0.0
		drop_bottle()


# Drops one bottle from just above a random open-water spot, so it lands
# with a splash.
func drop_bottle() -> void:
	var spot = find_open_water()
	if spot == null:
		push_warning("No open water found for the bottle.")
		return
	var bottle := bottle_scene.instantiate() as RigidBody3D
	get_parent().add_child(bottle)
	bottle.global_position = spot + Vector3.UP * drop_height
	bottle.rotation.y = randf() * TAU  # facing any which way
	bottle.set_beacon(beacon)


# A random spot of open water, away from the ships, or null if none found.
func find_open_water():
	for attempt in TRIES:
		var spot := Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread))
		if Sea.is_open_water(self, spot) and Sea.is_away_from_ships(self, spot, min_distance_from_ships):
			return spot
	return null


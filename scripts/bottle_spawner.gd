extends Node3D
## Drops messages in bottles (bottle.gd) into the sea during the battle.
##
## While `enabled`, a bottle drops every `bottle_time` seconds on average
## (each gap is random, 0.5x to 1.5x), until `max_bottles` are in the sea;
## then the clock pauses until one is picked up. Each lands with a splash on
## open water away from the ships. Its kind is random, weighted by
## `kind_weights`: about 4 red (heal) to 2 blue (speed) to 1 yellow (shield).
## Switching off stops new drops; bottles already out stay. The debug panel
## changes enabled, bottle_time, max_bottles and beacon live.
##
## HOW TO USE
##   Add a Node3D with this script to the main scene.

## What gets dropped.
@export var bottle_scene: PackedScene = preload("res://scenes/bottle.tscn")
## Drop bottles or not. Switching on restarts the clock.
@export var enabled := true:
	set(on):
		if on and not enabled:
			waited = 0.0
			pick_next_gap()
		enabled = on
## Average seconds between bottles (and before the first).
@export var bottle_time := 5.0:
	set(value):
		bottle_time = value
		pick_next_gap()
## The most bottles in the sea at once.
@export_range(1, 10) var max_bottles := 10
## Give bottles their beam of light and glow, so they're easy to spot.
@export var beacon := true:
	set(on):
		beacon = on
		if is_inside_tree():
			for bottle in get_tree().get_nodes_in_group("pickups"):
				bottle.set_beacon(on)
## How often each kind turns up, relative to the others: heal, speed, shield.
@export var kind_weights := PackedFloat32Array([4.0, 2.0, 1.0])
## Never closer than this to a ship.
@export var min_distance_from_ships := 6.0
## How high above the water it's dropped from (high enough to splash).
@export var drop_height := 2.0

# How many random spots to try before giving up.
const TRIES := 100
# Each gap is bottle_time times a random number between these two.
const GAP_MIN := 0.5
const GAP_MAX := 1.5

# Seconds counted toward the next bottle, and how long this gap lasts.
var waited := 0.0
var next_gap := 5.0
var random := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("bottle_spawner")  # how the debug panel finds it
	pick_next_gap()


# Counts up rather than using a Timer, so a new bottle_time applies at once.
func _process(delta: float) -> void:
	if not enabled:
		return
	if get_tree().get_node_count_in_group("pickups") >= max_bottles:
		return  # full: wait until one is picked up
	waited += delta
	if waited >= next_gap:
		waited = 0.0
		pick_next_gap()
		drop_bottle()


# A fresh random wait before the next bottle.
func pick_next_gap() -> void:
	next_gap = bottle_time * randf_range(GAP_MIN, GAP_MAX)


# Drops one bottle from just above a random open-water spot.
func drop_bottle() -> void:
	var spot = find_open_water()
	if spot == null:
		push_warning("No open water found for the bottle.")
		return
	var bottle := bottle_scene.instantiate() as RigidBody3D
	bottle.kind = random.rand_weighted(kind_weights)
	get_parent().add_child(bottle)
	bottle.global_position = spot + Vector3.UP * drop_height
	bottle.rotation.y = randf() * TAU
	bottle.set_beacon(beacon)


# A random spot of open water away from the ships, or null if none found.
func find_open_water():
	var extent := Sea.spot_extent()  # anywhere on the sea, off the walls
	for attempt in TRIES:
		var spot := Vector3(randf_range(-extent, extent), 0.0, randf_range(-extent, extent))
		if Sea.is_open_water(self, spot) and Sea.is_away_from_ships(self, spot, min_distance_from_ships):
			return spot
	return null

extends Node3D
## Brings the French ship (french_ship.gd) into the battle and takes it away.
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". Toggle "Enabled"
##   (the debug panel's "French ship" switch): on sails a fresh ship in from
##   the edge of the sea, by the open spot just inside a wall nearest the
##   players (Sea.find_entry); off removes it at once. When it sinks this
##   switches itself off, so switching on again brings a new one.

## The WaterVolume node, handed on to the French ship for its splashes.
@export var water: Area3D
## The French ship to bring in.
@export var ship_scene: PackedScene = preload("res://scenes/french_ship.tscn")
## On = the French ship is in the battle.
@export var enabled := false:
	set(value):
		if value == enabled:
			return
		enabled = value
		if not is_node_ready():
			return  # _ready brings it in if it starts on
		if enabled:
			bring_in()
		else:
			take_away()
## It appears at least this far from every other ship.
@export var min_distance_from_ships := 10.0

# It comes in with CLEARANCE of open water round it, and sails SAIL_IN in
# from the wall before cruising about.
const CLEARANCE := 3.0
const SAIL_IN := 15.0
# With no room by any wall, it appears anywhere on the sea instead, trying
# this many random spots.
const TRIES := 40
# Same float height the players' ships start at.
const FLOAT_HEIGHT := 0.05

# The French ship while it's in the battle, else null.
var ship: Node3D = null


func _ready() -> void:
	add_to_group("french_ship_spawner")  # how the debug panel finds us
	if enabled:
		bring_in.call_deferred()  # once the rest of the scene is ready


# Sails a new French ship in from the edge of the sea.
func bring_in() -> void:
	take_away()
	var entry := Sea.find_entry(self, Sea.players_middle(self), CLEARANCE, min_distance_from_ships)
	if entry.is_empty():
		# No room by any wall: appear somewhere out at sea instead.
		var spot = find_spot()
		if spot == null:
			push_warning("No open water for the French ship; try switching it on again.")
			enabled = false
			return
		entry = {"spot": spot, "inward": Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)}
	ship = ship_scene.instantiate()
	ship.water = water
	ship.position = entry.spot + Vector3.UP * FLOAT_HEIGHT
	ship.rotation.y = Sea.facing(entry.inward)
	# Match the players' cannon knockback (the debug panel may change it).
	var player_ship := get_tree().get_first_node_in_group("ships")
	if player_ship:
		ship.recoil_kick = player_ship.recoil_kick
	ship.sank.connect(_on_ship_sank.bind(ship))
	get_parent().add_child(ship)
	# Sail in clear of the wall first, then cruise (french_ship.gd's captain).
	var inside: Vector3 = entry.spot + entry.inward * SAIL_IN
	if entry.has("side") and Sea.has_room(self, inside, CLEARANCE):
		ship.captain.destination = inside


# Removes the French ship, if there is one.
func take_away() -> void:
	if is_instance_valid(ship):
		ship.queue_free()
	ship = null


# Once it has gone under, tidy it away and switch off.
func _on_ship_sank(sunk: Node3D) -> void:
	await get_tree().create_timer(sunk.sink_time + 0.5).timeout
	if sunk == ship:  # not already replaced or removed
		enabled = false


# A random spot of open water away from every ship, or null.
func find_spot():
	for attempt in TRIES:
		var extent := Sea.spot_extent()
		var spot := Vector3(randf_range(-extent, extent), 0.0, randf_range(-extent, extent))
		if Sea.has_room(self, spot, CLEARANCE) and Sea.is_away_from_ships(self, spot, min_distance_from_ships):
			return spot
	return null

extends Node3D
## Brings the computer's French ship (french_ship.gd) into the battle and
## takes it away again. This is what the debug panel's "French ship" switch
## turns on and off.
##
## HOW TO USE
##   Add a Node3D to the main scene, put this script on it and set "Water"
##   to the WaterVolume node. "Enabled" starts off, like every hazard.
##
## WHAT THE SWITCH DOES
##   On : a fresh French ship appears in open water, well away from the
##        players, facing a random way. Its peace countdown starts then.
##   Off: the French ship is removed straight away (peaceful or not).
##   Once the French ship has sunk, this switches itself off (and the debug
##   panel's switch follows), so switching on again brings a new one.
##
## The French ship is never in the win/lose count: only the players' ships
## decide who wins (restart.gd).

## Sent the moment the French ship takes its last hit and starts to sink.
## In a 1 player game that's a win (restart.gd listens for it).
signal ship_sank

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

# It appears within this distance of the middle of the sea.
const SEA_EXTENT := Sea.SPOT_EXTENT
# Room it needs around its starting spot (see Sea.has_room).
const CLEARANCE := 2.5
const TRIES := 40
# The same float height the players' ships start at.
const FLOAT_HEIGHT := 0.05

# The French ship while it's in the battle, else null.
var ship: Node3D = null


func _ready() -> void:
	add_to_group("french_ship_spawner")  # how the debug panel finds us
	if enabled:
		bring_in.call_deferred()  # once the rest of the scene is ready


# Puts a new French ship in open water, away from the players.
func bring_in() -> void:
	take_away()
	var spot = find_spot()
	if spot == null:
		push_warning("No open water for the French ship; try switching it on again.")
		enabled = false
		return
	ship = ship_scene.instantiate()
	ship.water = water
	ship.position = spot + Vector3.UP * FLOAT_HEIGHT
	ship.rotation.y = randf() * TAU
	# Same cannon knockback as the players' ships (the debug panel may have
	# changed theirs).
	var player_ship := get_tree().get_first_node_in_group("ships")
	if player_ship:
		ship.recoil_kick = player_ship.recoil_kick
	ship.sank.connect(_on_ship_sank.bind(ship))
	get_parent().add_child(ship)


# Removes the French ship, if there is one.
func take_away() -> void:
	if is_instance_valid(ship):
		ship.queue_free()
	ship = null


# Once it has gone under, tidy it away and switch off.
func _on_ship_sank(sunk: Node3D) -> void:
	ship_sank.emit()
	await get_tree().create_timer(sunk.sink_time + 0.5).timeout
	if sunk == ship:  # not already replaced or removed
		enabled = false


# A random spot of open water away from every ship, or null.
func find_spot():
	for attempt in TRIES:
		var spot := Vector3(randf_range(-SEA_EXTENT, SEA_EXTENT), 0.0, randf_range(-SEA_EXTENT, SEA_EXTENT))
		if Sea.has_room(self, spot, CLEARANCE) and Sea.is_away_from_ships(self, spot, min_distance_from_ships):
			return spot
	return null

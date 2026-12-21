extends Node3D
## The pirate fleet, as an event: a few ships under the Jolly Roger
## (pirate_ship.gd) appear at once in open water away from the players and
## hunt them (and any other ship that isn't a pirate) from the start. They're
## allies: they never fight each other, and come to each other's aid.
## Sinking them all is the end of the event: it switches itself off (a story
## can wait for that: "wait until pirate fleet sunk", story.gd).
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". Toggle "Enabled"
##   (the debug panel's "Pirate fleet" switch, or "pirate fleet on" in a
##   story): on brings the fleet in; off takes every pirate away at once.
##
## HOW MANY
##   "Ships Per Player" for each person sailing in this sea, and never fewer
##   than "Min Ships" (a demo with nobody playing gets "Min Ships").

## The WaterVolume node, handed on to each ship for its splashes.
@export var water: Area3D
## The ship to bring in.
@export var ship_scene: PackedScene = preload("res://scenes/pirate_ship.tscn")
## On = the fleet is out.
@export var enabled := false:
	set(value):
		if value == enabled:
			return
		enabled = value
		if not is_node_ready():
			return  # _ready starts it if it starts on
		if enabled:
			start()
		else:
			take_away()
@export var ships_per_player := 2
@export var min_ships := 3

# Each pirate appears at a random spot with ROOM of open water round it, at
# least FAR_FROM_SHIPS from every other ship; if that finds nothing after
# SPOT_TRIES, the distance is halved and it tries again (down to NEAR_ENOUGH).
const ROOM := 3.0
const FAR_FROM_SHIPS := 40.0
const NEAR_ENOUGH := 8.0
const SPOT_TRIES := 200
# Same float height the players' ships start at.
const FLOAT_HEIGHT := 0.05

# Every pirate still in the battle.
var ships: Array[Node3D] = []


func _ready() -> void:
	add_to_group("pirate_fleet_spawner")  # how the debug panel and stories find it
	if enabled:
		start.call_deferred()  # once the rest of the scene is ready


# Brings in the whole fleet, each pirate facing the players.
func start() -> void:
	take_away()
	var count := maxi(min_ships, ships_per_player * people_here())
	for i in count:
		var spot = find_spot()
		if spot == null:
			push_warning("Pirate fleet: no open water for pirate %d of %d." % [i + 1, count])
			break
		bring_in(spot)
	if ships.is_empty():
		enabled = false


# How many of this sea's ships a person is sailing (the other player may be
# off in another sea).
func people_here() -> int:
	return Sea.nodes(self, "ships").filter(
		func(ship): return ship.player > 0 and GameMode.is_person(ship.player)).size()


# A random spot of open water well away from every ship, or null.
func find_spot():
	var extent := Sea.spot_extent(self)
	var away := FAR_FROM_SHIPS
	while away >= NEAR_ENOUGH:
		for attempt in SPOT_TRIES:
			var spot := Vector3(randf_range(-extent, extent), 0.0, randf_range(-extent, extent))
			if Sea.is_away_from_ships(self, spot, away) and Sea.has_room(self, spot, ROOM):
				return spot
		away /= 2.0
	return null


# Puts a pirate at `spot`, facing the players.
func bring_in(spot: Vector3) -> Node3D:
	var ship: Node3D = ship_scene.instantiate()
	ship.water = water
	ship.position = spot + Vector3.UP * FLOAT_HEIGHT
	var toward := Sea.players_middle(self) - spot
	toward.y = 0.0
	if toward.length() > 0.1:
		ship.rotation.y = Sea.facing(toward)
	# Match the players' cannon knockback (the debug panel may change it).
	var player_ship := Sea.first(self, "ships")
	if player_ship:
		ship.recoil_kick = player_ship.recoil_kick
	ship.sank.connect(_on_ship_sank.bind(ship))
	get_parent().add_child(ship)
	ships.append(ship)
	return ship


# Removes every pirate.
func take_away() -> void:
	for ship in ships:
		if is_instance_valid(ship):
			ship.queue_free()
	ships.clear()


# Once a pirate has gone under, tidy it away; with none left, switch off.
func _on_ship_sank(sunk: Node3D) -> void:
	await get_tree().create_timer(sunk.sink_time + 0.5, false).timeout
	ships.erase(sunk)
	if ships.is_empty() and enabled:
		enabled = false

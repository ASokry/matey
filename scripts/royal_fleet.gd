extends Node3D
## The Royal Battle Fleet of King Louis XIV, as an event. First one royal
## ship (royal_ship.gd) sails in from the most convenient edge of the sea and
## stops. It passes for the French ship that turns pirate: her tricolour, and
## announced as "A French ship approaches...". "Fleet Delay" seconds later
## 4 to 8 more sail in from the same edge, and the whole fleet cruises about.
## The fleet's banner waits until one of those ships is in a player's view.
## The fleet leaves everyone alone unless attacked (then the whole fleet
## fights back), but attacks a kraken tentacle and, once it hoists the Jolly
## Roger, the French ship.
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". Toggle "Enabled"
##   (the debug panel's "Royal fleet" switch, or "royal fleet on" in a story):
##   on starts the event; off takes every royal ship away at once. When the
##   whole fleet has sunk it switches itself off.
##
## THE MOST CONVENIENT EDGE
##   The spot just inside a wall, with open water, nearest the players' ships,
##   so the fleet is quickly seen. The first ship stops on its way toward
##   them, FIRST_SHIP_STOPS short. The rest come in along the same edge.

## The WaterVolume node, handed on to each ship for its splashes.
@export var water: Area3D
## The ship to bring in.
@export var ship_scene: PackedScene = preload("res://scenes/royal_ship.tscn")
## On = the event is running.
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
## Seconds after the first ship stops before the rest of the fleet arrives.
@export var fleet_delay := 60.0
## How many ships follow the first one.
@export var min_fleet := 4
@export var max_fleet := 8

# The first ship stops this far short of the players' ships.
const FIRST_SHIP_STOPS := 25.0
# Ships come in by a wall (Sea.find_entry), at least ENTRY_SPACING apart
# and AWAY_FROM_SHIPS from any other ship, with ENTRY_ROOM of open water.
const ENTRY_SPACING := 7.0
const AWAY_FROM_SHIPS := 6.0
const ENTRY_ROOM := 3.0
# The fleet sails this far in from the wall before cruising.
const SAIL_IN := 15.0
# With no room to come in, a ship waits ENTRY_WAIT seconds and looks again,
# up to MAX_ENTRY_WAITS times.
const ENTRY_WAIT := 1.5
const MAX_ENTRY_WAITS := 20
# The first ship gets this many seconds to reach its stopping place, and
# counts as stopped within STOPPED_DISTANCE of it (checked every STOP_CHECK s).
const MAX_SAIL_IN_TIME := 60.0
const STOPPED_DISTANCE := 4.0
const STOP_CHECK := 0.5
# Seconds between one ship of the fleet appearing and the next.
const ARRIVAL_GAP := 0.6
# Same float height the players' ships start at.
const FLOAT_HEIGHT := 0.05
# Until the rest of the fleet arrives, the first ship passes for the French
# ship: dressed like her, and announced the way stories/normal.txt
# announces her.
const FIRST_BANNER := "A French ship approaches..."
const FLEET_BANNER := "The Royal Battle Fleet of King Louis XIV!"
# The fleet's banner waits for one of the arriving ships to be on a
# player's screen and within SEEN_DISTANCE of that camera (further off,
# it's a speck in the haze). Checked every SEEN_CHECK seconds.
const SEEN_DISTANCE := 90.0
const SEEN_CHECK := 0.25

# Every royal ship still in the battle.
var ships: Array[Node3D] = []
# Which wall the fleet comes in by (a direction out of the sea).
var entry_side := Vector3.ZERO
# Counts up each start and stop, so a waiting arrival gives up if the
# event was stopped or started over meanwhile.
var run := 0


func _ready() -> void:
	add_to_group("royal_fleet_spawner")  # how the debug panel finds us
	if enabled:
		start.call_deferred()  # once the rest of the scene is ready


# The first ship sails in and stops; later the rest of the fleet follows.
func start() -> void:
	take_away()
	run += 1
	var this_run := run
	var entry := find_entry(Sea.players_middle(self), [])
	if entry.is_empty():
		push_warning("Royal fleet: no open water by any wall to sail in from.")
		enabled = false
		return
	entry_side = entry.side
	var first := bring_in(entry, true)  # dressed like the French ship
	first.captain.destination = stopping_place(entry)
	first.captain.hold_at_destination = true
	first.show_banner(FIRST_BANNER)

	# Wait for it to stop (or give up waiting after MAX_SAIL_IN_TIME), then
	# for the fleet.
	var waited := 0.0
	while run == this_run and is_instance_valid(first) and not first.sinking \
			and Sea.flat_distance(first.global_position, first.captain.destination) > STOPPED_DISTANCE \
			and waited < MAX_SAIL_IN_TIME:
		await get_tree().create_timer(STOP_CHECK).timeout
		waited += STOP_CHECK
	await get_tree().create_timer(fleet_delay).timeout
	if run != this_run:
		return
	bring_in_fleet(first, this_run)


# "Min Fleet" to "Max Fleet" more ships, one after another, along the first
# one's wall. Then the whole fleet, the first ship too, cruises about.
func bring_in_fleet(first: Node3D, this_run: int) -> void:
	var near: Vector3 = first.global_position if is_instance_valid(first) else Sea.players_middle(self)
	var count := randi_range(min_fleet, max_fleet)
	var fleet: Array[Node3D] = []  # the ships that follow the first one
	for i in count:
		# No room by the wall yet (a narrow river mouth, say): wait for the
		# ships ahead to sail clear, for up to MAX_ENTRY_WAITS tries.
		var entry := {}
		for attempt in MAX_ENTRY_WAITS:
			entry = find_entry(near, [entry_side])
			if not entry.is_empty():
				break
			await get_tree().create_timer(ENTRY_WAIT).timeout
			if run != this_run:
				return
		if entry.is_empty():
			entry = find_entry(near, [])  # that wall stays full: any wall will do
		if entry.is_empty():
			break
		var ship := bring_in(entry)
		var inside: Vector3 = entry.spot + entry.inward * SAIL_IN
		if Sea.has_room(self, inside, ENTRY_ROOM):
			ship.captain.destination = inside
		fleet.append(ship)
		if fleet.size() == 1:
			announce_when_seen(fleet, this_run)
		await get_tree().create_timer(ARRIVAL_GAP).timeout
		if run != this_run:
			return
	if is_instance_valid(first) and first.captain:
		first.captain.destination = null  # the fleet's here: off it goes


# Shows the fleet's banner once one of `fleet` (filled in as they arrive)
# is in view. Gives up if the event stops or they all sink unseen.
func announce_when_seen(fleet: Array[Node3D], this_run: int) -> void:
	while run == this_run:
		var afloat := fleet.filter(func(ship): return is_instance_valid(ship) and not ship.sinking)
		if afloat.is_empty():
			return
		for ship: Node3D in afloat:
			if in_view(ship.global_position):
				ship.show_banner(FLEET_BANNER)
				return
		await get_tree().create_timer(SEEN_CHECK).timeout


# True if `spot` is on a screen the players are watching: the main camera,
# or each half's camera in split screen (whichever are current).
func in_view(spot: Vector3) -> bool:
	for camera: Camera3D in get_tree().root.find_children("*", "Camera3D", true, false):
		if camera.current and camera.is_position_in_frustum(spot) \
				and camera.global_position.distance_to(spot) <= SEEN_DISTANCE:
			return true
	return false


# Puts a royal ship at `entry`, facing into the sea; with `french_colours`,
# it wears the French ship's tricolour instead of royal colours.
func bring_in(entry: Dictionary, french_colours := false) -> Node3D:
	var ship: Node3D = ship_scene.instantiate()
	ship.french_colours = french_colours
	ship.water = water
	ship.position = entry.spot + Vector3.UP * FLOAT_HEIGHT
	var inward: Vector3 = entry.inward
	ship.rotation.y = Sea.facing(inward)
	# Match the players' cannon knockback (the debug panel may change it).
	var player_ship := get_tree().get_first_node_in_group("ships")
	if player_ship:
		ship.recoil_kick = player_ship.recoil_kick
	ship.sank.connect(_on_ship_sank.bind(ship))
	get_parent().add_child(ship)
	ships.append(ship)
	return ship


# Removes every royal ship.
func take_away() -> void:
	run += 1
	for ship in ships:
		if is_instance_valid(ship):
			ship.queue_free()
	ships.clear()


# Once a ship has gone under, tidy it away; with none left, switch off.
func _on_ship_sank(sunk: Node3D) -> void:
	await get_tree().create_timer(sunk.sink_time + 0.5).timeout
	ships.erase(sunk)
	if ships.is_empty() and enabled:
		enabled = false


# The spot just inside a wall nearest `near` for a ship to come in by
# (see Sea.find_entry), or {}. `sides` limits which walls.
func find_entry(near: Vector3, sides: Array) -> Dictionary:
	return Sea.find_entry(self, near, ENTRY_ROOM, maxf(AWAY_FROM_SHIPS, ENTRY_SPACING), sides)


# Where the first ship stops: on the way from `entry` toward the players,
# FIRST_SHIP_STOPS short of them, in open water.
func stopping_place(entry: Dictionary) -> Vector3:
	var start_spot: Vector3 = entry.spot
	var toward: Vector3 = Sea.players_middle(self) - start_spot
	toward.y = 0.0
	var travel := maxf(toward.length() - FIRST_SHIP_STOPS, SAIL_IN)
	var direction: Vector3 = toward.normalized() if toward.length() > 0.1 else entry.inward
	while travel > 4.0:
		var spot: Vector3 = start_spot + direction * travel
		if Sea.has_room(self, spot, ENTRY_ROOM):
			return spot
		travel -= 4.0
	return entry.spot + entry.inward * 4.0

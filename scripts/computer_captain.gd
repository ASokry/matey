class_name ComputerCaptain
extends Node
## The computer's captain: sails a ship instead of a player. Put it on a
## ship (boat.gd) as a child and set the ship's `captain` to it; the ship
## then asks the captain for its controls instead of reading the keys.
##
## WHO USES IT
##   - Player 2's ship in a one player game (game_mode.gd adds it, set up
##     from the ship file, see SHIP FILE below).
##   - The French ship (french_ship.gd): peaceful at first, then aggressive
##     once it hoists the Jolly Roger.
##
## PERSONALITIES
##   aggressive : comes straight for the nearest enemy and fights it
##                side-on, firing broadsides. Never stops.
##   friendly   : sails along beside you, matching your course and speed,
##                and never fires first. Hit it and it fights back for
##                "Grudge Time" seconds, then calms down again.
##   explorer   : roams the sea from place to place and goes after any
##                bottle it sees. Leaves you alone unless you hit it: then
##                it fights back for "Grudge Time" seconds, like friendly.
##   On top of that, while `peaceful` is true it only cruises about and
##   never fires or fights back, whatever happens (the French ship before
##   it hoists the Jolly Roger).
##
## SHIP FILE
##   ships/computer.txt sets up the computer's ship in a one player game:
##   its top speed, cannon power, colour and personality. read_ship_file()
##   reads it; game_mode.gd applies it. The debug panel's "Computer" list
##   changes the personality during a battle (GameMode.computer_personality).
##
## HOW IT SAILS
##   boat.gd asks read_throttle(), read_steer() and wants_to_fire() for its
##   controls. With a captain, those answer from three "wishes" that think()
##   works out every physics tick, just before the ship moves:
##     throttle_wish : how much sail to set (-1 astern .. 1 full ahead)
##     steer_wish    : which way to turn (1 hard left .. -1 hard right)
##     fire_wish     : "fire_left", "fire_right", or "" for hold fire
##   So the ship obeys exactly the same rules as a player's: it can't sail
##   into the wind, it reloads, it runs aground.
##
## WHO IT FIGHTS
##   Whoever or whatever damaged it most recently, if it can: a ship that
##   shot or rammed it, or a kraken tentacle that struck it (the ship's
##   last_attacker, see boat.gd). Damage with nobody behind it (lightning,
##   a waterspout, the whirlpool) doesn't change its target. If it hasn't
##   been damaged yet, or its attacker has sunk or gone, it picks the
##   nearest enemy: a player's ship, or a ship that has turned pirate.
##   An aggressive captain switches to its latest attacker straight away;
##   a friendly or explorer one fights back against it for "Grudge Time".
##
## HOW IT FIGHTS
##   Far from its target, it sails straight at it. Within "Broadside Range"
##   it turns side-on so the cannons point at it, and fires the side it's on
##   whenever it's within "Aim Angle" of straight out of that side. It aims
##   a little ahead of a moving target ("Lead Time").
##   Wind: if the wind won't let it sail the course it wants (too close to
##     where the wind blows from), it takes the nearest course that it will,
##     zigzagging upwind like a player has to (sailable()).
##   Stuck (barely moving for "Stuck Time": against a rock, the beach,
##     another ship, or pointing into the wind): back off for a moment, then
##     sail off at an angle for a few seconds before trying again.

const PERSONALITIES := ["aggressive", "friendly", "explorer"]
## Where the computer's ship is set up for a one player game.
const SHIP_FILE := "res://ships/computer.txt"

## How it behaves: "aggressive", "friendly" or "explorer" (see above).
@export_enum("aggressive", "friendly", "explorer") var personality := "aggressive"

@export_group("Sailing")
## How much sail it sets while cruising (0..1). Less than full, so it
## looks like it's in no hurry.
@export_range(0.0, 1.0) var cruise_throttle := 0.6
## How much sail it sets while circling its target, side-on.
@export_range(0.0, 1.0) var attack_throttle := 0.6
## Barely moving for this many seconds counts as stuck.
@export var stuck_time := 2.0
## Cruising waypoints are picked within this distance of the middle of the
## sea: anywhere, keeping off the walls (see sea.gd).
@export var wander_extent := Sea.SPOT_EXTENT

@export_group("Fighting")
## Within this distance of its target it turns side-on and fights; farther
## away it sails straight at it.
@export var broadside_range := 4.5
## Closer than this it turns away a little, so it doesn't just ram.
@export var too_close := 2.5
## It only fires at a target closer than this (about a cannonball's reach).
@export var fire_range := 6.5
## How far off straight out of the side (degrees) a target may be and still
## be fired at.
@export_range(0.0, 90.0) var aim_angle := 20.0
## Seconds ahead it aims at a moving target (where it will be, not where
## it is).
@export var lead_time := 0.5

@export_group("Personality")
## Friendly and explorer: seconds it fights back after being hit.
@export var grudge_time := 20.0
## Explorer: goes after bottles closer than this.
@export var bottle_sight := 15.0
## Friendly: how far from your ship it likes to sail.
@export var escort_distance := 5.0

# A waypoint this close counts as reached.
const ARRIVED := 2.0
# New waypoints are at least this far away, so it actually goes somewhere.
const MIN_WAYPOINT_DISTANCE := 8.0
# Room a waypoint needs around it (see Sea.has_room).
const WAYPOINT_CLEARANCE := 2.5
const WAYPOINT_TRIES := 30
# Slower than this (units per second), while trying to sail, counts as stuck.
const STUCK_SPEED := 0.4
# Getting unstuck: back off for BACK_OFF_TIME, then sail at TACK_ANGLE off
# the course it wanted until TACK_TIME is up.
const TACK_TIME := 3.5
const BACK_OFF_TIME := 1.0
const TACK_ANGLE := deg_to_rad(70.0)
# Turning: a course this far off (radians) or more gets full rudder; less
# gets less, so it eases onto its course instead of wobbling past it.
const FULL_RUDDER_ANGLE := 0.4
# Facing more than this far away from its course, it eases off the sail so
# it turns in a tighter circle.
const SHARP_TURN := deg_to_rad(90.0)
const SHARP_TURN_THROTTLE := 0.3
# Wind: a course at least this fast, compared with the best course, counts
# as sailable (see sailable()). Straight into the wind a ship makes half
# speed, so it'd rather zigzag than crawl straight there. Two side-on
# courses within SAME_WIND of each other count as just as good.
const GOOD_ENOUGH_WIND := 0.7
const SAME_WIND := 0.15

## While true it only cruises: never fires, never fights back.
var peaceful := false
# The ship it sails (its parent, a boat.gd).
var ship: Node3D = null
# The ship it's fighting, or null.
var target: Node3D = null
# Where it's cruising to.
var waypoint := Vector3.ZERO
# What it wants to do this tick (see HOW IT SAILS above).
var throttle_wish := 0.0
var steer_wish := 0.0
var fire_wish := ""
# Getting unstuck: seconds it's been stuck, seconds of tacking left, and
# which way it turns off (1 = left, -1 = right; swaps each time).
var stuck_timer := 0.0
var tack_left := 0.0
var tack_side := 1.0
# Friendly and explorer: seconds left of fighting back after being hit.
var grudge_left := 0.0
# The ship's hits last tick, to notice new ones.
var hits_before := 0


func _ready() -> void:
	ship = get_parent()
	# Think before the ship moves each tick, so it sails on fresh wishes.
	process_physics_priority = -1
	hits_before = ship.hits
	pick_waypoint()


func _physics_process(delta: float) -> void:
	fire_wish = ""
	if ship.sinking or ship.thrown:
		throttle_wish = 0.0
		steer_wish = 0.0
		return
	think(delta)


# =============================================================================
# DECIDING
# =============================================================================

# Works out this tick's wishes.
func think(delta: float) -> void:
	notice_hits(delta)

	# The course it wants, from its personality.
	var course: Vector3
	if wants_a_fight():
		if not is_still_a_target(target):
			target = nearest_enemy()
		course = hunt() if target else cruise()
	elif peaceful:
		course = cruise()
	elif personality == "friendly":
		course = escort()
	elif personality == "explorer":
		course = explore()
	else:
		course = cruise()  # aggressive with nobody left to fight

	# The wind may not allow that course: take the nearest one it does.
	course = sailable(course)

	# Getting unstuck overrides that for a while.
	watch_for_stuck(delta)
	if tack_left > 0.0:
		tack_left -= delta
		course = course.rotated(Vector3.UP, TACK_ANGLE * tack_side)
		if tack_left > TACK_TIME - BACK_OFF_TIME:
			throttle_wish = -1.0  # backing off first
		else:
			throttle_wish = 1.0

	# Turn toward the course; ease off the sail if it's far behind us.
	var off_course := flat(-ship.global_transform.basis.z).signed_angle_to(course, Vector3.UP)
	steer_wish = clampf(off_course / FULL_RUDDER_ANGLE, -1.0, 1.0)
	if absf(off_course) > SHARP_TURN and throttle_wish > 0.0:
		throttle_wish = minf(throttle_wish, SHARP_TURN_THROTTLE)


# True while it should be fighting: always when aggressive, and for a while
# after being hit when friendly or an explorer. Never while peaceful.
func wants_a_fight() -> bool:
	if peaceful:
		return false
	return personality == "aggressive" or grudge_left > 0.0


# A new hit turns it on whoever did it (the ship's last_attacker), if that's
# something it can fight. Friendly and explorer: it also starts (or
# restarts) a grudge, so it fights back for a while.
func notice_hits(delta: float) -> void:
	grudge_left = maxf(grudge_left - delta, 0.0)
	if ship.hits > hits_before and not peaceful:
		if is_still_a_target(ship.last_attacker):
			target = ship.last_attacker
		elif not is_still_a_target(target):
			target = nearest_enemy()
		if personality != "aggressive":
			grudge_left = grudge_time
	hits_before = ship.hits  # repairs lower it, which isn't a hit


# Cruising: head for the waypoint, picking a new one on arrival.
# Returns the course (a flat direction).
func cruise() -> Vector3:
	if Sea.flat_distance(ship.global_position, waypoint) < ARRIVED:
		pick_waypoint()
	throttle_wish = cruise_throttle
	return flat(waypoint - ship.global_position)


# Friendly: sail beside the nearest player's ship, the same way and about
# as fast, "Escort Distance" away. Returns the course.
func escort() -> Vector3:
	var friend := nearest_player()
	if friend == null:
		return cruise()
	var to_friend := flat(friend.global_position - ship.global_position)
	var distance := Sea.flat_distance(friend.global_position, ship.global_position)
	var heading := flat(-friend.global_transform.basis.z)
	if distance > escort_distance * 1.5:
		throttle_wish = 1.0
		return to_friend  # fallen behind: catch up
	if distance < escort_distance * 0.6:
		throttle_wish = 0.5
		return flat(heading - to_friend)  # too close: ease away, same way
	# Alongside: the same course, drifting in or out to the right distance,
	# and the same speed (a little more if it's falling behind).
	var gap := distance - escort_distance
	throttle_wish = clampf(friend.speed / ship.move_speed + gap * 0.1, 0.0, 1.0)
	return flat(heading + to_friend * gap * 0.2)


# Explorer: go after the nearest bottle in sight, otherwise roam the sea.
# Returns the course.
func explore() -> Vector3:
	var bottle := nearest_bottle()
	if bottle:
		throttle_wish = 1.0
		return flat(bottle.global_position - ship.global_position)
	return cruise()


# Fighting: close in on the target, then fight side-on. Also decides
# whether to fire. Returns the course (a flat direction).
func hunt() -> Vector3:
	# Aim where the target will be, not where it is.
	var moving: Vector3 = target.get("velocity") if target.get("velocity") != null else Vector3.ZERO
	var aim: Vector3 = target.global_position + moving * lead_time
	var toward := flat(aim - ship.global_position)
	var distance := Sea.flat_distance(ship.global_position, aim)
	aim_cannons(toward, distance)

	if distance > broadside_range + 1.5:
		throttle_wish = 1.0
		return toward  # far away: sail straight at it

	# Close: side-on to it. Of the two side-on courses, take the one the
	# wind fills the sails better on; if that's about the same, the one
	# nearer where we're already facing, so we don't turn right round.
	var side_on := toward.cross(Vector3.UP)
	var other_power: float = ship.speed_with_wind(-side_on) - ship.speed_with_wind(side_on)
	if other_power > SAME_WIND or (other_power > -SAME_WIND \
			and side_on.dot(flat(-ship.global_transform.basis.z)) < 0.0):
		side_on = -side_on
	if distance < too_close:
		side_on = (side_on - toward * 0.7).normalized()  # veer away a little
	elif distance > broadside_range:
		side_on = (side_on + toward * 0.5).normalized()  # edge in a little
	throttle_wish = attack_throttle
	return side_on


# Fires the side the target is on if it's in range and near enough to
# straight out of that side. (boat.gd still makes each side reload.)
func aim_cannons(toward: Vector3, distance: float) -> void:
	if distance > fire_range:
		return
	var starboard := flat(ship.global_transform.basis.x)  # our right
	var across := toward.dot(starboard)  # 1 = dead right, -1 = dead left
	if absf(across) >= cos(deg_to_rad(aim_angle)):
		fire_wish = "fire_right" if across > 0.0 else "fire_left"


# `course`, or if the wind makes that slow (too close to where it blows
# from), the nearest course either side that's quicker: the
# ship zigzags upwind ("tacking"), just as a player has to. Without wind
# (or with the wind off), every course is fine.
func sailable(course: Vector3) -> Vector3:
	var best_power := 0.0
	for step in range(0, 360, 15):
		best_power = maxf(best_power, ship.speed_with_wind(course.rotated(Vector3.UP, deg_to_rad(step))))
	if best_power <= 0.0:
		return course  # a flat calm: no course is better than another
	# Try turning off 15, 30, ... degrees, the side we're already facing first.
	var facing_side := signf(course.signed_angle_to(flat(-ship.global_transform.basis.z), Vector3.UP))
	if facing_side == 0.0:
		facing_side = 1.0
	for step in range(0, 181, 15):
		for side in [facing_side, -facing_side]:
			var option := course.rotated(Vector3.UP, deg_to_rad(step) * side)
			if ship.speed_with_wind(option) >= best_power * GOOD_ENOUGH_WIND:
				return option
	return course


# Counts how long it's been barely moving while trying to sail, and starts
# getting unstuck once that's "Stuck Time".
func watch_for_stuck(delta: float) -> void:
	if tack_left > 0.0 or absf(throttle_wish) < 0.1 or ship.velocity.length() > STUCK_SPEED:
		stuck_timer = 0.0
		return
	stuck_timer += delta
	if stuck_timer >= stuck_time:
		stuck_timer = 0.0
		tack_left = TACK_TIME
		tack_side = -tack_side
		if not wants_a_fight():
			pick_waypoint()  # probably something in the way: go elsewhere


# =============================================================================
# THE SHIP FILE
# =============================================================================

# Reads a ship file (see ships/computer.txt): one setting per line, a name
# then its value, notes after a # (a # followed by six hex digits is a
# colour, not a note). Returns the settings it found:
# {"top speed": float, "cannon power": int, "color": Color,
#  "personality": String}. Settings missing from the file are left out, and
# a line it doesn't understand is skipped with a warning.
static func read_ship_file(path: String = SHIP_FILE) -> Dictionary:
	var settings := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("No ship file at %s: the computer's ship keeps its own settings." % path)
		return settings
	# A note starts at a # -- unless it's a hex colour like #3080ff.
	var note := RegEx.create_from_string("#(?![0-9a-fA-F]{6}([0-9a-fA-F]{2})?\\b).*$")
	var number := 0
	while not file.eof_reached():
		number += 1
		var line := note.sub(file.get_line(), "").strip_edges()
		if line.is_empty():
			continue
		var lower := line.to_lower()
		if lower.begins_with("top speed"):
			settings["top speed"] = maxf(line.substr(9).strip_edges().to_float(), 0.1)
		elif lower.begins_with("cannon power"):
			settings["cannon power"] = maxi(line.substr(12).strip_edges().to_int(), 0)
		elif lower.begins_with("colour") or lower.begins_with("color"):
			var value := line.substr(6 if lower.begins_with("colour") else 5).strip_edges()
			var color := Color.from_string(value.replace(" ", "_"), Color(0, 0, 0, 0))
			if color.a == 0.0:
				push_warning("%s line %d: don't know the colour '%s'." % [path, number, value])
			else:
				settings["color"] = color
		elif lower.begins_with("personality"):
			var value := lower.substr(11).strip_edges()
			if value in PERSONALITIES:
				settings["personality"] = value
			else:
				push_warning("%s line %d: personality should be one of %s." % [path, number, ", ".join(PERSONALITIES)])
		else:
			push_warning("%s line %d: don't understand '%s'." % [path, number, line])
	return settings


# =============================================================================
# HELPERS
# =============================================================================

# A spot of open water to cruise to, away from where it is now.
func pick_waypoint() -> void:
	for attempt in WAYPOINT_TRIES:
		var spot := Vector3(randf_range(-wander_extent, wander_extent), 0.0,
			randf_range(-wander_extent, wander_extent))
		if Sea.flat_distance(spot, ship.global_position) >= MIN_WAYPOINT_DISTANCE \
				and Sea.has_room(ship, spot, WAYPOINT_CLEARANCE):
			waypoint = spot
			return
	waypoint = Vector3.ZERO  # nothing found: head for the middle for now


# The nearest ship still afloat that it would fight: a player's ship, or a
# computer ship that has turned hostile (the pirates). Never its own. Or null.
func nearest_enemy() -> Node3D:
	return nearest_ship(func(other): return other.player > 0 or other.get("hostile") == true)


# The nearest player's ship (not its own) still afloat, or null.
func nearest_player() -> Node3D:
	return nearest_ship(func(other): return other.player > 0)


# The nearest ship still afloat, other than its own, that `wanted(ship)`
# says yes to; or null.
func nearest_ship(wanted: Callable) -> Node3D:
	var nearest: Node3D = null
	for other: Node3D in get_tree().get_nodes_in_group("ships"):
		if other == ship or not is_still_fighting(other) or not wanted.call(other):
			continue
		if nearest == null or Sea.flat_distance(other.global_position, ship.global_position) \
				< Sea.flat_distance(nearest.global_position, ship.global_position):
			nearest = other
	return nearest


# The nearest bottle within "Bottle Sight", or null.
func nearest_bottle() -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := bottle_sight
	for bottle: Node3D in get_tree().get_nodes_in_group("pickups"):
		var distance := Sea.flat_distance(bottle.global_position, ship.global_position)
		if distance < nearest_distance:
			nearest = bottle
			nearest_distance = distance
	return nearest


# True if `other` can still be fought: a ship still in the battle, or a
# kraken tentacle that isn't sinking back down or beaten. Never its own ship.
func is_still_a_target(other: Node3D) -> bool:
	if not is_instance_valid(other) or other == ship:
		return false
	if other.is_in_group("ships"):
		return not other.sinking
	return other.get("state") != null and other.state != "leaving"


# True if `other` is still in the battle (not sunk, sinking or removed).
func is_still_fighting(other: Node3D) -> bool:
	return is_instance_valid(other) and other.is_in_group("ships") and not other.sinking


# `direction` flattened onto the water and made length 1.
func flat(direction: Vector3) -> Vector3:
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.001 else Vector3.FORWARD

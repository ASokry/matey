class_name ComputerCaptain
extends Node
## The computer's captain: sails a ship instead of a player.
##
## HOW TO USE
##   Add it as a child of a ship (boat.gd) and set the ship's `captain` to it.
##   boat.gd then reads throttle_wish, steer_wish and fire_wish instead of
##   the keys, so the ship follows a player's rules (wind, reloads, running
##   aground). Used for Player 2 in a one player game (game_mode.gd, set up
##   from ships/computer.txt), the French ship and the Royal fleet.
##
## PERSONALITIES
##   aggressive : hunts the nearest enemy and fights it side-on with broadsides.
##   friendly   : sails beside you, never fires first. Hit it and it fights
##                back for "Grudge Time" seconds. With `escorting` set, it
##                sails beside that ship instead (an admiral's escort,
##                high_scorers.gd).
##   explorer   : roams the sea. While bottles are switched on, about once a
##                minute ("Bottle Hunt Gap") it has a "Bottle Hunt Chance"
##                of going after the nearest bottle, anywhere, until it has
##                it. Fights back like friendly.
##   fleet      : the Royal Battle Fleet (royal_ship.gd). Cruises, and fights
##                only a kraken tentacle, a pirate (a ship that has hoisted
##                the Jolly Roger) or whoever attacks any ship of the fleet:
##                the whole fleet turns on them for "Grudge Time" seconds.
##   While `peaceful` is true it only cruises and never fires, whatever happens.
##
## SIDES
##   Pirates (any ship flying the Jolly Roger: the pirate fleet, and the
##   French ship once she hoists it) are one side and never fight each other.
##   They hunt every other ship that isn't peaceful: the players, the Royal
##   fleet, the high scorers. When a pirate is hit, every pirate in that sea
##   turns on the attacker (come_to_aid). The Royal fleet attacks pirates
##   on sight.
##
## SAILING IN
##   Set `destination` and it sails there before anything else it would
##   rather do (fighting still comes first). With `hold_at_destination` it
##   then stops there until `destination` is cleared; without, it carries on.
##
## TARGETS
##   It fights whatever damaged it last (the ship's last_attacker: a ship or a
##   kraken tentacle), else the nearest enemy: for a pirate, the nearest ship
##   that isn't a pirate (see SIDES); for anyone else, a player's ship or a
##   pirate.
##   Damage with nobody behind it (lightning, waterspouts) changes nothing.
##
## FIGHTING
##   Far off it sails straight at the target; within "Broadside Range" it turns
##   side-on and fires when the target is within "Aim Angle" of abeam, aiming
##   "Lead Time" ahead, but holds fire while an ally is in the way
##   (ally_in_line()). If the wind won't allow a course it tacks (sailable()).
##
## STEERING CLEAR
##   It looks "Look Ahead" units along its course and turns to the nearest
##   clear course if land is in the way (steer_clear()). Stuck anyway for
##   "Stuck Time", it backs straight off, then sails off at an angle.
##   An explorer that gets stuck going for a bottle leaves that bottle alone.

const PERSONALITIES := ["aggressive", "friendly", "explorer"]
## Group of every fleet captain, so one ship's attacker becomes all of theirs.
const FLEET_GROUP := "fleet_captains"
# How near the line of fire an ally can be before it holds fire (a hull's
# length and a bit: a broadside fires from along the whole side).
const ALLY_CLEARANCE := 3.0
## Where the computer's ship is set up for a one player game.
const SHIP_FILE := "res://ships/computer.txt"

## How it behaves (see PERSONALITIES in the header).
@export_enum("aggressive", "friendly", "explorer") var personality := "aggressive"

@export_group("Sailing")
## Sail set while cruising (0..1): less than full, so it's in no hurry.
@export_range(0.0, 1.0) var cruise_throttle := 0.6
## Sail set while circling its target, side-on.
@export_range(0.0, 1.0) var attack_throttle := 0.6
## Seconds of barely moving that count as stuck.
@export var stuck_time := 2.0
## How far ahead it looks for land, in units.
@export var look_ahead := 4.5

@export_group("Fighting")
## Within this distance it turns side-on to fight; farther, it sails straight at the target.
@export var broadside_range := 4.5
## Closer than this it veers away a little, so it doesn't just ram.
@export var too_close := 2.5
## It only fires at a target closer than this (about a cannonball's reach).
@export var fire_range := 6.5
## How far (degrees) off straight out of the side a target can be and still be fired at.
@export_range(0.0, 90.0) var aim_angle := 20.0
## Seconds ahead it aims at a moving target.
@export var lead_time := 0.5

@export_group("Personality")
## Friendly and explorer: seconds it fights back after being hit.
@export var grudge_time := 20.0
## Explorer: average seconds between its tries at going bottle hunting
## (each gap is random, 0.5x to 1.5x).
@export var bottle_hunt_gap := 60.0
## Explorer: the chance (0 to 1) each try sends it after a bottle.
@export_range(0.0, 1.0) var bottle_hunt_chance := 0.3
## Friendly: how far from your ship it likes to sail.
@export var escort_distance := 5.0
## Friendly: the ship to sail beside; null = the nearest player's.
var escorting: Node3D = null

# Waypoints: this close counts as arrived; new ones are at least
# MIN_WAYPOINT_DISTANCE away and need WAYPOINT_CLEARANCE of open water.
const ARRIVED := 2.0
const MIN_WAYPOINT_DISTANCE := 8.0
const WAYPOINT_CLEARANCE := 2.5
const WAYPOINT_TRIES := 30
# Slower than this (units/s) while trying to sail counts as stuck.
const STUCK_SPEED := 0.4
# Getting unstuck: back straight off for BACK_OFF_TIME, then sail TACK_ANGLE
# off course until TACK_TIME is up.
const TACK_TIME := 3.5
const BACK_OFF_TIME := 1.5
const TACK_ANGLE := deg_to_rad(70.0)
# Steering clear: land is looked for at LOOK_POINTS points along a course,
# each also LOOK_WIDTH either side (a little wider than the hull), and
# courses up to LOOK_TURN_STEPS × LOOK_TURN either side are tried. It looks
# again every LOOK_INTERVAL seconds, keeping the same turn in between.
const LOOK_POINTS := 3
const LOOK_WIDTH := 0.7
const LOOK_TURN := deg_to_rad(20.0)
const LOOK_TURN_STEPS := 8
const LOOK_INTERVAL := 0.1
# Once it has turned one way round something, it keeps to that side for
# KEEP_SIDE_TIME so it doesn't dither between the two.
const KEEP_SIDE_TIME := 3.0
# Seconds an explorer leaves alone a bottle it got stuck going for.
const GIVE_UP_TIME := 20.0
# Courses this far off (radians) or more get full rudder; less gets less,
# so it eases onto its course instead of wobbling past it.
const FULL_RUDDER_ANGLE := 0.4
# Facing more than SHARP_TURN away from its course, it eases off the sail
# to turn in a tighter circle.
const SHARP_TURN := deg_to_rad(90.0)
const SHARP_TURN_THROTTLE := 0.3
# Wind (see sailable()): a course at least GOOD_ENOUGH_WIND as fast as the
# best one is sailable. Into the wind a ship makes half speed, so it would
# rather zigzag than crawl. Side-on courses within SAME_WIND count as equal.
const GOOD_ENOUGH_WIND := 0.7
const SAME_WIND := 0.15

## While true it only cruises: never fires, never fights back.
var peaceful := false
## Where to sail first (see SAILING IN), or null.
var destination = null
## True: stop at `destination` and wait there.
var hold_at_destination := false
# Fleet: who attacked the fleet (fought while grudge_left lasts).
var grudge_target: Node3D = null
var ship: Node3D = null  # the ship it sails (its parent)
var target: Node3D = null  # what it's fighting, or null
var waypoint := Vector3.ZERO  # where it's cruising to
# This tick's controls, read by boat.gd: throttle -1 (astern) .. 1,
# steer 1 (hard left) .. -1 (hard right), fire "fire_left", "fire_right" or "".
var throttle_wish := 0.0
var steer_wish := 0.0
var fire_wish := ""
# Getting unstuck: seconds stuck so far, seconds of tacking left, and which
# way it turns off (1 = left, -1 = right; swaps each time).
var stuck_timer := 0.0
var tack_left := 0.0
var tack_side := 1.0
# Friendly and explorer: seconds left of fighting back after being hit.
var grudge_left := 0.0
# The ship's hit count last tick, to notice new hits.
var hits_before := 0
# Explorer: true while bottle hunting, and seconds to its next try.
var bottle_hunting := false
var bottle_hunt_left := 0.0
# Explorer: a bottle it got stuck going for, and seconds left leaving it alone.
var given_up_bottle: Node3D = null
var give_up_left := 0.0
# How far off what it's heading for is, so it doesn't look for land past it.
# Set each tick by whichever of sail_in(), cruise(), escort(), explore() or
# hunt() picks the course.
var goal_distance := INF
# Steering clear: the side it last turned to (1 left, -1 right, 0 none) and
# seconds left keeping to it.
var clear_side := 0.0
var keep_side_left := 0.0
# Steering clear: the turn off course it picked last look, and seconds to
# the next look.
var clear_turn := 0.0
var next_look_left := 0.0


func _ready() -> void:
	ship = get_parent()
	if personality == "fleet":
		add_to_group(FLEET_GROUP)
	# Think before the ship moves each tick, so it sails on fresh wishes.
	process_physics_priority = -1
	hits_before = ship.hits
	bottle_hunt_left = bottle_hunt_gap * randf_range(0.5, 1.5)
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
	give_up_left = maxf(give_up_left - delta, 0.0)
	keep_side_left = maxf(keep_side_left - delta, 0.0)
	next_look_left -= delta
	goal_distance = INF

	var course: Vector3
	if grudge_left > 0.0 and personality != "aggressive" and personality != "fleet" \
			and not (is_still_a_target(target) and may_fight(target)):
		grudge_left = 0.0  # whoever it had the grudge against is gone
	if wants_a_fight():
		if not is_still_a_target(target) or not may_fight(target):
			target = enemy_to_fight()
		course = hunt() if target else cruise()
	elif destination != null:
		target = null  # nothing to fight (a fleet's grudge has passed)
		course = sail_in()
	elif peaceful or personality == "fleet":
		target = null
		course = cruise()
	elif personality == "friendly":
		course = escort()
	elif personality == "explorer":
		course = explore(delta)
	else:
		course = cruise()  # aggressive with nobody left to fight

	course = sailable(course)

	# Getting unstuck overrides that for a while.
	watch_for_stuck(delta)
	if tack_left > TACK_TIME - BACK_OFF_TIME:
		# Backing off first, straight: turning could swing an end into land.
		tack_left -= delta
		throttle_wish = -1.0
		steer_wish = 0.0
		return
	if tack_left > 0.0:
		tack_left -= delta
		course = course.rotated(Vector3.UP, TACK_ANGLE * tack_side)
		throttle_wish = 1.0
	course = steer_clear(course)

	# Steer toward the course, easing off the sail for a sharp turn.
	var off_course := ship_heading().signed_angle_to(course, Vector3.UP)
	steer_wish = clampf(off_course / FULL_RUDDER_ANGLE, -1.0, 1.0)
	if absf(off_course) > SHARP_TURN and throttle_wish > 0.0:
		throttle_wish = minf(throttle_wish, SHARP_TURN_THROTTLE)


# True while it should be fighting: always when aggressive, and for a while
# after being hit when friendly or an explorer. Never while peaceful.
func wants_a_fight() -> bool:
	if peaceful:
		return false
	if personality == "fleet":
		return fleet_enemy() != null or (grudge_left > 0.0 and is_still_a_target(grudge_target))
	return personality == "aggressive" or grudge_left > 0.0


# Whom to fight now: for the fleet, whoever attacked it (while the grudge
# lasts), else a tentacle or a pirate; for the rest, the nearest enemy.
func enemy_to_fight() -> Node3D:
	if personality != "fleet":
		return nearest_enemy()
	if grudge_left > 0.0 and is_still_a_target(grudge_target):
		return grudge_target
	return fleet_enemy()


# The fleet fights only tentacles, pirates, and its attacker during a grudge.
func may_fight(other: Node3D) -> bool:
	if personality != "fleet":
		return true
	if grudge_left > 0.0 and other == grudge_target:
		return true
	var is_tentacle := not other.is_in_group("ships")  # the only other target
	return is_tentacle or other.get("hostile") == true


# Fleet: a kraken tentacle that's up, else the nearest pirate, else null.
func fleet_enemy() -> Node3D:
	var kraken := Sea.first(self, "kraken")  # kraken.gd
	var tentacle: Node3D = kraken.nearest_tentacle(ship.global_position) if kraken else null
	if is_still_a_target(tentacle):
		return tentacle
	return nearest_ship(func(other): return other.get("hostile") == true)


## Fleet: `attacker` hit one of the fleet, so this ship fights it too, for
## "Grudge Time" seconds (called on every fleet captain at once).
func rally(attacker: Node3D) -> void:
	grudge_target = attacker
	grudge_left = grudge_time
	target = attacker


# A new hit turns it on whoever did it (the ship's last_attacker), if it can
# be fought, and (unless aggressive) starts or restarts the grudge.
func notice_hits(delta: float) -> void:
	grudge_left = maxf(grudge_left - delta, 0.0)
	var was_hit: bool = ship.hits > hits_before
	hits_before = ship.hits  # repairs lower it, which isn't a hit
	if not was_hit:
		return
	if personality == "fleet":
		# The whole fleet turns on the attacker; a stray shot from one of
		# its own (or damage with nobody behind it) is let go.
		var attacker = ship.last_attacker  # untyped: it may have been freed
		if is_still_a_target(attacker) and not attacker.is_in_group("royal_fleet"):
			for member in Sea.nodes(ship, FLEET_GROUP):  # this sea's fleet only
				member.rally(attacker)
	elif not peaceful:
		# Damage with nobody behind it (lightning, a waterspout) changes
		# nothing, and nor does a bump or stray shot from an ally.
		if is_still_a_target(ship.last_attacker) and not is_ally(ship.last_attacker):
			target = ship.last_attacker
			if personality != "aggressive":
				grudge_left = grudge_time
			if is_pirate(ship):
				call_for_aid(ship.last_attacker)


# A pirate under attack: every other pirate in this sea turns on `attacker`.
func call_for_aid(attacker: Node3D) -> void:
	for other: Node3D in Sea.nodes(ship, "ships"):
		if other != ship and is_pirate(other) and other.captain != null:
			other.captain.come_to_aid(attacker)


## Another pirate is under attack by `attacker`: fight it (see SIDES).
func come_to_aid(attacker: Node3D) -> void:
	if peaceful or ship.sinking or not is_still_a_target(attacker) or is_ally(attacker):
		return
	target = attacker
	if personality != "aggressive":
		grudge_left = grudge_time


# sail_in(), cruise(), escort(), explore() and hunt() each set throttle_wish
# and return the course they want (a flat direction).

# Sailing in to `destination` (see SAILING IN): there, it either stops and
# waits, or forgets it and carries on as usual.
func sail_in() -> Vector3:
	var to_go := Sea.flat_distance(ship.global_position, destination)
	if to_go < ARRIVED * 2.0:
		if hold_at_destination:
			throttle_wish = 0.0
			goal_distance = 0.0
			return ship_heading()  # waiting: keep pointing the same way
		destination = null
		return cruise()
	throttle_wish = cruise_throttle
	goal_distance = to_go
	return flat(destination - ship.global_position)


# Cruising: head for the waypoint, picking a new one on arrival.
func cruise() -> Vector3:
	if Sea.flat_distance(ship.global_position, waypoint) < ARRIVED:
		pick_waypoint()
	throttle_wish = cruise_throttle
	goal_distance = Sea.flat_distance(ship.global_position, waypoint)
	return flat(waypoint - ship.global_position)


# Friendly: sail beside the nearest player's ship, the same way and about
# as fast, "Escort Distance" away.
func escort() -> Vector3:
	var friend: Node3D = escorting if is_still_a_target(escorting) else nearest_player()
	if friend == null:
		return cruise()
	var to_friend := flat(friend.global_position - ship.global_position)
	var distance := Sea.flat_distance(friend.global_position, ship.global_position)
	var heading := flat(-friend.global_transform.basis.z)
	goal_distance = distance
	if distance > escort_distance * 1.5:
		throttle_wish = 1.0
		return to_friend  # fallen behind: catch up
	if distance < escort_distance * 0.6:
		throttle_wish = 0.5
		return flat(heading - to_friend)  # too close: ease away, same way
	# Alongside: same course and speed, drifting toward the right distance.
	var gap := distance - escort_distance
	throttle_wish = clampf(friend.speed / ship.move_speed + gap * 0.1, 0.0, 1.0)
	return flat(heading + to_friend * gap * 0.2)


# Explorer: roam the sea, now and then going bottle hunting (see the header).
func explore(delta: float) -> Vector3:
	bottle_hunt_left -= delta
	if bottle_hunt_left <= 0.0:
		bottle_hunt_left = bottle_hunt_gap * randf_range(0.5, 1.5)
		if bottles_on() and randf() < bottle_hunt_chance:
			bottle_hunting = true
	var bottle := nearest_bottle() if bottle_hunting else null
	if bottle == null:
		bottle_hunting = false  # got it, or none left to get
		return cruise()
	throttle_wish = 1.0
	goal_distance = Sea.flat_distance(ship.global_position, bottle.global_position)
	return flat(bottle.global_position - ship.global_position)


# True if bottles are being dropped (the debug panel's "Bottles" switch).
func bottles_on() -> bool:
	var spawner := Sea.first(self, "bottle_spawner")
	return spawner != null and spawner.enabled


# Fighting: close in on the target, then fight side-on. Also decides
# whether to fire.
func hunt() -> Vector3:
	# Aim where the target will be. Tentacles have no velocity.
	var target_velocity = target.get("velocity")
	var moving: Vector3 = target_velocity if target_velocity != null else Vector3.ZERO
	var aim: Vector3 = target.global_position + moving * lead_time
	var toward := flat(aim - ship.global_position)
	var distance := Sea.flat_distance(ship.global_position, aim)
	goal_distance = distance
	aim_cannons(toward, distance)

	if distance > broadside_range + 1.5:
		throttle_wish = 1.0
		return toward  # far away: sail straight at it

	# Close: go side-on. Pick the side-on course with the better wind, or if
	# that's about equal, the one nearer our heading so we don't turn round.
	var side_on := toward.cross(Vector3.UP)
	var other_power: float = ship.speed_with_wind(-side_on) - ship.speed_with_wind(side_on)
	if other_power > SAME_WIND or (other_power > -SAME_WIND \
			and side_on.dot(ship_heading()) < 0.0):
		side_on = -side_on
	if distance < too_close:
		side_on = (side_on - toward * 0.7).normalized()  # veer away a little
	elif distance > broadside_range:
		side_on = (side_on + toward * 0.5).normalized()  # edge in a little
	throttle_wish = attack_throttle
	return side_on


# Fires the side the target is on if it's in range and near enough to
# abeam. (boat.gd still makes each side reload.)
func aim_cannons(toward: Vector3, distance: float) -> void:
	if distance > fire_range:
		return
	var starboard := flat(ship.global_transform.basis.x)  # our right
	var across := toward.dot(starboard)  # 1 = dead right, -1 = dead left
	if absf(across) < cos(deg_to_rad(aim_angle)):
		return
	var side := 1.0 if across > 0.0 else -1.0
	if not ally_in_line(starboard * side):
		fire_wish = "fire_right" if side > 0.0 else "fire_left"


# True if an ally (is_ally) is anywhere a broadside fired out of the side
# `out` could hit: within ALLY_CLEARANCE of that line, out to past the guns'
# reach (the balls fly on past a target they miss). It holds fire rather
# than hit a friend.
func ally_in_line(out: Vector3) -> bool:
	for other: Node3D in Sea.nodes(ship, "ships"):
		if other == ship or other == target or other.sinking or not is_ally(other):
			continue
		var to_other := other.global_position - ship.global_position
		to_other.y = 0.0
		var along := to_other.dot(out)
		if along > 0.0 and along < fire_range * 2.0 \
				and (to_other - out * along).length() < ALLY_CLEARANCE:
			return true
	return false


# `course`, or if the wind makes that too slow (too near where it blows
# from), the nearest course either side that's quick enough: the ship
# zigzags upwind ("tacking"), just as a player has to.
func sailable(course: Vector3) -> Vector3:
	if not ship.has_wind():
		return course  # no wind: every course is as fast as any other
	# Courses to try, nearest first: 0, 15, 30 ... 180 degrees off, the side
	# it's facing first. They go all the way round, so the same pass finds
	# the best speed.
	var facing_side := signf(course.signed_angle_to(ship_heading(), Vector3.UP))
	if facing_side == 0.0:
		facing_side = 1.0
	var options: Array[Vector3] = []
	var speeds: Array[float] = []
	var best_power := 0.0
	for step in range(0, 181, 15):
		for side in [facing_side, -facing_side]:
			if (step == 0 or step == 180) and side != facing_side:
				continue  # straight on and straight back have no other side
			var option := course.rotated(Vector3.UP, deg_to_rad(step) * side)
			var speed: float = ship.speed_with_wind(option)
			options.append(option)
			speeds.append(speed)
			best_power = maxf(best_power, speed)
	if best_power <= 0.0:
		return course  # a flat calm: no course is better than another
	for i in options.size():
		if speeds[i] >= best_power * GOOD_ENOUGH_WIND:
			return options[i]
	return course


# Starts getting unstuck after "Stuck Time" of barely moving while trying
# to sail: backs off, then tacks away on whichever side has more open water.
func watch_for_stuck(delta: float) -> void:
	if tack_left > 0.0 or absf(throttle_wish) < 0.1 or ship.velocity.length() > STUCK_SPEED:
		stuck_timer = 0.0
		return
	stuck_timer += delta
	if stuck_timer < stuck_time:
		return
	stuck_timer = 0.0
	tack_left = TACK_TIME
	var heading := ship_heading()
	tack_side = 1.0 if open_distance(heading.rotated(Vector3.UP, TACK_ANGLE)) \
		>= open_distance(heading.rotated(Vector3.UP, -TACK_ANGLE)) else -1.0
	if wants_a_fight():
		return
	if bottle_hunting:
		var bottle := nearest_bottle()
		if bottle:
			given_up_bottle = bottle  # can't get to it: leave it a while
			give_up_left = GIVE_UP_TIME
	pick_waypoint()  # probably something in the way: go elsewhere


# `course` if there's open water along it for "Look Ahead" (or up to what
# it's heading for, if nearer), else the nearest course either side that has.
# It tries the side it turned to last, else the side it's facing, first.
# With no clear course at all, the one with the most open water.
func steer_clear(course: Vector3) -> Vector3:
	if next_look_left <= 0.0:
		next_look_left = LOOK_INTERVAL
		clear_turn = pick_clear_turn(course)
	return course.rotated(Vector3.UP, clear_turn)


# The turn off `course` that steer_clear() wants (0 = keep to it).
func pick_clear_turn(course: Vector3) -> float:
	var reach := minf(look_ahead, goal_distance)
	if open_distance(course, reach) >= reach:
		return 0.0
	var first_side := clear_side
	if keep_side_left <= 0.0 or first_side == 0.0:
		first_side = signf(course.signed_angle_to(ship_heading(), Vector3.UP))
		if first_side == 0.0:
			first_side = 1.0
	var best_turn := 0.0
	var best_open := 0.0
	for step in range(1, LOOK_TURN_STEPS + 1):
		for side in [first_side, -first_side]:
			var turn: float = LOOK_TURN * step * side
			var open := open_distance(course.rotated(Vector3.UP, turn), look_ahead)
			if open >= look_ahead:
				clear_side = side
				keep_side_left = KEEP_SIDE_TIME
				return turn
			if open > best_open:
				best_turn = turn
				best_open = open
	return best_turn


# How far along `direction` the water stays open, up to `reach`: land is
# looked for at LOOK_POINTS evenly spaced points, each with one LOOK_WIDTH
# to either side, so the hull fits through.
func open_distance(direction: Vector3, reach: float = look_ahead) -> float:
	var spacing := reach / LOOK_POINTS
	var across := direction.cross(Vector3.UP) * LOOK_WIDTH
	var sides := [Vector3.ZERO, across, -across]
	for i in range(1, LOOK_POINTS + 1):
		var spot := ship.global_position + direction * spacing * i
		for side in sides:
			if not Sea.is_open_water(ship, spot + side):
				return spacing * (i - 1)
	return reach


# =============================================================================
# THE SHIP FILE
# =============================================================================

# Reads a ship file (see ships/*.txt): one "name value" per line, notes
# after a # (but #3080ff is a colour). Returns the settings found:
# {"hit points": int, "top speed": float, "cannon power": int,
#  "color": Color, "personality": String}.
# Missing settings are left out; lines it can't read are skipped with a warning.
static func read_ship_file(path: String = SHIP_FILE) -> Dictionary:
	var settings := {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("No ship file at %s: the ship keeps its own settings." % path)
		return settings
	# A note starts at a #, unless it's a hex colour like #3080ff.
	var note := RegEx.create_from_string("#(?![0-9a-fA-F]{6}([0-9a-fA-F]{2})?\\b).*$")
	var number := 0
	while not file.eof_reached():
		number += 1
		var line := note.sub(file.get_line(), "").strip_edges()
		if line.is_empty():
			continue
		var lower := line.to_lower()
		if lower.begins_with("hit points"):
			settings["hit points"] = maxi(line.substr(10).strip_edges().to_int(), 1)
		elif lower.begins_with("top speed"):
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
		var extent := Sea.spot_extent(self)  # anywhere on the sea, off the walls
		var spot := Vector3(randf_range(-extent, extent), 0.0, randf_range(-extent, extent))
		if Sea.flat_distance(spot, ship.global_position) >= MIN_WAYPOINT_DISTANCE \
				and Sea.has_room(ship, spot, WAYPOINT_CLEARANCE):
			waypoint = spot
			return
	waypoint = Vector3.ZERO  # nothing found: head for the middle for now


# The nearest ship still afloat that it would fight, or null. A pirate
# fights any ship that isn't a pirate or peaceful (see SIDES); anyone else
# fights a player's ship or a pirate. Never its own.
func nearest_enemy() -> Node3D:
	if is_pirate(ship):
		return nearest_ship(func(other): return not is_pirate(other) and not is_peaceful(other))
	return nearest_ship(func(other): return other.player > 0 or is_pirate(other))


# The nearest player's ship (not its own) still afloat, or null.
func nearest_player() -> Node3D:
	return nearest_ship(func(other): return other.player > 0)


# The nearest ship still afloat, other than its own, that `wanted(ship)`
# says yes to; or null.
func nearest_ship(wanted: Callable) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	for other: Node3D in Sea.nodes(self, "ships"):
		if not is_still_a_target(other) or not wanted.call(other):
			continue
		var distance := Sea.flat_distance(other.global_position, ship.global_position)
		if distance < nearest_distance:
			nearest = other
			nearest_distance = distance
	return nearest


# The nearest bottle on the sea, or null. Skips the one it gave up on (for
# a while).
func nearest_bottle() -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	for bottle: Node3D in Sea.nodes(self, "pickups"):
		if bottle == given_up_bottle and give_up_left > 0.0:
			continue
		var distance := Sea.flat_distance(bottle.global_position, ship.global_position)
		if distance < nearest_distance:
			nearest = bottle
			nearest_distance = distance
	return nearest


# True if `other` is on its side: for a pirate, another pirate; else another
# computer ship that isn't a pirate (high scorers and their escorts, say).
func is_ally(other: Node3D) -> bool:
	if not other.is_in_group("ships"):
		return false  # a tentacle
	if is_pirate(ship):
		return is_pirate(other)
	return other.player == 0 and not is_pirate(other)


# True if `other` flies the Jolly Roger: a ship of the pirate fleet
# (pirate_ship.gd), or the French ship once she has hoisted it.
static func is_pirate(other: Node3D) -> bool:
	return other.get("hostile") == true


# True if `other` is a computer ship that never fires (the French ship
# before she turns pirate): pirates leave it alone.
static func is_peaceful(other: Node3D) -> bool:
	return other.captain != null and other.captain.peaceful


# True if `other` can still be fought: a ship that isn't sinking, or a
# kraken tentacle that isn't leaving. Never its own ship.
# Untyped: `other` may already be freed, which a typed argument rejects.
func is_still_a_target(other) -> bool:
	if not is_instance_valid(other) or other == ship:
		return false
	if other.is_in_group("ships"):
		return not other.sinking
	return other.get("state") != null and other.state != "leaving"


# The way the ship's bow points, flat.
func ship_heading() -> Vector3:
	return flat(-ship.global_transform.basis.z)


# `direction` flattened onto the water and made length 1.
func flat(direction: Vector3) -> Vector3:
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.001 else Vector3.FORWARD

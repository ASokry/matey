extends Node3D
## A ship that one player sails around the water, firing cannons out of either
## side. After enough hits from the other ship it loses its sails, catches fire
## and sinks.
##
## HOW TO USE
##   Put this script on a Node3D with two children:
##     Ship  : the 3D model (Kenney's ship-large.glb). Its parts must include
##             "sail-a", "sail-b" and some "flag-..." meshes (see PARTS below).
##     Trail : a GPUParticles3D for the foam trail, at the stern.
##   Set "Water" to the WaterVolume node and pick a Player (1 or 2).
##   A ship the computer sails has a captain (computer_captain.gd) as a
##   child, set as its `captain`: then the captain's decisions replace the
##   keys. That's Player 2's ship in a one player game (game_mode.gd adds
##   the captain) and the French ship (player 0, french_ship.gd).
##   Every setting shows up in the Inspector, grouped by topic; hover over one
##   to see what it does.
##
## HOW THIS FILE IS LAID OUT
##   1. Settings (the @export lines): everything you can tweak in the Inspector
##   2. Fixed values: key bindings and other constants
##   3. Each frame: _physics_process, then sailing (with wind and
##      whirlpools), a whirlpool's middle, firing, the wake and the flags
##   4. Staying in the water: depth checks under the hull, and not sailing
##      through the other ship
##   5. Taking hits: hitbox, falling sails, repairs (bottles), red sails
##      (kraken slayer), fire and sinking
##   6. Setting up: controls, sail colour, wind chart (run once at the start)
##
## SAILING AND WIND
##   "Forward" sets the sails. HALF the ship's speed is its own and the same
##   whichever way it heads; the other HALF depends on the WIND ("Wind
##   Share" in the Inspector sets the split). So straight into the wind a
##   ship still makes half speed, and with a good wind it makes full speed.
##   The wind's half follows a tall ship's sails: within about 60 degrees of
##   where the wind comes from, it adds almost nothing; it adds a lot with
##   the wind on the side, and most with the wind behind at an angle. That
##   speed-by-angle chart is "Wind Chart" in the Inspector (a curve you can
##   reshape by dragging). Zigzagging upwind ("tacking") is quicker than
##   heading straight into it.
##   The ship also has momentum: it gathers speed gradually and coasts after
##   you let go. The wind pushes it a little sideways too ("leeway").
##   Turning doesn't depend on the wind, so a ship with no sails left can
##   still turn on the spot.
##   The wind itself (direction, strength, gusts) comes from the Wind node
##   (wind.gd). Without one, or with the wind switched off (debug panel),
##   ships sail at full speed in every direction.
##
## CANNON RECOIL
##   Every shot pushes the ship sideways, away from the side that fired, and
##   the push fades over about a second. Fire one side over and over to
##   scoot sideways; fire both sides and the pushes cancel out. Set by
##   "Recoil Kick" and "Recoil Fade" under Cannons in the Inspector.
##
## SHIPS BUMPING INTO EACH OTHER
##   Ships can't sail through each other: they stop when they touch, just
##   like running into a rock. For this each hull counts as a rounded box
##   ("capsule") seen from above (HULL_HALF_LENGTH and HULL_RADIUS below).
##   Ramming does damage, but ONLY to a ship struck on its SIDE:
##     bow into side   -> the ship hit in the side takes a hit
##     side into side  -> both take a hit
##     bow into bow, or bow into stern -> no damage, just a bump
##   A gentle touch does nothing; the ships must be closing faster than
##   "Ram Min Speed". After a bump, the same two ships can't hurt each other
##   again until they've been apart for "Ram Cooldown" seconds.
##
## WHIRLPOOLS
##   Inside a whirlpool's reach the ship is carried round it, pulled in, and
##   slowly turned on the spot (whirlpool.gd's pull_at() and spin_at()). The
##   pull is weaker than full sail, so a ship can sail its way out.
##   Caught in the very middle (the whirlpool's "Middle Radius"), the ship
##   dips below the surface and takes a hit; stay there and it takes another
##   every "Whirlpool Hit Gap" seconds (2), never faster, even if it slips
##   out and back in. Out of the middle, it bobs back up.
##
## BOTTLE EFFECTS
##   Bottles (bottle.gd) can give the ship an effect for a while, through
##   add_effect(name, seconds, colour):
##     "speed"  : sails "Speed Boost" times as fast (1.5 = 50% faster)
##     "shield" : takes no damage at all (take_hit() does nothing)
##     "repair" : nothing but the glow; a red bottle heals straight away
##   While one lasts, the ship glows softly in its colour (an extra layer
##   drawn over it, see shaders/ship_glow.gdshader); in the last few seconds
##   the glow blinks as a warning. With two at once, the glow fades between
##   the two colours. A shield that blocks a hit flares up for a moment.
##
## KRAKEN SLAYER
##   The ship that deals a kraken tentacle its last blow (a cannonball or a
##   ram) gets red sails for the rest of the battle (turn_red(), called by tentacle.gd). It's
##   only a badge: the hull and flags keep their colours, and nothing else
##   about the ship changes. This reward is switched on and off by the
##   Kraken node ("Slayer Sails", the debug panel's "Kraken slayer" switch);
##   switching it off calls turn_back() to undo the red.
##
## DIRECTIONS
##   Like every Godot 3D node, the ship points down its own -Z axis. So
##   -Z is forward (the bow), +Z is back (the stern), +X is right (starboard)
##   and -X is left (port).


# =============================================================================
# 1. SETTINGS
# =============================================================================

## The WaterVolume node: makes splashes and wake rings, and knows the water level.
@export var water: Area3D

@export_group("Sailing")
## Top speed, in units per second: full sails, normal wind, best angle to it.
@export var move_speed := 4.0
## How fast the ship turns, in radians per second (1.5 is a full circle in about 4 s).
@export var turn_speed := 1.5
## How quickly the ship gathers speed, in units per second, per second.
@export var acceleration := 1.5
## How quickly it slows down when you ease off, in units per second, per
## second. Lower = longer coasting.
@export var coast_slowdown := 0.8
## Backing the sails (holding "back") moves the ship slowly astern, at this
## fraction of top speed. The wind doesn't matter for this.
@export_range(0.0, 1.0) var reverse_speed := 0.25
## How much the wind pushes the ship sideways while its sails are set.
## 0 = not at all; 0.15 = a gentle drift.
@export_range(0.0, 1.0) var leeway := 0.15
## Speed by angle to the wind. Left end (0) = heading straight into the
## wind, middle (0.5) = wind on the side, right end (1) = wind straight
## behind. Height = how much of the wind's share of the speed it gives
## (see Wind Share below). Leave empty for the built-in
## tall-ship chart (see make_wind_chart).
@export var wind_chart: Curve
## How much of the ship's speed comes from the wind (0..1). The rest is the
## ship's own, the same whichever way it heads. 0.5 = half and half: dead
## into the wind it still makes half speed; with a good wind, full speed.
## 1 = all from the wind (can't sail into it); 0 = the wind doesn't matter.
@export_range(0.0, 1.0) var wind_share := 0.5

@export_group("Controls")
## Which player sails this ship: 1 or 2. Picks the keys (see KEYBOARD below)
## and the controller (player 1 = first controller, player 2 = second).
## 0 means nobody: the computer sails it (see french_ship.gd).
@export_range(0, 2) var player := 1
## The computer's captain sailing this ship (computer_captain.gd), or null
## for a player sailing it with the keys. Set in code, not the Inspector.
var captain: Node = null
## The ship or kraken tentacle that last damaged this ship, or null. Hits
## with nobody behind them (lightning, waterspouts, the whirlpool) leave it
## as it was. The computer's captain fights back against it.
var last_attacker: Node3D = null

@export_group("Looks")
## Colour for the sails and flags. White keeps the model's own colours.
@export var sail_color := Color.WHITE

@export_group("Wake")
## Seconds between wake rings while moving.
@export var wake_interval := 0.15
## How big each wake ring is.
@export var wake_strength := 0.6

@export_group("Staying in the water")
## The ship won't move or turn anywhere shallower than this.
@export var min_depth := 0.4
## Spots under the hull that must all be over deep water, in the ship's own
## space (-Z is forward): bow, stern, middle, left side, right side. If you
## resize the ship, move these to match its new outline.
@export var hull_points: PackedVector3Array = [
	Vector3(0, 0, -1.3), Vector3(0, 0, 1.3), Vector3(0, 0, 0),
	Vector3(-0.45, 0, 0), Vector3(0.45, 0, 0),
]

@export_group("Cannons")
## What gets fired.
@export var cannonball_scene: PackedScene = preload("res://scenes/cannonball.tscn")
## How hard a cannonball is fired out sideways (sets how far it goes).
@export var cannon_speed := 9.0
## How hard it's fired upward (sets how high it arcs).
@export var cannon_lift := 2.5
## Seconds before the same side can fire again.
@export var cannon_cooldown := 0.4
## How many hits each of this ship's cannonballs does to the ship it hits.
@export_range(0, 5) var cannon_power := 1
## Seconds a cannonball lasts before it's removed.
@export var cannonball_lifetime := 6.0
## How high above the ship's origin the cannons are (about deck level).
@export var cannon_height := 0.45
## How far out from the middle of the ship the cannons are (just past the hull).
@export var cannon_offset := 0.6
## Recoil: each shot shoves the ship sideways, away from the side that fired,
## at this speed (units per second). 0 = no recoil.
@export var recoil_kick := 2.5
## How quickly the recoil shove dies away, in units per second, per second.
## With the defaults each shot slides the ship about 1.25 units over 1 second.
@export var recoil_fade := 2.5
## Quick shots add up, but the shove never gets faster than this (units per
## second), so firing one side nonstop can't turn into a sideways rocket.
## (A single shot always gets its full Recoil Kick, even if that's bigger.)
@export var recoil_max := 4.0

@export_group("Damage")
## Hits before this ship sinks: from cannonballs, ramming, the kraken or
## a whirlpool's middle.
@export var max_hits := 6
## On this hit, the rear sail comes down.
@export var rear_sail_hits := 3
## On this hit, the front sail comes down.
@export var front_sail_hits := 5
## Speed with one sail down, as a fraction of full speed (0.5 = half).
@export_range(0.0, 1.0) var one_sail_speed := 0.5
## Speed with both sails down (0 = can only turn on the spot).
@export_range(0.0, 1.0) var no_sail_speed := 0.0
## Seconds the burning ship takes to go under.
@export var sink_time := 6.0

@export_group("Ramming")
## Hits a ship takes when it's rammed in the side.
@export var ram_hits := 1
## The ships must be closing at least this fast (units per second) for a
## bump to do damage. Top sailing speed is about 4.
@export var ram_min_speed := 1.0
## After touching, the same two ships can't damage each other again until
## they've been apart for this many seconds.
@export var ram_cooldown := 1.0

@export_group("Whirlpool")
## The fewest seconds between two hits from a whirlpool's middle.
@export var whirlpool_hit_gap := 2.0
## How far below its usual height the ship dips in a whirlpool's middle.
@export var whirlpool_dip := 0.6

@export_group("Bottle Effects")
## How much faster a blue bottle ("speed") makes the ship: 1.5 = 50% faster.
@export var speed_boost := 1.5
## How strongly the ship glows while an effect lasts (0 = not at all).
@export var effect_glow := 0.7

@export_group("")


# =============================================================================
# 2. FIXED VALUES
# =============================================================================

# --- Controls ---
# The ship listens to named input actions rather than specific keys, named
# after the player: "p1_forward", "p2_fire_left" and so on. Each action can be
# set off by several keys, sticks or buttons, so keyboard and controller both
# work with no extra code. Controllers (Xbox, PlayStation, Switch Pro and most
# others) work as soon as they're plugged in.
#
#                player 1          player 2          controller (either player)
#   forward      W                 Up arrow          left stick up, D-pad up, right trigger
#   back         S                 Down arrow        left stick down, D-pad down, left trigger
#   left         A                 Left arrow        left stick left, D-pad left
#   right        D                 Right arrow       left stick right, D-pad right
#   fire_left    F                 K                 left shoulder (LB / L1)
#   fire_right   G                 L                 right shoulder (RB / R1)
#
# Player 1 is on the left of the keyboard (and starts on the left of the
# screen); Player 2 is on the right.
#
# To change a key, edit the tables below. To add a key, add it to the list.
# The stick and triggers are analog: push a little to go or turn slowly.
#
# The actions are created when the game starts. If you'd rather set them up in
# the editor, add actions with the same names under Project > Project
# Settings > Input Map, and this script will leave yours alone.
const KEYBOARD := {
	1: {
		"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"fire_left": [KEY_F], "fire_right": [KEY_G],
	},
	2: {
		"forward": [KEY_UP], "back": [KEY_DOWN], "left": [KEY_LEFT], "right": [KEY_RIGHT],
		"fire_left": [KEY_K], "fire_right": [KEY_L],
	},
}
# For each control: controller buttons, and stick/trigger axes as
# [axis, direction], where direction is -1.0 or +1.0.
const CONTROLLER := {
	"forward": {"buttons": [JOY_BUTTON_DPAD_UP], "axes": [[JOY_AXIS_LEFT_Y, -1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"back": {"buttons": [JOY_BUTTON_DPAD_DOWN], "axes": [[JOY_AXIS_LEFT_Y, 1.0], [JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"left": {"buttons": [JOY_BUTTON_DPAD_LEFT], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	"right": {"buttons": [JOY_BUTTON_DPAD_RIGHT], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	"fire_left": {"buttons": [JOY_BUTTON_LEFT_SHOULDER], "axes": []},
	"fire_right": {"buttons": [JOY_BUTTON_RIGHT_SHOULDER], "axes": []},
}
# Stick movement smaller than this is ignored, so a slightly off-centre stick
# doesn't make the ship creep.
const STICK_DEADZONE := 0.2
# Slower than this (units per second) counts as standing still: no wake, no trail.
const MIN_WAKE_SPEED := 0.3

# --- Parts of the ship model (Kenney ship-large.glb) ---
const REAR_SAIL := "sail-b"
const FRONT_SAIL := "sail-a"
# Every part whose name starts with one of these gets the sail colour.
const TINTED_PARTS := ["sail", "flag"]

# --- Wake ---
# How far behind the ship's centre the wake rings are dropped.
const WAKE_BEHIND := 0.8

# --- Depth check ---
# Rays for the depth check start this far above the water and end this far
# below it, which covers everything from rock tops to the seabed.
const RAY_START_ABOVE := 5.0
const RAY_END_BELOW := 20.0
# A ray may pass through this many floating things (cannonballs, bottles)
# before giving up.
const MAX_BALLS_IN_THE_WAY := 3

# --- Bumping into other ships ---
# Each hull, seen from above, is a line from bow to stern this far each way
# from the middle, thickened by HULL_RADIUS all round (a capsule). Together
# that's about 2.8 long and 1.0 wide, the same as the hitbox below.
const HULL_HALF_LENGTH := 0.9
const HULL_RADIUS := 0.5
# A contact counts as "on the side" if it's within 45 degrees of straight
# out sideways from the ship (cos 45 = 0.707). Nearer the bow or stern
# than that, it's a bow or stern contact and does no damage.
const SIDE_CONTACT := 0.707

# --- Whirlpools ---
# How fast (units per second) the ship dips into a whirlpool's middle and
# bobs back up.
const DIP_SPEED := 1.5

# --- Hits ---
# The invisible box around the hull that cannonballs hit: width, height
# (up to the lower sails), length. Raised a little so it covers the deck.
const HITBOX_SIZE := Vector3(1.0, 1.8, 2.8)
const HITBOX_RAISE := 0.5
# Size of the splinter burst where a ball strikes.
const SPLINTER_SIZE := 0.5
# A dropped sail shrinks to this fraction of its height, over this many seconds.
const DROPPED_SAIL_HEIGHT := 0.06
const SAIL_DROP_TIME := 0.6
# The hit flash: the whole ship flashes bright for a moment when a shot lands
# (see hit_flash.gdshader). HIT_FLASH_TIME is how long it takes to fade out.
const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
const HIT_FLASH_TIME := 0.18
# The bottle-effect glow (see BOTTLE EFFECTS).
const GLOW_SHADER := preload("res://shaders/ship_glow.gdshader")
const EFFECT_WARNING_TIME := 3.0  # blinks for this long before running out...
const EFFECT_BLINK_RATE := 3.0    # ...this many times a second
const EFFECT_COLOR_TIME := 1.0    # with two effects, seconds on each colour
# The smoke trail that follows each cannonball (see smoke_trail.gd).
const SMOKE_TRAIL := preload("res://scripts/smoke_trail.gd")

# --- Kraken slayer ---
# The colour the sails turn, and how long the change takes.
const SLAYER_COLOR := Color(0.9, 0.12, 0.08)
const SLAYER_FADE_TIME := 0.8

# --- Sinking ---
const SINK_DEPTH := 3.0          # how far down she goes
const SINK_PITCH_DEGREES := 25.0 # stern goes under first, bow tips up
const SINK_ROLL_DEGREES := 15.0  # rolls over onto one side
# The flames go out this far through the sinking (once the deck is under).
const FIRE_OUT_AT := 0.6
# The orange glow from the fire.
const FIRE_LIGHT_COLOR := Color(1.0, 0.5, 0.15)
const FIRE_LIGHT_ENERGY := 3.0
const FIRE_LIGHT_RANGE := 5.0
# The char shader that blackens the ship while it burns (see burn.gdshader).
# The char spreads over the same part of the sinking as the flames (FIRE_OUT_AT).
const BURN_SHADER := preload("res://shaders/burn.gdshader")


# =============================================================================
# STATE (changes while the game runs)
# =============================================================================

## Sent the moment this ship takes its last hit and starts to sink.
## The restart button (restart.gd) listens for it.
signal sank

@onready var trail: GPUParticles3D = $Trail

# Forward speed in units per second (negative = moving astern). Kept from
# frame to frame: that's the ship's momentum.
var speed := 0.0
# The Wind node (wind.gd), found on the first frame. null = no wind.
var wind: Node = null
# The flag parts of the model, which turn to stream downwind.
var flags: Array[Node3D] = []

var hits := 0
var sails_down := 0  # 0, 1 or 2
# Each dropped sail's full height, so it can be put back up: {part name: scale.y}.
var sail_heights := {}
var sinking := false
# True while a waterspout has the ship up in the air (waterspout.gd moves
# it then): no sailing or firing until it lands.
var thrown := false
# The char material shared by every part of this ship. null until she sinks.
var burn_material: ShaderMaterial = null
# The hit-flash material shared by every part of this ship, and the tween that fades it out.
var flash_material: ShaderMaterial = null
var flash_tween: Tween = null
# True once this ship has slain a kraken tentacle and has red sails (see turn_red).
var is_red := false
# While the sails are red: each sail material that was tinted, and the
# colour it had before, so turn_back can restore it. {material: colour}.
var colors_before_red := {}
# Bottle effects in play: {name: {"left": seconds left, "total": seconds it
# was given for, "color": its glow colour}}. See BOTTLE EFFECTS above.
var effects := {}
var glow_material: ShaderMaterial = null
# A shield flaring up as it blocks a hit: 1, fading to 0.
var shield_flare := 0.0
# How fast the ship is moving, so cannonballs keep the ship's speed too.
var velocity := Vector3.ZERO
# The sideways shove from cannon recoil (a velocity, fading to zero).
var recoil := Vector3.ZERO
# The ship's usual height on the water, and how far it's dipped below that
# by a whirlpool right now.
var float_height := 0.0
var dip := 0.0
# Seconds until a whirlpool's middle can hurt this ship again.
var whirlpool_timer := 0.0
var wake_timer := 0.0
# Seconds until each side can fire again.
var cannon_timers := {"fire_left": 0.0, "fire_right": 0.0}
# Ships we've touched recently: {ship: seconds until ramming it can do
# damage again}. See ram_cooldown.
var ram_timers := {}


func _ready() -> void:
	setup_controls()
	paint_sails()
	flash_material = make_flash_material()
	glow_material = make_glow_material()
	make_hitbox()
	if wind_chart == null:
		wind_chart = make_wind_chart()
	for part in find_children("flag*", "Node3D", true, false):
		flags.append(part)
	# Lets the camera find every ship to keep them all in view.
	add_to_group("ships")
	float_height = position.y


# =============================================================================
# 3. EACH FRAME
# =============================================================================

# Runs every physics tick (60 times a second).
func _physics_process(delta: float) -> void:
	if sinking or thrown:
		return  # no steering or firing once she's going down, or in the air
	if wind == null:
		# The Wind node may start up after the ships, so look for it here.
		wind = get_tree().get_first_node_in_group("wind")
	var moved := sail(delta)
	feel_whirlpool_middle(delta)
	fire_cannons(delta)
	leave_wake(delta, moved)
	fly_flags()


# Reads the player's controls, works out the ship's speed from its sails and
# the wind, and moves and turns it, but only into deep enough water.
# Returns true if the ship actually moved.
func sail(delta: float) -> bool:
	var start_position := global_position
	var throttle := read_throttle()  # how much sail is set, -1..1
	var steer := read_steer()  # -1 (hard right) .. 1 (hard left)

	# Whirlpools (if any are on and we're in reach) drag us round and turn us.
	var whirl_drift := Vector3.ZERO
	var whirl_spin := 0.0
	for pool in get_tree().get_nodes_in_group("whirlpools"):
		whirl_drift += pool.pull_at(global_position)
		whirl_spin += pool.spin_at(global_position)

	# Turning first: it doesn't depend on speed or wind.
	var new_basis := global_transform.basis.rotated(Vector3.UP, (steer * turn_speed + whirl_spin) * delta)
	var forward := -new_basis.z

	# The speed the sails are trying to reach right now.
	# Forward: limited by sails left (damage) and the angle to the wind.
	# Back: a slow, steady crawl astern.
	var target_speed: float
	if throttle >= 0.1:
		target_speed = throttle * move_speed * sail_power() * speed_with_wind(forward)
	else:
		target_speed = throttle * move_speed * reverse_speed * sail_power()
	if has_effect("speed"):
		target_speed *= speed_boost  # a blue bottle

	# Momentum: ease the actual speed toward the target, quickly when speeding
	# up, slowly when slowing down (coasting).
	var rate := acceleration if absf(target_speed) > absf(speed) else coast_slowdown
	speed = move_toward(speed, target_speed, rate * delta)

	# Cannon recoil fades away a little every frame.
	recoil = recoil.move_toward(Vector3.ZERO, recoil_fade * delta)

	# Where the ship WANTS to be: along its heading, plus sideways drift from
	# the wind, plus any shove from cannon recoil, plus any whirlpool's drag.
	var motion := forward * speed + leeway_drift(forward, absf(throttle)) + recoil + whirl_drift
	var new_position := global_position + motion * delta

	# Would that put us into the other ship? Then it's a collision (which
	# may do damage); the cases below then stop us, like hitting a rock.
	var bumped := ship_in_the_way(new_position, new_basis)
	if bumped:
		collide_with(bumped, new_position, new_basis, motion)
	count_down_rams(delta)

	# Go there only if it's deep water and clear of other ships. Four cases:
	if is_clear(new_position, new_basis):
		# 1. All clear: move and turn.
		global_transform = Transform3D(new_basis, new_position)
	elif is_clear(global_position, new_basis):
		# 2. Moving would run aground (or into the other ship): stop dead,
		#    but still allow the turn, so the player can steer away.
		global_transform.basis = new_basis
		speed = 0.0
		recoil = Vector3.ZERO
	elif is_clear(new_position, global_transform.basis):
		# 3. Only the turn is the problem (e.g. bow against a rock while
		#    backing out): keep going straight, skip the turn.
		global_position = new_position
	else:
		# 4. Boxed in: stay put and stop.
		speed = 0.0
		recoil = Vector3.ZERO

	velocity = (global_position - start_position) / delta
	return velocity.length() > MIN_WAKE_SPEED


# The ship's speed heading `forward`, as a fraction of top speed: its own
# share (1 - Wind Share), which is always there, plus the wind's share
# times how well the wind fills the sails that way (wind_power).
# Half and half (the default): 0.5 straight into the wind, 1.0 with a good
# wind at normal strength. With the wind off, always 1.0.
func speed_with_wind(forward: Vector3) -> float:
	return (1.0 - wind_share) + wind_share * wind_power(forward)


# How well the wind fills the sails heading `forward`, from the Wind Chart,
# times how strong the wind is. With no wind (no Wind node, or switched
# off), always 1.0.
func wind_power(forward: Vector3) -> float:
	if not has_wind():
		return 1.0
	var blow: Vector3 = wind.blowing_toward()
	if blow.length() < 0.001:
		return 0.0  # flat calm: sails do nothing
	# The angle between where the ship is heading and where the wind is
	# coming FROM: 0 = straight into it, 180 = wind right behind.
	var wind_from := -blow.normalized()
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	var angle := rad_to_deg(acos(clampf(flat_forward.dot(wind_from), -1.0, 1.0)))
	return wind_chart.sample(angle / 180.0) * blow.length()


# The sideways push of the wind on the sails, as a velocity. Only the part of
# the wind across the ship counts (a ship slides sideways, not backward),
# and only as much as sail is set and still standing.
func leeway_drift(forward: Vector3, sail_set: float) -> Vector3:
	if not has_wind():
		return Vector3.ZERO
	var blow: Vector3 = wind.blowing_toward()
	var across := blow - forward * blow.dot(forward)  # remove the along-the-ship part
	across.y = 0.0
	return across * leeway * move_speed * sail_set * sail_power()


# True if there's a wind to sail by: a Wind node that's switched on.
func has_wind() -> bool:
	return wind != null and wind.enabled


# How much sail the ship has left to drive it, from 1.0 (both sails up) down
# to no_sail_speed (both sails shot down).
func sail_power() -> float:
	match sails_down:
		0: return 1.0
		1: return one_sail_speed
		_: return no_sail_speed


# Fires a cannonball out of the matching side when a fire button is pressed
# and that side has reloaded.
func fire_cannons(delta: float) -> void:
	for control in cannon_timers:
		cannon_timers[control] = maxf(cannon_timers[control] - delta, 0.0)
		if wants_to_fire(control) and cannon_timers[control] == 0.0:
			cannon_timers[control] = cannon_cooldown
			var starboard := global_transform.basis.x  # the ship's right
			fire_cannon(-starboard if control == "fire_left" else starboard)


# Launches one cannonball out of the side of the ship in `direction`.
func fire_cannon(direction: Vector3) -> void:
	var ball := cannonball_scene.instantiate() as RigidBody3D
	# Add it to the scene, not to the ship, so it flies on its own instead of
	# being carried along as the ship moves and turns.
	get_parent().add_child(ball)
	ball.global_position = global_position + direction * cannon_offset + Vector3.UP * cannon_height
	# Out, up, plus the ship's own speed so the ball doesn't fall behind.
	ball.linear_velocity = direction * cannon_speed + Vector3.UP * cannon_lift + velocity
	# Remember who fired it, so a ship's own cannonballs never count as hits on it.
	ball.set_meta("shooter", self)
	ball.set_meta("power", cannon_power)  # hits it does (see _on_hitbox_body_entered)
	ball.water_level = water.water_height  # where it sinks (cannonball.gd)
	SMOKE_TRAIL.attach(ball)
	Audio.play_sfx_3d("placeholder_cannon", ball.global_position)  # sound: audio/sfx/placeholder_cannon.*
	# Tidy up: remove it after a while so they don't pile up.
	get_tree().create_timer(cannonball_lifetime).timeout.connect(ball.queue_free)
	# Recoil: the ship is shoved the opposite way to the shot. Added on top of
	# any recoil still fading, so rapid fire builds up a bigger shove (up to
	# recoil_max, or one full kick if recoil_kick is set higher than that).
	recoil = (recoil - direction * recoil_kick).limit_length(maxf(recoil_max, recoil_kick))


# While moving: run the foam trail and drop a ring on the water behind the
# ship every wake_interval seconds.
func leave_wake(delta: float, moved: bool) -> void:
	trail.emitting = moved
	if not moved:
		return
	wake_timer -= delta
	if wake_timer <= 0.0:
		wake_timer = wake_interval
		var stern := global_position + global_transform.basis.z * WAKE_BEHIND
		water.add_impact(stern, wake_strength)


# Turns every flag to stream downwind. Each flag's cloth hangs along its own
# -Z axis from the pole, so pointing -Z the way the wind blows does it.
# Basis.looking_at builds exactly that: a rotation whose -Z faces a direction.
func fly_flags() -> void:
	if not has_wind():
		return
	var blow: Vector3 = wind.blowing_toward()
	if blow.length() < 0.001:
		return  # no wind: leave them as they are
	for flag in flags:
		var size := flag.global_basis.get_scale()  # keep the model's scale
		flag.global_basis = Basis.looking_at(blow.normalized(), Vector3.UP).scaled(size)


# In a whirlpool's middle the ship is dragged down a little and takes a hit,
# at most one every whirlpool_hit_gap seconds; out of it, it rises back up.
func feel_whirlpool_middle(delta: float) -> void:
	whirlpool_timer = maxf(0.0, whirlpool_timer - delta)
	var in_middle := false
	for pool in get_tree().get_nodes_in_group("whirlpools"):
		if pool.is_in_middle(global_position):
			in_middle = true
	dip = move_toward(dip, whirlpool_dip if in_middle else 0.0, DIP_SPEED * delta)
	position.y = float_height - dip
	if in_middle and whirlpool_timer <= 0.0:
		whirlpool_timer = whirlpool_hit_gap
		take_hit(global_position + Vector3.UP * HITBOX_RAISE)


# =============================================================================
# 4. STAYING IN THE WATER
# =============================================================================

# True if the ship can be at `pos`, turned to `ship_basis`: deep water
# underneath and no other ship in the way.
func is_clear(pos: Vector3, ship_basis: Basis) -> bool:
	return is_afloat(pos, ship_basis) and ship_in_the_way(pos, ship_basis) == null


# True if the ship, placed at `pos` and turned to `ship_basis`, has deep enough
# water under every one of its hull_points.
func is_afloat(pos: Vector3, ship_basis: Basis) -> bool:
	for point in hull_points:
		if not is_deep_water(pos + ship_basis * point):
			return false
	return true


# Shoots a ray straight down through `point` and looks at the first solid
# thing it hits: the seabed (fine if deep enough), the shore or a rock (too
# shallow). The water itself isn't solid, so the ray passes through it. If the
# ray hits nothing at all, the point is off the edge of the world.
func is_deep_water(point: Vector3) -> bool:
	var water_level: float = water.water_height
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(point.x, water_level + RAY_START_ABOVE, point.z),
		Vector3(point.x, water_level - RAY_END_BELOW, point.z))
	for attempt in MAX_BALLS_IN_THE_WAY + 1:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return false  # off the edge of the world
		if hit.collider is RigidBody3D:
			# Something floating (a cannonball or bottle) isn't land: ignore it
			# and look again.
			query.exclude = query.exclude + [hit.rid]
			continue
		return hit.position.y < water_level - min_depth
	return false


# The other ship this one would overlap if it were at `pos`, turned to
# `ship_basis`, or null if none. Ships that are sinking don't count: they're
# going under, so others can sail over them.
func ship_in_the_way(pos: Vector3, ship_basis: Basis) -> Node3D:
	for other in get_tree().get_nodes_in_group("ships"):
		if other == self or other.sinking:
			continue
		var touch := closest_hull_points(pos, ship_basis, other.global_position, other.global_basis)
		if touch[0].distance_to(touch[1]) < HULL_RADIUS * 2.0:
			return other
	return null


# Where two hulls come nearest each other, seen from above: returns
# [the point on hull A's bow-to-stern line, the point on hull B's].
func closest_hull_points(pos_a: Vector3, basis_a: Basis, pos_b: Vector3, basis_b: Basis) -> PackedVector3Array:
	var a := keel_line(pos_a, basis_a)
	var b := keel_line(pos_b, basis_b)
	return Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])


# A hull's bow-to-stern centre line, flattened onto the water (y = 0).
func keel_line(pos: Vector3, ship_basis: Basis) -> PackedVector3Array:
	var flat_pos := Vector3(pos.x, 0.0, pos.z)
	var along := ship_basis.z * HULL_HALF_LENGTH
	along.y = 0.0
	return [flat_pos - along, flat_pos + along]


# We're about to sail into `other`. Works out where the hulls touch and, if
# we were closing fast enough, damages whichever ship was struck on its side.
func collide_with(other: Node3D, my_pos: Vector3, my_basis: Basis, motion: Vector3) -> void:
	var already_touching: bool = ram_timers.has(other)
	# Either way, these two can't hurt each other again until they've been
	# apart for ram_cooldown seconds.
	ram_timers[other] = ram_cooldown
	other.ram_timers[self] = ram_cooldown
	if already_touching:
		return

	var touch := closest_hull_points(my_pos, my_basis, other.global_position, other.global_basis)
	var toward_them := touch[1] - touch[0]
	if toward_them.length() < 0.001:
		return  # exactly on top of each other: no sensible direction
	toward_them = toward_them.normalized()

	# How fast we're coming together: our motion minus theirs, along the line
	# between the hulls.
	var closing: float = (motion - other.velocity).dot(toward_them)
	if closing < ram_min_speed:
		return  # just a nudge

	# Splinters fly where the hulls meet, at deck height.
	var contact := (touch[0] + touch[1]) / 2.0 + Vector3.UP * (global_position.y + HITBOX_RAISE)
	if is_side_contact(other.global_basis, -toward_them):
		for i in ram_hits:
			other.take_hit(contact, self)
	if is_side_contact(my_basis, toward_them):
		for i in ram_hits:
			take_hit(contact, other)


# True if `direction` (from a ship's centre line toward the point of contact)
# points out of the ship's side rather than out of its bow or stern.
func is_side_contact(ship_basis: Basis, direction: Vector3) -> bool:
	var starboard := Vector3(ship_basis.x.x, 0.0, ship_basis.x.z).normalized()
	return absf(direction.dot(starboard)) > SIDE_CONTACT


# Counts down the ram timers; a ship we've been apart from for long enough is
# forgotten, so ramming it again can do damage.
func count_down_rams(delta: float) -> void:
	for other in ram_timers.keys():
		ram_timers[other] -= delta
		if ram_timers[other] <= 0.0:
			ram_timers.erase(other)


# =============================================================================
# 5. TAKING HITS
# =============================================================================

# Builds an invisible box around the hull. An Area3D doesn't push anything;
# it just reports when a physics body (like a cannonball) flies into it.
func make_hitbox() -> void:
	var box := BoxShape3D.new()
	box.size = HITBOX_SIZE
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0, HITBOX_RAISE, 0)
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox"
	hitbox.add_child(shape)
	add_child(hitbox)
	hitbox.body_entered.connect(_on_hitbox_body_entered)


# Something flew into the hitbox.
func _on_hitbox_body_entered(body: Node3D) -> void:
	# A pickup (a message in a bottle, see bottle.gd): collect it.
	if body.has_method("pick_up"):
		if not sinking:
			body.pick_up(self)
		return
	# Only cannonballs count (they carry a "shooter"), and never our own.
	if sinking or not body.has_meta("shooter") or body.get_meta("shooter") == self:
		return
	var where := body.global_position
	var power: int = body.get_meta("power", 1)  # the firing ship's Cannon Power
	var shooter: Variant = body.get_meta("shooter")
	if not is_instance_valid(shooter):
		shooter = null  # its ship has gone since it fired
	body.queue_free()  # the ball is spent
	for i in power:
		take_hit(where, shooter)


# Counts one hit and does whatever that hit number causes:
# splinters always, a sail coming down at some counts, sinking at the last.
# `attacker` is the ship or kraken tentacle that did it, if any (see
# last_attacker).
func take_hit(where: Vector3, attacker: Node3D = null) -> void:
	if sinking:
		return  # already going down: further hits change nothing
	if has_effect("shield"):
		shield_flare = 1.0  # a yellow bottle: blocked, no damage
		return
	if attacker:
		last_attacker = attacker
	hits += 1
	hit_flash()
	Audio.play_sfx_3d("placeholder_hit_wood", where)  # sound: audio/sfx/placeholder_hit_wood.*
	# Splinters: reuse the water's splash effect at the point of impact.
	if water.splash_scene:
		var splinters = water.splash_scene.instantiate()
		get_parent().add_child(splinters)
		splinters.global_position = where
		splinters.setup(SPLINTER_SIZE)
	if hits == rear_sail_hits:
		drop_sail(REAR_SAIL)
	if hits == front_sail_hits:
		drop_sail(FRONT_SAIL)
	if hits >= max_hits:
		sink()


# Brings a sail down: it collapses toward the yard at its base, as if the
# rigging holding it up has been shot away.
func drop_sail(part_name: String) -> void:
	var sail_part := find_child(part_name, true, false) as Node3D
	sails_down += 1  # slows the ship (see sail_power), even if the part is missing
	if sail_part == null:
		push_warning("No part called '%s' in the ship model." % part_name)
		return
	# Remember its full height the first time, so raise_sail can restore it.
	if not sail_heights.has(part_name):
		sail_heights[part_name] = sail_part.scale.y
	create_tween().tween_property(sail_part, "scale:y", sail_part.scale.y * DROPPED_SAIL_HEIGHT, SAIL_DROP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# Puts a dropped sail back up (after a repair): the reverse of drop_sail.
func raise_sail(part_name: String) -> void:
	sails_down = maxi(sails_down - 1, 0)
	var sail_part := find_child(part_name, true, false) as Node3D
	if sail_part == null or not sail_heights.has(part_name):
		return
	create_tween().tween_property(sail_part, "scale:y", sail_heights[part_name], SAIL_DROP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)  # a little overshoot as it fills


# Repairs `amount` hits of damage (a message in a bottle does this).
# It can go past full health: hits below 0 are extra hits the ship can take
# before it sinks. If the hits drop back below the count that brought a sail
# down, that sail goes back up, and the ship gets its speed back.
func heal(amount: int = 1) -> void:
	if sinking:
		return  # too late
	var before := hits
	hits -= amount
	if before >= front_sail_hits and hits < front_sail_hits:
		raise_sail(FRONT_SAIL)
	if before >= rear_sail_hits and hits < rear_sail_hits:
		raise_sail(REAR_SAIL)


# This ship finished off a kraken tentacle: its sails turn red. Each sail
# gets its own copy of its material, tinted SLAYER_COLOR (the tint
# multiplies the texture, so the sails keep their shading), fading in over
# SLAYER_FADE_TIME. The hull and flags are left alone.
# Only sails that are still up show it; a shot-down sail is shrunk flat, but
# turns red too and shows it if a bottle puts it back up.
func turn_red() -> void:
	if is_red:
		return  # already a slayer
	is_red = true
	var model := get_node("Ship")
	# "sail*" finds both sails (REAR_SAIL and FRONT_SAIL).
	# owned = false: the parts belong to the imported model, not this scene.
	for part: MeshInstance3D in model.find_children("sail*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			# A sail already tinted (see paint_sails) has its own copy;
			# otherwise start from the model's own material.
			var material := part.get_surface_override_material(surface)
			if material == null:
				material = part.mesh.surface_get_material(surface)
			if not material is StandardMaterial3D:
				continue
			var tinted := material.duplicate() as StandardMaterial3D
			part.set_surface_override_material(surface, tinted)
			colors_before_red[tinted] = tinted.albedo_color
			create_tween().tween_property(tinted, "albedo_color", SLAYER_COLOR, SLAYER_FADE_TIME)


# Undoes turn_red: the sails fade back to the colours they had before.
func turn_back() -> void:
	if not is_red:
		return
	is_red = false
	for tinted: StandardMaterial3D in colors_before_red:
		create_tween().tween_property(tinted, "albedo_color", colors_before_red[tinted], SLAYER_FADE_TIME)
	colors_before_red.clear()


# The last hit: fire breaks out, then she tips and goes under.
func sink() -> void:
	sinking = true
	trail.emitting = false
	Audio.play_sfx_3d("placeholder_burning", global_position)  # sound: audio/sfx/placeholder_burning.*
	sank.emit()

	var fire := make_fire()
	add_child(fire)
	var glow := OmniLight3D.new()
	glow.light_color = FIRE_LIGHT_COLOR
	glow.light_energy = FIRE_LIGHT_ENERGY
	glow.omni_range = FIRE_LIGHT_RANGE
	glow.position = Vector3(0, 1.0, 0)
	add_child(glow)
	
	# Char the hull and sails: the fire starts amidships and spreads outward.
	burn_material = make_burn_material()

	# Everything below runs at the same time (set_parallel), over sink_time.
	# rotation.x and rotation.z tilt the ship around its own sideways and
	# lengthways axes, on top of whichever way it was heading.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - SINK_DEPTH, sink_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)  # slow, then faster
	tween.tween_property(self, "rotation:x", rotation.x + deg_to_rad(SINK_PITCH_DEGREES), sink_time)
	tween.tween_property(self, "rotation:z", rotation.z + deg_to_rad(SINK_ROLL_DEGREES), sink_time)
	tween.tween_property(glow, "light_energy", 0.0, sink_time * FIRE_OUT_AT)
	# The char spreads from nothing to the whole ship while the flames burn.
	tween.tween_method(func(amount: float): burn_material.set_shader_parameter("burn", amount), 
		0.0, 1.0, sink_time * FIRE_OUT_AT)
	tween.tween_callback(func(): fire.emitting = false).set_delay(sink_time * FIRE_OUT_AT)
	# Then, once she's gone: hide her, and let the camera forget her.
	tween.chain().tween_callback(func():
		hide()
		remove_from_group("ships"))


# Makes the char material and lays it over every mesh of the ship as a
# "material overlay": drawn on top of the model's own material, so the original
# textures (and the sail tint from paint_sails) stay underneath.
func make_burn_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BURN_SHADER
	material.set_shader_parameter("burn", 0.0)
	material.set_shader_parameter("ship_inverse", Projection(global_transform.affine_inverse()))
	# A mesh has only one overlay slot, and the hit flash already uses it.
	# So the char goes in after the flash material and the effect glow
	# ("next pass": drawn right after them).
	glow_material.next_pass = material
	return material


# Makes the hit-flash material and lays it over every mesh of the ship as a
# material overlay. It is invisible (flash = 0) until a shot lands.
func make_flash_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLASH_SHADER
	material.set_shader_parameter("flash", 0.0)
	for part in find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_overlay = material
	return material


# Flashes the whole ship bright, then fades it back to normal.
func hit_flash() -> void:
	if flash_tween:
		flash_tween.kill()  # a second hit restarts the flash
	flash_material.set_shader_parameter("flash", 1.0)
	flash_tween = create_tween()
	flash_tween.tween_method(func(amount: float): flash_material.set_shader_parameter("flash", amount),
		1.0, 0.0, HIT_FLASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# Makes the effect-glow material (see BOTTLE EFFECTS) and chains it after
# the hit flash, so it's drawn over every mesh of the ship too. It starts
# with no glow.
func make_glow_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("strength", 0.0)
	flash_material.next_pass = material
	return material


# Gives the ship a bottle's effect for `seconds`, glowing `color` (see
# BOTTLE EFFECTS above). The same effect again starts its time over.
func add_effect(effect: String, seconds: float, color: Color) -> void:
	if sinking:
		return
	effects[effect] = {"left": seconds, "total": seconds, "color": color}


# True while the ship has `effect` ("speed", "shield", ...).
func has_effect(effect: String) -> bool:
	return effects.has(effect)


# Counts the effects down, removes any that have run out, and sets the glow.
func update_effects(delta: float) -> void:
	shield_flare = move_toward(shield_flare, 0.0, delta * 2.0)
	for effect in effects.keys():
		effects[effect]["left"] -= delta
		if effects[effect]["left"] <= 0.0 or sinking:
			effects.erase(effect)
	if effects.is_empty():
		glow_material.set_shader_parameter("strength", 0.0)
		return
	# One effect: its colour. More: fade from one to the next, a second each.
	var all := effects.values()
	var time := Time.get_ticks_msec() / 1000.0
	var color: Color = all[0]["color"]
	if all.size() > 1:
		var step := time / EFFECT_COLOR_TIME
		var from: Color = all[int(step) % all.size()]["color"]
		var to: Color = all[(int(step) + 1) % all.size()]["color"]
		color = from.lerp(to, smoothstep(0.6, 1.0, fposmod(step, 1.0)))
	# Blink as the last effect runs out (only effects that last a while).
	var strength := effect_glow
	var soonest: Dictionary = all.reduce(func(a, b): return a if a["left"] < b["left"] else b)
	if soonest["left"] < EFFECT_WARNING_TIME and soonest["total"] > EFFECT_WARNING_TIME * 2.0:
		strength *= 0.5 + 0.5 * sin(time * TAU * EFFECT_BLINK_RATE)
	strength += shield_flare * 1.5 if has_effect("shield") else 0.0
	glow_material.set_shader_parameter("glow_color", color)
	glow_material.set_shader_parameter("strength", strength)


# Every frame: counts down any bottle effects (and sets their glow), and
# while she burns, tells the char shader where the ship is. It works in the
# ship's own space, so the char stays stuck to the hull as she tilts and sinks.
func _process(delta: float) -> void:
	update_effects(delta)
	if burn_material:
		burn_material.set_shader_parameter("ship_inverse", Projection(global_transform.affine_inverse()))


# Builds the flames and smoke for a sinking ship: a particle system whose
# particles rise off the deck, starting yellow, turning orange and red, then
# fading to grey smoke.
func make_fire() -> GPUParticles3D:
	# Colour over each particle's life, from start (0.0) to end (1.0).
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	colors.colors = PackedColorArray([
		Color(1.0, 0.9, 0.35, 1.0),    # yellow
		Color(1.0, 0.45, 0.05, 1.0),   # orange
		Color(0.45, 0.08, 0.02, 0.8),  # dark red
		Color(0.15, 0.15, 0.15, 0.0),  # grey smoke, fading out
	])
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = colors

	# Size over each particle's life: full size, shrinking to 30%.
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.3))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = shrink

	# How particles are born and move.
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.35, 0.2, 1.1)  # the whole deck
	motion.direction = Vector3.UP
	motion.spread = 15.0  # degrees either side of straight up
	motion.initial_velocity_min = 0.8
	motion.initial_velocity_max = 2.0
	motion.gravity = Vector3(0, 1.0, 0)  # pulls up, not down: hot air rises
	motion.scale_min = 0.6
	motion.scale_max = 1.3
	motion.scale_curve = scale_curve
	motion.color_ramp = color_ramp

	# What each particle looks like: a small square that always faces the
	# camera, with a soft round blob on it so it reads as a puff.
	var blob := Gradient.new()
	blob.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var blob_texture := GradientTexture2D.new()
	blob_texture.gradient = blob
	blob_texture.fill = GradientTexture2D.FILL_RADIAL
	blob_texture.fill_from = Vector2(0.5, 0.5)
	blob_texture.fill_to = Vector2(1.0, 0.5)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # fire glows; no shadows on it
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true  # take the colour from the gradient above
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = blob_texture
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = look

	var fire := GPUParticles3D.new()
	fire.name = "Fire"
	fire.amount = 120
	fire.lifetime = 1.2  # seconds each particle lives
	fire.local_coords = false  # flames trail upward as the ship moves down
	fire.position = Vector3(0, 0.4, 0)
	fire.process_material = motion
	fire.draw_pass_1 = quad
	return fire


# =============================================================================
# 6. SETTING UP (runs once, from _ready)
# =============================================================================

# The built-in speed-by-wind-angle chart for a square-rigged tall ship.
# x = angle from where the wind comes from (0 = into it, 1 = 180 degrees,
# straight behind), y = fraction of top speed.
func make_wind_chart() -> Curve:
	var chart := Curve.new()
	var points := [
		Vector2(0.0, 0.1),     # 0 deg, straight into the wind: barely creeping
		Vector2(0.333, 0.15),  # 60 deg: still too close to the wind to sail well
		Vector2(0.5, 0.8),     # 90 deg, wind on the side (beam reach): good
		Vector2(0.75, 1.0),    # 135 deg, wind behind at an angle (broad reach): best
		Vector2(1.0, 0.85),    # 180 deg, wind straight behind (running): a bit less
	]
	for point in points:
		# Straight lines between the points, so the chart is easy to read.
		chart.add_point(point, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return chart


# THE CONTROLS, AS THE SHIP READS THEM
# sail() and fire_cannons() ask these three, never the keyboard directly.
# Here they read the player's keys and controller, or, if the computer sails
# this ship, its captain's decisions (computer_captain.gd).

# How much sail to set: 1 = full ahead, 0 = none, -1 = back astern.
func read_throttle() -> float:
	if captain:
		return captain.throttle_wish
	return Input.get_axis(act("back"), act("forward"))


# Which way to turn: 1 = hard left, 0 = straight, -1 = hard right.
func read_steer() -> float:
	if captain:
		return captain.steer_wish
	return Input.get_axis(act("right"), act("left"))


# True on the frame the player presses "fire_left" or "fire_right".
func wants_to_fire(control: String) -> bool:
	if captain:
		return control == captain.fire_wish
	return Input.is_action_just_pressed(act(control))


# The full action name for this ship's player: act("forward") -> "p2_forward".
func act(control: String) -> String:
	return "p%d_%s" % [player, control]


# Creates this player's input actions from the KEYBOARD and CONTROLLER tables.
func setup_controls() -> void:
	if player == 0:
		return  # the computer sails this one: no keys needed
	var device := player - 1  # controllers are numbered from 0
	for control in CONTROLLER:
		var action := act(control)
		if InputMap.has_action(action):
			continue  # already set up in Project Settings > Input Map
		InputMap.add_action(action, STICK_DEADZONE)

		for keycode in KEYBOARD[player][control]:
			var key := InputEventKey.new()
			# physical_keycode = the key's POSITION, so WASD stays in the same
			# place on French (ZQSD) and other keyboard layouts.
			key.physical_keycode = keycode
			InputMap.action_add_event(action, key)

		for button_index in CONTROLLER[control]["buttons"]:
			var button := InputEventJoypadButton.new()
			button.button_index = button_index
			button.device = device
			InputMap.action_add_event(action, button)

		for axis_and_direction in CONTROLLER[control]["axes"]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = axis_and_direction[0]
			stick.axis_value = axis_and_direction[1]
			stick.device = device
			InputMap.action_add_event(action, stick)


# Recolours the sails and flags. Each of those parts gets its own copy of its
# material with a colour tint. The tint multiplies the texture, so the white
# sails come out the tint colour and keep their shading.
# Can run again after sail_color changes (game_mode.gd does, for the
# computer's ship): white puts the model's own materials back.
func paint_sails() -> void:
	# The last argument (owned = false) makes it also search inside the
	# imported model, whose parts belong to the model rather than to this node.
	for part in find_children("*", "MeshInstance3D", true, false):
		if not TINTED_PARTS.any(func(prefix): return part.name.begins_with(prefix)):
			continue
		var mesh_part := part as MeshInstance3D
		for surface in mesh_part.mesh.get_surface_count():
			var material := mesh_part.mesh.surface_get_material(surface)
			if sail_color == Color.WHITE:
				mesh_part.set_surface_override_material(surface, null)
			elif material is StandardMaterial3D:
				var tinted := material.duplicate() as StandardMaterial3D
				tinted.albedo_color = sail_color
				mesh_part.set_surface_override_material(surface, tinted)

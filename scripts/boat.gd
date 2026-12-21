extends Node3D
## A ship sailed by a player (or the computer) that fires cannons out of
## either side. Enough hits bring its sails down, then it burns and sinks.
##
## HOW TO USE
##   Put this on a Node3D with two children: "Ship" (the ship-large.glb model,
##   with "sail-a", "sail-b" and "flag-..." parts) and "Trail" (a
##   GPUParticles3D foam trail at the stern). Set Water, and Player to 1 or 2.
##   For a computer-sailed ship, add a captain (computer_captain.gd) as a child
##   and set it as `captain`; its decisions then replace the keys.
##   Hover over any setting in the Inspector to see what it does.
##
## HOW IT WORKS
##   Sailing: half the speed is the ship's own, half comes from the wind
##   ("Wind Share"), scaled by the angle to it ("Wind Chart"). Speed builds
##   and coasts gradually, and the wind pushes the ship a little sideways.
##   Recoil: each shot shoves the ship away from the side that fired.
##   Ramming: ships can't overlap. A fast enough bump damages a ship struck on
##   its side (bow-to-bow or bow-to-stern does nothing).
##   Whirlpools drag and turn the ship; their middle pulls it under and hits
##   it every "Whirlpool Hit Gap" seconds.
##   Bottle effects (add_effect): "speed" (stacks), "shield" (blocks hits,
##   less often as it runs down) and "repair" make the ship glow in the
##   bottle's colour, blinking before they run out.
##   Kraken slayer: turn_red() gives red sails as a badge.
##   Damage shows on the ship and as pips above it (damage_look.gd).
##   The ship points down -Z (bow); +X is starboard (right).


# =============================================================================
# 1. SETTINGS
# =============================================================================

## The WaterVolume node: makes splashes and wake rings, and knows the water level.
@export var water: Area3D
## Its hit points and top speed (see ships/player.txt). Empty: the settings below.
@export_file("*.txt") var ship_file := "res://ships/player.txt"

@export_group("Sailing")
## Top speed, in units per second: full sails, normal wind, best angle to it.
## The ship file's "top speed" replaces it.
@export var move_speed := 4.0
## How fast the ship turns, in radians per second (1.5 is a full circle in about 4 s).
@export var turn_speed := 1.5
## How quickly the ship gathers speed, in units per second, per second.
@export var acceleration := 1.5
## How quickly it slows when you ease off. Lower = longer coasting.
@export var coast_slowdown := 0.8
## Speed astern (holding "back"), as a fraction of top speed. Ignores the wind.
@export_range(0.0, 1.0) var reverse_speed := 0.25
## How much the wind pushes the ship sideways under sail (0.15 = gentle drift).
@export_range(0.0, 1.0) var leeway := 0.15
## Wind's share of speed by angle: 0 = into the wind, 0.5 = wind on the side,
## 1 = wind behind. Leave empty for the built-in tall-ship chart.
@export var wind_chart: Curve
## How much of the speed comes from the wind; the rest is the ship's own.
## 0.5 = half speed dead into the wind; 1 = can't sail into it; 0 = no wind effect.
@export_range(0.0, 1.0) var wind_share := 0.5

@export_group("Controls")
## Which player's keys and controller sail this ship (1 or 2). 0 = the computer.
@export_range(0, 2) var player := 1
## The computer's captain (computer_captain.gd), or null for a player. Set in code.
var captain: Node = null
## The ship or tentacle that last hit this ship (the captain fights back
## against it). Hits from nobody, like lightning, leave it unchanged.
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
## Spots under the hull (bow, stern, middle, sides, in the ship's own space)
## that must all be over deep water. Move them if you resize the ship.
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
## Sideways shove from each shot, in units per second. 0 = no recoil.
@export var recoil_kick := 3.5
## How quickly the recoil fades (defaults: each shot slides about 2.5 units).
@export var recoil_fade := 2.5
## Cap on the combined recoil from rapid fire (one shot still gets its full kick).
@export var recoil_max := 4.0

@export_group("Damage")
## Hits before this ship sinks. The ship file's "hit points" replaces it.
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
## Closing speed a bump needs to do damage (top sailing speed is about 4).
@export var ram_min_speed := 1.0
## Seconds two ships must be apart before ramming each other can hurt again.
@export var ram_cooldown := 1.0

@export_group("Whirlpool")
## The fewest seconds between two hits from a whirlpool's middle.
@export var whirlpool_hit_gap := 2.0
## How far below its usual height the ship dips in a whirlpool's middle.
@export var whirlpool_dip := 0.6

@export_group("Bottle Effects")
## Top speed times this for each blue bottle ("speed") in play: 2 = double,
## two bottles 4x.
@export var speed_boost := 2.0
## How strongly the ship glows while an effect lasts (0 = not at all).
@export var effect_glow := 0.7

@export_group("")


# =============================================================================
# 2. FIXED VALUES
# =============================================================================

# --- Controls ---
# The ship reads input actions named per player ("p1_forward", "p2_fire_left"),
# each bound to keys and controller inputs. They're created at startup unless
# the Input Map already has them. Edit the tables below to change keys.
#
#                player 1          player 2          controller (either player)
#   forward      W                 Up arrow          left stick up, D-pad up, right trigger
#   back         S                 Down arrow        left stick down, D-pad down, left trigger
#   left         A                 Left arrow        left stick left, D-pad left
#   right        D                 Right arrow       left stick right, D-pad right
#   fire_left    F                 K                 left shoulder (LB / L1)
#   fire_right   G                 L                 right shoulder (RB / R1)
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
# Controller buttons, and analog axes as [axis, direction (-1 or +1)].
const CONTROLLER := {
	"forward": {"buttons": [JOY_BUTTON_DPAD_UP], "axes": [[JOY_AXIS_LEFT_Y, -1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"back": {"buttons": [JOY_BUTTON_DPAD_DOWN], "axes": [[JOY_AXIS_LEFT_Y, 1.0], [JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"left": {"buttons": [JOY_BUTTON_DPAD_LEFT], "axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	"right": {"buttons": [JOY_BUTTON_DPAD_RIGHT], "axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	"fire_left": {"buttons": [JOY_BUTTON_LEFT_SHOULDER], "axes": []},
	"fire_right": {"buttons": [JOY_BUTTON_RIGHT_SHOULDER], "axes": []},
}
# Ignore small stick movement so an off-centre stick doesn't make the ship creep.
const STICK_DEADZONE := 0.2
# Slower than this (units per second) counts as standing still: no wake, no trail.
const MIN_WAKE_SPEED := 0.3

# --- Parts of the ship model (Kenney ship-large.glb) ---
const REAR_SAIL := "sail-b"
const FRONT_SAIL := "sail-a"
# Every part whose name starts with one of these gets the sail colour.
const TINTED_PARTS := ["sail", "flag"]
# How much sunlight shines through the sails and flags, so their far side
# shows their own colour rather than only the blue sky light (0 = none).
const CLOTH_GLOW := Color(1.0, 1.0, 1.0)

# --- Sounds ---
# How loud a cannonball's crash into a ship is (audio/sfx/cannon_hit.ogg is
# much louder than the other effects).
const CANNON_HIT_VOLUME := -12.0

# --- Wake ---
# How far behind the ship's centre the wake rings are dropped.
const WAKE_BEHIND := 0.8

# --- Depth check ---
# Depth-check rays run from this far above the water to this far below it.
const RAY_START_ABOVE := 5.0
const RAY_END_BELOW := 20.0
# Floating things (cannonballs, bottles) a ray may skip before giving up.
const MAX_BALLS_IN_THE_WAY := 3

# --- Bumping into other ships ---
# Seen from above, each hull is a capsule: a bow-to-stern line this far each
# way from the middle, thickened by HULL_RADIUS (about 2.8 x 1.0, like the hitbox).
const HULL_HALF_LENGTH := 0.9
const HULL_RADIUS := 0.5
# A contact within 45 degrees of straight out sideways (cos 45) is "on the side".
const SIDE_CONTACT := 0.707

# --- Whirlpools ---
# How fast the ship dips into a whirlpool's middle and bobs back up.
const DIP_SPEED := 1.5

# --- Hits ---
# The invisible box cannonballs hit (width, height, length), raised to cover the deck.
const HITBOX_SIZE := Vector3(1.0, 1.8, 2.8)
const HITBOX_RAISE := 0.5
# Size of the splinter burst where a ball strikes.
const SPLINTER_SIZE := 0.5
# A dropped sail shrinks to this fraction of its height, over this many seconds.
const DROPPED_SAIL_HEIGHT := 0.06
const SAIL_DROP_TIME := 0.6
# The bright flash when a shot lands, and how long it takes to fade.
const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
const HIT_FLASH_TIME := 0.18
# The bottle-effect glow.
const GLOW_SHADER := preload("res://shaders/ship_glow.gdshader")
const EFFECT_WARNING_TIME := 3.0  # blinks for this long before running out...
const EFFECT_BLINK_RATE := 3.0    # ...this many times a second
const EFFECT_COLOR_TIME := 1.0    # with two effects, seconds on each colour
# Effects that add up when picked up again (the others just restart).
const STACKING_EFFECTS := ["speed"]
# The smoke trail behind each cannonball.
const SMOKE_TRAIL := preload("res://scripts/smoke_trail.gd")

# --- Kraken slayer ---
# The colour the sails turn, and how long the change takes.
const SLAYER_COLOR := Color(0.9, 0.12, 0.08)
const SLAYER_FADE_TIME := 0.8

# --- Sinking ---
const SINK_DEPTH := 3.0          # how far down she goes
const SINK_PITCH_DEGREES := 25.0 # stern goes under first, bow tips up
const SINK_ROLL_DEGREES := 15.0  # rolls over onto one side
# The flames (and the spreading char) finish this far through the sinking.
const FIRE_OUT_AT := 0.6
# The orange glow from the fire.
const FIRE_LIGHT_COLOR := Color(1.0, 0.5, 0.15)
const FIRE_LIGHT_ENERGY := 3.0
const FIRE_LIGHT_RANGE := 5.0
# Blackens the ship while it burns.
const BURN_SHADER := preload("res://shaders/burn.gdshader")
const DamageLook := preload("res://scripts/damage_look.gd")


# =============================================================================
# STATE (changes during play)
# =============================================================================

## Sent when this ship takes its last hit and starts to sink.
signal sank

@onready var trail: GPUParticles3D = $Trail

# Forward speed (negative = astern). Kept between frames: the ship's momentum.
var speed := 0.0
# The Wind node (wind.gd), or null for no wind.
var wind: Node = null
# The flag parts of the model, which turn to stream downwind.
var flags: Array[Node3D] = []

var hits := 0
var sails_down := 0  # 0, 1 or 2
# Each dropped sail's full height, for raising it again: {part name: scale.y}.
var sail_heights := {}
var sinking := false
# True while a waterspout holds the ship in the air: no sailing or firing.
var thrown := false
# Overlay materials shared by every part of the ship: flash, then glow, then
# char (null until she sinks), chained by next_pass.
var flash_material: ShaderMaterial = null
var glow_material: ShaderMaterial = null
var burn_material: ShaderMaterial = null
var flash_tween: Tween = null
# Has red kraken-slayer sails.
var is_red := false
# Bottle effects in play:
# {name: {"left": seconds, "total": seconds, "color": glow, "stacks": count}}.
var effects := {}
# 1 when a shield blocks a hit, fading to 0.
var shield_flare := 0.0
# The ship's actual velocity last tick (cannonballs inherit it).
var velocity := Vector3.ZERO
# Sideways shove from cannon recoil, fading to zero.
var recoil := Vector3.ZERO
# Usual height on the water, and how far a whirlpool, and the damage it has
# taken (damage_look.gd), have put it below that.
var float_height := 0.0
var dip := 0.0
var damage_depth := 0.0
# Seconds until a whirlpool's middle can hurt this ship again.
var whirlpool_timer := 0.0
var wake_timer := 0.0
# Seconds until each side can fire again.
var cannon_timers := {"fire_left": 0.0, "fire_right": 0.0}
# Ships touched recently: {ship: seconds until ramming it can hurt again}.
var ram_timers := {}


func _ready() -> void:
	apply_ship_file()
	setup_controls()
	paint_sails()
	flash_material = make_flash_material()
	glow_material = make_glow_material()
	make_hitbox()
	if wind_chart == null:
		wind_chart = make_wind_chart()
	flags.assign(find_children("flag*", "Node3D", true, false))
	add_to_group("ships")  # for the camera, and for ships bumping into each other
	float_height = position.y
	add_child(DamageLook.new())  # smoke, settling and pips as it's hurt
	# The foam trail stays where it's let go, but can move with the ship
	# when the sea is swapped (anchored_particles.gd, game_mode.gd's swap_sea).
	AnchoredParticles.anchor(trail)


# Sets hit points and top speed from `ship_file`, and returns everything in
# it. The sails come down at the same share of the hit points as before.
func apply_ship_file() -> Dictionary:
	if ship_file == "":
		return {}
	var settings := ComputerCaptain.read_ship_file(ship_file)
	if settings.has("hit points"):
		var share := float(settings["hit points"]) / max_hits
		rear_sail_hits = maxi(roundi(rear_sail_hits * share), 1)
		front_sail_hits = maxi(roundi(front_sail_hits * share), 1)
		max_hits = settings["hit points"]
	move_speed = settings.get("top speed", move_speed)
	return settings


# =============================================================================
# 3. EACH FRAME
# =============================================================================

func _physics_process(delta: float) -> void:
	if sinking or thrown:
		return
	if wind == null:
		# The Wind node may start up after the ships, so look for it here.
		wind = Sea.first(self, "wind")
	var pools := Sea.nodes(self, "whirlpools")
	var moved := sail(delta, pools)
	feel_whirlpool_middle(delta, pools)
	fire_cannons(delta)
	leave_wake(delta, moved)
	fly_flags()


# Updates the bottle-effect glow, and keeps the char stuck to the hull as
# she tilts and sinks (the char shader works in the ship's own space).
func _process(delta: float) -> void:
	update_effects(delta)
	if burn_material:
		burn_material.set_shader_parameter("ship_inverse", Projection(global_transform.affine_inverse()))


# Steers and moves the ship from its controls, sails, wind, recoil and any
# whirlpools, but only into clear, deep water. Returns true if it moved.
func sail(delta: float, pools: Array[Node]) -> bool:
	var start_position := global_position
	var throttle := read_throttle()  # -1 (astern) .. 1 (full sail)
	var steer := read_steer()  # -1 (hard right) .. 1 (hard left)

	var whirl_drift := Vector3.ZERO
	var whirl_spin := 0.0
	for pool in pools:
		whirl_drift += pool.pull_at(global_position)
		whirl_spin += pool.spin_at(global_position)

	# Turning doesn't depend on speed or wind.
	var new_basis := global_transform.basis.rotated(Vector3.UP, (steer * turn_speed + whirl_spin) * delta)
	var forward := -new_basis.z

	# Ahead: limited by sails left and the wind. Astern: a slow crawl.
	var target_speed: float
	if throttle >= 0.1:
		target_speed = throttle * move_speed * sail_power() * speed_with_wind(forward)
	else:
		target_speed = throttle * move_speed * reverse_speed * sail_power()
	if has_effect("speed"):
		target_speed *= pow(speed_boost, effects["speed"]["stacks"])  # blue bottles

	# Momentum: speed up at one rate, coast down at another.
	var rate := acceleration if absf(target_speed) > absf(speed) else coast_slowdown
	speed = move_toward(speed, target_speed, rate * delta)

	recoil = recoil.move_toward(Vector3.ZERO, recoil_fade * delta)

	# No sideways drift astern (sails aren't drawing), so a ship can always
	# back straight off a shore.
	var motion := forward * speed + leeway_drift(forward, maxf(throttle, 0.0)) + recoil + whirl_drift
	var new_position := global_position + motion * delta

	# Running into another ship may do damage; the checks below then stop us.
	var bumped := ship_in_the_way(new_position, new_basis)
	if bumped:
		collide_with(bumped, new_position, new_basis, motion)
	count_down_rams(delta)

	if is_clear(new_position, new_basis):
		global_transform = Transform3D(new_basis, new_position)
	elif is_clear(global_position, new_basis):
		# Moving is blocked: stop, but still turn so the player can steer away.
		global_transform.basis = new_basis
		speed = 0.0
		recoil = Vector3.ZERO
	elif is_clear(new_position, global_transform.basis):
		# Only the turn is blocked (e.g. backing off a rock): move, don't turn.
		global_position = new_position
	else:
		# Boxed in.
		speed = 0.0
		recoil = Vector3.ZERO

	velocity = (global_position - start_position) / delta
	return velocity.length() > MIN_WAKE_SPEED


# Fraction of top speed heading `forward`: the ship's own share plus the
# wind's share times wind_power. Always 1.0 with the wind off.
func speed_with_wind(forward: Vector3) -> float:
	return (1.0 - wind_share) + wind_share * wind_power(forward)


# How well the wind fills the sails heading `forward` (Wind Chart times
# wind strength). 1.0 with no wind.
func wind_power(forward: Vector3) -> float:
	if not has_wind():
		return 1.0
	var blow: Vector3 = wind.blowing_toward()
	if blow.length() < 0.001:
		return 0.0  # flat calm: sails do nothing
	# Angle to where the wind comes FROM: 0 = into it, 180 = right behind.
	var wind_from := -blow.normalized()
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	var angle := rad_to_deg(acos(clampf(flat_forward.dot(wind_from), -1.0, 1.0)))
	return wind_chart.sample(angle / 180.0) * blow.length()


# The wind's sideways push on the sails, as a velocity: only the part across
# the ship, scaled by how much sail is set and standing.
func leeway_drift(forward: Vector3, sail_set: float) -> Vector3:
	if not has_wind():
		return Vector3.ZERO
	var blow: Vector3 = wind.blowing_toward()
	var across := blow - forward * blow.dot(forward)
	across.y = 0.0
	return across * leeway * move_speed * sail_set * sail_power()


# True if there's a wind to sail by: a Wind node that's switched on.
func has_wind() -> bool:
	return wind != null and wind.enabled


# Speed fraction from the sails left standing.
func sail_power() -> float:
	match sails_down:
		0: return 1.0
		1: return one_sail_speed
		_: return no_sail_speed


# Fires each side whose button is pressed and that has reloaded.
func fire_cannons(delta: float) -> void:
	for control in cannon_timers:
		cannon_timers[control] = maxf(cannon_timers[control] - delta, 0.0)
		if wants_to_fire(control) and cannon_timers[control] == 0.0:
			cannon_timers[control] = cannon_cooldown
			var starboard := global_transform.basis.x  # the ship's right
			fire_cannon(-starboard if control == "fire_left" else starboard)


# Launches one cannonball out of the side facing `direction`.
func fire_cannon(direction: Vector3) -> void:
	var ball := cannonball_scene.instantiate() as RigidBody3D
	# Added to the scene, not the ship, so it isn't carried along by the ship.
	get_parent().add_child(ball)
	ball.global_position = global_position + direction * cannon_offset + Vector3.UP * cannon_height
	ball.linear_velocity = direction * cannon_speed + Vector3.UP * cannon_lift + velocity
	ball.set_meta("shooter", self)  # so our own balls never hit us
	ball.set_meta("power", cannon_power)
	ball.water_level = water.water_height
	SMOKE_TRAIL.attach(ball)
	Audio.play_sfx_3d("cannon_fire", ball.global_position)
	get_tree().create_timer(cannonball_lifetime, false).timeout.connect(ball.queue_free)
	# Recoil builds up with rapid fire, capped at recoil_max (or one full kick).
	recoil = (recoil - direction * recoil_kick).limit_length(maxf(recoil_max, recoil_kick))


# While moving: run the foam trail and drop a wake ring every wake_interval.
func leave_wake(delta: float, moved: bool) -> void:
	trail.emitting = moved
	if not moved:
		return
	wake_timer -= delta
	if wake_timer <= 0.0:
		wake_timer = wake_interval
		var stern := global_position + global_transform.basis.z * WAKE_BEHIND
		water.add_impact(stern, wake_strength)


# Turns every flag to stream downwind. A flag's cloth hangs along its -Z,
# so point -Z the way the wind blows.
func fly_flags() -> void:
	if not has_wind():
		return
	var blow: Vector3 = wind.blowing_toward()
	if blow.length() < 0.001:
		return  # calm: leave them as they are
	var downwind := Basis.looking_at(blow.normalized(), Vector3.UP)
	for flag in flags:
		flag.global_basis = downwind.scaled(flag.global_basis.get_scale())


# In a whirlpool's middle the ship dips and takes a hit at most every
# whirlpool_hit_gap seconds; out of it, it rises back up.
func feel_whirlpool_middle(delta: float, pools: Array[Node]) -> void:
	whirlpool_timer = maxf(0.0, whirlpool_timer - delta)
	var in_middle := false
	for pool in pools:
		if pool.is_in_middle(global_position):
			in_middle = true
			break
	dip = move_toward(dip, whirlpool_dip if in_middle else 0.0, DIP_SPEED * delta)
	position.y = float_height - dip - damage_depth
	if in_middle and whirlpool_timer <= 0.0:
		whirlpool_timer = whirlpool_hit_gap
		take_hit(global_position + Vector3.UP * HITBOX_RAISE)


# =============================================================================
# 4. STAYING IN THE WATER
# =============================================================================

# True if the ship can be at `pos`, turned to `ship_basis`: deep water
# underneath and no other ship in the way. (Ships first: it's cheaper than raycasts.)
func is_clear(pos: Vector3, ship_basis: Basis) -> bool:
	return ship_in_the_way(pos, ship_basis) == null and is_afloat(pos, ship_basis)


# True if there's deep enough water under every one of the hull_points.
func is_afloat(pos: Vector3, ship_basis: Basis) -> bool:
	for point in hull_points:
		if not is_deep_water(pos + ship_basis * point):
			return false
	return true


# Casts a ray down through `point`: true if the first solid thing it hits
# (seabed, shore or rock) is deep enough. The water isn't solid.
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
			# A cannonball or bottle isn't land: skip it and look again.
			query.exclude = query.exclude + [hit.rid]
			continue
		return hit.position.y < water_level - min_depth
	return false


# The ship this one would overlap at `pos`, turned to `ship_basis`, or null.
# Sinking ships don't count, so others can sail over them.
func ship_in_the_way(pos: Vector3, ship_basis: Basis) -> Node3D:
	for other in Sea.nodes(self, "ships"):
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


# We're about to sail into `other`: if closing fast enough, damage whichever
# ship was struck on its side.
func collide_with(other: Node3D, my_pos: Vector3, my_basis: Basis, motion: Vector3) -> void:
	var already_touching: bool = ram_timers.has(other)
	# Touching restarts the cooldown for both ships, hit or not.
	ram_timers[other] = ram_cooldown
	other.ram_timers[self] = ram_cooldown
	if already_touching:
		return

	var touch := closest_hull_points(my_pos, my_basis, other.global_position, other.global_basis)
	var toward_them := touch[1] - touch[0]
	if toward_them.length() < 0.001:
		return  # exactly on top of each other: no sensible direction
	toward_them = toward_them.normalized()

	# How fast the hulls are coming together.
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


# True if `direction` (from the centre line to the contact) points out of the
# ship's side rather than its bow or stern.
func is_side_contact(ship_basis: Basis, direction: Vector3) -> bool:
	var starboard := Vector3(ship_basis.x.x, 0.0, ship_basis.x.z).normalized()
	return absf(direction.dot(starboard)) > SIDE_CONTACT


# Forgets ships we've been apart from for ram_cooldown, so ramming them hurts again.
func count_down_rams(delta: float) -> void:
	for other in ram_timers.keys():
		ram_timers[other] -= delta
		if ram_timers[other] <= 0.0:
			ram_timers.erase(other)


# =============================================================================
# 5. TAKING HITS
# =============================================================================

# Builds the invisible Area3D box that reports cannonballs and bottles flying in.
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


# Something flew into the hitbox: a bottle is picked up, a cannonball hits.
func _on_hitbox_body_entered(body: Node3D) -> void:
	if body.has_method("pick_up"):  # a bottle
		if not sinking:
			body.pick_up(self)
		return
	# Only cannonballs carry a "shooter"; ignore our own.
	if sinking or not body.has_meta("shooter"):
		return
	var shooter: Variant = body.get_meta("shooter")
	if shooter == self:
		return
	var where := body.global_position
	var power: int = body.get_meta("power", 1)
	if not is_instance_valid(shooter):
		shooter = null  # its ship has gone since it fired
	body.queue_free()
	# One cannonball, one crash (cannon_hit, CANNON_HIT_VOLUME), however
	# many hits it does.
	Audio.play_sfx_3d("cannon_hit", where, CANNON_HIT_VOLUME)
	for i in power:
		take_hit(where, shooter, false)


# Counts one hit: splinters, a sail down at some counts, sinking at the last.
# `attacker` is the ship or tentacle that did it, if any. `with_sound` false
# leaves out the crash (a cannonball plays its own).
func take_hit(where: Vector3, attacker: Node3D = null, with_sound := true) -> void:
	if sinking:
		return
	if has_effect("shield") and randf() < shield_strength():
		shield_flare = 1.0  # blocked
		return
	last_attacker = attacker  # null for damage with nobody behind it
	hits += 1
	hit_flash()
	if with_sound:
		Audio.play_sfx_3d("hit_wood", where)
	# Splinters reuse the water's splash effect.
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
	Ranks.credit_hit(attacker, self)  # rank points for whoever did it


# Brings a sail down: it shrinks toward the yard at its base.
func drop_sail(part_name: String) -> void:
	var sail_part := find_child(part_name, true, false) as Node3D
	sails_down += 1  # slows the ship even if the part is missing
	if sail_part == null:
		push_warning("No part called '%s' in the ship model." % part_name)
		return
	if not sail_heights.has(part_name):
		sail_heights[part_name] = sail_part.scale.y
	create_tween().tween_property(sail_part, "scale:y", sail_part.scale.y * DROPPED_SAIL_HEIGHT, SAIL_DROP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# Puts a dropped sail back up (after a repair).
func raise_sail(part_name: String) -> void:
	sails_down = maxi(sails_down - 1, 0)
	var sail_part := find_child(part_name, true, false) as Node3D
	if sail_part == null or not sail_heights.has(part_name):
		return
	create_tween().tween_property(sail_part, "scale:y", sail_heights[part_name], SAIL_DROP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)  # a little overshoot as it fills


# Repairs `amount` hits (a bottle does this); hits can go below 0 as spare
# health. A sail goes back up once hits drop below the count that downed it.
func heal(amount: int = 1) -> void:
	if sinking:
		return
	var before := hits
	hits -= amount
	if before >= front_sail_hits and hits < front_sail_hits:
		raise_sail(FRONT_SAIL)
	if before >= rear_sail_hits and hits < rear_sail_hits:
		raise_sail(REAR_SAIL)


# Kraken slayer badge: fades each sail (down or not) to SLAYER_COLOR, using
# its own copy of the material. Hull and flags are left alone.
func turn_red() -> void:
	if is_red:
		return
	is_red = true
	var model := get_node("Ship")
	# owned = false: the parts belong to the imported model, not this scene.
	for part: MeshInstance3D in model.find_children("sail*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			# Start from the paint_sails tint if there is one.
			var material := part.get_surface_override_material(surface)
			if material == null:
				material = part.mesh.surface_get_material(surface)
			if not material is StandardMaterial3D:
				continue
			var tinted := material.duplicate() as StandardMaterial3D
			part.set_surface_override_material(surface, tinted)
			create_tween().tween_property(tinted, "albedo_color", SLAYER_COLOR, SLAYER_FADE_TIME)


# The last hit: fire breaks out, then she tips and goes under.
func sink() -> void:
	sinking = true
	trail.emitting = false
	Audio.play_sfx_3d("burning", global_position)
	sank.emit()

	var fire := make_fire()
	add_child(fire)
	var glow := OmniLight3D.new()
	glow.light_color = FIRE_LIGHT_COLOR
	glow.light_energy = FIRE_LIGHT_ENERGY
	glow.omni_range = FIRE_LIGHT_RANGE
	glow.position = Vector3(0, 1.0, 0)
	add_child(glow)
	burn_material = make_burn_material()

	# All at once: sink, pitch and roll, while the fire and char play out.
	var tween := create_tween().set_parallel(true)
	# Sunk in mid-air (thrown by a waterspout): she falls into the sea.
	var from_y := float_height if thrown else position.y
	tween.tween_property(self, "position:y", from_y - SINK_DEPTH, sink_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)  # slow, then faster
	tween.tween_property(self, "rotation:x", rotation.x + deg_to_rad(SINK_PITCH_DEGREES), sink_time)
	tween.tween_property(self, "rotation:z", rotation.z + deg_to_rad(SINK_ROLL_DEGREES), sink_time)
	tween.tween_property(glow, "light_energy", 0.0, sink_time * FIRE_OUT_AT)
	tween.tween_method(func(amount: float): burn_material.set_shader_parameter("burn", amount),
		0.0, 1.0, sink_time * FIRE_OUT_AT)
	tween.tween_callback(func(): fire.emitting = false).set_delay(sink_time * FIRE_OUT_AT)
	# Once she's gone: hide her, and let the camera forget her.
	tween.chain().tween_callback(func():
		hide()
		remove_from_group("ships"))


# Makes the char material, drawn over the ship after the flash and glow.
func make_burn_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BURN_SHADER
	material.set_shader_parameter("burn", 0.0)
	material.set_shader_parameter("ship_inverse", Projection(global_transform.affine_inverse()))
	# A mesh has one overlay slot (the flash), so chain on after the glow.
	glow_material.next_pass = material
	return material


# Makes the hit-flash material and sets it as every mesh's overlay, which is
# drawn over the model's own materials. Invisible until a shot lands.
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


# Makes the bottle-effect glow material, chained after the hit flash.
func make_glow_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("strength", 0.0)
	flash_material.next_pass = material
	return material


## What carries over when the ship sails through a passage to another
## seascape (game_mode.gd): damage, bottle effects, red sails and speed.
func carry_state() -> Dictionary:
	return {"hits": hits, "effects": effects.duplicate(true), "red": is_red, "speed": speed}


## Puts back carry_state()'s damage (with its sails down), effects, red
## sails and speed, on a ship just built in the new seascape.
func restore_state(state: Dictionary) -> void:
	var carried_hits: int = state.get("hits", 0)
	for hit in range(1, carried_hits + 1):
		if hit == rear_sail_hits:
			drop_sail(REAR_SAIL)
		if hit == front_sail_hits:
			drop_sail(FRONT_SAIL)
	hits = carried_hits  # below 0 is spare health from bottles
	effects = state.get("effects", {}).duplicate(true)
	if state.get("red", false):
		turn_red()
	speed = state.get("speed", 0.0)


# Gives the ship a bottle's effect for `seconds`, glowing `color`.
# The same effect again restarts its time, and adds a stack if it stacks.
func add_effect(effect: String, seconds: float, color: Color) -> void:
	if sinking:
		return
	var stacks := 1
	if has_effect(effect) and effect in STACKING_EFFECTS:
		stacks += effects[effect]["stacks"]
	effects[effect] = {"left": seconds, "total": seconds, "color": color, "stacks": stacks}


# The chance a shield blocks a hit: 1 when picked up, fading to 0 as it runs out.
func shield_strength() -> float:
	if not has_effect("shield"):
		return 0.0
	return effects["shield"]["left"] / effects["shield"]["total"]


# True while the ship has `effect` ("speed", "shield", ...).
func has_effect(effect: String) -> bool:
	return effects.has(effect)


# Counts the effects down, removes any that have run out, and sets the glow.
func update_effects(delta: float) -> void:
	shield_flare = move_toward(shield_flare, 0.0, delta * 2.0)
	if effects.is_empty():
		return  # glow already off
	for effect in effects.keys():
		effects[effect]["left"] -= delta
		if effects[effect]["left"] <= 0.0 or sinking:
			effects.erase(effect)
	if effects.is_empty():
		glow_material.set_shader_parameter("strength", 0.0)
		return
	# With several effects, fade from one colour to the next.
	var all := effects.values()
	var time := Time.get_ticks_msec() / 1000.0
	var color: Color = all[0]["color"]
	if all.size() > 1:
		var step := time / EFFECT_COLOR_TIME
		var from: Color = all[int(step) % all.size()]["color"]
		var to: Color = all[(int(step) + 1) % all.size()]["color"]
		color = from.lerp(to, smoothstep(0.6, 1.0, fposmod(step, 1.0)))
	# Blink as the soonest effect runs out (only for longer effects).
	var strength := effect_glow
	var soonest: Dictionary = all.reduce(func(a, b): return a if a["left"] < b["left"] else b)
	if soonest["left"] < EFFECT_WARNING_TIME and soonest["total"] > EFFECT_WARNING_TIME * 2.0:
		strength *= 0.5 + 0.5 * sin(time * TAU * EFFECT_BLINK_RATE)
	# A shield's glow fades with it, and flares when it blocks a hit.
	if has_effect("shield"):
		strength = strength * (0.25 + 0.75 * shield_strength()) + shield_flare * 1.5
	glow_material.set_shader_parameter("glow_color", color)
	glow_material.set_shader_parameter("strength", strength)


# Builds the sinking ship's fire: particles rising off the deck, yellow to
# orange to red, fading to grey smoke.
func make_fire() -> GPUParticles3D:
	# Colour over each particle's life.
	# Colours change in flat steps (toon style), not a smooth blend.
	var colors := ToonStyle.flatten(Gradient.new())
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 0.85])
	colors.colors = PackedColorArray([
		Color(1.0, 0.9, 0.35, 1.0),    # yellow
		Color(1.0, 0.45, 0.05, 1.0),   # orange
		Color(0.95, 0.22, 0.06, 1.0),  # red
		Color(0.25, 0.25, 0.25, 0.5),  # grey smoke, then it vanishes
	])
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = colors

	# Size over each particle's life: full size, shrinking to 30%.
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.3))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = shrink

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

	# Each particle: a camera-facing square with a round blob (a flat disc with
	# a hard edge in the toon style).
	var blob_texture := ToonStyle.make_blob_texture()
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

# The built-in tall-ship wind chart: x = angle from the wind (0 = into it,
# 1 = straight behind), y = fraction of the wind's share of speed.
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
		chart.add_point(point, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return chart


# The ship's controls: the player's input, or the captain's decisions if the
# computer sails it.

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


# True on the frame "fire_left" or "fire_right" is pressed.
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
			# Physical keys keep WASD in place on other layouts (e.g. French ZQSD).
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


# Tints the sails and flags sail_color, each with its own material copy (the
# tint multiplies the texture, so shading stays), with sunlight shining
# through the cloth (CLOTH_GLOW). Safe to call again after sail_color
# changes; white gives back the model's own colours.
func paint_sails() -> void:
	# owned = false: also search inside the imported model.
	for part in find_children("*", "MeshInstance3D", true, false):
		if not TINTED_PARTS.any(func(prefix): return part.name.begins_with(prefix)):
			continue
		var mesh_part := part as MeshInstance3D
		for surface in mesh_part.mesh.get_surface_count():
			var material := mesh_part.mesh.surface_get_material(surface)
			if not material is StandardMaterial3D:
				continue
			var cloth := material.duplicate() as StandardMaterial3D
			cloth.albedo_color = sail_color
			cloth.backlight_enabled = true
			cloth.backlight = CLOTH_GLOW
			# The cloth would shade its own far side (shadows), which would
			# block the glow through it.
			cloth.disable_receive_shadows = true
			mesh_part.set_surface_override_material(surface, cloth)

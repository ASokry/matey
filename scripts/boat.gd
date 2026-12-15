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
##   Every setting shows up in the Inspector, grouped by topic; hover over one
##   to see what it does.
##
## HOW THIS FILE IS LAID OUT
##   1. Settings (the @export lines): everything you can tweak in the Inspector
##   2. Fixed values: key bindings and other constants
##   3. Each frame: _physics_process, then sailing (with wind), firing,
##      the wake and the flags
##   4. Staying in the water: depth checks under the hull
##   5. Taking hits: hitbox, falling sails, fire and sinking
##   6. Setting up: controls, sail colour, wind chart (run once at the start)
##
## SAILING AND WIND
##   "Forward" sets the sails; the WIND decides how fast that makes you go.
##   A tall ship (square sails) can't sail into the wind: within about 60
##   degrees of where the wind comes from, it barely moves. It's quick with
##   the wind on its side, and fastest with the wind behind it at an angle.
##   That speed-by-angle chart is "Wind Chart" in the Inspector (a curve you
##   can reshape by dragging). To get upwind, zigzag across it ("tacking").
##   The ship also has momentum: it gathers speed gradually and coasts after
##   you let go. The wind pushes it a little sideways too ("leeway").
##   Turning doesn't depend on the wind, so a ship with no sails left can
##   still turn on the spot.
##   The wind itself (direction, strength, gusts) comes from the Wind node
##   (wind.gd). Without one, ships sail at full speed in every direction.
##
## CANNON RECOIL
##   Every shot pushes the ship sideways, away from the side that fired, and
##   the push fades over about a second. Fire one side over and over to
##   scoot sideways; fire both sides and the pushes cancel out. Set by
##   "Recoil Kick" and "Recoil Fade" under Cannons in the Inspector.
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
## behind. Height = fraction of top speed. Leave empty for the built-in
## tall-ship chart (see make_wind_chart).
@export var wind_chart: Curve

@export_group("Controls")
## Which player sails this ship: 1 or 2. Picks the keys (see KEYBOARD below)
## and the controller (player 1 = first controller, player 2 = second).
@export_range(1, 2) var player := 1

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
@export var recoil_max := 4.0

@export_group("Damage")
## Hits from the other ship's cannonballs before this ship sinks.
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
#   forward      Up arrow          W                 left stick up, D-pad up, right trigger
#   back         Down arrow        S                 left stick down, D-pad down, left trigger
#   left         Left arrow        A                 left stick left, D-pad left
#   right        Right arrow       D                 left stick right, D-pad right
#   fire_left    , (comma)         Z                 left shoulder (LB / L1)
#   fire_right   . (period)        X                 right shoulder (RB / R1)
#
# To change a key, edit the tables below. To add a key, add it to the list.
# The stick and triggers are analog: push a little to go or turn slowly.
#
# The actions are created when the game starts. If you'd rather set them up in
# the editor, add actions with the same names under Project > Project
# Settings > Input Map, and this script will leave yours alone.
const KEYBOARD := {
	1: {
		"forward": [KEY_UP], "back": [KEY_DOWN], "left": [KEY_LEFT], "right": [KEY_RIGHT],
		"fire_left": [KEY_COMMA], "fire_right": [KEY_PERIOD],
	},
	2: {
		"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"fire_left": [KEY_Z], "fire_right": [KEY_X],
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
# A ray may pass through this many floating balls before giving up.
const MAX_BALLS_IN_THE_WAY := 3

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
# The smoke trail that follows each cannonball (see smoke_trail.gd).
const SMOKE_TRAIL := preload("res://scripts/smoke_trail.gd")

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
var sinking := false
# The char material shared by every part of this ship. null until she sinks.
var burn_material: ShaderMaterial = null
# The hit-flash material shared by every part of this ship, and the tween that fades it out.
var flash_material: ShaderMaterial = null
var flash_tween: Tween = null
# How fast the ship is moving, so cannonballs keep the ship's speed too.
var velocity := Vector3.ZERO
# The sideways shove from cannon recoil (a velocity, fading to zero).
var recoil := Vector3.ZERO
var wake_timer := 0.0
# Seconds until each side can fire again.
var cannon_timers := {"fire_left": 0.0, "fire_right": 0.0}


func _ready() -> void:
	setup_controls()
	paint_sails()
	flash_material = make_flash_material()
	make_hitbox()
	if wind_chart == null:
		wind_chart = make_wind_chart()
	for part in find_children("flag*", "Node3D", true, false):
		flags.append(part)
	# Lets the camera find every ship to keep them all in view.
	add_to_group("ships")


# =============================================================================
# 3. EACH FRAME
# =============================================================================

# Runs every physics tick (60 times a second).
func _physics_process(delta: float) -> void:
	if sinking:
		return  # no steering or firing once she's going down
	if wind == null:
		# The Wind node may start up after the ships, so look for it here.
		wind = get_tree().get_first_node_in_group("wind")
	var moved := sail(delta)
	fire_cannons(delta)
	leave_wake(delta, moved)
	fly_flags()


# Reads the player's controls, works out the ship's speed from its sails and
# the wind, and moves and turns it, but only into deep enough water.
# Returns true if the ship actually moved.
func sail(delta: float) -> bool:
	var start_position := global_position
	var throttle := Input.get_axis(act("back"), act("forward"))  # how much sail is set, -1..1
	var steer := Input.get_axis(act("right"), act("left"))

	# Turning first: it doesn't depend on speed or wind.
	var new_basis := global_transform.basis.rotated(Vector3.UP, steer * turn_speed * delta)
	var forward := -new_basis.z

	# The speed the sails are trying to reach right now.
	# Forward: limited by sails left (damage) and the angle to the wind.
	# Back: a slow, steady crawl astern.
	var target_speed: float
	if throttle >= 0.1:
		target_speed = throttle * move_speed * sail_power() * wind_power(forward)
	else:
		target_speed = throttle * move_speed * reverse_speed * sail_power()

	# Momentum: ease the actual speed toward the target, quickly when speeding
	# up, slowly when slowing down (coasting).
	var rate := acceleration if absf(target_speed) > absf(speed) else coast_slowdown
	speed = move_toward(speed, target_speed, rate * delta)

	# Cannon recoil fades away a little every frame.
	recoil = recoil.move_toward(Vector3.ZERO, recoil_fade * delta)

	# Where the ship WANTS to be: along its heading, plus sideways drift from
	# the wind, plus any shove from cannon recoil.
	var motion := forward * speed + leeway_drift(forward, absf(throttle)) + recoil
	var new_position := global_position + motion * delta

	# Go there only if it's deep water. Four cases:
	if is_afloat(new_position, new_basis):
		# 1. All clear: move and turn.
		global_transform = Transform3D(new_basis, new_position)
	elif is_afloat(global_position, new_basis):
		# 2. Moving would run aground: stop dead, but still allow the turn, so
		#    the player can steer away.
		global_transform.basis = new_basis
		speed = 0.0
		recoil = Vector3.ZERO
	elif is_afloat(new_position, global_transform.basis):
		# 3. Only the turn is the problem (e.g. bow against a rock while
		#    backing out): keep going straight, skip the turn.
		global_position = new_position
	else:
		# 4. Boxed in: stay put and stop.
		speed = 0.0
		recoil = Vector3.ZERO

	velocity = (global_position - start_position) / delta
	return velocity.length() > MIN_WAKE_SPEED


# How well the ship sails with the wind at its current angle, as a fraction
# of top speed (from the Wind Chart), times how strong the wind is.
# With no Wind node, always 1.0.
func wind_power(forward: Vector3) -> float:
	if wind == null:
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
	if wind == null:
		return Vector3.ZERO
	var blow: Vector3 = wind.blowing_toward()
	var across := blow - forward * blow.dot(forward)  # remove the along-the-ship part
	across.y = 0.0
	return across * leeway * move_speed * sail_set * sail_power()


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
		if Input.is_action_just_pressed(act(control)) and cannon_timers[control] == 0.0:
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
	SMOKE_TRAIL.attach(ball)
	Audio.play_sfx_3d("placeholder_cannon", ball.global_position)  # sound: audio/sfx/placeholder_cannon.*
	# Tidy up: remove it after a while so they don't pile up.
	get_tree().create_timer(cannonball_lifetime).timeout.connect(ball.queue_free)
	# Recoil: the ship is shoved the opposite way to the shot. Added on top of
	# any recoil still fading, so rapid fire builds up a bigger shove (up to
	# recoil_max).
	recoil = (recoil - direction * recoil_kick).limit_length(recoil_max)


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
	if wind == null:
		return
	var blow: Vector3 = wind.blowing_toward()
	if blow.length() < 0.001:
		return  # no wind: leave them as they are
	for flag in flags:
		var size := flag.global_basis.get_scale()  # keep the model's scale
		flag.global_basis = Basis.looking_at(blow.normalized(), Vector3.UP).scaled(size)


# =============================================================================
# 4. STAYING IN THE WATER
# =============================================================================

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
			# A floating ball isn't land: ignore it and look again.
			query.exclude = query.exclude + [hit.rid]
			continue
		return hit.position.y < water_level - min_depth
	return false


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
	# Only cannonballs count (they carry a "shooter"), and never our own.
	if sinking or not body.has_meta("shooter") or body.get_meta("shooter") == self:
		return
	var where := body.global_position
	body.queue_free()  # the ball is spent
	take_hit(where)


# Counts one hit and does whatever that hit number causes:
# splinters always, a sail coming down at some counts, sinking at the last.
func take_hit(where: Vector3) -> void:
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
	create_tween().tween_property(sail_part, "scale:y", sail_part.scale.y * DROPPED_SAIL_HEIGHT, SAIL_DROP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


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
	# So the char goes in as the flash material's "next pass": drawn right after it.
	flash_material.next_pass = material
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


# While she burns, tell the char shader where the ship is. It works in the
# ship's own space, so the char stays stuck to the hull as she tilts and sinks.
func _process(_delta: float) -> void:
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


# The full action name for this ship's player: act("forward") -> "p2_forward".
func act(control: String) -> String:
	return "p%d_%s" % [player, control]


# Creates this player's input actions from the KEYBOARD and CONTROLLER tables.
func setup_controls() -> void:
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
func paint_sails() -> void:
	if sail_color == Color.WHITE:
		return
	# The last argument (owned = false) makes it also search inside the
	# imported model, whose parts belong to the model rather than to this node.
	for part in find_children("*", "MeshInstance3D", true, false):
		if not TINTED_PARTS.any(func(prefix): return part.name.begins_with(prefix)):
			continue
		var mesh_part := part as MeshInstance3D
		for surface in mesh_part.mesh.get_surface_count():
			var material := mesh_part.mesh.surface_get_material(surface)
			if material is StandardMaterial3D:
				var tinted := material.duplicate() as StandardMaterial3D
				tinted.albedo_color = sail_color
				mesh_part.set_surface_override_material(surface, tinted)

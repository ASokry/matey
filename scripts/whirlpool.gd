extends Node3D
## A whirlpool that wanders slowly around the sea, dragging things round it.
##
## WHAT IT DOES
##   Anything on the water within `radius` is carried round the middle
##   (anticlockwise seen from above) and pulled in toward it. The closer to
##   the middle, the stronger: nothing at the edge, full strength in the
##   middle.
##     Ships     : carried round and pulled in, and slowly turned on the
##                 spot as well. At full sail a ship can still break free
##                 (top speed is about 4; the whirlpool's pull tops out
##                 below that). boat.gd asks pull_at() and spin_at() for this.
##                 In the very middle (`middle_radius`) a ship dips below
##                 the surface and takes a hit, at most one every 2 seconds
##                 (boat.gd asks is_in_middle()).
##     Floating things (bottles): carried round and pulled in. (Cannonballs
##                 sink as soon as they hit the water, see cannonball.gd.)
##   The whirlpool itself drifts slowly from one open-water spot to another,
##   never over the island or the rocks.
##
## SWITCHING IT ON AND OFF
##   `enabled` (the debug panel's Whirlpool switch). On: it appears in open
##   water away from the ships and fades in. Off: it fades out and lets go.
##   It starts off.
##
## HOW TO USE
##   Add a Node3D to the main scene and put this script on it. It builds its
##   own look (a disc drawn by whirlpool.gdshader).

## On or off. Starts off; the debug panel switches it.
@export var enabled := false:
	set(on):
		if on == enabled:
			return
		enabled = on
		if is_inside_tree():
			if on:
				appear()
			else:
				fade(0.0)

## How far out it reaches, in units (a ship is about 2.8 long).
@export var radius := 8.0
## How fast things are carried round, at the middle (units per second).
@export var swirl_speed := 2.5
## How fast things are pulled in, at the middle (units per second).
@export var pull_speed := 1.0
## How fast a ship is turned on the spot, at the middle (radians per second).
@export var spin_rate := 0.6
## A ship within this distance of the middle dips under and takes damage.
@export var middle_radius := 1.5
## How fast the whirlpool itself drifts around the sea.
@export var wander_speed := 0.5

# How high above the water the disc is drawn (just over the waves).
const DISC_HEIGHT := 0.08
# Seconds to fade in or out.
const FADE_TIME := 1.5
# Within this of the middle the inward pull eases off, so things circle
# the hole instead of jittering on the exact centre.
const EYE := 1.0
# Floating things higher than this above the water aren't affected
# (a cannonball still in the air flies over it).
const MAX_HEIGHT := 0.6
# How quickly a floating thing is brought up to the whirlpool's speed.
const GRIP := 2.0
# Open water all round the middle, this far out (see Sea.has_room), so the
# hole never sits on a rock or the beach.
const CLEARANCE := 3.0
# When switched on, it appears at least this far from every ship.
const AWAY_FROM_SHIPS := 9.0
# Random spots to try when looking for somewhere to appear or drift to.
const TRIES := 100
# It wanders anywhere on the sea, keeping off the walls (see sea.gd).
const SEA_EXTENT := Sea.SPOT_EXTENT

# 0 = not there, 1 = full strength. Fades in and out; scales everything.
var strength := 0.0
# The flat disc on the water that shows it, and the shader drawing the disc.
var disc: MeshInstance3D
var material: ShaderMaterial
# The looping rumble sound that follows the whirlpool (see make_rumble).
var rumble: AudioStreamPlayer3D
# The open-water spot it's drifting toward.
var wander_target := Vector3.ZERO
# The fade in progress, if any (stopped when a new fade starts).
var fade_tween: Tween


func _ready() -> void:
	add_to_group("whirlpools")  # ships look for this group
	add_to_group("whirlpool")   # the debug panel finds it with this
	make_disc()
	make_rumble()
	set_strength(0.0)
	if enabled:
		appear()


func _physics_process(delta: float) -> void:
	if strength <= 0.0:
		return
	wander(delta)
	carry_floating_things(delta)


# --- What ships ask (see boat.gd) ----------------------------------------

## The whirlpool's push on something at `where`, as a velocity: round the
## middle and in toward it. Zero outside the radius or when it's off.
func pull_at(where: Vector3) -> Vector3:
	var offset := Vector3(where.x - global_position.x, 0.0, where.z - global_position.z)
	var distance := offset.length()
	if strength <= 0.0 or distance >= radius or distance < 0.001:
		return Vector3.ZERO
	var closeness := 1.0 - distance / radius  # 0 at the edge, 1 in the middle
	var outward := offset / distance  # one unit, pointing away from the middle
	# Sideways to `outward` (a quarter turn): the way round the middle,
	# anticlockwise seen from above.
	var around := Vector3(outward.z, 0.0, -outward.x)
	# Full inward pull outside the eye, easing to nothing at the very centre.
	var inward_ease := minf(1.0, distance / EYE)
	var push := around * swirl_speed - outward * pull_speed * inward_ease
	return push * closeness * strength


## How fast a ship at `where` is turned on the spot (radians per second;
## positive = anticlockwise from above, same way as the swirl).
func spin_at(where: Vector3) -> float:
	var distance := Sea.flat_distance(where, global_position)
	if strength <= 0.0 or distance >= radius:
		return 0.0
	return spin_rate * (1.0 - distance / radius) * strength


## True if `where` is in the whirlpool's middle, where ships get dragged
## under. Only once it has (mostly) faded in.
func is_in_middle(where: Vector3) -> bool:
	if strength < 0.5:
		return false  # still fading in (or out)
	return Sea.flat_distance(where, global_position) < middle_radius


# --- Moving things -------------------------------------------------------

# Cannonballs and bottles floating in range get carried round too: their
# sideways speed is nudged toward the whirlpool's.
func carry_floating_things(delta: float) -> void:
	# Cannonballs and bottles are added straight into the main scene.
	for body in get_parent().get_children():
		if body is RigidBody3D:
			_carry(body, delta)


# Nudges one floating thing's sideways speed toward the whirlpool's push.
func _carry(body: RigidBody3D, delta: float) -> void:
	if body.global_position.y > MAX_HEIGHT:
		return  # still in the air
	var want := pull_at(body.global_position)
	if want == Vector3.ZERO:
		return
	var now := Vector3(body.linear_velocity.x, 0.0, body.linear_velocity.z)
	body.linear_velocity += (want - now) * minf(1.0, GRIP * delta)


# Drifts toward a target spot; picks a new one on arrival (or if the way
# ahead isn't open water).
func wander(delta: float) -> void:
	var to_target := wander_target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.5:
		pick_wander_target()
		return
	var step := to_target.normalized() * wander_speed * delta
	if Sea.has_room(self, global_position + to_target.normalized(), CLEARANCE):
		global_position += step
	else:
		pick_wander_target()


# Chooses a new open-water spot to drift toward.
func pick_wander_target() -> void:
	for attempt in TRIES:
		var spot := random_spot()
		if Sea.has_room(self, spot, CLEARANCE):
			wander_target = spot
			return
	wander_target = global_position  # nowhere to go: stay put


# --- Appearing and fading ------------------------------------------------

# Moves to open water away from the ships, then fades in.
func appear() -> void:
	for attempt in TRIES:
		var spot := random_spot()
		if Sea.has_room(self, spot, CLEARANCE) and Sea.is_away_from_ships(self, spot, AWAY_FROM_SHIPS):
			global_position = spot
			break
	pick_wander_target()
	fade(1.0)


# Fades the whirlpool's strength (and look) to `to`: 1 = full, 0 = gone.
func fade(to: float) -> void:
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.tween_method(set_strength, strength, to, FADE_TIME)


# Sets how strong it is right now; the disc hides when it's fully gone.
func set_strength(value: float) -> void:
	strength = value
	material.set_shader_parameter("strength", value)
	disc.visible = value > 0.0
	update_rumble(value)


# The whirlpool's sound: a loop that plays while it is out on the water. It is
# a child of this node, so it moves with the whirlpool and is louder the nearer
# the camera is. The file goes in audio/ambience/whirlpool.ogg (or .mp3/.wav).
# No file yet = no sound, and no problem.
func make_rumble() -> void:
	var stream: AudioStream = Audio.load_stream("ambience", "whirlpool")
	if stream == null:
		return
	Audio.set_loop(stream, true)
	rumble = AudioStreamPlayer3D.new()
	rumble.stream = stream
	rumble.bus = "Ambience"
	rumble.unit_size = radius * 10.0  # adjust volume based on radius
	add_child(rumble)


# Plays the sound while the whirlpool is out, as loud as it is strong, so the
# sound fades in and out along with the whirlpool itself.
func update_rumble(value: float) -> void:
	if rumble == null:
		return
	if value > 0.0:
		rumble.volume_db = linear_to_db(value)
		if not rumble.playing:
			rumble.play()
	elif rumble.playing:
		rumble.stop()


# A flat square on the water, as wide as the whirlpool, drawn by the shader.
func make_disc() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/whirlpool.gdshader")
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 2.0)
	mesh.material = material
	disc = MeshInstance3D.new()
	disc.mesh = mesh
	disc.position.y = DISC_HEIGHT
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


# --- Picking spots ------------------------------------------------------

# A random spot somewhere on the sea (not checked for open water).
func random_spot() -> Vector3:
	return Vector3(randf_range(-SEA_EXTENT, SEA_EXTENT), 0.0, randf_range(-SEA_EXTENT, SEA_EXTENT))

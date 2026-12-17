extends Node3D
## A whirlpool that wanders slowly between open-water spots, dragging things
## round it (anticlockwise from above) and in toward the middle, stronger the
## closer they are.
##   Ships   : carried, pulled and slowly turned (boat.gd asks pull_at() and
##             spin_at()). At full sail they can still break free. In the very
##             middle (`middle_radius`) a ship dips under and takes a hit, at
##             most one every 2 seconds (boat.gd asks is_in_middle()).
##   Bottles : carried and pulled. (Cannonballs sink on hitting the water.)
##
## HOW TO USE
##   Add a Node3D with this script to the main scene; it builds its own disc
##   (whirlpool.gdshader). `enabled` (the debug panel's "Whirlpool") makes it
##   appear away from the ships and fade in; off, it fades out. Starts off.

## On or off. The debug panel switches it.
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

const DISC_HEIGHT := 0.08  # just over the waves
const FADE_TIME := 1.5     # seconds to fade in or out
# Within this of the middle the inward pull eases off, so things circle
# the hole instead of jittering on the exact centre.
const EYE := 1.0
# Things higher than this above the water aren't affected (still in the air).
const MAX_HEIGHT := 0.6
# How quickly a floating thing is brought up to the whirlpool's speed.
const GRIP := 2.0
# Open water needed all round the middle (Sea.has_room), so it never sits
# on a rock or the beach.
const CLEARANCE := 3.0
const AWAY_FROM_SHIPS := 9.0  # appears at least this far from every ship
const TRIES := 100  # random spots to try when appearing or picking a target
const SEA_EXTENT := Sea.SPOT_EXTENT  # keeps off the walls (sea.gd)

# 0 = not there, 1 = full strength. Fades in and out; scales everything.
var strength := 0.0
var disc: MeshInstance3D
var material: ShaderMaterial  # draws the disc
var rumble: AudioStreamPlayer3D  # null if there's no sound file
var wander_target := Vector3.ZERO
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
	if strength <= 0.0:
		return Vector3.ZERO
	var offset := Vector3(where.x - global_position.x, 0.0, where.z - global_position.z)
	var distance := offset.length()
	if distance >= radius or distance < 0.001:
		return Vector3.ZERO
	var closeness := 1.0 - distance / radius  # 0 at the edge, 1 in the middle
	var outward := offset / distance  # unit vector away from the middle
	# A quarter turn from `outward`: round the middle, anticlockwise from above.
	var around := Vector3(outward.z, 0.0, -outward.x)
	# Full inward pull outside the eye, easing to nothing at the centre.
	var inward_ease := minf(1.0, distance / EYE)
	var push := around * swirl_speed - outward * pull_speed * inward_ease
	return push * closeness * strength


## How fast a ship at `where` is turned on the spot (radians per second;
## positive = anticlockwise from above, same way as the swirl).
func spin_at(where: Vector3) -> float:
	if strength <= 0.0:
		return 0.0
	var distance := Sea.flat_distance(where, global_position)
	if distance >= radius:
		return 0.0
	return spin_rate * (1.0 - distance / radius) * strength


## True if `where` is in the whirlpool's middle, where ships get dragged
## under. Only once it has (mostly) faded in.
func is_in_middle(where: Vector3) -> bool:
	if strength < 0.5:
		return false  # still fading in (or out)
	return Sea.flat_distance(where, global_position) < middle_radius


# --- Moving things -------------------------------------------------------

# Carries floating things (bottles, cannonballs), which are added straight
# into the main scene.
func carry_floating_things(delta: float) -> void:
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


# Drifts toward its target; picks a new one on arrival, or if the way ahead
# isn't open water.
func wander(delta: float) -> void:
	var to_target := wander_target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.5:
		pick_wander_target()
		return
	var heading := to_target.normalized()
	if Sea.has_room(self, global_position + heading, CLEARANCE):
		global_position += heading * wander_speed * delta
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


# Sets the strength now; the disc hides when it's fully gone.
func set_strength(value: float) -> void:
	strength = value
	material.set_shader_parameter("strength", value)
	disc.visible = value > 0.0
	update_rumble(value)


# A looping 3D rumble that moves with the whirlpool. The file goes in
# audio/ambience/whirlpool.ogg (or .mp3/.wav); with no file, no sound.
func make_rumble() -> void:
	var stream: AudioStream = Audio.load_stream("ambience", "whirlpool")
	if stream == null:
		return
	Audio.set_loop(stream, true)
	rumble = AudioStreamPlayer3D.new()
	rumble.stream = stream
	rumble.bus = "Ambience"
	rumble.unit_size = radius * 10.0  # bigger whirlpool, heard from further
	add_child(rumble)


# Plays the rumble as loud as the whirlpool is strong, so it fades with it.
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

extends Area3D
## The body of water. It does three things:
##   1. Makes things float. That part needs no code: this Area3D's own
##      settings in the Inspector (Gravity and Linear/Angular Damp, set to
##      "Replace") swap normal gravity for a gentle upward pull, plus drag,
##      for anything inside its box (which sits just under the surface).
##   2. Splashes when something falls in fast enough.
##   3. Keeps the list of rings spreading on the water (from splashes and ship
##      wakes) and passes it to the water shader every frame, which draws them.
##
## THE RING LIST
##   There are MAX_IMPACTS slots, each a Vector4 packed as
##       x = world x,  y = world z,  z = age in seconds,  w = strength
##   (x and y hold the spot on the water's surface; the names come from
##   Vector4 and don't mean the same as in world space).
##   New rings overwrite the oldest slot. The water shader stops drawing a
##   ring once its age passes ring_life, so an old ring simply fades out.
##   The shader's `impacts` array must be the same size as MAX_IMPACTS.


# How many rings can be on the water at once (must match water.gdshader).
const MAX_IMPACTS := 32
# The age given to empty slots, and the most any ring ages to. It's far past
# the shader's ring_life, so these slots draw nothing.
const FINISHED_AGE := 100.0

## The splash effect spawned when something falls in.
@export var splash_scene: PackedScene
## The water surface mesh whose shader draws the rings.
@export var water_mesh: MeshInstance3D
## Height of the water surface. Ships use this too, for their depth checks.
@export var water_height := 0.0
## Things entering slower than this don't splash.
@export var min_splash_speed := 2.0

var impacts := PackedVector4Array()
var next_slot := 0  # the slot the next ring goes into


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	impacts.resize(MAX_IMPACTS)
	for i in MAX_IMPACTS:
		impacts[i] = Vector4(0.0, 0.0, FINISHED_AGE, 0.0)  # empty slot


# Every frame: age every ring, then send the whole list to the shader.
func _process(delta: float) -> void:
	for i in MAX_IMPACTS:
		var impact := impacts[i]
		impact.z = minf(impact.z + delta, FINISHED_AGE)
		impacts[i] = impact
	var material := water_mesh.get_surface_override_material(0) as ShaderMaterial
	material.set_shader_parameter("impacts", impacts)


# Something entered the water: if it's a physics object moving fast enough,
# splash and start a ring where it went in.
func _on_body_entered(body: Node3D) -> void:
	var falling := body as RigidBody3D
	if falling == null:
		return
	var speed := falling.linear_velocity.length()
	if speed < min_splash_speed:
		return

	var where := Vector3(falling.global_position.x, water_height, falling.global_position.z)
	# Faster = bigger splash, within limits.
	var strength := clampf(speed / 10.0, 0.4, 1.5)

	var splash = splash_scene.instantiate()
	get_tree().current_scene.add_child(splash)
	splash.global_position = where
	Audio.play_sfx_3d("placeholder_splash", where)
	splash.setup(strength)

	add_impact(where, strength)


# Starts a new ring at `pos`, overwriting the oldest one.
# Also used by the ships for their wakes.
func add_impact(pos: Vector3, strength: float) -> void:
	impacts[next_slot] = Vector4(pos.x, pos.z, 0.0, strength)
	next_slot = (next_slot + 1) % MAX_IMPACTS

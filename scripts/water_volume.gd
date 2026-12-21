extends Area3D
## The body of water. It:
##   1. Makes things float, with no code: this Area3D's Gravity and Damp
##      settings ("Replace") give anything in its box an upward pull and drag.
##   2. Splashes when something falls in fast enough.
##   3. Ages the rings spreading on the water (splashes, wakes) and sends
##      them to the water shader every frame.
##
## Each ring slot is a Vector4: (world x, world z, age in seconds, strength).
## New rings overwrite the oldest slot; the shader hides rings older than
## its ring_life.
##
## HOW TO USE
##   On the WaterVolume in main.tscn. Others add rings with add_impact().

# How many rings can be on the water at once (must match water.gdshader).
const MAX_IMPACTS := 32
# Age of empty slots and the cap on ring age: far past ring_life, so they
# draw nothing.
const FINISHED_AGE := 100.0

## The splash effect spawned when something falls in.
@export var splash_scene: PackedScene
## The water surface mesh whose shader draws the rings.
@export var water_mesh: MeshInstance3D
## Height of the water surface. Ships use this too, for their depth checks.
@export var water_height := 0.0
## Things entering slower than this don't splash.
@export var min_splash_speed := 2.0

const CANNON_MISS_VOLUME := -10.0

var impacts := PackedVector4Array()
var next_slot := 0  # the slot the next ring goes into
# The water's shader material. Fetched once: it is never swapped at runtime.
@onready var water_material := water_mesh.get_surface_override_material(0) as ShaderMaterial


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	impacts.resize(MAX_IMPACTS)
	impacts.fill(Vector4(0.0, 0.0, FINISHED_AGE, 0.0))  # all slots empty


# Ages every ring, then sends the whole list to the shader.
func _process(delta: float) -> void:
	for i in MAX_IMPACTS:
		var impact := impacts[i]
		impact.z = minf(impact.z + delta, FINISHED_AGE)
		impacts[i] = impact
	water_material.set_shader_parameter("impacts", impacts)


# A physics object entering fast enough splashes and starts a ring.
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
	Sea.scene_of(self).add_child(splash)
	splash.global_position = where
	if falling.has_meta("shooter"):
		# A cannonball that missed (audio/sfx/cannon_miss.ogg is louder than
		# the other effects).
		Audio.play_sfx_3d("cannon_miss", where, CANNON_MISS_VOLUME)
	else:
		Audio.play_sfx_3d("splash", where)
	splash.setup(strength)

	add_impact(where, strength)


## Moves every ring on the water by `move`, with the ships, when the main
## sea is swapped for the next seascape (game_mode.gd's swap_sea).
func move_impacts(move: Transform3D) -> void:
	for i in MAX_IMPACTS:
		var impact := impacts[i]
		var spot := move * Vector3(impact.x, water_height, impact.y)
		impacts[i] = Vector4(spot.x, spot.z, impact.z, impact.w)


## Starts a new ring at `pos`, overwriting the oldest. Also used for ship
## wakes, the kraken and the storm.
func add_impact(pos: Vector3, strength: float) -> void:
	impacts[next_slot] = Vector4(pos.x, pos.z, 0.0, strength)
	next_slot = (next_slot + 1) % MAX_IMPACTS

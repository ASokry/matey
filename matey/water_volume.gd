extends Area3D

const MAX_IMPACTS := 32

@export var splash_scene: PackedScene
@export var water_mesh: MeshInstance3D
@export var water_height := 0.0
@export var min_splash_speed := 2.0

var impacts := PackedVector4Array() # x, z, age, strength
var next_slot := 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	impacts.resize(MAX_IMPACTS)
	for i in MAX_IMPACTS:
		impacts[i] = Vector4(0.0, 0.0, 100.0, 0.0) # empty slot

func _process(delta: float) -> void:
	# Age every ring, then send the whole list to the shader
	for i in MAX_IMPACTS:
		var imp := impacts[i]
		imp.z = min(imp.z + delta, 100.0)
		impacts[i] = imp
	var mat := water_mesh.get_surface_override_material(0) as ShaderMaterial
	mat.set_shader_parameter("impacts", impacts)

func _on_body_entered(body: Node3D) -> void:
	var rb := body as RigidBody3D
	if rb == null:
		return
	var speed := rb.linear_velocity.length()
	if speed < min_splash_speed:
		return

	var hit_pos := Vector3(rb.global_position.x, water_height, rb.global_position.z)
	var strength := clampf(speed / 10.0, 0.4, 1.5)

	var splash = splash_scene.instantiate()
	get_tree().current_scene.add_child(splash)
	splash.global_position = hit_pos
	splash.setup(strength)

	# Put this impact in the next slot, overwriting the oldest one
	add_impact(hit_pos, strength)
	
func add_impact(pos: Vector3, strength: float) -> void:
	impacts[next_slot] = Vector4(pos.x, pos.z, 0.0, strength)
	next_slot = (next_slot + 1) % MAX_IMPACTS
	

extends Node3D

@export var water: Area3D # the WaterVolume node
@export var move_speed := 4.0
@export var turn_speed := 1.5
@export var wake_interval := 0.15
@export var wake_strength := 0.6
@onready var trail: GPUParticles3D = $Trail

var wake_timer := 0.0

func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("ui_down", "ui_up")
	var steer := Input.get_axis("ui_right", "ui_left")
	trail.emitting = absf(throttle) > 0.1

	rotate_y(steer * turn_speed * delta)
	var forward := -global_transform.basis.z
	global_position += forward * throttle * move_speed * delta

	# Stamp a ring behind the boat while it moves
	if absf(throttle) > 0.1:
		wake_timer -= delta
		if wake_timer <= 0.0:
			wake_timer = wake_interval
			var stern := global_position + global_transform.basis.z * 0.8
			water.add_impact(stern, wake_strength)

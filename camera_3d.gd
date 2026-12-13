extends Camera3D

@export var ball_scene: PackedScene
@export var throw_speed := 12.0

func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var ball := ball_scene.instantiate() as RigidBody3D
		get_tree().current_scene.add_child(ball)
		ball.global_position = global_position
		# Throw toward wherever the mouse is pointing
		var direction := project_ray_normal(click.position)
		ball.linear_velocity = direction * throw_speed

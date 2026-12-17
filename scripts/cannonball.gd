extends RigidBody3D
## A cannonball. It flies under normal physics; on reaching the sea (where
## the WaterVolume splashes it) it stops colliding, so it can't hit a ship
## sailing over it, then sinks out of sight and is removed. A ball resting on
## land is removed by the firing ship's timer (boat.gd).
##
## HOW TO USE
##   On the Cannonball node in cannonball.tscn. boat.gd sets water_level
##   when it fires one.

## Height of the sea's surface (the WaterVolume's "Water Height").
@export var water_level := 0.0

# How far it sinks before it's gone, and how long that takes.
const SINK_DEPTH := 1.2
const SINK_TIME := 1.0
# How much of its sideways speed it keeps as it sinks (a little drift).
const DRIFT := 0.15

## True once it has hit the water (smoke_trail.gd stops puffing then).
var sinking := false


func _physics_process(_delta: float) -> void:
	if not sinking and global_position.y < water_level:
		sink()


# Stops it flying and colliding, and slides it down out of sight.
func sink() -> void:
	sinking = true
	var drift := Vector3(linear_velocity.x, 0.0, linear_velocity.z) * DRIFT
	# Frozen so the water can't float it back up; the tween moves it instead.
	# Deferred: physics settings can't change mid-step.
	set_deferred("freeze_mode", RigidBody3D.FREEZE_MODE_KINEMATIC)
	set_deferred("freeze", true)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", global_position + drift + Vector3.DOWN * SINK_DEPTH, SINK_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "scale", Vector3.ONE * 0.5, SINK_TIME)
	tween.chain().tween_callback(queue_free)

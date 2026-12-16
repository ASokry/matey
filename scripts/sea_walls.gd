extends Node3D
## Placeholder walls round the edge of the sea, so you can see where it ends.
## Four plain grey boxes; swap in real models later.
##
## The sea is a square, Sea.HALF_SIZE from its middle to each side (see
## sea.gd). Each wall's inner face is on that line. Ships can't sail past
## the edge anyway (no seabed beyond it, see is_deep_water in boat.gd); the
## walls show where it is and stop cannonballs.
##
## HOW TO USE
##   Add a Node3D to the main scene and put this script on it. It builds the
##   walls when the game starts. To move them, change Sea.HALF_SIZE (and
##   resize the Ground, Water and WaterVolume in main.tscn to match).

## How tall the walls stand above the water.
@export var height := 1.5
## How thick they are.
@export var thickness := 1.0
@export var color := Color(0.5, 0.5, 0.5)

# They reach down past the seabed (1.5 below the water), so there's no gap.
const BOTTOM := -1.8


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var length := (Sea.HALF_SIZE + thickness) * 2.0  # full width: they overlap at the corners
	var middle := Sea.HALF_SIZE + thickness / 2.0
	for side in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var size := Vector3(length, height - BOTTOM, thickness) if side.z != 0.0 \
			else Vector3(thickness, height - BOTTOM, length)
		var wall := MeshInstance3D.new()
		wall.mesh = BoxMesh.new()
		wall.mesh.size = size
		wall.material_override = material
		wall.position = side * middle + Vector3.UP * (BOTTOM + height) / 2.0
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.add_child(shape)
		wall.add_child(body)
		add_child(wall)

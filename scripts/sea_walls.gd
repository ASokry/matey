extends Node3D
## Placeholder walls round the edge of the sea: four grey boxes whose inner
## faces sit Sea.HALF_SIZE from the middle. Ships already can't pass the edge
## (no seabed beyond it); the walls show where it is and stop cannonballs.
##
## HOW TO USE
##   On a Node3D in the main scene; builds the walls on start. To move them,
##   change Sea.HALF_SIZE (see sea.gd).

## How tall the walls stand above the water.
@export var height := 1.5
## How thick they are.
@export var thickness := 1.0
## Wall colour.
@export var color := Color(0.5, 0.5, 0.5)

# Reaches below the seabed (-1.5) so there's no gap underneath.
const BOTTOM := -1.8


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var length := (Sea.HALF_SIZE + thickness) * 2.0  # overlap at the corners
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

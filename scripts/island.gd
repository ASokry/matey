extends Node3D
## A low-poly island: a sloping sand beach with a grassy hill on top.
##
## Ships' depth check (boat.gd) stops them at the beach; cannonballs bounce off.
##
## HOW TO USE
##   Drop island.tscn into the main scene and move, turn or scale it, keeping
##   its height (the beach sits on the seabed, 1.5 below the water). Reshape
##   it by editing the Beach and Hill cylinder meshes in island.tscn.


# Collision built from the meshes themselves, so it always matches their shape.
func _ready() -> void:
	for part in find_children("*", "MeshInstance3D"):
		part.create_trimesh_collision()

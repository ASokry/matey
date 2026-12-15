extends Node3D
## A low-poly island: a sloping sand beach with a grassy hill on top.
##
## Ships can't sail onto it: their depth check (boat.gd, "Staying in the
## water") sees the beach as too shallow and stops them at the water's edge.
## Cannonballs bounce off it.
##
## HOW TO USE
##   Drop island.tscn into the main scene and move, turn or scale it.
##   To reshape it, edit the Beach and Hill meshes in island.tscn: they're
##   plain cylinders (wider at the bottom), so the sizes are easy to change.
##   The beach's bottom sits on the seabed (1.5 below the water), so keep it
##   at the same height when you move the island.


# Solid ground for every part of the island, built from the meshes'
# own shapes, so whatever you reshape, the collision matches.
func _ready() -> void:
	for part in find_children("*", "MeshInstance3D"):
		part.create_trimesh_collision()

extends Node3D
## A rock sticking out of the sea (models from Kenney's Pirate Kit).
##
## Ships can't sail through it: their depth check (boat.gd, "Staying in the
## water") sees the rock as too shallow and stops them, like at the island.
## Cannonballs bounce off it.
##
## HOW TO USE
##   Drop rock_a.tscn, rock_b.tscn or rock_c.tscn into the main scene, then
##   move, turn or scale it. Keep its height at -1.5 so it stands on the
##   seabed (the models' bottoms are at 0).


# Solid ground for every part of the rock, built from the model's own shape.
func _ready() -> void:
	# owned = false: the parts belong to the imported model, not this scene.
	for part in find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()

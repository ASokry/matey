extends Node3D
## A rock sticking out of the sea (models from Kenney's Pirate Kit).
##
## Ships' depth check (boat.gd) stops them at it; cannonballs bounce off.
##
## HOW TO USE
##   Drop rock_a/b/c.tscn into the main scene and move, turn or scale it.
##   Keep its height at -1.5 so it stands on the seabed.


# Collision built from the model's own meshes.
func _ready() -> void:
	# owned = false: the parts belong to the imported model, not this scene.
	for part in find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()

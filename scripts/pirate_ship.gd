extends "res://scripts/french_ship.gd"
## A ship of the pirate fleet: the French ship's hull already flying the
## Jolly Roger (dark flags and sails) from the moment it appears, with an
## aggressive captain hunting every ship that isn't a pirate. Pirates (this
## fleet and the French ship once she turns) are allies: they never fight
## each other and come to each other's aid (computer_captain.gd's SIDES);
## the Royal fleet attacks them on sight. Sinking one scores like sinking any ship; it isn't the
## promotion that sinking the French ship is (ranks.gd).
##
## HOW TO USE
##   Don't place it by hand: pirate_fleet.gd brings the fleet in (the debug
##   panel's "Pirate fleet" switch, or "pirate fleet on" in a story). Tweak
##   it in scenes/pirate_ship.tscn and ships/pirate.txt.

## Every pirate fleet ship is in this group.
const GROUP := "pirate_fleet"


func _ready() -> void:
	super()  # the French ship, peaceful in her colours for now
	remove_from_group("french_ship")
	add_to_group(GROUP)
	# Pirate at once: no colours to strike, and no banner (the story or the
	# fleet announces them).
	hostile = true
	peace_left = INF
	for part in FLAG_PARTS:
		recolor(part, pirate_flag_color, 0.0)
	for material: StandardMaterial3D in sail_textures:
		material.albedo_texture = sail_textures[material]
		material.uv1_triplanar = false
		material.uv1_scale = Vector3.ONE
		material.uv1_offset = Vector3.ZERO
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		material.albedo_color = pirate_sail_color
	captain.peaceful = false


# Already flying it.
func hoist_jolly_roger() -> void:
	pass

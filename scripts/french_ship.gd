extends "res://scripts/boat.gd"
## A third ship that the computer sails. It starts out as a peaceful FRENCH
## ship (blue, white and red flags and striped sails) that ignores the
## players and cruises around the sea. After "Peace Time" seconds it HOISTS
## THE JOLLY ROGER: its flags turn black, its sails go dark, a banner
## announces it, and it hunts the nearest player's ship, firing broadsides,
## until that ship sinks or it is sunk itself. If its target sinks first, it
## goes after the next nearest enemy still afloat. Once it's a pirate,
## whoever or whatever damages it (a ship or a kraken tentacle) becomes its
## new target (see "WHO IT FIGHTS" in computer_captain.gd).
##
## Everything else comes from boat.gd, unchanged: the same sailing, wind,
## whirlpools, collisions, ramming, cannons, bottles and sinking. It takes
## "Max Hits" (10) to sink instead of a player's 6; its sails come down at
## 5 and 8 hits. Those numbers are set in scenes/french_ship.tscn.
##
## HOW TO USE
##   Don't place it by hand. The FrenchShip node in the main scene
##   (french_ship_spawner.gd) brings it in when the debug panel's
##   "French ship" switch is turned on, and takes it away when it's off.
##   To change how it behaves, open scenes/french_ship.tscn: its own settings
##   are under "French Ship" in the Inspector, and all of boat.gd's settings
##   are there too.
##
## HOW IT SAILS
##   It has a computer captain (computer_captain.gd), the same one that sails
##   Player 2's ship in a one player game. While it's French the captain is
##   "peaceful": it cruises from one spot of open water to the next and
##   never fires. Once it hoists the Jolly Roger the captain turns
##   "aggressive" and hunts. The captain's settings (how close it fights,
##   how it aims, and so on) are in computer_captain.gd.

## Sent the moment it hoists the Jolly Roger.
signal hoisted

const CAPTAIN := preload("res://scripts/computer_captain.gd")

@export_group("French Ship")
## Seconds of peaceful cruising before it hoists the Jolly Roger.
@export var peace_time := 30.0
## The French colours: blue, white and red. They're on its three flags
## (front, middle, back) and in three upright stripes across each sail.
@export var french_flags: Array[Color] = [Color(0.1, 0.25, 0.75), Color.WHITE, Color(0.85, 0.12, 0.12)]
@export var pirate_flag_color := Color(0.05, 0.05, 0.05)
@export var pirate_sail_color := Color(0.28, 0.27, 0.27)

# The three flags of the model, front to back (see the ship-large model).
const FLAG_PARTS := ["flag-a", "flag-b", "flag-c"]
const SAIL_PARTS := ["sail-a", "sail-b"]
# Seconds the colours take to change when it hoists the Jolly Roger.
const HOIST_FADE_TIME := 1.5
# How strictly the sail stripes are projected straight through the sail
# (see paint_french_sails). Higher = less smearing where the sail curves.
const STRIPE_SHARPNESS := 20.0
# The banner when it hoists the Jolly Roger.
const BANNER_TEXT := "The French ship hoists the Jolly Roger!"
const BANNER_TIME := 3.0
const BANNER_FONT_SIZE := 36

# True once it has hoisted the Jolly Roger (it never goes back).
var hostile := false
# Seconds of peace left before it hoists the Jolly Roger.
var peace_left := 0.0
# Its flag and sail materials (own copies, so recolouring them doesn't
# touch the other ships): {part name: [StandardMaterial3D, ...]}.
var part_materials := {}
# The sails' own textures, kept while they wear the French stripes:
# {sail material: its original texture}.
var sail_textures := {}


func _ready() -> void:
	super()  # everything boat.gd sets up (player 0 has no keys to set up)
	add_to_group("french_ship")
	for i in FLAG_PARTS.size():
		recolor(FLAG_PARTS[i], french_flags[i], 0.0)
	paint_french_sails()
	peace_left = peace_time
	# The computer sails it: peaceful now, aggressive once it hoists.
	captain = CAPTAIN.new()
	captain.personality = "aggressive"
	captain.peaceful = true
	add_child(captain)


func _physics_process(delta: float) -> void:
	if not sinking and not hostile:
		peace_left -= delta
		if peace_left <= 0.0:
			hoist_jolly_roger()
	super(delta)  # boat.gd sails, fires and so on, using the captain's wishes


# The colours change, a banner goes up, and it goes after the nearest player.
func hoist_jolly_roger() -> void:
	hostile = true
	captain.peaceful = false
	captain.target = captain.nearest_enemy()
	for part in FLAG_PARTS:
		recolor(part, pirate_flag_color, HOIST_FADE_TIME)
	if not is_red:  # red sails (a kraken slayer) stay red
		strike_french_sails()
	show_banner()
	hoisted.emit()


# =============================================================================
# LOOKS
# =============================================================================

# Paints both sails in upright blue, white and red stripes, like the French
# flag. The sails' own texture is swapped for a tiny 3-pixel image of the
# flag, stretched across each sail from side to side. The sails' texture
# coordinates only point at one spot of the model's colour sheet, so the
# stripes are laid on by position instead ("triplanar" mapping, in the
# sail's own space): the sail's left edge gets the left of the image, its
# right edge the right. The original texture is kept to put back later.
func paint_french_sails() -> void:
	var flag := Image.create(french_flags.size(), 1, false, Image.FORMAT_RGBA8)
	for i in french_flags.size():
		flag.set_pixel(i, 0, french_flags[i])
	var stripes := ImageTexture.create_from_image(flag)
	for part_name in SAIL_PARTS:
		recolor(part_name, Color.WHITE, 0.0)  # gives the sail its own materials
		var part := find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			continue
		var bounds := part.mesh.get_aabb()  # the sail's size, in its own space
		for material: StandardMaterial3D in part_materials[part_name]:
			sail_textures[material] = material.albedo_texture
			material.albedo_texture = stripes
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST  # sharp edges
			material.uv1_triplanar = true
			material.uv1_world_triplanar = false  # stripes move with the sail
			material.uv1_triplanar_sharpness = STRIPE_SHARPNESS
			# Left edge (bounds.position.x) -> 0, right edge -> 1.
			material.uv1_scale = Vector3.ONE / bounds.size.x
			material.uv1_offset = Vector3(-bounds.position.x / bounds.size.x, 0.0, 0.0)


# Hoisting the Jolly Roger: the striped sails darken, turn back into plain
# sailcloth while they're nearly black, then settle on the pirate colour.
func strike_french_sails() -> void:
	for material: StandardMaterial3D in sail_textures:
		var tween := create_tween()
		tween.tween_property(material, "albedo_color", Color.BLACK, HOIST_FADE_TIME / 2.0)
		tween.tween_callback(func():
			material.albedo_texture = sail_textures[material]
			material.uv1_triplanar = false
			material.uv1_scale = Vector3.ONE
			material.uv1_offset = Vector3.ZERO
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		tween.tween_property(material, "albedo_color", pirate_sail_color, HOIST_FADE_TIME / 2.0)


# Fades every surface of the part called `part_name` to `color` over
# `fade_time` seconds (0 = at once). The first time, the part gets its own
# copies of its materials, so no other ship changes colour.
func recolor(part_name: String, color: Color, fade_time: float) -> void:
	var part := find_child(part_name, true, false) as MeshInstance3D
	if part == null:
		push_warning("No part called '%s' in the ship model." % part_name)
		return
	if not part_materials.has(part_name):
		part_materials[part_name] = []
		for surface in part.mesh.get_surface_count():
			var material := part.get_surface_override_material(surface)
			if material == null:
				material = part.mesh.surface_get_material(surface)
			if material is StandardMaterial3D:
				var own := material.duplicate() as StandardMaterial3D
				part.set_surface_override_material(surface, own)
				part_materials[part_name].append(own)
	for material: StandardMaterial3D in part_materials[part_name]:
		if fade_time <= 0.0:
			material.albedo_color = color
		else:
			create_tween().tween_property(material, "albedo_color", color, fade_time)


# "The French ship hoists the Jolly Roger!" across the screen for a few
# seconds, then it fades out.
func show_banner() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # over the game, under the debug panel
	var label := Label.new()
	label.text = BANNER_TEXT
	label.add_theme_font_size_override("font_size", BANNER_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 90  # below the wind and kraken dials
	layer.add_child(label)
	# Added to the scene, not to the ship, so it stays up even if she sinks.
	get_parent().add_child(layer)
	var tween := layer.create_tween()
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)

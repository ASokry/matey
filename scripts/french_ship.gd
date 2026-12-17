extends "res://scripts/boat.gd"
## A third ship sailed by the computer. It starts as a peaceful French ship
## (tricolour flags and striped sails) that cruises about. After "Peace Time"
## seconds it hoists the Jolly Roger: flags and sails go dark, a banner goes
## up, and its (aggressive) captain stops being peaceful and hunts the nearest
## enemy (see computer_captain.gd for how it picks and fights targets).
##
## Everything else is boat.gd. Its hit points and sail damage are set in
## scenes/french_ship.tscn.
##
## HOW TO USE
##   Don't place it by hand: french_ship_spawner.gd brings it in and takes
##   it away (the debug panel's "French ship" switch). Tweak it in
##   scenes/french_ship.tscn ("French Ship" group in the Inspector).

## Sent the moment it hoists the Jolly Roger.
signal hoisted

const CAPTAIN := preload("res://scripts/computer_captain.gd")

@export_group("French Ship")
## Seconds of peaceful cruising before it hoists the Jolly Roger.
@export var peace_time := 30.0
## The French colours, for its three flags (front to back) and the sail stripes.
@export var french_flags: Array[Color] = [Color(0.1, 0.25, 0.75), Color.WHITE, Color(0.85, 0.12, 0.12)]
## Flag colour once it turns pirate.
@export var pirate_flag_color := Color(0.05, 0.05, 0.05)
## Sail colour once it turns pirate.
@export var pirate_sail_color := Color(0.28, 0.27, 0.27)

# Part names in the ship-large model: flags front to back, then sails.
const FLAG_PARTS := ["flag-a", "flag-b", "flag-c"]
const SAIL_PARTS := ["sail-a", "sail-b"]
# Seconds the colours take to change when it hoists the Jolly Roger.
const HOIST_FADE_TIME := 1.5
# Triplanar sharpness for the sail stripes: higher smears less where the sail curves.
const STRIPE_SHARPNESS := 20.0
# The banner when it hoists the Jolly Roger.
const BANNER_TEXT := "The French ship hoists the Jolly Roger!"
const BANNER_TIME := 3.0
const BANNER_FONT_SIZE := 36

# True once it has hoisted the Jolly Roger (it never goes back).
var hostile := false
# Seconds of peace left before it hoists the Jolly Roger.
var peace_left := 0.0
# Its own copies of the flag and sail materials, so recolouring doesn't
# touch other ships: {part name: [StandardMaterial3D, ...]}.
var part_materials := {}
# The sails' original textures while they wear the stripes: {material: texture}.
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


# Turns pirate: dark colours, a banner, and the captain goes hunting.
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

# Paints upright French stripes on both sails using a 3-pixel texture. The
# sails' UVs only point at one spot of the model's colour sheet, so the
# stripes are mapped by position instead (triplanar, in the sail's own space)
# and stretched from its left edge to its right. Originals are kept in
# sail_textures.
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


# Fades the striped sails to black, swaps back the plain sailcloth while
# they're dark (hiding the switch), then fades to the pirate colour.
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


# Fades every surface of the part `part_name` to `color` over `fade_time`
# seconds (0 = at once). The first call gives the part its own materials.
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


# Shows `text` at the top of the screen for a few seconds.
func show_banner(text := BANNER_TEXT) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # over the game, under the debug panel
	var label := Label.new()
	label.text = text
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

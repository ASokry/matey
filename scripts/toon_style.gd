class_name ToonStyle
extends Node
## Gives the whole game a flat, low-poly, cartoon ("toon") look.
##
## WHAT IT CHANGES
##   Ships, islands, rocks, bottles and the kraken: lit in two flat tones
##   (light side, shadow side) with no shine, instead of smooth realistic
##   lighting.
##   The sun's shadows: crisper, with a lighter shadow colour.
##   The fog: one flat pale colour that matches the sky near the horizon.
##   (The sky's flat colour bands are skybox_changer.gd's "Toon Levels"; the
##   flat puffs of smoke and fire use make_blob_texture() below.)
##
## HOW TO USE
##   Add a Node with this script to the main scene (it is already there).
##   It changes materials in memory only: nothing on disk is touched, so
##   switching `enabled` off and running the game again gives back the
##   original look (the flat puffs and clouds have their own switches).
##
## FOR OTHER SCRIPTS
##   ToonStyle.make_blob_texture() and ToonStyle.flatten(gradient) give
##   particle effects hard-edged, stepped colours (boat.gd's fire uses them).
##   ToonStyle.smoke_texture() is a soft white puff of smoke (Kenney's Smoke
##   Particles) for the cannonball trails and damage smoke (smoke_trail.gd,
##   damage_look.gd). Set FLAT_PUFFS to false to get the old soft puffs back.

# --- Look (change these to taste) --------------------------------------------
## false = the old soft, blurry smoke and fire puffs.
const FLAT_PUFFS := true
const SMOKE_PUFF := preload("res://images/kenney_smoke/white_puff.png")

@export_group("Toon style")
## Off = the game's original look (needs the game to be restarted).
@export var enabled := true

@export_group("Materials")
## How sharp the edge between light and shadow is on every surface.
## Small = crisp, 1 = soft and blurry.
@export_range(0.0, 1.0) var edge_softness := 0.05

@export_group("Light")
## How dark the sun's shadows are (1 = black, 0 = none).
@export_range(0.0, 1.0) var shadow_strength := 0.55
## 0 = hard shadow edges, higher = softer.
@export_range(0.0, 4.0) var shadow_blur := 0.4

@export_group("Fog")
## Colour the fog fades to. Set to match the sky near the horizon.
@export var fog_color := Color(0.78, 0.88, 0.97)
## How thick the fog is (the storm thickens it further).
@export var fog_density := 0.004

# How often (seconds) to look for new meshes that were not caught as they
# appeared, e.g. ones a script gives its material to a moment later.
const SWEEP_SECONDS := 1.5


# Runs before any other node's _ready, so the storm (storm.gd) saves the
# fog and sun settings below as the "calm" ones it fades back to.
func _enter_tree() -> void:
	if not enabled:
		return
	var scene := get_parent()
	if scene == null:
		return
	var world := scene.find_child("WorldEnvironment", false, false) as WorldEnvironment
	if world and world.environment:
		world.environment.fog_light_color = fog_color
		world.environment.fog_density = fog_density
	var sun := scene.find_child("DirectionalLight3D", false, false) as DirectionalLight3D
	if sun:
		sun.shadow_opacity = shadow_strength
		sun.shadow_blur = shadow_blur


func _ready() -> void:
	if not enabled:
		return
	# Everything that is already in the game, and everything added later.
	for mesh: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		toonify_mesh(mesh)
	get_tree().node_added.connect(on_node_added)
	var timer := Timer.new()
	timer.wait_time = SWEEP_SECONDS
	timer.timeout.connect(sweep)
	add_child(timer)
	timer.start()


# A node joined the game: if it is a mesh, restyle it once it has finished
# setting itself up (the next idle moment).
func on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		toonify_mesh.call_deferred(node)


# Restyles every mesh again, in case one got its material late.
func sweep() -> void:
	for mesh: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		toonify_mesh(mesh)


# Makes each of a mesh's materials toon. Each material is only changed once.
# `mesh` has no type on purpose: a puff or splash can be freed before this
# deferred call runs, and a typed argument would error on the freed node.
func toonify_mesh(mesh) -> void:
	if not is_instance_valid(mesh) or mesh.mesh == null:
		return
	if mesh.material_override is BaseMaterial3D:
		toonify_material(mesh.material_override)
	for surface in mesh.mesh.get_surface_count():
		var material: Material = mesh.get_active_material(surface)
		if material is BaseMaterial3D:
			toonify_material(material)


# Flat two-tone lighting and no shine on one material. Materials that glow
# or always face the camera (smoke, sparks, the health pips) are left alone.
func toonify_material(material: BaseMaterial3D) -> void:
	if material.has_meta("toon_done"):
		return
	material.set_meta("toon_done", true)
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if material.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.metallic = 0.0
	material.roughness = edge_softness  # in toon lighting, roughness is the edge's softness


# =============================================================================
# FLAT PARTICLE LOOK (used by smoke_trail.gd, boat.gd and damage_look.gd)
# =============================================================================

# A round puff for particles: a solid disc with a hard edge (or, with
# FLAT_PUFFS off, the old soft blurry blob).
static func make_blob_texture() -> GradientTexture2D:
	var blob := Gradient.new()
	if FLAT_PUFFS:
		blob.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		blob.offsets = PackedFloat32Array([0.0, 0.8])  # solid out to 80% of the radius
		blob.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	else:
		blob.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = blob
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture


# A soft white puff of smoke (images/kenney_smoke/white_puff.png), tinted by
# each particle's colour. With FLAT_PUFFS off, the old soft blob.
static func smoke_texture() -> Texture2D:
	if FLAT_PUFFS:
		return SMOKE_PUFF
	return make_blob_texture()


# Makes a colour-over-life gradient change in flat steps instead of a smooth
# blend (each colour holds until the next offset). Returns the same gradient.
static func flatten(gradient: Gradient) -> Gradient:
	if FLAT_PUFFS:
		gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return gradient

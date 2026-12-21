extends Node3D
## Shows how hurt a ship is, without numbers. Every ship (boat.gd) adds one
## of these to itself.
##
## ON THE SHIP
##   Smoke rises from the deck after the first hit, thicker with each one.
##   Small flames join it for the last LAST_HITS_FLAMES hits before sinking.
##   The ship rides lower in the water and lists to one side as it fills.
## ABOVE THE SHIP
##   A row of pips, one per hit point: full ones green, then yellow, then red
##   as they run out; empty ones dark. Spare health from red bottles shows as
##   gold pips after them (up to MAX_GOLD_PIPS). It always faces the camera
##   and stays the same size on screen at any distance.
##
## The debug panel's "Damage display" switch (GameMode.show_damage) hides it
## all; its "Health pips" switch (GameMode.show_pips) hides just the pips.
## While the ship sinks, its own fire takes over.

# Smoke and flames get thicker up to these at the last hit.
const SMOKE_AMOUNT := 48
const FLAME_AMOUNT := 40
const LAST_HITS_FLAMES := 2
# At the last hit before sinking: this much lower in the water, and this
# many degrees over to one side. Eased in, not jumped.
const MAX_DEPTH := 0.3
const MAX_LIST_DEGREES := 8.0
const SETTLE_SPEED := 0.5  # share of the way per second

# The pips: how high above the ship, their size on screen, and colours.
const PIP_HEIGHT := 2.0
const PIP_SIZE := 12            # pixels across
const PIP_GAP := 3
const PIP_OUTLINE := 2
const MAX_GOLD_PIPS := 5
const PIXEL_SIZE := 0.0016      # world size of one texture pixel at fixed size
const FULL_COLOR := Color(0.35, 0.9, 0.35)
const HALF_COLOR := Color(1.0, 0.85, 0.2)    # half or less left
const LOW_COLOR := Color(1.0, 0.3, 0.2)      # the last LAST_HITS_FLAMES
const EMPTY_COLOR := Color(0.1, 0.1, 0.12, 0.7)
const GOLD_COLOR := Color(1.0, 0.8, 0.25)
const OUTLINE_COLOR := Color(0, 0, 0, 0.85)
const BACKING_COLOR := Color(0.05, 0.07, 0.1, 0.55)  # the strip behind the pips
const BACKING_MARGIN := 3

var ship: Node3D
var model: Node3D  # the ship's "Ship" model, which lists
var model_roll := 0.0  # the model's own roll, before any list
var smoke: GPUParticles3D
var flames: GPUParticles3D
var pips: MeshInstance3D  # a camera-facing quad showing the pips image
var pips_material: StandardMaterial3D
var pips_key := ""  # what the pips show now, to redraw only on a change
var settled := 0.0  # 0 = afloat as normal, 1 = as low and listed as it goes


func _ready() -> void:
	ship = get_parent()
	model = ship.get_node_or_null("Ship")
	if model:
		model_roll = model.rotation.z
	smoke = make_smoke()
	add_child(smoke)
	flames = ship.make_fire()  # the sinking fire, smaller
	flames.amount = FLAME_AMOUNT
	flames.scale = Vector3.ONE * 0.6
	flames.emitting = false
	add_child(flames)
	# Both stay where they're let go, but move with the ship when the sea is
	# swapped (anchored_particles.gd).
	AnchoredParticles.anchor(smoke)
	AnchoredParticles.anchor(flames)
	pips_material = StandardMaterial3D.new()
	pips_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pips_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pips_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED  # faces the camera
	pips_material.fixed_size = true  # same size on screen at any distance
	pips_material.no_depth_test = true  # never hidden behind sails or land
	pips_material.disable_fog = true  # never faded by distance
	pips_material.render_priority = 10  # drawn over smoke and spray
	pips = MeshInstance3D.new()
	pips.mesh = QuadMesh.new()
	pips.material_override = pips_material
	pips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pips.top_level = true  # level and upright, whatever the ship does
	pips.visible = false  # a bare 1 x 1 quad until draw_pips() runs: shown at once, it is a white square
	add_child(pips)


func _process(delta: float) -> void:
	var shown: bool = GameMode.show_damage and not ship.sinking and ship.is_visible_in_tree()
	var share := damage_share()
	# Smoke from the first hit; flames for the last few.
	smoke.emitting = shown and share > 0.0
	smoke.amount_ratio = clampf(share, 0.15, 1.0)
	flames.emitting = shown and ship.hits >= ship.max_hits - LAST_HITS_FLAMES
	# Settle lower and list, easing toward how hurt it is.
	settled = move_toward(settled, share if shown else 0.0, SETTLE_SPEED * delta)
	if not ship.sinking:  # the sinking tween owns the ship then
		ship.damage_depth = settled * MAX_DEPTH
		if model:
			model.rotation.z = model_roll + deg_to_rad(MAX_LIST_DEGREES) * settled
	# The pips.
	pips.visible = shown and GameMode.show_pips
	if pips.visible:
		pips.global_position = ship.global_position + Vector3.UP * PIP_HEIGHT
		draw_pips()


# How hurt it is: 0 unhurt (or spare health), 1 at the last hit before sinking.
func damage_share() -> float:
	return clampf(float(ship.hits) / maxf(ship.max_hits - 1, 1), 0.0, 1.0)


# Redraws the pips if the hits have changed.
func draw_pips() -> void:
	var max_hits: int = ship.max_hits
	var hits: int = ship.hits
	var key := "%d/%d" % [hits, max_hits]
	if key == pips_key:
		return
	pips_key = key
	var left := clampi(max_hits - hits, 0, max_hits)
	var gold := clampi(-hits, 0, MAX_GOLD_PIPS)
	var count := max_hits + gold
	var full_color := FULL_COLOR
	if left <= LAST_HITS_FLAMES:
		full_color = LOW_COLOR
	elif left * 2 <= max_hits:
		full_color = HALF_COLOR
	var width := count * PIP_SIZE + (count - 1) * PIP_GAP + BACKING_MARGIN * 2
	var image := Image.create(width, PIP_SIZE + BACKING_MARGIN * 2, false, Image.FORMAT_RGBA8)
	image.fill(BACKING_COLOR)
	for i in count:
		var color := EMPTY_COLOR
		if i < left:
			color = full_color
		elif i >= max_hits:
			color = GOLD_COLOR
		draw_pip(image, BACKING_MARGIN + i * (PIP_SIZE + PIP_GAP), color)
	pips_material.albedo_texture = ImageTexture.create_from_image(image)
	(pips.mesh as QuadMesh).size = Vector2(image.get_width(), image.get_height()) * PIXEL_SIZE


# One round pip at `left` with a dark outline.
func draw_pip(image: Image, left: int, color: Color) -> void:
	var radius := PIP_SIZE / 2.0
	var center := Vector2(left + radius, BACKING_MARGIN + radius)
	for y in range(BACKING_MARGIN, BACKING_MARGIN + PIP_SIZE):
		for x in range(left, left + PIP_SIZE):
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if distance <= radius - PIP_OUTLINE:
				image.set_pixel(x, y, color)
			elif distance <= radius:
				image.set_pixel(x, y, OUTLINE_COLOR)


# Grey smoke rising off the deck and drifting away (world space, so it
# trails behind a moving ship).
func make_smoke() -> GPUParticles3D:
	# Flat steps (toon style): dark, then lighter, then a faint last stage.
	var colors := ToonStyle.flatten(Gradient.new())
	colors.offsets = PackedFloat32Array([0.0, 0.5, 0.8])
	colors.colors = PackedColorArray([Color(0.3, 0.3, 0.3, 0.7), Color(0.45, 0.45, 0.45, 0.5),
		Color(0.6, 0.6, 0.6, 0.25)])
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = colors
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = grow

	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.3, 0.1, 0.9)
	motion.direction = Vector3.UP
	motion.spread = 20.0
	motion.initial_velocity_min = 0.6
	motion.initial_velocity_max = 1.2
	motion.gravity = Vector3(0, 0.4, 0)  # drifts up
	motion.scale_min = 0.8
	motion.scale_max = 1.4
	motion.scale_curve = scale_curve
	motion.color_ramp = color_ramp
	motion.angle_max = 360.0  # each puff turned its own way

	var blob_texture := ToonStyle.smoke_texture()  # a soft white puff
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_texture = blob_texture
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = look

	var particles := GPUParticles3D.new()
	particles.name = "DamageSmoke"
	particles.amount = SMOKE_AMOUNT
	particles.lifetime = 2.5
	particles.local_coords = false
	particles.position = Vector3(0, 0.5, 0)
	particles.process_material = motion
	particles.draw_pass_1 = quad
	particles.emitting = false
	return particles

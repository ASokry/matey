extends GPUParticles3D
## A smoke trail for a cannonball: soft grey puffs left hanging in the air
## behind it, which grow and fade away.
##
## HOW TO USE
##   preload this script and call attach(ball) right after adding the ball to
##   the scene (boat.gd's fire_cannon does). The trail follows the ball; once
##   the ball is gone or sinking it stops puffing, lets the last puffs fade,
##   then deletes itself.

# --- Look (change these to taste) --------------------------------------------
## Puffs made per second.
const PUFFS_PER_SECOND := 60
## Seconds each puff lasts.
const PUFF_LIFETIME := 0.5
## Puff size at the start and the end of its life, in metres.
const PUFF_START_SIZE := 0.12
const PUFF_END_SIZE := 0.4
## Smoke colour and the most solid it ever gets (0 = invisible, 1 = solid).
const SMOKE_COLOR := Color(1, 1, 1)
const SMOKE_OPACITY := 0.3
const SMOKE_DARK := Color(0.1, 0.1, 0.1)
const SMOKE_LIGHT := Color(0.3, 0.3, 0.3)

# Every trail looks the same, so they share one particle material and puff
# mesh, built on first use (saves rebuilding textures on every shot).
static var shared_process_material: ParticleProcessMaterial
static var shared_puff_mesh: QuadMesh

# The ball this trail follows, and whether we are still following it.
# (A deleted ball can compare equal to null, so a separate flag is safer.)
var target: Node3D = null
var following := false
var embers: GPUParticles3D

## Makes a trail and sets it following `ball`.
static func attach(ball: Node3D) -> void:
	var trail := new()
	ball.get_parent().add_child(trail)
	trail.follow(ball)


# Starts puffing at `ball` and following it.
func follow(ball: Node3D) -> void:
	target = ball
	following = true
	global_position = ball.global_position
	setup_particles()
	emitting = true
	add_embers()


func _process(_delta: float) -> void:
	if not following:
		return
	# A ball sinking in the sea (cannonball.gd) makes no more smoke.
	if is_instance_valid(target) and target.is_inside_tree() and not target.get("sinking"):
		global_position = target.global_position
	else:
		# The ball is gone: stop puffing, let the last puffs fade, then clean up.
		following = false
		target = null
		emitting = false
		embers.emitting = false
		get_tree().create_timer(PUFF_LIFETIME + 0.2).timeout.connect(queue_free)


# Sets up this particle node to draw the shared smoke puffs.
func setup_particles() -> void:
	amount = int(PUFFS_PER_SECOND * PUFF_LIFETIME)
	lifetime = PUFF_LIFETIME
	# Puffs every frame, evenly spaced. (The default of 30 fps batched them,
	# which made the trail's brightness lumpy.)
	fixed_fps = 0
	# Puffs stay where they were made, not carried along with the ball.
	local_coords = false
	# Smoke drifts far from the node, so never cull it as "off screen".
	visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shared_process_material == null:
		shared_process_material = make_process_material()
		shared_puff_mesh = make_puff_mesh()
	process_material = shared_process_material
	draw_pass_1 = shared_puff_mesh


# How each puff moves, grows and fades.
static func make_process_material() -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.05
	process.direction = Vector3.UP
	process.spread = 180.0  # puffs wander off in every direction
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.2
	process.gravity = Vector3(0, 0.2, 0)  # smoke slowly rises
	process.damping_min = 0.2
	process.damping_max = 0.5
	process.angle_min = 0.0
	process.angle_max = 360.0
	process.scale_min = PUFF_START_SIZE
	process.scale_max = PUFF_START_SIZE * 1.3
	# Grow from 1x to the end size over the puff's life.
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 1.0))
	grow.add_point(Vector2(1.0, PUFF_END_SIZE / PUFF_START_SIZE))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	# Full strength right behind the ball (so the trail is even all the way
	# up to it), then thinning smoothly to nothing.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	fade.colors = PackedColorArray([
		Color(SMOKE_DARK, SMOKE_OPACITY),
		Color(SMOKE_LIGHT, SMOKE_OPACITY * 0.5),
		Color(SMOKE_LIGHT, 0.0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	return process


# Each puff: a camera-facing square with a soft round blob on it.
static func make_puff_mesh() -> QuadMesh:
	var blob := Gradient.new()
	blob.offsets = PackedFloat32Array([0.0, 1.0])
	blob.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var blob_texture := GradientTexture2D.new()
	blob_texture.gradient = blob
	blob_texture.fill = GradientTexture2D.FILL_RADIAL
	blob_texture.fill_from = Vector2(0.5, 0.5)
	blob_texture.fill_to = Vector2(1.0, 0.5)
	blob_texture.width = 64
	blob_texture.height = 64

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = SMOKE_COLOR
	material.albedo_texture = blob_texture
	material.disable_receive_shadows = true

	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = material
	return quad

# A few tiny glowing sparks that fall away from the ball at the start of the trail.
func add_embers() -> void:
	embers = GPUParticles3D.new()
	embers.amount = 12
	embers.lifetime = 0.35
	embers.local_coords = false
	embers.fixed_fps = 0
	embers.visibility_aabb = visibility_aabb
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 180.0
	process.initial_velocity_min = 0.3
	process.initial_velocity_max = 0.8
	process.gravity = Vector3(0, -3.0, 0)
	embers.process_material = process
	var spark := QuadMesh.new()
	spark.size = Vector2(0.03, 0.03)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(1.0, 0.55, 0.15)
	spark.material = material
	embers.draw_pass_1 = spark
	add_child(embers)
	embers.emitting = true

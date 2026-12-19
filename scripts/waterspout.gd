extends Node3D
## A waterspout: a spinning funnel of spray reaching up into the storm clouds.
## It fades in, wanders toward the ships, and dies away after "Life" seconds.
## A ship within "Catch Radius" is lifted, spun round and thrown "Throw
## Distance" across the sea (no steering or firing meanwhile: boat.gd's
## `thrown`), landing in open water with "Damage" hits. With no clear landing
## spot it comes back down where it was caught.
##
## HOW TO USE
##   storm.gd makes these at stage 4. To try one alone, add a Node3D with
##   this script to the main scene and set "Water".

## The WaterVolume node: for the splash when a thrown ship lands.
@export var water: Area3D
## Seconds before it dies away.
@export var life := 25.0
## How fast it wanders, in units per second (a ship at full sail does 4).
@export var wander_speed := 1.2
## A ship this close to its middle (seen from above) gets caught.
@export var catch_radius := 1.4
## How far a caught ship is thrown: a random distance between these two.
@export var throw_distance_min := 9.0
@export var throw_distance_max := 15.0
## How high a caught ship is lifted before it's thrown.
@export var lift_height := 5.0
## Hits of damage a thrown ship takes when it lands.
@export var damage := 1
## Seconds before a ship it threw can be caught again.
@export var catch_again_after := 5.0

const HEIGHT := 26.0          # from the sea up into the clouds
const TOP_RADIUS := 3.0
const BOTTOM_RADIUS := 0.4
const FADE_TIME := 2.0        # seconds to appear, and to die away
const OPACITY := 0.85
const NEW_TARGET_TIME := 6.0  # picks a new target at least this often
const LIFT_TIME := 1.5        # seconds going up and round...
const LIFT_TURNS := 1.5       # ...going round this many times
const FLY_TIME := 1.6         # seconds flying through the air
const FLY_ARC := 3.0          # how much higher the flight goes, at its middle
const SPIN_TURNS := 3.0       # ship's own spins over the whole throw
const LANDING_CLEARANCE := 1.6  # open water round the landing spot
const LANDING_FROM_SHIPS := 3.0  # and how far it must be from other ships
const LANDING_TRIES := 30
const SHADER := preload("res://shaders/waterspout.gdshader")

var age := 0.0
var dying := false
var target := Vector3.ZERO
var target_timer := 0.0
# Ships it threw, and when: {ship: age at the throw}.
var last_thrown := {}
# Ships thrown and not yet landed (the spout waits for them before freeing).
var throws_in_air := 0
var funnel_material: ShaderMaterial
var spray: GPUParticles3D


func _ready() -> void:
	add_to_group("waterspouts")
	build_funnel()
	build_spray()
	pick_target()
	# Grow out of the sea.
	scale = Vector3(0.05, 1.0, 0.05)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ONE, FADE_TIME)
	tween.tween_method(set_opacity, 0.0, OPACITY, FADE_TIME)


func _physics_process(delta: float) -> void:
	age += delta
	if age >= life:
		die_away()
	wander(delta)
	if not dying:
		catch_ships()


# Shrinks, fades and frees itself. storm.gd calls this too when it calms.
func die_away() -> void:
	if dying:
		return
	dying = true
	spray.emitting = false
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector3(0.05, 1.0, 0.05), FADE_TIME)
	tween.tween_method(set_opacity, OPACITY, 0.0, FADE_TIME)
	tween.chain().tween_callback(free_when_landed)


# Frees the spout once no ship it threw is still in the air: the throw runs
# through the spout's own functions, so freeing it sooner would leave the
# ship hanging in mid-air for good. Gives up after one throw's time (a ship
# freed mid-air never lands).
func free_when_landed() -> void:
	visible = false
	var waited := 0.0
	while throws_in_air > 0 and waited < LIFT_TIME + FLY_TIME + 1.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	queue_free()


# Tweened to fade the funnel in and out.
func set_opacity(opacity: float) -> void:
	funnel_material.set_shader_parameter("opacity", opacity)


# Drifts toward its target, picking a new one on arrival, every so often,
# or when land is in the way.
func wander(delta: float) -> void:
	target_timer -= delta
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 1.0 or target_timer <= 0.0:
		pick_target()
		return
	var next := global_position + to_target.normalized() * wander_speed * delta
	if Sea.is_open_water(self, next):
		global_position = next
	else:
		pick_target()


# Somewhere near a random ship (so it's a danger), or anywhere at sea.
func pick_target() -> void:
	target_timer = NEW_TARGET_TIME
	var ships := Sea.nodes(self, "ships")
	var extent := Sea.spot_extent(self)  # stays inside the walls
	var spot: Vector3
	if not ships.is_empty() and randf() < 0.7:
		spot = ships.pick_random().global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
	else:
		spot = Vector3(randf_range(-extent, extent), 0, randf_range(-extent, extent))
	spot.x = clampf(spot.x, -extent, extent)
	spot.z = clampf(spot.z, -extent, extent)
	spot.y = 0.0
	target = spot


# =============================================================================
# CATCHING AND THROWING SHIPS
# =============================================================================

# Throws any ship close enough to the middle, unless it threw that ship
# only a moment ago.
func catch_ships() -> void:
	for ship: Node3D in Sea.nodes(self, "ships"):
		if ship.sinking or ship.thrown or not ship.visible:
			continue
		if last_thrown.has(ship) and age - last_thrown[ship] < catch_again_after:
			continue
		if Sea.flat_distance(ship.global_position, global_position) < catch_radius:
			throw(ship)


# Up and round the funnel, then through the air to a landing spot.
func throw(ship: Node3D) -> void:
	last_thrown[ship] = age
	throws_in_air += 1
	ship.thrown = true  # boat.gd: no sailing or firing in the air
	ship.speed = 0.0
	ship.recoil = Vector3.ZERO
	ship.trail.emitting = false
	var middle := Vector3(global_position.x, 0.0, global_position.z)
	var start: Vector3 = ship.global_position
	var start_offset := start - middle
	start_offset.y = 0.0
	var start_angle := atan2(start_offset.x, start_offset.z)
	var start_turn: float = ship.rotation.y
	var landing := landing_spot(ship, middle)
	# Where the lift ends: close round the funnel, up high.
	var end_angle := start_angle + TAU * LIFT_TURNS
	var top := middle + Vector3(sin(end_angle), 0.0, cos(end_angle)) * BOTTOM_RADIUS * 2.0 \
		+ Vector3.UP * (start.y + lift_height)
	var lift_spin := TAU * SPIN_TURNS * LIFT_TIME / (LIFT_TIME + FLY_TIME)

	# The tween belongs to the ship, so it stops if the ship is freed. Its
	# steps are the spout's, so the spout waits for it (free_when_landed).
	var tween := ship.create_tween()
	tween.tween_method(func(t: float):
		if ship.sinking:
			return
		var angle := start_angle + TAU * LIFT_TURNS * t
		var radius := lerpf(start_offset.length(), BOTTOM_RADIUS * 2.0, t)
		ship.global_position = middle + Vector3(sin(angle), 0.0, cos(angle)) * radius \
			+ Vector3.UP * lerpf(start.y, start.y + lift_height, ease(t, 0.6))
		ship.rotation.y = start_turn + lift_spin * t,
		0.0, 1.0, LIFT_TIME)
	tween.tween_method(func(t: float):
		if ship.sinking:
			return
		var spot := top.lerp(landing, t)
		spot.y = lerpf(top.y, landing.y, t * t) + sin(PI * t) * FLY_ARC
		ship.global_position = spot
		ship.rotation.y = start_turn + lift_spin + (TAU * SPIN_TURNS - lift_spin) * t,
		0.0, 1.0, FLY_TIME)
	tween.tween_callback(func(): land(ship, landing))


# Splash down: back in the water, steerable again, and `damage` hits.
func land(ship: Node3D, landing: Vector3) -> void:
	throws_in_air -= 1
	ship.thrown = false
	if ship.sinking:
		return
	ship.global_position = landing
	Audio.play_sfx_3d("splash", landing)
	if water:
		water.add_impact(landing, 2.0)
		if water.splash_scene:
			var splash = water.splash_scene.instantiate()
			get_parent().add_child(splash)
			splash.global_position = landing
			splash.setup(1.6)
	for i in damage:
		ship.take_hit(landing + Vector3.UP * 0.5)


# Open water "Throw Distance" away, with room for the ship and clear of the
# others; failing that, back where it was caught.
func landing_spot(ship: Node3D, middle: Vector3) -> Vector3:
	var float_height: float = ship.float_height
	var extent := Sea.spot_extent(self)
	for attempt in LANDING_TRIES:
		var angle := randf() * TAU
		var distance := randf_range(throw_distance_min, throw_distance_max)
		var spot := middle + Vector3(sin(angle), 0.0, cos(angle)) * distance
		if absf(spot.x) > extent or absf(spot.z) > extent:
			continue
		spot.y = float_height
		if Sea.has_room(self, spot, LANDING_CLEARANCE) and Sea.is_away_from_ships(self, spot, LANDING_FROM_SHIPS) \
				and ship.is_clear(spot, ship.global_transform.basis):
			return spot
	return Vector3(ship.global_position.x, float_height, ship.global_position.z)


# =============================================================================
# BUILDING IT
# =============================================================================

# The funnel: a tall cone, narrow at the sea, wide at the clouds.
func build_funnel() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	funnel_material = ShaderMaterial.new()
	funnel_material.shader = SHADER
	funnel_material.set_shader_parameter("noise", texture)
	var cone := CylinderMesh.new()
	cone.top_radius = TOP_RADIUS
	cone.bottom_radius = BOTTOM_RADIUS
	cone.height = HEIGHT
	cone.radial_segments = 24
	cone.rings = 8
	cone.cap_top = false
	cone.cap_bottom = false
	var funnel := MeshInstance3D.new()
	funnel.mesh = cone
	funnel.material_override = funnel_material
	funnel.position.y = HEIGHT / 2.0
	funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(funnel)


# Spray thrown up and round at the foot of the funnel.
func build_spray() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = 1.0
	process.emission_ring_inner_radius = 0.5
	process.emission_ring_height = 0.1
	process.direction = Vector3.UP
	process.spread = 35.0
	process.initial_velocity_min = 2.0
	process.initial_velocity_max = 4.0
	process.gravity = Vector3(0, -3, 0)
	process.tangential_accel_min = 6.0
	process.tangential_accel_max = 10.0
	process.scale_min = 0.6
	process.scale_max = 1.4
	var drop := SphereMesh.new()
	drop.radius = 0.07
	drop.height = 0.14
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.62, 0.66, 0.7, 0.55)  # grey spray under a dark sky
	drop.material = look
	spray = GPUParticles3D.new()
	spray.process_material = process
	spray.draw_pass_1 = drop
	spray.amount = 140
	spray.lifetime = 1.2
	spray.local_coords = false
	spray.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 10, 12))
	add_child(spray)

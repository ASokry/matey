extends Node3D
## A storm that builds up in stages, each adding to the last:
##   1 Clouds and rain : the sky darkens, fog closes in, rain falls.
##   2 Swirling winds  : if the wind is on, the storm takes it over (stronger,
##                       gustier, direction turning). Wind streaks, slanted
##                       rain and a rough sea. If the wind is off, it stays off.
##   3 Lightning       : strikes every few seconds, mostly into the sea near a
##                       ship; now and then ("Ship Strike Chance") onto a ship.
##   4 Waterspout      : now and then one forms and wanders (waterspout.gd).
##
## Switched on, it starts at stage 1 and climbs a stage every "Stage Time"
## seconds up to "Severity"; lowering severity drops it back at once.
## Switched off, the sky clears, the wind is handed back and any waterspout
## dies away. Both are on the debug panel.
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". It finds the
##   WorldEnvironment, DirectionalLight3D and Water/FarWater meshes by name,
##   and the wind by its "wind" group.
##
## The Environment and water materials are shared resources, so their
## original values are put back when this node leaves the scene.
## Sounds: rain (ambience), thunder (sfx).

## The WaterVolume node: for splashes and ripples where lightning hits.
@export var water: Area3D
## On = the storm is here (and building). Off = it clears.
@export var enabled := false:
	set(value):
		if value == enabled:
			return
		enabled = value
		if is_node_ready():
			stage_timer = 0.0
			set_stage(1 if enabled else 0)
## How far the storm builds, 1 (clouds and rain) to 4 (waterspouts).
@export_range(1, 4) var severity := 4:
	set(value):
		severity = clampi(value, 1, 4)
		if is_node_ready() and stage > severity:
			set_stage(severity)

@export_group("Build-up")
## Seconds at each stage before the next one comes in.
@export var stage_time := 12.0
## Seconds the sky takes to darken (or clear).
@export var fade_time := 5.0

@export_group("Rain")
## Raindrops falling at once, at the heaviest.
@export var rain_amount := 3000
## Rain level (0..1) at each stage, from no storm (0) to waterspouts (4).
@export var rain_by_stage: Array[float] = [0.0, 0.45, 0.7, 1.0, 1.0]

@export_group("Swirling Wind")
## The wind's strength during the storm (1 = normal, 2 = a gale).
@export var storm_wind_strength := 1.5
## How fast the wind's direction turns, in degrees per second.
@export var swirl_speed := 20.0
## How much the wind gusts during the storm (0..1).
@export var storm_gustiness := 0.6

@export_group("Lightning")
## Seconds between strikes: a random time between these two.
@export var strike_gap_min := 2.5
@export var strike_gap_max := 6.0
## The chance (0..1) that a strike hits a ship instead of the sea.
@export_range(0.0, 1.0) var ship_strike_chance := 0.12
## Hits of damage a lightning strike does to a ship.
@export var lightning_damage := 1

@export_group("Waterspout")
## Seconds between waterspouts (after one dies away): random between these two.
@export var spout_gap_min := 6.0
@export var spout_gap_max := 18.0
## How long a waterspout lasts, in seconds.
@export var spout_life := 25.0

# Stage names by number, for the debug panel.
const STAGE_NAMES := ["calm", "clouds and rain", "swirling winds", "lightning", "waterspout"]

# The scene at the height of the storm.
const DARKNESS_BY_STAGE := [0.0, 0.6, 0.75, 0.9, 1.0]
const STORM_SKY_ENERGY := 0.2
const STORM_FOG_COLOR := Color(0.2, 0.22, 0.26)
const STORM_FOG_DENSITY := 0.02
const STORM_AMBIENT := 0.45
const STORM_SUN_ENERGY := 0.3
const STORM_SUN_COLOR := Color(0.7, 0.75, 0.9)
const STORM_DEEP_WATER := Color(0.04, 0.12, 0.22, 0.95)
const STORM_SHALLOW_WATER := Color(0.16, 0.38, 0.42, 0.55)  # round the island and rocks
const STORM_FOAM := Color(0.5, 0.55, 0.6)  # whitecaps and ripples
# Rough sea (stage 2 and up).
const STORM_WAVE_HEIGHT := 0.2
const STORM_RIPPLE_SPEED := 3.0
# Cloud sheet size and height.
const CLOUD_SIZE := 2000.0  # reaches almost to the horizon
const CLOUD_HEIGHT := 24.0
# Rain falls from this high above the ships, over this wide a square.
const RAIN_HEIGHT := 20.0
const RAIN_SPREAD := 28.0
const RAIN_SPEED := 20.0
const RAIN_SLANT := 0.35  # how much the wind slants it
# Wind streaks over the water.
const GUST_COUNT := 120
const GUST_SPEED := 12.0
# Lightning bolts.
const BOLT_TOP := 28.0
const BOLT_SEGMENTS := 10
const BOLT_JITTER := 0.9
const BOLT_WIDTH := 0.12
const BOLT_COLOR := Color(0.85, 0.9, 1.0)
const MISS_DISTANCE_MIN := 5.0  # a miss lands this far from a ship...
const MISS_DISTANCE_MAX := 14.0  # ...up to this far
const FLASH_FADE := 5.0  # flash fades by this much per second
const THUNDER_DELAY_MAX := 1.2  # seconds after the flash, for a miss

const WATERSPOUT := preload("res://scripts/waterspout.gd")
const CLOUD_SHADER := preload("res://shaders/storm_clouds.gdshader")

var stage := 0  # 0 (none) to 4
var stage_timer := 0.0
# Eased from 0 (fine weather) to 1 (height of the storm).
var darkness := 0.0
var roughness := 0.0  # sea and wind streaks (stage 2 and up)
var rain_level := 0.0
var flash := 0.0  # 1 right after a strike, fading to 0
# True once the calm looks are applied, so they aren't re-sent every frame.
var looks_at_rest := true
var strike_timer := 0.0
var spout_timer := 0.0
var spout: Node3D = null

# What the storm changes, and the original values (`saved`) to put back.
var environment: Environment = null
var sun: DirectionalLight3D = null
var water_materials: Array[ShaderMaterial] = []
var rough_material: ShaderMaterial = null  # the near Water (gets waves)
var saved := {}
var wind: Node = null
var saved_wind := {}

var clouds: MeshInstance3D
var cloud_material: ShaderMaterial
var rain: GPUParticles3D
var gusts: GPUParticles3D

# The skybox to swap to while it rains (a name in skybox_changer's list), and
# the one that was showing before, so it can go back when the rain stops.
const STORM_SKYBOX := "night"
var skybox_before := ""

func _ready() -> void:
	add_to_group("storm")  # how the debug panel finds it
	find_scene_parts()
	build_clouds()
	rain = build_rain()
	gusts = build_gusts()
	if enabled:
		set_stage(1)


# Puts the sky, fog, sun, water and wind back as they were.
func _exit_tree() -> void:
	darkness = 0.0
	roughness = 0.0
	flash = 0.0
	apply_looks()
	if stage >= 2:
		give_back_wind()
	if not raining_elsewhere():
		Audio.stop_ambience("rain", 0.0)


# True if a storm in another sea (game_mode.gd's separate seas) is raining,
# so the rain sound, which every sea shares, keeps going.
func raining_elsewhere() -> bool:
	for other in get_tree().get_nodes_in_group("storm"):
		if other != self and other.stage >= 1:
			return true
	return false


func _process(delta: float) -> void:
	if enabled and stage < severity:
		stage_timer += delta
		if stage_timer >= stage_time:
			stage_timer = 0.0
			set_stage(stage + 1)

	# Ease the looks toward this stage's.
	var step := delta / fade_time
	darkness = move_toward(darkness, DARKNESS_BY_STAGE[stage], step)
	roughness = move_toward(roughness, 1.0 if stage >= 2 else 0.0, step)
	rain_level = move_toward(rain_level, rain_by_stage[stage], step)
	flash = move_toward(flash, 0.0, delta * FLASH_FADE)
	var at_rest := darkness == 0.0 and roughness == 0.0 and flash == 0.0
	if not (at_rest and looks_at_rest):
		apply_looks()
	looks_at_rest = at_rest
	update_rain_and_gusts()

	# Swirl the wind while it's on. Switched on mid-storm, the storm takes it
	# over; switched off, it's handed back.
	if stage >= 2:
		if wind == null:
			take_wind()
		elif not wind.enabled:
			give_back_wind()
		else:
			wind.direction_degrees = fposmod(wind.direction_degrees + swirl_speed * delta, 360.0)

	if stage >= 3:
		strike_timer -= delta
		if strike_timer <= 0.0:
			strike_timer = randf_range(strike_gap_min, strike_gap_max)
			strike()

	if stage >= 4 and not is_instance_valid(spout):
		spout_timer -= delta
		if spout_timer <= 0.0:
			spout_timer = randf_range(spout_gap_min, spout_gap_max)
			make_spout()


# Moves to `new_stage`, starting or stopping whatever the stages in between add.
func set_stage(new_stage: int) -> void:
	var before := stage
	stage = new_stage
	if stage >= 1 and before == 0:
		Audio.play_ambience("rain", 9.0)
		change_skybox(true)
	elif stage == 0 and before >= 1:
		change_skybox(false)  # this sea's own sky
		if not raining_elsewhere():  # the rain sound is shared by every sea
			Audio.stop_ambience("rain")
	if stage >= 2 and before < 2:
		take_wind()
	elif stage < 2 and before >= 2:
		give_back_wind()
	if stage >= 3 and before < 3:
		strike_timer = randf_range(1.0, strike_gap_min)  # the first one soon
	if stage >= 4 and before < 4:
		spout_timer = randf_range(2.0, 5.0)
	elif stage < 4 and is_instance_valid(spout):
		spout.die_away()


# =============================================================================
# THE SKY, THE SEA AND THE RAIN
# =============================================================================

# Finds what the storm changes and saves each original value.
func find_scene_parts() -> void:
	var scene := get_parent()
	var world := scene.find_child("WorldEnvironment", false, false) as WorldEnvironment
	if world:
		environment = world.environment
		saved["sky_energy"] = environment.background_energy_multiplier
		saved["fog_color"] = environment.fog_light_color
		saved["fog_density"] = environment.fog_density
		saved["fog_sky"] = environment.fog_sky_affect
		saved["fog_aerial"] = environment.fog_aerial_perspective
		saved["ambient"] = environment.ambient_light_energy
	sun = scene.find_child("DirectionalLight3D", false, false) as DirectionalLight3D
	if sun:
		saved["sun_energy"] = sun.light_energy
		saved["sun_color"] = sun.light_color
	for mesh_name in ["Water", "FarWater"]:
		var mesh := scene.find_child(mesh_name, false, false) as MeshInstance3D
		if mesh == null:
			continue
		var material := mesh.get_surface_override_material(0) as ShaderMaterial
		if material == null:
			continue
		water_materials.append(material)
		saved[material] = {
			"deep": material.get_shader_parameter("deep_color"),
			"waves": material.get_shader_parameter("wave_height"),
			"scroll_a": material.get_shader_parameter("scroll_a"),
			"scroll_b": material.get_shader_parameter("scroll_b"),
			"shallow": material.get_shader_parameter("shallow_color"),
			"ripples": material.get_shader_parameter("ripple_color"),
			"foam": material.get_shader_parameter("foam_color"),
		}
		if mesh_name == "Water":
			rough_material = material


# Sets the sky, fog, sun, clouds and water for the current darkness,
# roughness and flash.
func apply_looks() -> void:
	var d := darkness
	if environment:
		environment.background_energy_multiplier = lerpf(saved["sky_energy"], STORM_SKY_ENERGY, d) + flash * 1.5
		environment.fog_light_color = (saved["fog_color"] as Color).lerp(STORM_FOG_COLOR, d)
		environment.fog_density = lerpf(saved["fog_density"], STORM_FOG_DENSITY, d)
		environment.fog_sky_affect = lerpf(saved["fog_sky"], 1.0, d)
		# In the storm the fog uses its own grey instead of the sky's blue.
		environment.fog_aerial_perspective = lerpf(saved["fog_aerial"], 0.0, d)
		environment.ambient_light_energy = lerpf(saved["ambient"], STORM_AMBIENT, d) + flash
	if sun:
		sun.light_energy = lerpf(saved["sun_energy"], STORM_SUN_ENERGY, d) + flash * 2.5
		sun.light_color = (saved["sun_color"] as Color).lerp(STORM_SUN_COLOR, d)
	var faster := lerpf(1.0, STORM_RIPPLE_SPEED, roughness)
	for material in water_materials:
		var was: Dictionary = saved[material]
		material.set_shader_parameter("deep_color", (was["deep"] as Color).lerp(STORM_DEEP_WATER, d))
		material.set_shader_parameter("shallow_color", (was["shallow"] as Color).lerp(STORM_SHALLOW_WATER, d))
		material.set_shader_parameter("ripple_color", (was["ripples"] as Color).lerp(STORM_FOAM, d))
		material.set_shader_parameter("foam_color", (was["foam"] as Color).lerp(STORM_FOAM, d))
		material.set_shader_parameter("scroll_a", was["scroll_a"] * faster)
		material.set_shader_parameter("scroll_b", was["scroll_b"] * faster)
		# Choppy peaked waves, dark troughs and whitecaps (water.gdshader).
		material.set_shader_parameter("storm", roughness)
		if material == rough_material:
			material.set_shader_parameter("wave_height", lerpf(was["waves"], STORM_WAVE_HEIGHT, roughness))
	if cloud_material:
		cloud_material.set_shader_parameter("cover", d)
		cloud_material.set_shader_parameter("flash", flash)
		clouds.visible = d > 0.001


# The cloud sheet: a huge flat mesh high over the sea, seen from below.
# The clouds' noise picture: the same for every storm, so it's made once and
# shared (making it holds the game up for a moment, as a new sea is built).
static var cloud_noise: NoiseTexture2D

func build_clouds() -> void:
	if cloud_noise == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 4
		cloud_noise = NoiseTexture2D.new()
		cloud_noise.noise = noise
		cloud_noise.seamless = true
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = CLOUD_SHADER
	cloud_material.set_shader_parameter("noise", cloud_noise)
	var plane := PlaneMesh.new()
	plane.size = Vector2(CLOUD_SIZE, CLOUD_SIZE)
	clouds = MeshInstance3D.new()
	clouds.mesh = plane
	clouds.material_override = cloud_material
	clouds.position.y = CLOUD_HEIGHT
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.visible = false
	add_child(clouds)


# Rain: thin streaks falling over the ships.
func build_rain() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(RAIN_SPREAD, 0.5, RAIN_SPREAD)
	process.direction = Vector3.DOWN
	process.spread = 0.0
	process.initial_velocity_min = RAIN_SPEED
	process.initial_velocity_max = RAIN_SPEED * 1.15
	process.gravity = Vector3.ZERO
	var streak := QuadMesh.new()
	streak.size = Vector2(0.025, 0.7)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.8, 0.85, 0.95, 0.35)
	look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y  # faces the camera, stays upright
	streak.material = look
	return make_particles(process, streak, rain_amount, RAIN_HEIGHT / RAIN_SPEED * 1.2)


# Wind streaks: thin white lines skimming over the water.
func build_gusts() -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(RAIN_SPREAD, 1.2, RAIN_SPREAD)
	process.spread = 3.0
	process.initial_velocity_min = GUST_SPEED * 0.8
	process.initial_velocity_max = GUST_SPEED * 1.2
	process.gravity = Vector3.ZERO
	process.particle_flag_align_y = true  # each line points the way it's going
	var line := BoxMesh.new()
	line.size = Vector3(0.025, 1.6, 0.025)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(1, 1, 1, 0.3)
	line.material = look
	return make_particles(process, line, GUST_COUNT, 1.5)


# A particle emitter for `mesh`, switched off until the storm needs it.
func make_particles(process: ParticleProcessMaterial, mesh: Mesh, count: int, life: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.amount = count
	particles.lifetime = life
	particles.local_coords = false  # drops keep falling where they are when the emitter moves
	particles.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 60, 80))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emitting = false
	add_child(particles)
	return particles


# Keeps the rain and wind streaks over the ships, slanted with the wind and
# as heavy as the storm is.
func update_rain_and_gusts() -> void:
	if rain_level <= 0.01 and roughness <= 0.01:
		rain.emitting = false
		gusts.emitting = false
		return
	var middle := ships_middle()
	var blow := Vector3.ZERO
	if wind and wind.enabled:
		blow = wind.blowing_toward()
	var blowing := blow.length() > 0.01
	rain.global_position = middle + Vector3.UP * RAIN_HEIGHT
	rain.amount_ratio = rain_level
	rain.emitting = rain_level > 0.01
	(rain.process_material as ParticleProcessMaterial).direction = (Vector3.DOWN + blow * RAIN_SLANT).normalized()
	gusts.global_position = middle + Vector3.UP * 1.5
	gusts.amount_ratio = roughness
	gusts.emitting = roughness > 0.01 and blowing
	if blowing:
		(gusts.process_material as ParticleProcessMaterial).direction = blow.normalized()


# The middle of all the ships at sea level, or the middle of the sea if none.
func ships_middle() -> Vector3:
	var ships := Sea.nodes(self, "ships")
	if ships.is_empty():
		return Vector3.ZERO
	var middle := Vector3.ZERO
	for ship: Node3D in ships:
		middle += ship.global_position
	middle /= ships.size()
	middle.y = 0.0
	return middle


# Fades to the storm sky, or back to what was showing before. Only this
# sea's sky (game_mode.gd's separate seas each have their own).
func change_skybox(storming: bool) -> void:
	var changer := Sea.first(self, "skybox")
	if changer == null:
		return
	if storming:
		if STORM_SKYBOX in changer.skyboxes:
			skybox_before = changer.current_name
			changer.show_skybox(STORM_SKYBOX, fade_time)
	elif skybox_before != "":
		changer.show_skybox(skybox_before, fade_time)
		skybox_before = ""


# =============================================================================
# SWIRLING WIND (stage 2 and up)
# =============================================================================

# Takes over the wind (if it's on), making it stronger and gustier.
func take_wind() -> void:
	var found := Sea.first(self, "wind")  # wind.gd
	if found == null or not found.enabled:
		return  # the wind is off: leave it alone
	wind = found
	saved_wind = {
		"strength": wind.strength,
		"gustiness": wind.gustiness,
		"direction": wind.direction_degrees,
	}
	wind.strength = storm_wind_strength
	wind.gustiness = storm_gustiness


# Hands the wind back as it was before the storm.
func give_back_wind() -> void:
	if is_instance_valid(wind) and not saved_wind.is_empty():
		wind.strength = saved_wind["strength"]
		wind.gustiness = saved_wind["gustiness"]
		wind.direction_degrees = saved_wind["direction"]
	wind = null
	saved_wind = {}


# =============================================================================
# LIGHTNING (stage 3 and up)
# =============================================================================

# One bolt: usually into the sea near a ship, now and then onto a ship.
func strike() -> void:
	var ships := Sea.nodes(self, "ships").filter(
		func(ship): return ship.visible and not ship.sinking and not ship.thrown)
	var victim: Node3D = null
	var point: Vector3
	if not ships.is_empty() and randf() < ship_strike_chance:
		victim = ships.pick_random()
		point = victim.global_position + Vector3.UP * 1.6  # top of the mast
	else:
		# Into the sea near a ship, so it's on screen.
		var near: Vector3 = ships.pick_random().global_position if not ships.is_empty() else Vector3.ZERO
		var angle := randf() * TAU
		var distance := randf_range(MISS_DISTANCE_MIN, MISS_DISTANCE_MAX)
		point = Vector3(near.x + sin(angle) * distance, 0.0, near.z + cos(angle) * distance)
	draw_bolt(point)
	flash = 1.0
	if victim:
		for i in lightning_damage:
			victim.take_hit(point)
	elif water:
		water.add_impact(point, 1.5)
		if water.splash_scene:
			var splash = water.splash_scene.instantiate()
			get_parent().add_child(splash)
			splash.global_position = point
			splash.setup(1.2)
	# Thunder: at once for a ship hit, a moment later (and quieter) for a miss.
	var delay := 0.0 if victim else randf_range(0.2, THUNDER_DELAY_MAX)
	get_tree().create_timer(delay, false).timeout.connect(
		func(): Audio.play_sfx("thunder", 0.0 if victim else -3.0))


# A jagged bolt from the clouds down to `point`, with one branch, that
# flickers and is gone in a moment.
func draw_bolt(point: Vector3) -> void:
	var bolt := Node3D.new()
	get_parent().add_child(bolt)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = BOLT_COLOR
	look.disable_fog = true
	var top := point + Vector3(randf_range(-4, 4), BOLT_TOP, randf_range(-4, 4))
	var path := jagged_line(top, point, BOLT_SEGMENTS, BOLT_JITTER)
	add_segments(bolt, path, BOLT_WIDTH, look)
	# A branch splitting off partway down.
	var fork := path[randi_range(2, floori(BOLT_SEGMENTS / 2.0))]
	var fork_end := fork + Vector3(randf_range(-5, 5), -randf_range(5, 9), randf_range(-5, 5))
	add_segments(bolt, jagged_line(fork, fork_end, 4, BOLT_JITTER * 0.7), BOLT_WIDTH * 0.6, look)
	# A burst of light where it lands.
	var glow := OmniLight3D.new()
	glow.light_color = BOLT_COLOR
	glow.light_energy = 8.0
	glow.omni_range = 12.0
	glow.position = point + Vector3.UP
	bolt.add_child(glow)
	# On, off, on again, gone.
	var tween := bolt.create_tween()
	tween.tween_interval(0.08)
	tween.tween_callback(bolt.hide)
	tween.tween_interval(0.06)
	tween.tween_callback(bolt.show)
	tween.tween_interval(0.14)
	tween.tween_callback(bolt.queue_free)


# Points from `from` to `to` in `pieces` steps, each middle point pushed
# sideways at random by up to `jitter`.
func jagged_line(from: Vector3, to: Vector3, pieces: int, jitter: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in pieces + 1:
		var spot := from.lerp(to, float(i) / pieces)
		if i > 0 and i < pieces:
			spot += Vector3(randf_range(-jitter, jitter), 0.0, randf_range(-jitter, jitter))
		points.append(spot)
	return points


# A thin box along each step of `points`.
func add_segments(parent: Node3D, points: PackedVector3Array, width: float, look: Material) -> void:
	for i in points.size() - 1:
		var from := points[i]
		var to := points[i + 1]
		var box := BoxMesh.new()
		box.size = Vector3(width, width, from.distance_to(to))
		box.material = look
		var piece := MeshInstance3D.new()
		piece.mesh = box
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(piece)
		# The box's length runs along Z: point it from one end to the other.
		piece.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.RIGHT), (from + to) / 2.0)


# =============================================================================
# WATERSPOUTS (stage 4)
# =============================================================================

# A new waterspout in open water, away from the ships.
func make_spout() -> void:
	var middle := ships_middle()
	for attempt in 30:
		var angle := randf() * TAU
		var distance := randf_range(8.0, 16.0)
		var spot := Vector3(middle.x + sin(angle) * distance, 0.0, middle.z + cos(angle) * distance)
		if Sea.has_room(self, spot, 2.0) and Sea.is_away_from_ships(self, spot, 6.0):
			spout = WATERSPOUT.new()
			spout.water = water
			spout.life = spout_life
			spout.position = spot
			get_parent().add_child(spout)
			return
	# Nowhere suitable right now: try again shortly.
	spout_timer = 2.0

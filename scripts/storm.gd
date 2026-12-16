extends Node3D
## A storm that builds up in stages, each one adding to the last:
##
##   1  Clouds and rain : the sky darkens, dark clouds roll in overhead, fog
##                        closes in and rain starts.
##   2  Swirling winds  : if the wind is on (debug panel's "Wind"), the storm
##                        takes it over (wind.gd): it gets stronger and
##                        gustier and its direction keeps turning round. If
##                        the wind is off, the storm leaves it off. Streaks of wind blow across the
##                        water, the rain slants, and the sea gets rough.
##   3  Lightning       : bolts strike every few seconds, with a flash and
##                        thunder. Most hit the sea near the ships, but now
##                        and then ("Ship Strike Chance") one hits a ship
##                        and does 1 hit of damage.
##   4  Waterspout      : now and then a waterspout forms and wanders the
##                        sea (waterspout.gd). A ship it catches is lifted,
##                        spun round, thrown across the sea and takes 1 hit
##                        when it lands.
##
## "Severity" (1 to 4) is how far the storm builds: at 1 it never gets past
## clouds and rain; at 4 it goes all the way to waterspouts. Switched on, it
## starts at stage 1 and moves up one stage every "Stage Time" seconds until
## it reaches the severity. Lowering the severity drops it back straight
## away; raising it lets it carry on building.
## Switched off, the sky clears, the rain stops, the wind goes back to how
## it was and any waterspout dies away.
##
## Both are on the debug panel ("Storm" and "Storm severity").
##
## HOW TO USE
##   Add a Node3D to the main scene, put this script on it, and set "Water"
##   to the WaterVolume node. It finds the rest by itself: the
##   WorldEnvironment, the DirectionalLight3D, the Water and FarWater
##   meshes (by name, in the same scene) and the wind (the "wind" group).
##   "Enabled" starts off, like every hazard.
##
## WHAT IT CHANGES, AND PUTS BACK
##   The sky, fog, sunlight and water colour are eased between how the scene
##   was made and the stormy values under "STORMY LOOKS" below. The
##   environment and water materials are shared resources (they'd stay
##   stormy after a Restart otherwise), so everything is put back as it was
##   when this node leaves the scene.
##
## SOUNDS
##   Rain: audio/ambience/placeholder_rain.wav (looping). Thunder:
##   audio/sfx/placeholder_thunder.wav. Both are simple made-up placeholders;
##   drop in better files with the same names (see audio_manager.gd).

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
## How fast the wind's direction turns round, in degrees per second.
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
## Seconds between waterspouts (after one dies away): a random time
## between these two.
@export var spout_gap_min := 6.0
@export var spout_gap_max := 18.0
## How long a waterspout lasts, in seconds.
@export var spout_life := 25.0

# The stages, by number (for the debug panel too).
const STAGE_NAMES := ["calm", "clouds and rain", "swirling winds", "lightning", "waterspout"]

# STORMY LOOKS: what the scene looks like at the height of the storm.
# How dark (0..1) the sky gets at each stage.
const DARKNESS_BY_STAGE := [0.0, 0.6, 0.75, 0.9, 1.0]
const STORM_SKY_ENERGY := 0.2          # the sky picture, dimmed
const STORM_FOG_COLOR := Color(0.2, 0.22, 0.26)
const STORM_FOG_DENSITY := 0.02
const STORM_AMBIENT := 0.45
const STORM_SUN_ENERGY := 0.3
const STORM_SUN_COLOR := Color(0.7, 0.75, 0.9)
const STORM_DEEP_WATER := Color(0.04, 0.12, 0.22, 0.95)
const STORM_SHALLOW_WATER := Color(0.16, 0.38, 0.42, 0.55)  # round the island and rocks
const STORM_FOAM := Color(0.5, 0.55, 0.6)  # whitecaps and ripples, under a dark sky
# Rough sea (from stage 2): bigger waves, faster ripples.
const STORM_WAVE_HEIGHT := 0.14
const STORM_RIPPLE_SPEED := 3.0
# Clouds: a sheet this big, this high over the sea.
const CLOUD_SIZE := 2000.0  # big enough to reach almost to the horizon
const CLOUD_HEIGHT := 24.0
# Rain falls from this high above the ships, over this wide a square.
const RAIN_HEIGHT := 20.0
const RAIN_SPREAD := 28.0
const RAIN_SPEED := 20.0
const RAIN_SLANT := 0.35       # how much the wind slants it
# Wind streaks over the water (from stage 2).
const GUST_COUNT := 120
const GUST_SPEED := 12.0
# Lightning: where bolts start, how jagged they are, how long they show.
const BOLT_TOP := 28.0
const BOLT_SEGMENTS := 10
const BOLT_JITTER := 0.9
const BOLT_WIDTH := 0.12
const BOLT_COLOR := Color(0.85, 0.9, 1.0)
const MISS_DISTANCE_MIN := 5.0  # a strike that misses lands this far from a ship...
const MISS_DISTANCE_MAX := 14.0 # ...at most this far
const FLASH_FADE := 5.0         # how fast the flash dies away (per second)
# Thunder comes this many seconds after the flash (sooner when it's close).
const THUNDER_DELAY_MAX := 1.2

const WATERSPOUT := preload("res://scripts/waterspout.gd")
const CLOUD_SHADER := preload("res://shaders/storm_clouds.gdshader")

# The stage the storm is at right now, 0 (none) to 4.
var stage := 0
var stage_timer := 0.0
# Eased from 0 (fine weather) to 1 (the height of the storm).
var darkness := 0.0
var roughness := 0.0   # the sea and the wind streaks (stage 2 and up)
var rain_level := 0.0
# A lightning flash: 1 right after a strike, dying away to 0.
var flash := 0.0
var strike_timer := 0.0
var spout_timer := 0.0
var spout: Node3D = null

# What it changes, and how it was before (put back when it leaves).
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


func _ready() -> void:
	add_to_group("storm")  # how the debug panel finds it
	find_scene_parts()
	build_clouds()
	rain = build_rain()
	gusts = build_gusts()
	if enabled:
		set_stage(1)


# Puts the sky, fog, sun and water back as they were.
func _exit_tree() -> void:
	darkness = 0.0
	roughness = 0.0
	flash = 0.0
	apply_looks()
	if stage >= 2:
		give_back_wind()
	Audio.stop_ambience("placeholder_rain", 0.0)


func _process(delta: float) -> void:
	# Building up, one stage at a time.
	if enabled and stage < severity:
		stage_timer += delta
		if stage_timer >= stage_time:
			stage_timer = 0.0
			set_stage(stage + 1)

	# Ease the looks toward this stage's.
	darkness = move_toward(darkness, DARKNESS_BY_STAGE[stage], delta / fade_time)
	roughness = move_toward(roughness, 1.0 if stage >= 2 else 0.0, delta / fade_time)
	rain_level = move_toward(rain_level, rain_by_stage[stage], delta / fade_time)
	flash = move_toward(flash, 0.0, delta * FLASH_FADE)
	apply_looks()
	update_rain_and_gusts()

	# Swirling winds, but only while the wind is switched on (debug panel's
	# "Wind"). Switched on mid-storm, the storm takes it over; switched off,
	# it gets its old settings back and the storm leaves it alone.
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


# Moves the storm to `new_stage`, starting or stopping whatever that stage
# adds.
func set_stage(new_stage: int) -> void:
	var before := stage
	stage = new_stage
	if stage >= 1 and before == 0:
		Audio.play_ambience("placeholder_rain", -4.0)
	elif stage == 0 and before >= 1:
		Audio.stop_ambience("placeholder_rain")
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

# Finds what the storm changes and remembers how each one was.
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
		# Fog normally takes its colour from the (blue) sky; in the storm it's
		# its own grey, which greys out the sky too.
		environment.fog_aerial_perspective = lerpf(saved["fog_aerial"], 0.0, d)
		environment.ambient_light_energy = lerpf(saved["ambient"], STORM_AMBIENT, d) + flash
	if sun:
		sun.light_energy = lerpf(saved["sun_energy"], STORM_SUN_ENERGY, d) + flash * 2.5
		sun.light_color = (saved["sun_color"] as Color).lerp(STORM_SUN_COLOR, d)
	for material in water_materials:
		var was: Dictionary = saved[material]
		material.set_shader_parameter("deep_color", (was["deep"] as Color).lerp(STORM_DEEP_WATER, d))
		material.set_shader_parameter("shallow_color", (was["shallow"] as Color).lerp(STORM_SHALLOW_WATER, d))
		material.set_shader_parameter("ripple_color", (was["ripples"] as Color).lerp(STORM_FOAM, d))
		material.set_shader_parameter("foam_color", (was["foam"] as Color).lerp(STORM_FOAM, d))
		var faster := lerpf(1.0, STORM_RIPPLE_SPEED, roughness)
		material.set_shader_parameter("scroll_a", was["scroll_a"] * faster)
		material.set_shader_parameter("scroll_b", was["scroll_b"] * faster)
		if material == rough_material:
			material.set_shader_parameter("wave_height", lerpf(was["waves"], STORM_WAVE_HEIGHT, roughness))
	if cloud_material:
		cloud_material.set_shader_parameter("cover", d)
		cloud_material.set_shader_parameter("flash", flash)
		clouds.visible = d > 0.001


# The cloud sheet: a huge flat mesh high over the sea, seen from below.
func build_clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = CLOUD_SHADER
	cloud_material.set_shader_parameter("noise", texture)
	var plane := PlaneMesh.new()
	plane.size = Vector2(CLOUD_SIZE, CLOUD_SIZE)
	clouds = MeshInstance3D.new()
	clouds.mesh = plane
	clouds.material_override = cloud_material
	clouds.position.y = CLOUD_HEIGHT
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.visible = false
	add_child(clouds)


# Rain: thin streaks falling from a wide square over the ships.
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
	look.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y  # always faces the camera, stays upright
	streak.material = look
	return make_particles(process, streak, rain_amount, RAIN_HEIGHT / RAIN_SPEED * 1.2)


# Wind streaks: long, thin white lines skimming over the water.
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


# Keeps the rain and the wind streaks over the ships, slanted with the wind,
# and as heavy as the storm is.
func update_rain_and_gusts() -> void:
	var middle := ships_middle()
	var blow := Vector3.ZERO
	if wind and wind.enabled:
		blow = wind.blowing_toward()
	rain.global_position = middle + Vector3.UP * RAIN_HEIGHT
	rain.amount_ratio = rain_level
	rain.emitting = rain_level > 0.01
	(rain.process_material as ParticleProcessMaterial).direction = (Vector3.DOWN + blow * RAIN_SLANT).normalized()
	gusts.global_position = middle + Vector3.UP * 1.5
	gusts.amount_ratio = roughness
	gusts.emitting = roughness > 0.01 and blow.length() > 0.01
	if blow.length() > 0.01:
		(gusts.process_material as ParticleProcessMaterial).direction = blow.normalized()


# The middle of all the ships (where the rain falls), or the middle of the sea.
func ships_middle() -> Vector3:
	var ships := get_tree().get_nodes_in_group("ships")
	if ships.is_empty():
		return Vector3.ZERO
	var middle := Vector3.ZERO
	for ship: Node3D in ships:
		middle += ship.global_position
	middle /= ships.size()
	middle.y = 0.0
	return middle


# =============================================================================
# SWIRLING WIND (stage 2 and up)
# =============================================================================

# The storm takes over the wind, if it's switched on: stronger, gustier. (Its
# direction is turned a little every frame in _process.)
func take_wind() -> void:
	var found := get_tree().get_first_node_in_group("wind")  # wind.gd
	if found == null or not found.enabled:
		return  # the wind is off: the storm doesn't touch it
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
	var ships := get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.visible and not ship.sinking and not ship.thrown)
	var victim: Node3D = null
	var point: Vector3
	if not ships.is_empty() and randf() < ship_strike_chance:
		victim = ships.pick_random()
		point = victim.global_position + Vector3.UP * 1.6  # the top of the mast
	else:
		# Into the sea somewhere near a ship, so it's on screen.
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
	# Thunder: right away for a ship hit, a moment later otherwise.
	var delay := 0.0 if victim else randf_range(0.2, THUNDER_DELAY_MAX)
	get_tree().create_timer(delay).timeout.connect(
		func(): Audio.play_sfx("placeholder_thunder", 0.0 if victim else -4.0))


# A jagged white bolt from the clouds down to `point`, with one branch,
# that flickers and is gone in a moment.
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
		# The box's length runs along its Z: point that from one end to the other.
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
	# Nowhere suitable right now: try again in a little while.
	spout_timer = 2.0

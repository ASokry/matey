extends WorldEnvironment
## Changes the skybox while the game runs, with a smooth cross-fade.
##
## HOW TO USE
##   Put this on the WorldEnvironment in main.tscn and fill "Skyboxes" with
##   2:1 panorama images (slot 0 shows at the start; empty = keep the scene's
##   sky). Then from any script:
##       var sky := get_tree().get_first_node_in_group("skybox")
##       sky.show_skybox(1)          # slot 1
##       sky.next_skybox()           # the next one (wraps around)
##       sky.random_skybox()         # a different one at random
##       sky.show_texture(my_image)  # any panorama loaded in code
##       sky.show_skybox(2, 5.0)     # slot 2, fading over 5 seconds

## The panorama images you can switch between. Slot 0 shows at the start.
@export var skyboxes: Array[Texture2D] = []
## Seconds a change takes to fade, unless the call gives its own.
@export var fade_time := 3.0
## Brightness of the sky (1 = the picture as it is).
@export var brightness := 1.0:
	set(value):
		brightness = value
		apply_look()
## Colour tint on the sky (white = none), e.g. dusk orange or night blue.
@export var tint := Color.WHITE:
	set(value):
		tint = value
		apply_look()
## Change to the next skybox on its own every this many seconds (0 = never).
@export var auto_change_seconds := 0.0

# Mixes picture A and B by `blend`. SKY_COORDS maps them exactly as Godot's
# own PanoramaSkyMaterial does.
const SKY_SHADER_CODE := """
shader_type sky;
uniform sampler2D picture_a : source_color, filter_linear;
uniform sampler2D picture_b : source_color, filter_linear;
uniform float blend : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
void sky() {
	vec3 a = texture(picture_a, SKY_COORDS).rgb;
	vec3 b = texture(picture_b, SKY_COORDS).rgb;
	COLOR = mix(a, b, blend) * tint.rgb * brightness;
}
"""

var sky_material: ShaderMaterial
# The Environment is shared and outlives this node (each battle loads the
# scene again but keeps the resource), so what we change is put back on exit.
var original_sky: Sky
var original_sky_material: Material
var original_background_mode: Environment.BGMode
var current_index := -1
var current_texture: Texture2D
var fade_tween: Tween
var timer: Timer


func _ready() -> void:
	add_to_group("skybox")
	if environment == null:
		push_warning("SkyboxChanger: this WorldEnvironment has no Environment.")
		return
	# The scene's own picture, used if the list is empty.
	var starting_picture: Texture2D = null
	if environment.sky and environment.sky.sky_material is PanoramaSkyMaterial:
		starting_picture = environment.sky.sky_material.panorama
	if not skyboxes.is_empty():
		starting_picture = skyboxes[0]
		current_index = 0
	original_sky = environment.sky
	original_sky_material = environment.sky.sky_material if environment.sky else null
	original_background_mode = environment.background_mode
	# Swap the panorama material for the two-picture shader.
	var shader := Shader.new()
	shader.code = SKY_SHADER_CODE
	sky_material = ShaderMaterial.new()
	sky_material.shader = shader
	if environment.sky == null:
		environment.sky = Sky.new()
		environment.background_mode = Environment.BG_SKY
	environment.sky.sky_material = sky_material
	current_texture = starting_picture
	sky_material.set_shader_parameter("picture_a", starting_picture)
	sky_material.set_shader_parameter("picture_b", starting_picture)
	sky_material.set_shader_parameter("blend", 0.0)
	apply_look()
	if auto_change_seconds > 0.0 and skyboxes.size() > 1:
		timer = Timer.new()
		timer.wait_time = auto_change_seconds
		timer.timeout.connect(func(): next_skybox())
		add_child(timer)
		timer.start()


# Puts the scene's own sky back, so the next battle starts from it again.
func _exit_tree() -> void:
	if environment == null or sky_material == null:
		return
	if original_sky:
		original_sky.sky_material = original_sky_material
	environment.sky = original_sky
	environment.background_mode = original_background_mode


# Sends brightness and tint to the shader (also called by their setters, so
# Inspector tweaks show while the game runs).
func apply_look() -> void:
	if sky_material == null:
		return
	sky_material.set_shader_parameter("brightness", brightness)
	sky_material.set_shader_parameter("tint", tint)


## Fades to slot `index` of the Skyboxes list.
func show_skybox(index: int, fade: float = -1.0) -> void:
	if index < 0 or index >= skyboxes.size():
		push_warning("SkyboxChanger: there is no skybox in slot %d." % index)
		return
	current_index = index
	show_texture(skyboxes[index], fade)


## Fades to the next skybox in the list (back to the first after the last).
func next_skybox(fade: float = -1.0) -> void:
	if skyboxes.is_empty():
		return
	show_skybox((current_index + 1) % skyboxes.size(), fade)


## Fades to a different skybox from the list, picked at random.
func random_skybox(fade: float = -1.0) -> void:
	if skyboxes.size() < 2:
		return
	var choice := current_index
	while choice == current_index:
		choice = randi() % skyboxes.size()
	show_skybox(choice, fade)


## Fades to any panorama image. `fade` is in seconds; leave it out to use
## the Fade Time from the Inspector. Use 0 for an instant change.
func show_texture(texture: Texture2D, fade: float = -1.0) -> void:
	if sky_material == null or texture == null or texture == current_texture:
		return
	if fade < 0.0:
		fade = fade_time
	if fade_tween:
		fade_tween.kill()
	# Mid-fade, jump to whichever picture was closer, then fade from there.
	var blend_now: float = sky_material.get_shader_parameter("blend")
	if blend_now > 0.5:
		sky_material.set_shader_parameter("picture_a", sky_material.get_shader_parameter("picture_b"))
	sky_material.set_shader_parameter("picture_b", texture)
	sky_material.set_shader_parameter("blend", 0.0)
	current_texture = texture
	if fade <= 0.0:
		sky_material.set_shader_parameter("picture_a", texture)
		return
	fade_tween = create_tween()
	fade_tween.tween_method(func(amount: float): sky_material.set_shader_parameter("blend", amount), 0.0, 1.0, fade)
	fade_tween.tween_callback(func():
		sky_material.set_shader_parameter("picture_a", texture)
		sky_material.set_shader_parameter("blend", 0.0))

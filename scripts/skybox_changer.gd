extends WorldEnvironment
## Changes the skybox while the game runs, with a smooth cross-fade.
##
## HOW TO SET IT UP (once)
##   1. Select the WorldEnvironment node in main.tscn.
##   2. Drag this script onto it (or Script > Load in the Inspector).
##   3. In the Inspector, find "Skyboxes" and set its size, then drag your
##      panorama images into the slots. Slot 0 is the one shown at the start.
##      (If you leave the list empty, the sky already in the scene is used.)
##
## HOW TO CHANGE THE SKY
##   Any script can find this node and call one of the functions below, e.g.
##   from a script on another node in the main scene:
##
##       var sky := get_tree().get_first_node_in_group("skybox")
##       sky.show_skybox(1)          # go to slot 1 of the list
##       sky.next_skybox()           # go to the next one (wraps around)
##       sky.random_skybox()         # a different one at random
##       sky.show_texture(my_image)  # any panorama image, loaded in code
##       sky.show_skybox(2, 5.0)     # slot 2, fading over 5 seconds
##
## Panorama images are the usual 2:1 "equirectangular" pictures, the same
## kind you already use now.

## The panorama images you can switch between. Slot 0 shows at the start.
@export var skyboxes: Array[Texture2D] = []
## Seconds a change takes to fade, unless the call gives its own.
@export var fade_time := 3.0
## Brightness of the sky (1 = the picture as it is).
@export var brightness := 1.0
## Colour tint on the sky. White = no tint. A dusk-orange or night-blue tint
## is an easy way to get extra moods out of one image.
@export var tint := Color.WHITE
## Change to the next skybox on its own every this many seconds (0 = never).
@export var auto_change_seconds := 0.0

# The sky shader: shows picture A and picture B, mixed by `blend`.
# SKY_COORDS is how Godot's own panorama sky maps an image onto the sky, so
# the pictures sit exactly as they do with the standard panorama material.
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
var current_index := -1
var current_texture: Texture2D
var fade_tween: Tween
var timer: Timer


func _ready() -> void:
	add_to_group("skybox")
	if environment == null:
		push_warning("SkyboxChanger: this WorldEnvironment has no Environment.")
		return
	# The picture the scene started with, in case the list is empty.
	var starting_picture: Texture2D = null
	if environment.sky and environment.sky.sky_material is PanoramaSkyMaterial:
		starting_picture = environment.sky.sky_material.panorama
	if not skyboxes.is_empty():
		starting_picture = skyboxes[0]
		current_index = 0
	# Swap the standard panorama material for our two-picture one.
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


func _process(_delta: float) -> void:
	# Lets you tweak brightness and tint in the Inspector while the game runs.
	if sky_material:
		apply_look()


func apply_look() -> void:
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
	# If a fade is still running, the sky jumps to whichever picture it was
	# closer to, then fades to the new one from there.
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
	fade_tween.tween_callback(func(): sky_material.set_shader_parameter("picture_a", texture))
	fade_tween.tween_callback(func(): sky_material.set_shader_parameter("blend", 0.0))

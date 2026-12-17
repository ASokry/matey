extends WorldEnvironment
## Changes the skybox while the game runs, with a smooth cross-fade.
##
## HOW TO SET IT UP (once)
##   1. Select the WorldEnvironment node in main.tscn.
##   2. Drag this script onto it (or Script > Load in the Inspector).
##   3. In the Inspector, find "Skyboxes" and press "Add Key/Value Pair" once
##      per sky: type its name (e.g. "sunset") as the key and drag the
##      panorama image into the value. Then type the name of the one to
##      show at the start into "Start Skybox".
##      (If you leave it empty, the sky already in the scene is used.)
##
## HOW TO CHANGE THE SKY
##   Any script can find this node and call one of the functions below, e.g.
##   from a script on another node in the main scene:
##
##       var sky := get_tree().get_first_node_in_group("skybox")
##       sky.show_skybox("sunset")       # go to the sky named "sunset"
##       sky.show_skybox("night", 5.0)   # ... fading over 5 seconds
##       sky.show_skybox(1)              # a number still works: the 2nd one
##       sky.next_skybox()               # the next one (wraps around)
##       sky.random_skybox()             # a different one at random
##       sky.show_texture(my_image)      # any panorama image, loaded in code
##       sky.skybox_names()              # all the names, in order
##       sky.current_name                # the name showing now ("" if none)
##
## Panorama images are the usual 2:1 "equirectangular" pictures, the same
## kind you already use now.

## The panorama images you can switch between, by name: {"sunset": image, ...}.
## Godot saves these in the scene sorted by name (A to Z), whatever order you
## typed them in, so that A to Z order is also what next_skybox() goes through.
@export var skyboxes: Dictionary[String, Texture2D] = {}
## The name of the skybox to show at the start, e.g. "sunset". Leave it empty
## to start with the first one in the list.
@export var start_skybox := ""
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
var current_name := ""  # the name of the skybox showing now ("" = none from the list)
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
		current_name = skyboxes.keys()[0]
		if start_skybox != "":
			if skyboxes.has(start_skybox):
				current_name = start_skybox
			else:
				push_warning("SkyboxChanger: Start Skybox '%s' isn't in the list. The names are: %s" % [start_skybox, ", ".join(skybox_names())])
		starting_picture = skyboxes[current_name]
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


## The names of all the skyboxes, in order.
func skybox_names() -> Array:
	return skyboxes.keys()


## Fades to a skybox from the list. `skybox` is its name ("sunset"), or its
## position in the list (0 = the first) if you'd rather use a number.
func show_skybox(skybox: Variant, fade: float = -1.0) -> void:
	var skybox_name := ""
	if skybox is int:
		var names := skybox_names()
		if skybox < 0 or skybox >= names.size():
			push_warning("SkyboxChanger: there is no skybox number %d." % skybox)
			return
		skybox_name = names[skybox]
	else:
		skybox_name = str(skybox)
	if not skyboxes.has(skybox_name):
		push_warning("SkyboxChanger: there is no skybox named '%s'. The names are: %s" % [skybox_name, ", ".join(skybox_names())])
		return
	current_name = skybox_name
	show_texture(skyboxes[skybox_name], fade)


## Fades to the next skybox in the list (back to the first after the last).
func next_skybox(fade: float = -1.0) -> void:
	if skyboxes.is_empty():
		return
	var names := skybox_names()
	var position := names.find(current_name)  # -1 if none yet: goes to the first
	show_skybox(names[(position + 1) % names.size()], fade)


## Fades to a different skybox from the list, picked at random.
func random_skybox(fade: float = -1.0) -> void:
	if skyboxes.size() < 2:
		return
	var choices := skybox_names()
	choices.erase(current_name)
	show_skybox(choices.pick_random(), fade)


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

extends WorldEnvironment
## Changes the skybox while the game runs, with a smooth cross-fade.
##
## HOW TO SET IT UP
##   On main.tscn's WorldEnvironment. In "Skyboxes", add one entry per sky:
##   its name (e.g. "sunset") as the key, the panorama image as the value.
##   Put the first one to show in "Start Skybox". With no skyboxes, the
##   scene's own sky is used.
##
## HOW TO CHANGE THE SKY (from any script)
##       var sky := get_tree().get_first_node_in_group("skybox")
##       sky.show_skybox("sunset")       # go to the sky named "sunset"
##       sky.show_skybox("night", 5.0)   # ... fading over 5 seconds
##       sky.show_skybox(1)              # by position: the 2nd one
##       sky.next_skybox()               # the next one (wraps around)
##       sky.random_skybox()             # a different one at random
##       sky.show_texture(my_image)      # any panorama image, loaded in code
##       sky.skybox_names()              # all the names, in order
##       sky.current_name                # the name showing now ("" if none)
##
## Images are 2:1 "equirectangular" panoramas.

## The panoramas to switch between, by name: {"sunset": image, ...}. The
## scene saves them A to Z, which is the order next_skybox() goes through.
@export var skyboxes: Dictionary[String, Texture2D] = {}
## The skybox to show at the start, e.g. "sunset". Empty: the first one.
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
## Toon style: how many flat colour steps the sky is made of (smaller = chunkier
## bands, 0 = the smooth picture as it is).
@export_range(0, 32) var toon_levels := 7:
	set(value):
		toon_levels = value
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
uniform float levels = 0.0;  // flat colour bands per channel (0 = smooth, as in the picture)
void sky() {
	vec3 a = texture(picture_a, SKY_COORDS).rgb;
	vec3 b = texture(picture_b, SKY_COORDS).rgb;
	vec3 picture = mix(a, b, blend);
	// Toon style: round the brightness to one of a few flat steps, so the sky
	// is made of hard-edged bands instead of a smooth blend. Only the
	// brightness is rounded, so the colours keep their own hue.
	if (levels > 0.0) {
		float light = dot(picture, vec3(0.299, 0.587, 0.114));
		float flat_light = floor(light * levels + 0.5) / levels;
		picture = clamp(picture * (flat_light / max(light, 0.001)), 0.0, 1.0);
	}
	COLOR = picture * tint.rgb * brightness;
}
"""

var sky_material: ShaderMaterial
var current_name := ""  # the name of the skybox showing now ("" = none from the list)
var current_texture: Texture2D
var fade_tween: Tween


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
		var timer := Timer.new()
		timer.wait_time = auto_change_seconds
		timer.timeout.connect(next_skybox)
		add_child(timer)
		timer.start()


# Sends brightness, tint and toon levels to the shader (also called by their setters, so
# Inspector tweaks show while the game runs).
func apply_look() -> void:
	if sky_material == null:
		return
	sky_material.set_shader_parameter("brightness", brightness)
	sky_material.set_shader_parameter("tint", tint)
	sky_material.set_shader_parameter("levels", float(toon_levels))


## The names of all the skyboxes, in order.
func skybox_names() -> Array:
	return skyboxes.keys()


## Fades to a skybox from the list, by name ("sunset") or position (0 = first).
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


## Fades to any panorama image over `fade` seconds (default Fade Time; 0 =
## instant).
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

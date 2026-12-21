class_name EightBit
extends CanvasLayer
## Makes the whole screen look 16-bit: big pixels (320 across, like the
## Mega Drive and the arcade boards of its day), and colour held to a 16-bit
## console's 512 colours (8 shades each of red, green and blue), with a
## checkered pattern blending between them. The 8-bit NES palette is still
## here as a choice (`nes_palette`). It's purely a shader
## (shaders/eight_bit.gdshader) drawn over the finished picture, timers and
## messages included; the game itself is unchanged. The wind socks and rank
## icons (layer 6) and the debug panel (layer 7) stay sharp on top.
##
## HOW TO USE
##   A CanvasLayer with this script is in the main scene. Turn it on and off
##   with the "16-bit" switch in the debug panel (debug.gd), or the `enabled`
##   tick box on this node in the Inspector. Off by default.

## On = the 16-bit look.
@export var enabled := false:
	set(value):
		enabled = value
		apply_look()
## Widescreen: size of one big pixel in the game's 1920 x 1080 layout
## (6 = 320 x 180 big pixels, 16-bit width). Any window size scales to match.
@export_range(1.0, 16.0, 1.0) var pixel_size := 6.0:
	set(value):
		pixel_size = value
		apply_look()
## The 4:3 arcade screen (screen_shape.gd): size of one big pixel in its
## 1280 x 960 layout (4 = 320 x 240 big pixels, a 16-bit arcade screen;
## 5 = 256 x 192, the 8-bit consoles').
@export_range(1.0, 16.0, 1.0) var arcade_pixel_size := 4.0:
	set(value):
		arcade_pixel_size = value
		apply_look()
## Off = 16-bit colour (the shades per channel below). On = the 8-bit
## NES's 55 colours instead.
@export var nes_palette := false:
	set(value):
		nes_palette = value
		apply_look()
## With nes_palette off: shades per colour channel. 8, 8, 8 = the Mega
## Drive's 512 colours (16-bit); 8, 8, 4 = the 8-bit computers' 256;
## 16, 16, 16 = a smoother 4096 (16-bit arcade boards).
@export_range(2.0, 16.0, 1.0) var red_levels := 8.0:
	set(value):
		red_levels = value
		apply_look()
@export_range(2.0, 16.0, 1.0) var green_levels := 8.0:
	set(value):
		green_levels = value
		apply_look()
@export_range(2.0, 16.0, 1.0) var blue_levels := 8.0:
	set(value):
		blue_levels = value
		apply_look()
## 0 = flat bands of colour, 1 = full checkered blending between them.
@export_range(0.0, 1.0) var dither := 0.7:
	set(value):
		dither = value
		apply_look()

const SHADER := preload("res://shaders/eight_bit.gdshader")

var rect: ColorRect
var material: ShaderMaterial


func _ready() -> void:
	# A separate sea (game_mode.gd) is drawn inside the main scene's picture,
	# so the main scene's overlay already covers it.
	if Sea.is_extra(self):
		queue_free()
		return
	add_to_group("eight_bit")  # the debug panel finds it here
	layer = 5  # over the game's own screen items; under the wind socks, rank icons (6) and debug panel (7)
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # must never take clicks
	material = ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	add_child(rect)
	get_viewport().size_changed.connect(apply_look)
	apply_look()


# Sends the settings to the shader. The big pixels are sized in the game's
# layout (widescreen or 4:3, screen_shape.gd) and scaled to the real window,
# with the grid starting at the game area's corner (past any black bars).
func apply_look() -> void:
	if material == null:  # a setter ran before _ready
		return
	rect.visible = enabled
	var window := get_window()
	var layout := Vector2(window.content_scale_size)
	var real := Vector2(window.size)
	if layout.x <= 0.0 or layout.y <= 0.0 or real.y <= 0.0:
		return
	var scale := minf(real.x / layout.x, real.y / layout.y)  # window pixels per layout pixel
	var arcade := window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP
	var size := (arcade_pixel_size if arcade else pixel_size) * scale
	# Kept to 4:3, the game area is centred with bars round it; widescreen
	# fills the window.
	var origin := ((real - layout * scale) / 2.0).floor() if arcade else Vector2.ZERO
	material.set_shader_parameter("pixel_size", maxf(size, 1.0))
	material.set_shader_parameter("origin", origin)
	material.set_shader_parameter("use_palette", nes_palette)
	material.set_shader_parameter("red_levels", red_levels)
	material.set_shader_parameter("green_levels", green_levels)
	material.set_shader_parameter("blue_levels", blue_levels)
	material.set_shader_parameter("dither", dither)

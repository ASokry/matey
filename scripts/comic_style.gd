class_name ComicStyle
extends CanvasLayer
## Gives the picture a comic-book look: pure marker colours and ink outlines.
##
## WHAT IT CHANGES
##   Darker areas can get printed-style dots (bigger the darker it is; off
##   by default).
##   The edges of ships, rocks, islands and foam get a thin ink outline.
##   Colours are at full strength and in a few flat shades, like felt-tip
##   markers.
##   It is drawn over the finished picture, under the buttons, icons and
##   other screen items, so the game itself (and split screen) is unchanged.
##
## HOW TO USE
##   Add a CanvasLayer with this script to the main scene (it is already
##   there). Turn it on and off with the "Comic style" switch in the debug
##   panel (debug.gd), or the `enabled` tick box on this node in the Inspector.
##
##   The look itself is in shaders/comic_halftone.gdshader.

# --- Look (change these to taste) --------------------------------------------
@export_group("Comic style")
## Off = the game's normal look.
@export var enabled := true:
	set(value):
		enabled = value
		apply_look()

## On = the first comic look (ORIGINAL_LOOK below): dots in the shadows,
## the game's own colours, smooth shading, whatever the Dots and Marker
## colours settings say. Off = those settings.
@export var original_look := false:
	set(value):
		original_look = value
		apply_look()

@export_group("Dots")
## Dots in the shadows on/off.
@export var dots := false:
	set(value):
		dots = value
		apply_look()
## Space between dots, in pixels on a 1080-pixel-tall screen (other sizes
## scale to match, so the look stays the same).
@export_range(3.0, 20.0) var dot_size := 7.0:
	set(value):
		dot_size = value
		apply_look()
## Dots start in anything darker than this (0 = black, 1 = white).
## Higher = more of the picture gets dots.
@export_range(0.0, 1.0) var shadow_below := 0.55:
	set(value):
		shadow_below = value
		apply_look()
## How much darker a dot is than the colour under it (0 = no dots to see,
## 1 = black dots).
@export_range(0.0, 1.0) var dot_darkness := 0.18:
	set(value):
		dot_darkness = value
		apply_look()

@export_group("Marker colours")
## How strong the colours are: 1 = the game's own, higher = more vivid.
@export_range(0.0, 3.0) var saturation := 1.45:
	set(value):
		saturation = value
		apply_look()
## Shades of brightness, for flat marker-like colour (0 = smooth).
## Fewer = flatter and bolder.
@export_range(0.0, 16.0, 1.0) var color_steps := 7.0:
	set(value):
		color_steps = value
		apply_look()
## Every coloured area at its full-strength hue: 0 = off, 1 = 100%. Whites
## and greys (foam, clouds) stay as they are.
@export_range(0.0, 1.0) var pure_colors := 1.0:
	set(value):
		pure_colors = value
		apply_look()

@export_group("Outlines")
## Ink outlines on/off.
@export var outlines := true:
	set(value):
		outlines = value
		apply_look()
## Outline thickness, in pixels on a 1080-pixel-tall screen.
@export_range(0.5, 4.0) var outline_width := 1.5:
	set(value):
		outline_width = value
		apply_look()
## Higher = only strong edges get a line (fewer lines on the water's foam).
@export_range(0.05, 1.0) var outline_strength := 0.35:
	set(value):
		outline_strength = value
		apply_look()
## The colour of the outlines.
@export var ink := Color(0.10, 0.07, 0.16):
	set(value):
		ink = value
		apply_look()

# --- How it works (no need to change) ----------------------------------------
const SHADER := preload("res://shaders/comic_halftone.gdshader")
# The first comic look's settings (original_look): darker dots, the game's
# own colours, smooth shading.
const ORIGINAL_LOOK := {"dots": true, "dot_darkness": 0.32, "saturation": 1.0,
	"color_steps": 0.0, "pure_colors": 0.0}
# The screen height the sizes above are written for.
const DESIGN_HEIGHT := 1080.0

var rect: ColorRect
var material: ShaderMaterial


func _ready() -> void:
	# A separate sea (game_mode.gd) is drawn inside the main scene's picture,
	# so the main scene's overlay already covers it.
	if Sea.is_extra(self):
		queue_free()
		return
	add_to_group("comic_style")  # the debug panel finds it here
	layer = 0  # over the 3D view (split screen sits at -1), under the game's own screen items
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # must never take clicks
	material = ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	add_child(rect)
	get_viewport().size_changed.connect(apply_look)
	apply_look()


# Sends the settings to the shader, scaled to the window's size.
func apply_look() -> void:
	if material == null:  # a setter ran before _ready
		return
	rect.visible = enabled
	var ratio := get_viewport().get_visible_rect().size.y / DESIGN_HEIGHT
	material.set_shader_parameter("dots_on", ORIGINAL_LOOK.dots if original_look else dots)
	material.set_shader_parameter("outlines_on", outlines)
	material.set_shader_parameter("dot_size", dot_size * ratio)
	material.set_shader_parameter("shadow_below", shadow_below)
	material.set_shader_parameter("dot_darkness", ORIGINAL_LOOK.dot_darkness if original_look else dot_darkness)
	material.set_shader_parameter("saturation", ORIGINAL_LOOK.saturation if original_look else saturation)
	material.set_shader_parameter("color_steps", ORIGINAL_LOOK.color_steps if original_look else color_steps)
	material.set_shader_parameter("pure_colors", ORIGINAL_LOOK.pure_colors if original_look else pure_colors)
	material.set_shader_parameter("outline_width", outline_width * ratio)
	material.set_shader_parameter("outline_strength", outline_strength)
	material.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))


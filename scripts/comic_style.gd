class_name ComicStyle
extends CanvasLayer
## Gives the picture a comic-book look: dots in the shadows and ink outlines.
##
## WHAT IT CHANGES
##   Darker areas get printed-style dots (bigger the darker it is).
##   The edges of ships, rocks, islands and foam get a thin ink outline.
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

@export_group("Dots")
## Dots in the shadows on/off.
@export var dots := true:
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
	material.set_shader_parameter("dots_on", dots)
	material.set_shader_parameter("outlines_on", outlines)
	material.set_shader_parameter("dot_size", dot_size * ratio)
	material.set_shader_parameter("shadow_below", shadow_below)
	material.set_shader_parameter("outline_width", outline_width * ratio)
	material.set_shader_parameter("outline_strength", outline_strength)
	material.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))


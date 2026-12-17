extends Node
## The wind over the whole sea, shared by every ship.
##
## WHAT IT DOES
##   * Holds the wind's direction and strength. Both drift slowly over time,
##     so the wind shifts and gusts a little instead of staying fixed.
##   * Draws a wind arrow at the top of the screen, turned to match the
##     camera, so players can always see where the wind is blowing. It sits
##     just left of the kraken timer (kraken.gd), or in the middle if the
##     kraken is off; it's hidden while the wind is off.
##
## HOW SHIPS USE IT
##   Ships find this node through the "wind" group (see boat.gd), then call:
##     wind.blowing_toward()  -> a flat Vector3 pointing the way the wind
##                               blows, its length = the current strength
##   With no Wind node in the scene, or with `enabled` switched off (the
##   debug panel does this), ships sail as if there were no wind at all.
##
## DIRECTIONS
##   direction_degrees is the compass direction the wind blows TOWARD,
##   measured on the water: 0 = toward -Z (straight "up" the screen at the
##   start), 90 = toward +X (right), 180 = toward +Z, 270 = toward -X.


@export_group("Wind")
## Switch the wind off and ships sail at full speed in every direction,
## with no sideways drift. The debug panel (debug.gd) flips this.
## Starts off.
## While it's on, the wind's ambient sound plays (audio/ambience/wind.*).
@export var enabled := false:
	set(on):
		enabled = on
		update_sound()
## Which way the wind blows toward at the start (see DIRECTIONS above).
@export_range(0.0, 360.0) var direction_degrees := 90.0
## How strong the wind is on average. 1.0 = normal sailing speed.
@export_range(0.0, 2.0) var strength := 1.0

@export_group("Shifting")
## How far the wind can swing either side of its starting direction, in degrees.
@export_range(0.0, 180.0) var max_swing_degrees := 40.0
## How quickly the direction wanders. Smaller = slower, calmer changes.
@export var swing_speed := 0.02
## Gusts: how much the strength rises and falls, as a fraction (0.25 = ±25%).
@export_range(0.0, 1.0) var gustiness := 0.25
## How quickly gusts come and go.
@export var gust_speed := 0.15

@export_group("Arrow")
## Show the wind arrow at the top of the screen.
@export var show_arrow := true
@export_group("")

# The wind's sound: a file name in audio/ambience/, and how loud it is
# (0 = normal, -10 = quieter).
const WIND_SOUND := "wind"
const WIND_SOUND_DB := 0.0

# Smooth random values over time ("noise"), one for the direction and one for
# gusts. Noise is like a random number that changes gently instead of jumping.
var direction_noise := FastNoiseLite.new()
var gust_noise := FastNoiseLite.new()
var time := 0.0

# The wind right now, updated every frame from the settings and the noise.
var current_degrees := 0.0
var current_strength := 0.0


func _ready() -> void:
	add_to_group("wind")
	update_sound()  # a restart brings a new Wind node: match the sound to it
	direction_noise.seed = randi()
	gust_noise.seed = randi()
	update_wind(0.0)
	if show_arrow:
		var layer := CanvasLayer.new()  # draws on top of the 3D view
		layer.add_child(WindArrow.new(self))
		add_child(layer)


func _process(delta: float) -> void:
	update_wind(delta)


# Plays the wind's ambient loop while the wind is on, and fades it out when
# it's off. The file goes in audio/ambience/wind.ogg (or .mp3/.wav).
func update_sound() -> void:
	if enabled:
		Audio.play_ambience(WIND_SOUND, WIND_SOUND_DB)
	else:
		Audio.stop_ambience(WIND_SOUND)


# Moves the wind along: swings the direction and varies the strength.
func update_wind(delta: float) -> void:
	time += delta
	# get_noise_1d gives a smooth value between -1 and 1.
	current_degrees = direction_degrees + direction_noise.get_noise_1d(time * swing_speed * 100.0) * max_swing_degrees
	current_strength = strength * (1.0 + gust_noise.get_noise_1d(time * gust_speed * 100.0) * gustiness)


# The way the wind blows, flat on the water. Its length is the strength.
func blowing_toward() -> Vector3:
	var radians := deg_to_rad(current_degrees)
	# 0 degrees = toward -Z, turning clockwise seen from above (toward +X at 90).
	return Vector3(sin(radians), 0.0, -cos(radians)) * current_strength


# ---------------------------------------------------------------------------
# The wind arrow: a small panel at the top centre of the screen, beside the
# kraken timer.
# ---------------------------------------------------------------------------
class WindArrow extends Control:
	var wind: Node
	const RADIUS := 34.0  # size of the circle the arrow sits in, in pixels
	# Centre to centre, the wind arrow and the kraken timer are this far
	# apart (kraken.gd uses the same number).
	const SPACING := 120.0

	func _init(owner_wind: Node) -> void:
		wind = owner_wind
		# Stretch across the top of the screen; drawing is centred in _draw.
		set_anchors_preset(Control.PRESET_TOP_WIDE)
		custom_minimum_size = Vector2(0, RADIUS * 2.0 + 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks pass through

	func _process(_delta: float) -> void:
		queue_redraw()  # redraw every frame: the wind and camera keep moving

	func _draw() -> void:
		if not wind.enabled:
			return  # wind switched off: nothing to show
		# Top centre; shifted left to make room when the kraken timer shows.
		var center := Vector2(size.x / 2.0, RADIUS + 12.0)
		var kraken := get_tree().get_first_node_in_group("kraken")
		if kraken and kraken.enabled:
			center.x -= SPACING / 2.0
		draw_circle(center, RADIUS, Color(0, 0, 0, 0.35))
		draw_arc(center, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 2.0)
		var font := get_theme_default_font()

		# Turn the wind into a direction on screen. The camera may be turned
		# any way, so measure the wind against the camera's own right and
		# forward directions, flattened onto the water.
		var camera := get_viewport().get_camera_3d()
		var blow: Vector3 = wind.blowing_toward()
		var on_screen := Vector2.UP
		if camera and blow.length() > 0.001:
			var right := camera.global_basis.x
			var forward := -camera.global_basis.z
			right.y = 0.0
			forward.y = 0.0
			var flat := blow.normalized()
			# Screen y grows downward, so "forward" (away from the camera) is up.
			on_screen = Vector2(flat.dot(right.normalized()), -flat.dot(forward.normalized())).normalized()

		# The arrow: a line through the circle with a head where the wind goes.
		var tip := center + on_screen * (RADIUS - 6.0)
		var tail := center - on_screen * (RADIUS - 6.0)
		var side := on_screen.orthogonal() * 8.0
		draw_line(tail, tip, Color.WHITE, 3.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - on_screen * 14.0 + side, tip - on_screen * 14.0 - side]), Color.WHITE)

		draw_caption(font, center, "WIND %d%%" % roundi(wind.current_strength * 100.0))

	# The small label under the circle.
	func draw_caption(font: Font, center: Vector2, label: String) -> void:
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, center + Vector2(-text_size.x / 2.0, RADIUS + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

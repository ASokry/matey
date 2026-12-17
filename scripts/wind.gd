extends Node
## The wind over the whole sea, shared by every ship. Its direction and
## strength drift slowly (shifts and gusts), and an arrow at the top of the
## screen shows where it blows, turned to match the camera.
##
## HOW TO USE
##   Add a Node with this script to the main scene. Ships find it through the
##   "wind" group (boat.gd) and call blowing_toward(). With no Wind node, or
##   `enabled` off (the debug panel's "Wind"), ships ignore wind entirely.
##
## DIRECTIONS
##   direction_degrees is the way the wind blows TOWARD, on the water:
##   0 = -Z (up the screen at the start), 90 = +X, 180 = +Z, 270 = -X.

@export_group("Wind")
## Off = ships sail at full speed every way, with no drift. The debug panel flips this.
@export var enabled := false
## Which way the wind blows toward (see DIRECTIONS above).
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

# Smooth random values over time: one swings the direction, one makes gusts.
var direction_noise := FastNoiseLite.new()
var gust_noise := FastNoiseLite.new()
var time := 0.0

# The wind right now (settings plus noise), updated every frame.
var current_degrees := 0.0
var current_strength := 0.0


func _ready() -> void:
	add_to_group("wind")
	direction_noise.seed = randi()
	gust_noise.seed = randi()
	update_wind(0.0)
	if show_arrow:
		var layer := CanvasLayer.new()  # draws on top of the 3D view
		layer.add_child(WindArrow.new(self))
		add_child(layer)


func _process(delta: float) -> void:
	update_wind(delta)


# Moves the wind along: swings the direction and varies the strength.
func update_wind(delta: float) -> void:
	time += delta
	# get_noise_1d gives a smooth value from -1 to 1.
	current_degrees = direction_degrees + direction_noise.get_noise_1d(time * swing_speed * 100.0) * max_swing_degrees
	current_strength = strength * (1.0 + gust_noise.get_noise_1d(time * gust_speed * 100.0) * gustiness)


# The way the wind blows, flat on the water. Its length is the strength.
func blowing_toward() -> Vector3:
	var radians := deg_to_rad(current_degrees)
	# 0 degrees = toward -Z, turning clockwise seen from above (toward +X at 90).
	return Vector3(sin(radians), 0.0, -cos(radians)) * current_strength


# ---------------------------------------------------------------------------
# The wind arrow: top centre of the screen, just left of the kraken timer
# (kraken.gd) when that shows. Hidden while the wind is off.
# ---------------------------------------------------------------------------
class WindArrow extends Control:
	var wind: Node
	const RADIUS := 34.0  # the arrow's circle, in pixels
	# Centre-to-centre gap to the kraken timer (kraken.gd uses the same).
	const SPACING := 120.0

	func _init(owner_wind: Node) -> void:
		wind = owner_wind
		# Stretch across the top of the screen; drawing is centred in _draw.
		set_anchors_preset(Control.PRESET_TOP_WIDE)
		custom_minimum_size = Vector2(0, RADIUS * 2.0 + 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks pass through

	func _process(_delta: float) -> void:
		queue_redraw()  # the wind and camera keep moving

	func _draw() -> void:
		if not wind.enabled:
			return
		# Top centre; shifted left to make room when the kraken timer shows.
		var center := Vector2(size.x / 2.0, RADIUS + 12.0)
		var kraken := get_tree().get_first_node_in_group("kraken")
		if kraken and kraken.enabled:
			center.x -= SPACING / 2.0
		draw_circle(center, RADIUS, Color(0, 0, 0, 0.35))
		draw_arc(center, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 2.0)
		var font := get_theme_default_font()

		# Measure the wind against the camera's right and forward, flattened
		# onto the water, so the arrow matches the view.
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

		# A line through the circle, with the head where the wind goes.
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

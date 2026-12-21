extends Node
## The wind over the whole sea, shared by every ship. Its direction and
## strength drift slowly (shifts and gusts), and each player's wind sock at
## the top of the screen shows where it blows, turned to match the camera
## (one sock while nobody is playing).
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
## Off = full speed every way and no drift. Starts on; the debug panel
## flips it. While on, the wind's ambient sound plays.
@export var enabled := true:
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

@export_group("Wind socks")
## Show each player's wind sock at the top of the screen.
@export var show_socks := true
@export_group("")

# The wind's sound (audio/ambience/) and its volume in dB (0 = normal).
const WIND_SOUND := "wind"
const WIND_SOUND_DB := -3.0

# Smoothly changing random values: one swings the direction, one makes gusts.
var direction_noise := FastNoiseLite.new()
var gust_noise := FastNoiseLite.new()
var time := 0.0

# The wind right now (settings plus noise), updated every frame.
var current_degrees := 0.0
var current_strength := 0.0
# The screen layer the socks are drawn on: over the 16-bit look
# (eight_bit.gd, 5), so they stay sharp; under the debug panel (7).
const SOCK_LAYER := 6
# The CanvasLayer the socks are drawn on (split screen hides it).
var sock_layer: CanvasLayer = null


func _ready() -> void:
	add_to_group("wind")
	add_to_group(GameMode.PLAYERS_CHANGED)  # a sock for each player who joins
	update_sound()  # a new battle brings a new Wind node: match the sound to it
	direction_noise.seed = randi()
	gust_noise.seed = randi()
	update_wind(0.0)
	if show_socks:
		sock_layer = CanvasLayer.new()  # draws on top of the 3D view
		sock_layer.layer = SOCK_LAYER
		add_child(sock_layer)
		_on_players_changed()


# A sock for each person playing (just one, Player 1's place, for nobody).
func _on_players_changed() -> void:
	if sock_layer == null:
		return
	for sock in sock_layer.get_children():
		sock.queue_free()
	var players := [1, 2].filter(func(player): return GameMode.is_person(player))
	if players.is_empty():
		players = [1]
	for player in players:
		sock_layer.add_child(WindSock.new(self, player))


func _process(delta: float) -> void:
	update_wind(delta)


# Plays the wind's ambient loop while the wind is on; fades it out when off.
func update_sound() -> void:
	if enabled:
		Audio.play_ambience(WIND_SOUND, WIND_SOUND_DB)
	else:
		Audio.stop_ambience(WIND_SOUND)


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
# A player's wind sock, at the top of the screen. It streams from its hoop
# the way the wind blows (turned to match the camera), longer and livelier
# in a strong wind. Hidden while the wind is off.
#
# Where it goes, in a view shared by everyone: one player's sock sits at the
# top centre, or just left of the kraken timer (kraken.gd) when that shows.
# Two players' socks sit either side of the centre, with the timer between.
# In split screen each half has just its own player's sock.
# ---------------------------------------------------------------------------
class WindSock extends Control:
	var wind: Node
	var player: int
	var in_split_half: bool
	var shown := false  # drawn last frame (so switching off clears it once)
	## The view whose camera the sock turns with; null = the one it's drawn
	## in. Split screen draws each half's sock over that half (so the 16-bit
	## look leaves it sharp) and sets this to the half's view.
	var camera_view: Viewport = null

	const RADIUS := 34.0  # the dark disc behind the sock, in pixels
	# Centre-to-centre gap to the kraken timer (kraken.gd uses the same).
	const SPACING := 120.0
	const CENTER_Y := 46.0  # same height as the kraken timer
	const STRIPES := 5  # alternating orange and white, hoop to tail
	const ORANGE := Color(1.0, 0.45, 0.1)
	const HOOP_WIDTH := 18.0  # the sock's width at the hoop, in pixels
	const TAIL_WIDTH := 7.0  # and at the tail
	const FLUTTER_SPEED := 9.0

	func _init(owner_wind: Node, owner_player: int, split_half := false) -> void:
		wind = owner_wind
		player = owner_player
		in_split_half = split_half
		set_anchors_preset(Control.PRESET_FULL_RECT)  # drawing is placed in _draw
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks pass through

	## Where `player`'s sock is centred across a view `view_width` wide.
	## ranks.gd uses this too, to put each rank icon beside its sock.
	## `kraken` is the kraken of the sea this view shows (its timer sits
	## beside the sock while it's on).
	static func center_x(kraken: Node, view_width: float, for_player: int, split_half: bool) -> float:
		var middle := view_width / 2.0
		var kraken_up: bool = kraken != null and kraken.enabled
		if split_half or GameMode.player_count() < 2:
			# One sock in this view: centre, or left of the timer.
			return middle - (SPACING / 2.0 if kraken_up else 0.0)
		# Two socks: either side of the centre (or of the timer).
		var offset := SPACING if kraken_up else SPACING / 2.0
		return middle - offset if for_player == 1 else middle + offset

	func _process(_delta: float) -> void:
		if not is_instance_valid(wind):
			return  # its sea has closed; split_screen.gd swaps it for another
		if wind.enabled or shown:
			queue_redraw()  # the wind and camera keep moving

	func _draw() -> void:
		shown = wind.enabled
		if not shown:
			return
		var center := Vector2(center_x(Sea.first(self, "kraken"), size.x, player, in_split_half), CENTER_Y)
		draw_circle(center, RADIUS, Color(0, 0, 0, 0.35))
		draw_arc(center, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 2.0)

		var blow := screen_direction()
		# 0 = calm, 1 = full wind; gusts past full strength count as full.
		var force := clampf(wind.current_strength, 0.0, 1.0)
		# The hoop sits upwind of the centre; the sock streams downwind.
		var hoop := center - blow * (RADIUS - 10.0)
		var length := lerpf(0.4, 1.0, force) * (RADIUS - 6.0) * 2.0 - 4.0
		var across := blow.orthogonal()
		var seconds := Time.get_ticks_msec() / 1000.0

		# Cross-sections from hoop to tail, each nudged sideways by the
		# flutter, more toward the tail; the stripes fill between them.
		var lefts: Array[Vector2] = []
		var rights: Array[Vector2] = []
		for i in STRIPES + 1:
			var along := float(i) / STRIPES
			var flutter := sin(seconds * FLUTTER_SPEED * (0.5 + force) - along * 4.0) * along * 3.0 * force
			var middle := hoop + blow * length * along + across * flutter
			var half_width := lerpf(HOOP_WIDTH, TAIL_WIDTH, along) / 2.0
			lefts.append(middle + across * half_width)
			rights.append(middle - across * half_width)
		for i in STRIPES:
			var stripe := PackedVector2Array([lefts[i], lefts[i + 1], rights[i + 1], rights[i]])
			draw_colored_polygon(stripe, ORANGE if i % 2 == 0 else Color.WHITE)

		# The hoop, and the pole it hangs from (seen from above, a dot).
		draw_line(lefts[0], rights[0], Color(0.2, 0.2, 0.2), 3.0)
		draw_circle(hoop, 3.5, Color(0.2, 0.2, 0.2))

		var font := get_theme_default_font()
		var label := "WIND %d%%" % roundi(wind.current_strength * 100.0)
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		draw_string(font, center + Vector2(-text_size.x / 2.0, RADIUS + 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

	# The way the wind blows, as a screen direction: measured against the
	# camera's right and forward, flattened onto the water, so it matches
	# the view. Straight up if there's no camera or no wind.
	func screen_direction() -> Vector2:
		var view := camera_view if is_instance_valid(camera_view) else get_viewport()
		var camera := view.get_camera_3d()
		var blow: Vector3 = wind.blowing_toward()
		if camera == null or blow.length() < 0.001:
			return Vector2.UP
		var right := camera.global_basis.x
		var forward := -camera.global_basis.z
		right.y = 0.0
		forward.y = 0.0
		var flat := blow.normalized()
		# Screen y grows downward, so "forward" (away from the camera) is up.
		return Vector2(flat.dot(right.normalized()), -flat.dot(forward.normalized())).normalized()

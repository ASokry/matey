extends Node3D
## The kraken: every so often one of its tentacles comes up near the ships.
##
## THE CYCLE
##   1. Countdown: `first_wait` seconds (60) at the start of the game. A
##      green pie at the top of the screen, beside the wind arrow, shows the
##      time left: it starts as a full circle and the slice shrinks away to
##      nothing.
##   2. At zero a tentacle (tentacle.tscn / tentacle.gd) pokes up out of the
##      water near the ships and feels around. While it's up, the circle
##      turns red and shows the tentacle's hit points instead.
##   3. When the tentacle is gone (it gave up, struck its blow, sank a ship,
##      or was beaten by cannon fire and ramming), the countdown starts
##      again from `next_wait` seconds (120). How it fights is in
##      tentacle.gd.
##   Restart starts the whole cycle over.
##
## SWITCHING IT OFF
##   With `enabled` off (the debug panel's Kraken switch does this), the
##   countdown pauses where it is, a tentacle that's up sinks straight back
##   under, and the timer is hidden. Switch it back on and the countdown
##   carries on from where it paused.
##   Beating a tentacle switches the kraken off by itself (the debug panel's
##   Kraken switch flips off too). Switch it back on for another round: the
##   countdown starts from `next_wait`.
##
## KRAKEN SLAYER
##   With `slayer_sails` on (the debug panel's "Kraken slayer" switch), the
##   ship that deals a tentacle its last blow (a shot or a ram) gets red
##   sails (see tentacle.gd and turn_red() in boat.gd). Switching it off
##   puts every ship's sails back to their own colours. Starts off.
##
## WHERE THE TENTACLE APPEARS
##   In open water near the middle of the ships, so it's on screen:
##   between `min_distance` and `max_distance` from that middle, and never
##   closer than `min_distance_from_ships` to any ship. "Open water" means
##   deep sea with room all round (sea.gd), so it never comes up on the
##   island or hugging a rock.
##
## HOW TO USE
##   Add a Node3D to the main scene, put this script on it, and set "Water"
##   to the WaterVolume node.

## The WaterVolume node: for the tentacle's splashes.
@export var water: Area3D
## What comes up.
@export var tentacle_scene: PackedScene = preload("res://scenes/tentacle.tscn")
## Seconds before the first tentacle appears.
@export var first_wait := 60.0
## Seconds between one tentacle going and the next one appearing.
@export var next_wait := 120.0
## Off = no kraken: the countdown pauses and no tentacles come up.
## Starts off; the debug panel switches it on.
@export var enabled := false:
	set(on):
		enabled = on
		# Switched off while a tentacle is up: send it back under.
		if not on and tentacle != null and tentacle.state != "leaving":
			tentacle.sink_back()
## On = the ship that finishes off a tentacle gets red sails. Off = no
## reward, and any red sails go back to their own colours.
## Starts off; the debug panel switches it.
@export var slayer_sails := false:
	set(on):
		slayer_sails = on
		if not on and is_inside_tree():
			for ship in get_tree().get_nodes_in_group("ships"):
				ship.turn_back()

@export_group("Where it appears")
## Distance from the middle of the ships: at least this ...
@export var min_distance := 5.0
## ... and at most this.
@export var max_distance := 9.0
## Never closer than this to any ship.
@export var min_distance_from_ships := 4.0
@export_group("")

# Open water all round the spot, this far out (see Sea.has_room).
const CLEARANCE := 2.0
# Random spots to try before giving up on this time.
const TRIES := 100

# Seconds left on the countdown, and what it counted down from (for the pie).
var time_left := 0.0
var countdown_length := 0.0
# The tentacle that's up right now, or null while counting down.
var tentacle: Node3D = null


func _ready() -> void:
	add_to_group("kraken")  # so the debug panel can find it
	start_countdown(first_wait)
	var layer := CanvasLayer.new()  # draws the timer on top of the 3D view
	layer.add_child(KrakenTimer.new(self))
	add_child(layer)


func _process(delta: float) -> void:
	if not enabled:
		return  # switched off: the countdown pauses
	if tentacle != null:
		return  # one is up: the countdown waits
	time_left -= delta
	if time_left <= 0.0:
		send_tentacle()


# Sets the countdown (and the pie) to `seconds`.
func start_countdown(seconds: float) -> void:
	countdown_length = seconds
	time_left = seconds


# The countdown reached zero: bring a tentacle up near the ships.
func send_tentacle() -> void:
	var spot = find_spot()
	if spot == null:
		start_countdown(5.0)  # nowhere free right now: try again shortly
		return
	tentacle = tentacle_scene.instantiate()
	tentacle.water = water
	tentacle.slayer_sails = slayer_sails
	tentacle.position = spot
	tentacle.rotation.y = randf() * TAU
	get_parent().add_child(tentacle)
	tentacle.gone.connect(_on_tentacle_gone)
	Audio.play_sfx("kraken")


# The tentacle is finished (gave up, struck its blow, sank a ship or was
# beaten): start the next, longer countdown. If it was beaten, the kraken
# has been defeated: switch it off.
func _on_tentacle_gone() -> void:
	var beaten: bool = tentacle.hp <= 0
	tentacle = null
	start_countdown(next_wait)
	if beaten:
		enabled = false


# A random spot of open water near the ships (so it's on screen), or null.
func find_spot():
	var ships := get_tree().get_nodes_in_group("ships")
	if ships.is_empty():
		return null
	var middle := Vector3.ZERO
	for ship: Node3D in ships:
		middle += ship.global_position
	middle /= ships.size()
	for attempt in TRIES:
		var angle := randf() * TAU
		var distance := randf_range(min_distance, max_distance)
		var spot := Vector3(middle.x + sin(angle) * distance, 0.0, middle.z + cos(angle) * distance)
		if Sea.has_room(self, spot, CLEARANCE) and Sea.is_away_from_ships(self, spot, min_distance_from_ships):
			return spot
	return null


# ---------------------------------------------------------------------------
# The timer at the top centre, just right of the wind arrow (or in the
# middle if the wind is off).
#   Counting down: a green slice that starts as a full circle and shrinks
#                  clockwise to nothing, with the seconds left underneath.
#   Tentacle up:   a red slice showing its hit points, "KRAKEN!" underneath.
# ---------------------------------------------------------------------------
class KrakenTimer extends Control:
	var kraken: Node
	const RADIUS := 30.0
	# Lined up with the wind arrow (wind.gd): same height, its circle's
	# centre this far down, and the two this far apart centre to centre.
	const CENTER_Y := 46.0
	const CAPTION_Y := 52.0  # caption baseline below the centre
	const SPACING := 120.0
	const GREEN := Color(0.3, 0.85, 0.35)
	const RED := Color(0.9, 0.2, 0.2)
	const POINTS := 64  # smoothness of the circle
	const FONT_SIZE := 14

	func _init(owner_kraken: Node) -> void:
		kraken = owner_kraken
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks pass through

	func _process(_delta: float) -> void:
		queue_redraw()  # redraw every frame: the countdown keeps moving

	func _draw() -> void:
		if not kraken.enabled:
			return  # kraken switched off: nothing to show
		# Top centre; shifted right to make room when the wind arrow shows.
		var center := Vector2(size.x / 2.0, CENTER_Y)
		var wind := get_tree().get_first_node_in_group("wind")  # wind.gd
		if wind and wind.enabled and wind.show_arrow:
			center.x += SPACING / 2.0
		draw_circle(center, RADIUS, Color(0, 0, 0, 0.35))  # the empty circle

		var fraction: float
		var color: Color
		var caption: String
		if kraken.tentacle != null:
			fraction = float(kraken.tentacle.hp) / kraken.tentacle.max_hp
			color = RED
			caption = "KRAKEN! %d/%d" % [kraken.tentacle.hp, kraken.tentacle.max_hp]
		else:
			fraction = clampf(kraken.time_left / kraken.countdown_length, 0.0, 1.0)
			color = GREEN
			var seconds := ceili(kraken.time_left)
			caption = "KRAKEN %d:%02d" % [floori(seconds / 60.0), seconds % 60]

		draw_pie(center, fraction, color)
		draw_arc(center, RADIUS, 0.0, TAU, POINTS, Color(1, 1, 1, 0.6), 2.0)

		var font := get_theme_default_font()
		# The caption, centred under the circle.
		var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		draw_string(font, Vector2(center.x - text_size.x / 2.0, center.y + CAPTION_Y), caption,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)

	# A pie slice covering `fraction` of the circle, starting at 12 o'clock.
	# As the fraction shrinks, the slice gets thinner, clockwise.
	func draw_pie(center: Vector2, fraction: float, color: Color) -> void:
		if fraction <= 0.0:
			return
		if fraction >= 1.0:
			draw_circle(center, RADIUS, color)
			return
		var start := -PI / 2.0  # 12 o'clock
		var steps := maxi(2, ceili(POINTS * fraction))
		var points := PackedVector2Array([center])
		for i in steps + 1:
			var angle := start + TAU * fraction * i / steps
			points.append(center + Vector2(cos(angle), sin(angle)) * RADIUS)
		draw_colored_polygon(points, color)

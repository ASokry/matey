extends Node3D
## The kraken: every so often one of its tentacles (tentacle.gd) comes up
## near the ships.
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". It starts off;
##   the debug panel's Kraken switch turns it on.
##
## THE CYCLE
##   A countdown ("First Wait", then "Next Wait"; a green pie at the top of
##   the screen), then a tentacle rises in open water near the ships (the pie
##   turns red and shows its hit points). When it's gone the countdown
##   restarts. Switched off, the countdown pauses and any tentacle sinks back.
##
## WAVES
##   A story can summon several tentacles at once (summon(), "summon
##   tentacles 3"). The tentacles up together are a wave; the timer shows
##   their hit points added up. Each ship that beats a tentacle gets red
##   sails (boat.gd's turn_red()). Beating the last of a wave, with none of
##   it escaping, beats the kraken: an instant promotion (ranks.gd) and the
##   kraken switches off. Beating any other tentacle is worth a sinking's
##   points. A lone tentacle is a wave of one.

## The WaterVolume node, for the tentacle's splashes.
@export var water: Area3D
## What comes up.
@export var tentacle_scene: PackedScene = preload("res://scenes/tentacle.tscn")
## Seconds before the first tentacle appears.
@export var first_wait := 60.0
## Seconds between one tentacle going and the next one appearing.
@export var next_wait := 120.0
## Off pauses the countdown and sends any tentacle back under.
@export var enabled := false:
	set(on):
		enabled = on
		if not on:
			for tentacle in tentacles:
				if tentacle.state != "leaving":
					tentacle.sink_back()

@export_group("Where it appears")
## Minimum distance from the middle of the ships.
@export var min_distance := 5.0
## Maximum distance from the middle of the ships (keeps it on screen).
@export var max_distance := 9.0
## Never closer than this to any ship.
@export var min_distance_from_ships := 4.0
@export_group("")

# Open water needed around a spot (see Sea.has_room), and spots to try.
const CLEARANCE := 2.0
const TRIES := 100
# Tentacles of one wave come up at least this far apart; when the ring
# round the ships is full, further out by WIDEN each time, up to WIDEN_TIMES.
const TENTACLE_GAP := 3.0
const WIDEN := 3.0
const WIDEN_TIMES := 4

# Seconds left, and what the countdown started from (for the pie).
var time_left := 0.0
var countdown_length := 0.0
# The tentacles up right now (the wave), empty while counting down.
var tentacles: Array[Node3D] = []
# True once a tentacle of this wave has gone back under unbeaten.
var wave_escaped := false


func _ready() -> void:
	add_to_group("kraken")  # how the debug panel finds it
	start_countdown(first_wait)
	var layer := CanvasLayer.new()  # draws the timer over the 3D view
	layer.add_child(KrakenTimer.new(self))
	add_child(layer)


func _process(delta: float) -> void:
	if not enabled or not tentacles.is_empty():
		return  # paused while off or while tentacles are up
	time_left -= delta
	if time_left <= 0.0:
		summon(1)
		if tentacles.is_empty():
			start_countdown(5.0)  # nowhere free right now: try again shortly


# Restarts the countdown (and the pie) from `seconds`.
func start_countdown(seconds: float) -> void:
	countdown_length = seconds
	time_left = seconds


## Brings `count` tentacles up near the ships now, joining any already up,
## and switches the kraken on (a story's "summon tentacles 3").
func summon(count: int) -> void:
	enabled = true
	var risen := 0
	for i in count:
		var spot = null
		for widen in WIDEN_TIMES + 1:
			spot = find_spot(widen * WIDEN)
			if spot != null:
				break
		if spot == null:
			break  # no open water left round the ships
		var tentacle: Node3D = tentacle_scene.instantiate()
		tentacle.water = water
		tentacle.position = spot
		tentacle.rotation.y = randf() * TAU
		get_parent().add_child(tentacle)
		tentacle.gone.connect(_on_tentacle_gone.bind(tentacle))
		tentacle.beaten.connect(_on_tentacle_beaten.bind(tentacle))
		tentacles.append(tentacle)
		risen += 1
	if risen > 0:
		Audio.play_sfx("kraken")


## The nearest tentacle still up and unbeaten, or null (for ships that fight it).
func nearest_tentacle(from: Vector3) -> Node3D:
	var best: Node3D = null
	for tentacle in tentacles:
		if tentacle.hp > 0 and tentacle.state != "leaving" and (best == null \
				or from.distance_to(tentacle.global_position) < from.distance_to(best.global_position)):
			best = tentacle
	return best


# `slayer` beat `tentacle`: red sails, and a promotion if that beats the
# whole wave, else a sinking's points.
func _on_tentacle_beaten(slayer: Node3D, _tentacle: Node3D) -> void:
	if is_instance_valid(slayer) and slayer.has_method("turn_red"):
		slayer.turn_red()
	if not wave_escaped and tentacles.all(func(other): return other.hp <= 0):
		Ranks.promote(slayer)
	else:
		Ranks.award(slayer, "sink")


# A tentacle is finished. Once the whole wave is, the next countdown starts,
# and the kraken switches off if none of the wave escaped.
func _on_tentacle_gone(tentacle: Node3D) -> void:
	if tentacle.hp > 0:
		wave_escaped = true
	tentacles.erase(tentacle)
	if not tentacles.is_empty():
		return
	start_countdown(next_wait)
	if not wave_escaped:
		enabled = false
	wave_escaped = false


# A random spot of open water near the middle of the ships (`further` out
# than usual), clear of the other tentacles, or null.
func find_spot(further := 0.0):
	var ships := Sea.nodes(self, "ships")
	if ships.is_empty():
		return null
	var middle := Vector3.ZERO
	for ship: Node3D in ships:
		middle += ship.global_position
	middle /= ships.size()
	for attempt in TRIES:
		var angle := randf() * TAU
		var distance := randf_range(min_distance, max_distance) + further
		var spot := Vector3(middle.x + sin(angle) * distance, 0.0, middle.z + cos(angle) * distance)
		if Sea.has_room(self, spot, CLEARANCE) and Sea.is_away_from_ships(self, spot, min_distance_from_ships) \
				and tentacles.all(func(other): return Vector2(other.position.x - spot.x, other.position.z - spot.z).length() >= TENTACLE_GAP):
			return spot
	return null


# ---------------------------------------------------------------------------
# The pie timer at the top centre, beside the wind socks (wind.gd). Green
# while counting down, red with the tentacles' hit points while they're up.
# ---------------------------------------------------------------------------
class KrakenTimer extends Control:
	var kraken: Node
	const RADIUS := 30.0
	# Lined up with the wind socks (wind.gd): same centre height, and SPACING
	# apart centre to centre.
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

	# Hidden (and not redrawn) while the kraken is off.
	func _process(_delta: float) -> void:
		visible = kraken.enabled
		if visible:
			queue_redraw()

	func _draw() -> void:
		# Top centre; shifted right of a lone wind sock (two players' socks
		# sit either side of it instead).
		var center := Vector2(size.x / 2.0, CENTER_Y)
		var wind := Sea.first(self, "wind")  # wind.gd
		# Beside the one sock in this view: one player, or an extra sea shown
		# in its player's half (game_mode.gd).
		if wind and wind.enabled and wind.show_socks \
				and (GameMode.player_count() < 2 or Sea.is_extra(self)):
			center.x += SPACING / 2.0
		draw_circle(center, RADIUS, Color(0, 0, 0, 0.35))  # the empty circle

		var fraction: float
		var color: Color
		var caption: String
		if not kraken.tentacles.is_empty():
			var hp := 0
			var max_hp := 0
			for tentacle in kraken.tentacles:  # a wave's hit points, added up
				hp += tentacle.hp
				max_hp += tentacle.max_hp
			fraction = float(hp) / max_hp
			color = RED
			caption = "KRAKEN! %d/%d" % [hp, max_hp]
			if kraken.tentacles.size() > 1:
				caption = "KRAKEN x%d! %d/%d" % [kraken.tentacles.size(), hp, max_hp]
		else:
			fraction = clampf(kraken.time_left / kraken.countdown_length, 0.0, 1.0)
			color = GREEN
			var seconds := ceili(kraken.time_left)
			caption = "KRAKEN %d:%02d" % [floori(seconds / 60.0), seconds % 60]

		draw_pie(center, fraction, color)
		draw_arc(center, RADIUS, 0.0, TAU, POINTS, Color(1, 1, 1, 0.6), 2.0)

		# The caption, centred under the circle.
		var font := get_theme_default_font()
		var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
		draw_string(font, Vector2(center.x - text_size.x / 2.0, center.y + CAPTION_Y), caption,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)

	# A slice covering `fraction` of the circle, clockwise from 12 o'clock.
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

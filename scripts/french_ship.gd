extends "res://scripts/boat.gd"
## A third ship that the computer sails. It starts out as a peaceful FRENCH
## ship (blue, white and red flags and striped sails) that ignores the players and cruises
## around the sea. After "Peace Time" seconds it HOISTS THE JOLLY ROGER:
## its flags turn black, its sails go dark, a banner announces it, and it
## hunts the nearest player's ship, firing broadsides, until that ship sinks
## or it is sunk itself. If its target sinks first, it goes after the next
## nearest player still afloat.
##
## Everything else comes from boat.gd, unchanged: the same sailing, wind,
## whirlpools, collisions, ramming, cannons, bottles and sinking. It takes
## "Max Hits" (10) to sink instead of a player's 6; its sails come down at
## 5 and 8 hits. Those numbers are set in scenes/french_ship.tscn.
##
## HOW TO USE
##   Don't place it by hand. The FrenchShip node in the main scene
##   (french_ship_spawner.gd) brings it in when the debug panel's
##   "French ship" switch is turned on, and takes it away when it's off.
##   To change how it behaves, open scenes/french_ship.tscn: its own settings
##   are under "French Ship" in the Inspector, and all of boat.gd's settings
##   are there too.
##
## HOW IT SAILS
##   boat.gd asks read_throttle(), read_steer() and wants_to_fire() for its
##   controls. A player's ship answers from the keys; this one answers from
##   three "wishes" that think() works out every physics tick:
##     throttle_wish : how much sail to set (-1 astern .. 1 full ahead)
##     steer_wish    : which way to turn (1 hard left .. -1 hard right)
##     fire_wish     : "fire_left", "fire_right", or "" for hold fire
##   So it obeys exactly the same rules as a player: it can't sail into the
##   wind, it reloads, it runs aground.
##
## HOW IT DECIDES
##   French (peaceful): steer for a random spot of open water ("waypoint");
##     on arrival pick another. Never fires.
##   Pirate (hostile): far from its target, sail straight at it. Within
##     "Broadside Range", turn side-on to it so the cannons point at it, and
##     fire the side it's on whenever it's within "Aim Angle" of straight out
##     of that side. It aims a little ahead of a moving target ("Lead Time").
##   Wind: if the wind won't let it sail the course it wants (too close to
##     where the wind blows from), it takes the nearest course that it will,
##     zigzagging upwind like a player has to (sailable()).
##   Stuck (barely moving for "Stuck Time": against a rock, the beach,
##     another ship, or pointing into the wind): back off for a moment, then
##     sail off at an angle for a few seconds before trying again. A peaceful
##     ship also picks a new waypoint.

## Sent the moment it hoists the Jolly Roger.
signal hoisted

@export_group("French Ship")
## Seconds of peaceful cruising before it hoists the Jolly Roger.
@export var peace_time := 30.0
## How much sail it sets while cruising (0..1). Less than full, so it
## looks like it's in no hurry.
@export_range(0.0, 1.0) var cruise_throttle := 0.6
## How much sail it sets while circling its target, side-on.
@export_range(0.0, 1.0) var attack_throttle := 0.6
## Within this distance of its target it turns side-on and fights; farther
## away it sails straight at it.
@export var broadside_range := 4.5
## Closer than this it turns away a little, so it doesn't just ram.
@export var too_close := 2.5
## It only fires at a target closer than this (about a cannonball's reach).
@export var fire_range := 6.5
## How far off straight out of the side (degrees) a target may be and still
## be fired at.
@export_range(0.0, 90.0) var aim_angle := 20.0
## Seconds ahead it aims at a moving target (where it will be, not where
## it is).
@export var lead_time := 0.5
## Barely moving for this many seconds counts as stuck.
@export var stuck_time := 2.0
## Waypoints are picked within this distance of the middle of the sea.
@export var wander_extent := 18.0
## The French colours: blue, white and red. They're on its three flags
## (front, middle, back) and in three upright stripes across each sail.
@export var french_flags: Array[Color] = [Color(0.1, 0.25, 0.75), Color.WHITE, Color(0.85, 0.12, 0.12)]
@export var pirate_flag_color := Color(0.05, 0.05, 0.05)
@export var pirate_sail_color := Color(0.28, 0.27, 0.27)

# The three flags of the model, front to back (see the ship-large model).
const FLAG_PARTS := ["flag-a", "flag-b", "flag-c"]
const SAIL_PARTS := ["sail-a", "sail-b"]
# Seconds the colours take to change when it hoists the Jolly Roger.
const HOIST_FADE_TIME := 1.5
# How strictly the sail stripes are projected straight through the sail
# (see paint_french_sails). Higher = less smearing where the sail curves.
const STRIPE_SHARPNESS := 20.0
# A waypoint this close counts as reached.
const ARRIVED := 2.0
# New waypoints are at least this far away, so it actually goes somewhere.
const MIN_WAYPOINT_DISTANCE := 8.0
# Room a waypoint needs around it (see Sea.has_room).
const WAYPOINT_CLEARANCE := 2.5
const WAYPOINT_TRIES := 30
# Slower than this (units per second), while trying to sail, counts as stuck.
const STUCK_SPEED := 0.4
# Getting unstuck: back off for BACK_OFF_TIME, then sail at TACK_ANGLE off
# the course it wanted until TACK_TIME is up.
const TACK_TIME := 3.5
const BACK_OFF_TIME := 1.0
const TACK_ANGLE := deg_to_rad(70.0)
# Turning: a course this far off (radians) or more gets full rudder; less
# gets less, so it eases onto its course instead of wobbling past it.
const FULL_RUDDER_ANGLE := 0.4
# Facing more than this far away from its course, it eases off the sail so
# it turns in a tighter circle.
const SHARP_TURN := deg_to_rad(90.0)
const SHARP_TURN_THROTTLE := 0.3
# Wind: a course at least this fast, compared with the best course, counts
# as sailable (see sailable()). Straight into the wind a ship makes half
# speed, so it'd rather zigzag than crawl straight there. Two side-on courses within SAME_WIND
# of each other count as just as good.
const GOOD_ENOUGH_WIND := 0.7
const SAME_WIND := 0.15
# The banner when it hoists the Jolly Roger.
const BANNER_TEXT := "The French ship hoists the Jolly Roger!"
const BANNER_TIME := 3.0
const BANNER_FONT_SIZE := 36

# True once it has hoisted the Jolly Roger (it never goes back).
var hostile := false
# Seconds of peace left before it hoists the Jolly Roger.
var peace_left := 0.0
# The player's ship it's hunting (only while hostile).
var target: Node3D = null
# Where it's cruising to (only while peaceful).
var waypoint := Vector3.ZERO
# What it wants to do this tick (see HOW IT SAILS above).
var throttle_wish := 0.0
var steer_wish := 0.0
var fire_wish := ""
# Getting unstuck: seconds it's been stuck, seconds of tacking left, and
# which way it turns off (1 = left, -1 = right; swaps each time).
var stuck_timer := 0.0
var tack_left := 0.0
var tack_side := 1.0
# Its flag and sail materials (own copies, so recolouring them doesn't
# touch the other ships): {part name: [StandardMaterial3D, ...]}.
var part_materials := {}
# The sails' own textures, kept while they wear the French stripes:
# {sail material: its original texture}.
var sail_textures := {}


func _ready() -> void:
	super()  # everything boat.gd sets up (player 0 has no keys to set up)
	add_to_group("french_ship")
	for i in FLAG_PARTS.size():
		recolor(FLAG_PARTS[i], french_flags[i], 0.0)
	paint_french_sails()
	peace_left = peace_time
	pick_waypoint()


func _physics_process(delta: float) -> void:
	if not sinking:
		if not hostile:
			peace_left -= delta
			if peace_left <= 0.0:
				hoist_jolly_roger()
		think(delta)
	super(delta)  # boat.gd sails, fires and so on, using the wishes


# =============================================================================
# THE CONTROLS (replacing the player's keys, see boat.gd)
# =============================================================================

func read_throttle() -> float:
	return throttle_wish


func read_steer() -> float:
	return steer_wish


func wants_to_fire(control: String) -> bool:
	return control == fire_wish


# =============================================================================
# DECIDING
# =============================================================================

# Works out this tick's wishes.
func think(delta: float) -> void:
	fire_wish = ""
	if hostile and not is_still_fighting(target):
		target = nearest_player()

	# The course it wants: toward its target, or toward its waypoint.
	var course: Vector3
	if hostile and target:
		course = hunt()
	else:
		course = cruise()

	# The wind may not allow that course: take the nearest one it does.
	course = sailable(course)

	# Getting unstuck overrides that for a while.
	watch_for_stuck(delta)
	if tack_left > 0.0:
		tack_left -= delta
		course = course.rotated(Vector3.UP, TACK_ANGLE * tack_side)
		if tack_left > TACK_TIME - BACK_OFF_TIME:
			throttle_wish = -1.0  # backing off first
		else:
			throttle_wish = 1.0

	# Turn toward the course; ease off the sail if it's far behind us.
	var off_course := flat(-global_transform.basis.z).signed_angle_to(course, Vector3.UP)
	steer_wish = clampf(off_course / FULL_RUDDER_ANGLE, -1.0, 1.0)
	if absf(off_course) > SHARP_TURN and throttle_wish > 0.0:
		throttle_wish = minf(throttle_wish, SHARP_TURN_THROTTLE)


# Peaceful: head for the waypoint, picking a new one on arrival.
# Returns the course (a flat direction).
func cruise() -> Vector3:
	if Sea.flat_distance(global_position, waypoint) < ARRIVED:
		pick_waypoint()
	throttle_wish = cruise_throttle
	return flat(waypoint - global_position)


# Hostile: close in on the target, then fight side-on. Also decides
# whether to fire. Returns the course (a flat direction).
func hunt() -> Vector3:
	# Aim where the target will be, not where it is.
	var aim: Vector3 = target.global_position + target.velocity * lead_time
	var toward := flat(aim - global_position)
	var distance := Sea.flat_distance(global_position, aim)
	aim_cannons(toward, distance)

	if distance > broadside_range + 1.5:
		throttle_wish = 1.0
		return toward  # far away: sail straight at it

	# Close: side-on to it. Of the two side-on courses, take the one the
	# wind fills the sails better on; if that's about the same, the one
	# nearer where we're already facing, so we don't turn right round.
	var side_on := toward.cross(Vector3.UP)
	var other_power := speed_with_wind(-side_on) - speed_with_wind(side_on)
	if other_power > SAME_WIND or (other_power > -SAME_WIND \
			and side_on.dot(flat(-global_transform.basis.z)) < 0.0):
		side_on = -side_on
	if distance < too_close:
		side_on = (side_on - toward * 0.7).normalized()  # veer away a little
	elif distance > broadside_range:
		side_on = (side_on + toward * 0.5).normalized()  # edge in a little
	throttle_wish = attack_throttle
	return side_on


# Fires the side the target is on if it's in range and near enough to
# straight out of that side. (boat.gd still makes each side reload.)
func aim_cannons(toward: Vector3, distance: float) -> void:
	if distance > fire_range:
		return
	var starboard := flat(global_transform.basis.x)  # our right
	var across := toward.dot(starboard)  # 1 = dead right, -1 = dead left
	if absf(across) >= cos(deg_to_rad(aim_angle)):
		fire_wish = "fire_right" if across > 0.0 else "fire_left"


# `course`, or if the wind makes that slow (too close to where it blows
# from), the nearest course either side that's quicker: the
# ship zigzags upwind ("tacking"), just as a player has to. Without wind
# (or with the wind off), every course is fine.
func sailable(course: Vector3) -> Vector3:
	var best_power := 0.0
	for step in range(0, 360, 15):
		best_power = maxf(best_power, speed_with_wind(course.rotated(Vector3.UP, deg_to_rad(step))))
	if best_power <= 0.0:
		return course  # a flat calm: no course is better than another
	# Try turning off 15, 30, ... degrees, the side we're already facing first.
	var facing_side := signf(course.signed_angle_to(flat(-global_transform.basis.z), Vector3.UP))
	if facing_side == 0.0:
		facing_side = 1.0
	for step in range(0, 181, 15):
		for side in [facing_side, -facing_side]:
			var option := course.rotated(Vector3.UP, deg_to_rad(step) * side)
			if speed_with_wind(option) >= best_power * GOOD_ENOUGH_WIND:
				return option
	return course


# Counts how long it's been barely moving while trying to sail, and starts
# getting unstuck once that's "Stuck Time".
func watch_for_stuck(delta: float) -> void:
	if tack_left > 0.0 or absf(throttle_wish) < 0.1 or velocity.length() > STUCK_SPEED:
		stuck_timer = 0.0
		return
	stuck_timer += delta
	if stuck_timer >= stuck_time:
		stuck_timer = 0.0
		tack_left = TACK_TIME
		tack_side = -tack_side
		if not hostile:
			pick_waypoint()  # probably something in the way: go elsewhere


# The colours change, a banner goes up, and it goes after the nearest player.
func hoist_jolly_roger() -> void:
	hostile = true
	target = nearest_player()
	for part in FLAG_PARTS:
		recolor(part, pirate_flag_color, HOIST_FADE_TIME)
	if not is_red:  # red sails (a kraken slayer) stay red
		strike_french_sails()
	show_banner()
	hoisted.emit()


# =============================================================================
# HELPERS
# =============================================================================

# A spot of open water to cruise to, away from where it is now.
func pick_waypoint() -> void:
	for attempt in WAYPOINT_TRIES:
		var spot := Vector3(randf_range(-wander_extent, wander_extent), 0.0,
			randf_range(-wander_extent, wander_extent))
		if Sea.flat_distance(spot, global_position) >= MIN_WAYPOINT_DISTANCE \
				and Sea.has_room(self, spot, WAYPOINT_CLEARANCE):
			waypoint = spot
			return
	waypoint = Vector3.ZERO  # nothing found: head for the middle for now


# The nearest player's ship that's still afloat, or null.
func nearest_player() -> Node3D:
	var nearest: Node3D = null
	for ship: Node3D in get_tree().get_nodes_in_group("ships"):
		if ship.player == 0 or not is_still_fighting(ship):
			continue
		if nearest == null or Sea.flat_distance(ship.global_position, global_position) \
				< Sea.flat_distance(nearest.global_position, global_position):
			nearest = ship
	return nearest


# True if `ship` is still in the battle (not sunk, sinking or removed).
func is_still_fighting(ship: Node3D) -> bool:
	return is_instance_valid(ship) and ship.is_in_group("ships") and not ship.sinking


# `direction` flattened onto the water and made length 1.
func flat(direction: Vector3) -> Vector3:
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.001 else Vector3.FORWARD


# Paints both sails in upright blue, white and red stripes, like the French
# flag. The sails' own texture is swapped for a tiny 3-pixel image of the
# flag, stretched across each sail from side to side. The sails' texture
# coordinates only point at one spot of the model's colour sheet, so the
# stripes are laid on by position instead ("triplanar" mapping, in the
# sail's own space): the sail's left edge gets the left of the image, its
# right edge the right. The original texture is kept to put back later.
func paint_french_sails() -> void:
	var flag := Image.create(french_flags.size(), 1, false, Image.FORMAT_RGBA8)
	for i in french_flags.size():
		flag.set_pixel(i, 0, french_flags[i])
	var stripes := ImageTexture.create_from_image(flag)
	for part_name in SAIL_PARTS:
		recolor(part_name, Color.WHITE, 0.0)  # gives the sail its own materials
		var part := find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			continue
		var bounds := part.mesh.get_aabb()  # the sail's size, in its own space
		for material: StandardMaterial3D in part_materials[part_name]:
			sail_textures[material] = material.albedo_texture
			material.albedo_texture = stripes
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST  # sharp edges
			material.uv1_triplanar = true
			material.uv1_world_triplanar = false  # stripes move with the sail
			material.uv1_triplanar_sharpness = STRIPE_SHARPNESS
			# Left edge (bounds.position.x) -> 0, right edge -> 1.
			material.uv1_scale = Vector3.ONE / bounds.size.x
			material.uv1_offset = Vector3(-bounds.position.x / bounds.size.x, 0.0, 0.0)


# Hoisting the Jolly Roger: the striped sails darken, turn back into plain
# sailcloth while they're nearly black, then settle on the pirate colour.
func strike_french_sails() -> void:
	for material: StandardMaterial3D in sail_textures:
		var tween := create_tween()
		tween.tween_property(material, "albedo_color", Color.BLACK, HOIST_FADE_TIME / 2.0)
		tween.tween_callback(func():
			material.albedo_texture = sail_textures[material]
			material.uv1_triplanar = false
			material.uv1_scale = Vector3.ONE
			material.uv1_offset = Vector3.ZERO
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		tween.tween_property(material, "albedo_color", pirate_sail_color, HOIST_FADE_TIME / 2.0)


# Fades every surface of the part called `part_name` to `color` over
# `fade_time` seconds (0 = at once). The first time, the part gets its own
# copies of its materials, so no other ship changes colour.
func recolor(part_name: String, color: Color, fade_time: float) -> void:
	var part := find_child(part_name, true, false) as MeshInstance3D
	if part == null:
		push_warning("No part called '%s' in the ship model." % part_name)
		return
	if not part_materials.has(part_name):
		part_materials[part_name] = []
		for surface in part.mesh.get_surface_count():
			var material := part.get_surface_override_material(surface)
			if material == null:
				material = part.mesh.surface_get_material(surface)
			if material is StandardMaterial3D:
				var own := material.duplicate() as StandardMaterial3D
				part.set_surface_override_material(surface, own)
				part_materials[part_name].append(own)
	for material: StandardMaterial3D in part_materials[part_name]:
		if fade_time <= 0.0:
			material.albedo_color = color
		else:
			create_tween().tween_property(material, "albedo_color", color, fade_time)


# "The French ship hoists the Jolly Roger!" across the screen for a few
# seconds, then it fades out.
func show_banner() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # over the game, under the debug panel
	var label := Label.new()
	label.text = BANNER_TEXT
	label.add_theme_font_size_override("font_size", BANNER_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 90  # below the wind and kraken dials
	layer.add_child(label)
	# Added to the scene, not to the ship, so it stays up even if she sinks.
	get_parent().add_child(layer)
	var tween := layer.create_tween()
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(layer.queue_free)

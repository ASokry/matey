extends Node3D
## Captains from the HIGH RANKS table (high_scores.gd) sailing into the
## battle, as an event. One captain from the table, picked at random, sails
## in from the wall nearest the players in a ship like theirs, in their sail
## colour, with their rank and name above it ("Admiral Zheng He"). An
## admiral (rear admiral and up) brings an escort of ESCORTS more ships in
## the same colours, which sail in behind along the same wall. They're
## computer ships (computer_captain.gd, "aggressive"): they hunt the
## players. They never fight each other.
##
## FRIENDLY
##   With `friendly` on ("friendly captains on" in a story) they're
##   "friendly" instead: each captain sails beside the nearest player and
##   each escort beside its own admiral. They never fire first, but fight
##   back for a while if hit. Switching it changes the ships already here.
##
## SUMMONING ADMIRALS
##   summon_admirals(count) ("summon admirals 2" in a story) brings in that
##   many different admirals from the table, each with their escort, a few
##   seconds apart, alongside any already here.
##
## NAMES
##   The famous captains the table starts with go by their names
##   (HighScores.CAPTAIN_NAMES). A player's own entry has only their
##   initials, so that's the name it sails under.
##
## HOW TO USE
##   Put this on a Node3D in the main scene and set "Water". Toggle "Enabled"
##   ("high scorers on" in a story): on brings a captain in; off takes their
##   ships away at once. Once all of them have sunk it switches itself off,
##   so switching on again brings another captain.

## The WaterVolume node, handed on to each ship for its splashes.
@export var water: Area3D
## On = a captain (and any escort) is in the battle.
@export var enabled := false:
	set(value):
		if value == enabled:
			return
		enabled = value
		if not is_node_ready() or quietly:
			return  # _ready starts it if it starts on
		if enabled:
			start()
		else:
			take_away()
## Sail beside the players instead of hunting them (see FRIENDLY).
@export var friendly := false:
	set(value):
		friendly = value
		for ship in ships:
			if is_instance_valid(ship) and ship.captain:
				ship.captain.personality = personality()
				ship.captain.target = null

## Rank (high_scores.gd's "rank", 0 = landsman) from which a captain is an
## admiral and comes with an escort: 9 is rear admiral.
const ADMIRAL_RANK := 9
const ESCORTS := 3
## Each rank's title, lowest first, as ranks.gd orders them.
const TITLES := ["Landsman", "Ordinary Seaman", "Able Seaman", "Midshipman",
	"Master's Mate", "Lieutenant", "Commander", "Captain", "Commodore",
	"Rear Admiral", "Vice Admiral", "Admiral", "Admiral of the Fleet"]
# Ships come in by a wall (Sea.find_entry) with ENTRY_ROOM of open water,
# at least AWAY_FROM_SHIPS from other ships, escorts ENTRY_SPACING apart.
const ENTRY_ROOM := 3.0
const AWAY_FROM_SHIPS := 10.0
const ENTRY_SPACING := 7.0
# Seconds between the captain appearing and each escort after, and between
# summoned admirals.
const ARRIVAL_GAP := 1.5
const ADMIRAL_GAP := 5.0
# Friendly escorts keep this far from their admiral, one further than the
# next, so they don't crowd the same spot.
const ESCORT_DISTANCES := [4.0, 6.5, 9.0]
# An escort with no room to come in looks again every ENTRY_WAIT seconds,
# up to MAX_ENTRY_WAITS times.
const ENTRY_WAIT := 1.5
const MAX_ENTRY_WAITS := 20
# Ships sail this far in from the wall first.
const SAIL_IN := 15.0
# Spots tried when there's no room to come in by a wall.
const OPEN_WATER_TRIES := 80
# The name above the captain's ship.
const NAME_HEIGHT := 3.0
const NAME_COLOR := Color(1.0, 0.85, 0.3)
# The banner as they sail in.
const BANNER_TIME := 4.0
const BANNER_FONT_SIZE := 36

# The captain's ship and escorts still in the battle.
var ships: Array[Node3D] = []
# Counts up each start and stop, so a waiting escort gives up if the event
# was stopped or restarted meanwhile.
var run := 0
# Set while switching on without bringing a random captain in (summoning).
var quietly := false


func _ready() -> void:
	add_to_group("high_scorers_spawner")  # how the debug panel finds us
	if enabled:
		start.call_deferred()  # once the rest of the scene is ready


# Brings in a captain from the table, and their escort if they're an admiral.
func start() -> void:
	take_away()
	run += 1
	var this_run := run
	var table: Array = load("res://scripts/high_scores.gd").load_table()
	var entry: Dictionary = table.pick_random() if not table.is_empty() else {}
	var way_in := captain_way_in()
	if entry.is_empty() or way_in.is_empty():
		push_warning("High scorers: no captain, or no open water by any wall to sail in from.")
		enabled = false
		return
	if bring_captain(entry, way_in, this_run) == null:
		enabled = false


## Brings in `count` different admirals from the table (as many as there
## are), each with their escort, ADMIRAL_GAP seconds apart.
func summon_admirals(count: int) -> void:
	var table: Array = load("res://scripts/high_scores.gd").load_table()
	var admirals := table.filter(func(entry): return int(entry.get("rank", 0)) >= ADMIRAL_RANK)
	admirals.shuffle()
	if admirals.is_empty():
		push_warning("High scorers: no admirals in the high ranks table.")
		return
	if not enabled:
		quietly = true
		enabled = true  # without a random captain
		quietly = false
		run += 1
	var this_run := run
	for i in mini(count, admirals.size()):
		if i > 0:
			await get_tree().create_timer(ADMIRAL_GAP, false).timeout
			if run != this_run or not enabled:
				return  # stopped meanwhile
		var way_in := captain_way_in()
		if way_in.is_empty():
			push_warning("High scorers: no open water for an admiral to sail in.")
			continue
		bring_captain(admirals[i], way_in, this_run)
	if run == this_run and enabled and ships.is_empty():
		enabled = false  # nobody came: off again, so it can be switched on


# Brings in the captain of table `entry` at `way_in`, named and announced,
# then their escort if they're an admiral. Returns their ship, or null.
func bring_captain(entry: Dictionary, way_in: Dictionary, this_run: int) -> Node3D:
	var rank := clampi(int(entry.get("rank", 0)), 0, TITLES.size() - 1)
	var title: String = TITLES[rank] + " " + captain_name(entry)
	var captain := bring_in(way_in, entry)
	if captain == null:
		return null
	add_name(captain, title)
	var admiral := rank >= ADMIRAL_RANK
	show_banner("%s sails in%s%s!" % [title, " with an escort" if admiral else "",
		", as a friend" if friendly else ""])
	if admiral:
		bring_in_escort(way_in, entry, captain, this_run)
	return captain


# How their captains sail: see FRIENDLY.
func personality() -> String:
	return "friendly" if friendly else "aggressive"


# Where a captain comes in: just inside the wall nearest the players, else
# (no room by any wall, as in the cove, whose only way in is the river)
# out on open water away from every ship. {spot, inward, side (only by a
# wall)}, or {} if there's no room anywhere.
func captain_way_in() -> Dictionary:
	var middle := Sea.players_middle(self)
	var way_in := Sea.find_entry(self, middle, ENTRY_ROOM, AWAY_FROM_SHIPS)
	if way_in.is_empty():
		way_in = open_water_way_in(middle, AWAY_FROM_SHIPS)
	return way_in


# A spot of open water at least `away` from every ship, as near `near` as
# can be found, facing `near`; or {}.
func open_water_way_in(near: Vector3, away: float) -> Dictionary:
	var best := {}
	var best_distance := INF
	var extent := Sea.spot_extent(self)
	for attempt in OPEN_WATER_TRIES:
		# Half the tries close round `near`, half anywhere on the sea.
		var spot: Vector3
		if attempt % 2 == 0:
			spot = near + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(away, away * 3.0)
		else:
			spot = Vector3(randf_range(-extent, extent), 0.0, randf_range(-extent, extent))
		spot.y = 0.0
		if absf(spot.x) > extent or absf(spot.z) > extent:
			continue
		var distance := Sea.flat_distance(spot, near)
		if distance >= best_distance:
			continue
		if Sea.has_room(self, spot, ENTRY_ROOM) and Sea.is_away_from_ships(self, spot, away):
			var toward := near - spot
			toward.y = 0.0
			best = {"spot": spot, "inward": toward.normalized() if toward.length() > 0.1 else Vector3.FORWARD}
			best_distance = distance
	return best


# The name a table entry sails under: a famous captain's name, else the
# initials.
func captain_name(entry: Dictionary) -> String:
	var names: Dictionary = load("res://scripts/high_scores.gd").CAPTAIN_NAMES
	return names.get(entry.get("initials", ""), entry.get("initials", "???"))


# The escort sails in behind the captain along the same wall, one by one.
func bring_in_escort(captain_entry: Dictionary, entry: Dictionary, admiral: Node3D, this_run: int) -> void:
	for i in ESCORTS:
		await get_tree().create_timer(ARRIVAL_GAP, false).timeout
		var way_in := {}
		for wait in MAX_ENTRY_WAITS:
			if run != this_run or not enabled:
				return  # stopped or restarted meanwhile
			if captain_entry.has("side"):
				way_in = Sea.find_entry(self, captain_entry.spot, ENTRY_ROOM, ENTRY_SPACING, [captain_entry.side])
				if way_in.is_empty():
					way_in = Sea.find_entry(self, captain_entry.spot, ENTRY_ROOM, ENTRY_SPACING)
			else:
				way_in = open_water_way_in(captain_entry.spot, ENTRY_SPACING)  # out at sea, near the admiral
			if not way_in.is_empty():
				break
			await get_tree().create_timer(ENTRY_WAIT, false).timeout
		if way_in.is_empty():
			return  # no room anywhere: the escort is smaller this time
		var ship := bring_in(way_in, entry)
		if ship:
			ship.captain.escorting = admiral  # when friendly, it keeps beside its admiral
			ship.captain.escort_distance = ESCORT_DISTANCES[i % ESCORT_DISTANCES.size()]


# A ship like the players', in the entry's sail colour and sailed by the
# computer, coming in at `way_in`. Null if there's no ship to copy.
func bring_in(way_in: Dictionary, entry: Dictionary) -> Node3D:
	var game_mode := Sea.first(self, "game_mode")  # game_mode.gd keeps a spare players' ship
	if game_mode == null or game_mode.spare_ships.is_empty():
		push_warning("High scorers: no players' ship to copy.")
		return null
	var spare: Node3D = game_mode.spare_ships.values()[0]
	var ship: Node3D = spare.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
	ship.water = water if water else spare.water
	ship.player = 0  # nobody's: no keys, no rank
	ship.ship_file = ComputerCaptain.SHIP_FILE
	ship.sail_color = Color.from_string(String(entry.get("color", "ffffff")), Color.WHITE)
	ship.position = way_in.spot + Vector3.UP * spare.position.y
	ship.rotation.y = Sea.facing(way_in.inward)
	ship.recoil_kick = game_mode.current_knockback(ship.recoil_kick)
	ship.sank.connect(_on_ship_sank.bind(ship))
	get_parent().add_child(ship)
	var settings: Dictionary = ComputerCaptain.read_ship_file(ComputerCaptain.SHIP_FILE)
	ship.cannon_power = settings.get("cannon power", ship.cannon_power)
	var captain := ComputerCaptain.new()
	captain.personality = personality()
	ship.add_child(captain)
	ship.captain = captain
	var inside: Vector3 = way_in.spot + way_in.inward * SAIL_IN
	if way_in.has("side") and Sea.has_room(self, inside, ENTRY_ROOM):
		captain.destination = inside
	ships.append(ship)
	return ship


# Puts `title` above the captain's ship, always facing the camera.
func add_name(ship: Node3D, title: String) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = Vector3.UP * NAME_HEIGHT
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.pixel_size = 0.01
	label.modulate = NAME_COLOR
	label.outline_size = 18
	label.outline_modulate = Color.BLACK
	label.no_depth_test = true  # readable through sails and smoke
	ship.add_child(label)


# Shows `text` at the top of the screen for a few seconds, like the French
# ship's banner.
func show_banner(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # over the game, under the debug panel
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", BANNER_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 90  # below the wind and kraken dials
	layer.add_child(label)
	get_parent().add_child(layer)  # the sea's own words (split_screen.gd)
	var tween := layer.create_tween()
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(layer.queue_free)


# Removes every one of their ships at once.
func take_away() -> void:
	for ship in ships:
		if is_instance_valid(ship):
			ship.queue_free()
	ships.clear()


# Once the last of them has gone under, switch off (which tidies up).
func _on_ship_sank(sunk: Node3D) -> void:
	await get_tree().create_timer(sunk.sink_time + 0.5, false).timeout
	if not ships.has(sunk):
		return  # already taken away
	ships.erase(sunk)
	if is_instance_valid(sunk):
		sunk.queue_free()
	if ships.is_empty():
		enabled = false

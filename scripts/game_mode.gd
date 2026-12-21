class_name GameMode
extends Node
## Who sails each of the two players' ships, and players joining mid-battle,
## plus the settings saved between launches.
##
## SEATS
##   Player 1 and Player 2 each have a seat, which is one of:
##     PLAYER   : a person sails it.
##     COMPUTER : the computer sails it (computer_captain.gd), set up from
##                ships/computer.txt.
##     EMPTY    : no ship.
##   The start menu fills them: 2 = both players; 1 = Player 1 against the
##   computer; nobody picking = both empty, and the sea carries on without
##   them. The battle never ends. Pressing 1 or 2 when that player has no
##   ship afloat (never joined, or sunk) sails a new one in from the edge of
##   the sea, and that seat becomes PLAYER. A sunk player keeps their rank.
##   Pressing 2 while the computer sails Player 2's ship sends the computer's
##   ship off to the edge of the sea (send_away) as Player 2 sails in.
##   With `respawn` off (the debug panel's "Player respawn", or a story), a
##   player whose own ship sank can't sail again; restart.gd ends the game
##   once every player is out.
##   VOYAGES: a player's ship sailing into a passage (passage.gd) takes that
##   player to its seascape (sail_through). When the main sea changes
##   seascape (nobody else is in it), nothing stops: only the sea's own
##   parts (PER_SEA: its islands and land, walls, hazards and story) are
##   swapped for fresh ones, while the ship, its wake, the camera and the
##   water carry on, moved into the new sea's place (swap_sea). The old
##   islands and land fade into the new ones. The computer's ship (a
##   COMPUTER seat) comes too, beside the player's.
##   Otherwise (into or out of an extra sea) the view of the old sea
##   dissolves into the new one (VoyageFade) as the ship sails straight on
##   through the passage back: the same speed, heading and place across the
##   gap, with its camera where it was (way_out, seascape.gd's
##   place_arrival). It keeps its damage, bottle effects and red sails
##   (boat.gd's carry_state). Ranks always carry on. The computer's ship
##   follows a person's ship when the main sea is built again: it sails in
##   beside them, keeping its damage too (follower_states).
##   SEPARATE SEAS: each player sails their own way. If the other player is
##   already in that seascape, the ship joins them there (receive).
##   Otherwise, if nobody else is in the main sea (the main scene), it's
##   built again in the new seascape, as when the game had only one sea
##   (a sunk player there counts as in it: they stay). Otherwise the player
##   gets an extra sea of their own (open_sea): a copy of the main scene in
##   a 3D world of its own, minus the parts there's only one of (MAIN_ONLY),
##   shown in their half of the split screen (split_screen.gd). An extra
##   sea nobody's in any more is closed. Each sea has its own French ship,
##   fleet, kraken, bottles, weather and story; the 1 and 2 keys, the quit
##   prompts and the high scores belong to the main one. `homes` says which
##   sea each player is in; a sunk player sails again in theirs.
##   QUITTING: once a person's ship has sunk, both players are offered Quit
##   (restart.gd). A player who quits leaves (leave): their seat empties,
##   and when nobody's left playing it's back to the start menu.
##   A player entering their initials for the high scores can't sail again
##   until they're done (high_scores.gd).
##   A seat stays empty until its player presses their button.
##
##   Like the start menu, a press counts when the key is let go, and not if
##   the other key went down meanwhile: 1 and 2 together quit (exit.gd).
##
## HOW TO USE
##   Put this script on a Node in the main scene, after the players' ships.
##   Scripts that care when a player joins put themselves in the
##   PLAYERS_CHANGED group and get _on_players_changed() called.
##
## SAVED SETTINGS
##   save_setting() and saved_setting() write and read SETTINGS_FILE (browser
##   storage on the web). Used by the debug panel, story mode and full screen.
##   Delete the file to go back to the defaults.

## Where settings are saved. On a Mac, user:// is
## ~/Library/Application Support/Godot/app_userdata/matey/.
const SETTINGS_FILE := "user://settings.cfg"

const PLAYER := "player"
const COMPUTER := "computer"
const EMPTY := "empty"
## The group told (via _on_players_changed) when a player joins.
const PLAYERS_CHANGED := "players_changed"

# A new ship comes in from the edge with this much open water round it, at
# least AWAY_FROM_SHIPS from the others (as the French ship does).
const CLEARANCE := 3.0
const AWAY_FROM_SHIPS := 10.0
# Seconds after a sunk ship has gone under before it's removed.
const TIDY_DELAY := 1.0
# A computer ship sent away (send_away): it counts as gone within
# LEAVE_REACHED of where ships come in by any wall, or after LEAVE_TIME
# seconds trying, then sinks out of sight over LEAVE_SINK_TIME seconds,
# LEAVE_SINK_DEPTH down.
const LEAVE_REACHED := 6.0
const LEAVE_TIME := 30.0
const LEAVE_SINK_TIME := 2.0
const LEAVE_SINK_DEPTH := 3.0

## Each seat: {1: PLAYER/COMPUTER/EMPTY, 2: ...}. Set by the start menu;
## static so it outlives the start menu.
static var seats := {1: PLAYER, 2: PLAYER}
## True while story mode is on (story.gd). Switched from the debug panel.
static var story: bool = saved_setting("story", "on", true)
## Which story plays: a file name in stories/, without ".txt".
static var story_name: String = saved_setting("story", "name", "normal")
## Which seascape the battle is fought in (seascape.gd): a file name in
## seascapes/, without ".txt". Picked in the debug panel.
static var seascape_name: String = saved_setting("sea", "seascape", "begin")
## Show how hurt each ship is (damage_look.gd): the debug panel's "Damage
## display" switch, saved like its other settings.
static var show_damage: bool = saved_setting("debug", "damage display", true)
## The debug panel's "Health pips" switch: the pips above each ship (damage_look.gd).
static var show_pips: bool = saved_setting("debug", "health pips", true)
## The computer ship's personality, picked in the debug panel; "" = the one
## in the ship file.
static var computer_personality: String = saved_setting("computer", "personality", "")

## True once a player has quit (leave); restart.gd then goes back to the
## start menu when nobody's left playing.
var someone_left := false
## Set while a sea is being built for ships sailing in through a passage:
## {to, from, side, ships: {player: boat.gd's carry_state}}. seascape.gd,
## this script and high_scores.gd read it as the sea is built.
static var voyage := {}
## Which sea each player is in: {player: an extra sea's holder}. A player
## who isn't in it (or whose holder has gone) is in the main sea.
static var homes := {}
## The main scene's parts there's only one of: left out of extra seas.
const MAIN_ONLY := ["Restart", "Ranks", "HighScores", "Fullscreen", "Camera3D"]
const MAIN_SCENE := "res://scenes/main.tscn"
## The main scene's parts that belong to one seascape: swapped for fresh
## ones when the main sea sails on to another (swap_sea). The rest (the
## ships sailing on, the camera, the water, the wind, the screen items)
## stays. Seascape comes first: the others read the sea it builds. Story
## comes last, after the debug panel's saved switches are put back.
const PER_SEA := ["Seascape", "SeaWalls", "Bottles", "Kraken", "Whirlpool", "FrenchShip",
	"RoyalFleet", "PirateFleet", "HighScorers", "Storm", "Story"]
## Of those, the ones that fade out where they were as the new ones fade in.
const FADE_OUT := ["Seascape", "SeaWalls"]
## Seconds after a sea is ready before the copy for the next swap is made.
const SPARE_SEA_DELAY := 1.0
## How far inside the new sea's wall a ship swapped in is, at least.
const MIN_ARRIVE_DEPTH := 0.5
## Seconds the old sea's islands, land and walls take to fade into the new.
const SWAP_FADE_TIME := 1.2
## The water surfaces whose pattern moves with a swap (water.gdshader).
const WATER_MESHES := ["Water", "FarWater"]
## Players may sail again after sinking. Each battle starts with it on; the
## debug panel's saved setting or a story can switch it off. The main sea's
## counts.
var respawn := true
## Players whose own ship has sunk this battle, in any sea: {player: true}.
static var out := {}
# Players on their way to another sea, until they get there: {player: true}.
static var travelling := {}
## Where each arriving player's camera goes, from their ship: {player:
## Vector3}. Set as the ship is placed (seascape.gd), used once by the camera
## (camera_3d.gd, split_camera.gd), so the view carries on without a jump.
static var camera_offsets := {}
## Where the water's pattern is drawn from (water.gdshader's frame): moved
## with everything else by each swap, so the waves round the ship carry on.
var water_frame := Transform2D.IDENTITY
# A fresh copy of the main scene, made ahead of time (spare_sea_later), for
# swap_sea to take the new sea's parts from. Never in the game itself.
var spare_sea: Node = null
# A fresh, unused copy of each player's ship, to build new ones from:
# {player: Node3D}. Taken before the ships set themselves up.
var spare_ships := {}
# The 1 or 2 key being held down (0 = neither), and whether the other one
# was pressed too while it was down (the quit combo, not a join).
var key_down := 0
var combo := false


## How many people are playing (seats set to PLAYER): 0, 1 or 2.
static func player_count() -> int:
	return seats.values().count(PLAYER)


## True if a person sails `player`'s ship (1 or 2; 0, the French ship, never).
static func is_person(player: int) -> bool:
	return seats.get(player) == PLAYER


# Runs before the ships' _ready (the whole scene enters the tree before any
# of it is ready), so the copies have nothing added at runtime.
func _enter_tree() -> void:
	if not spare_ships.is_empty():
		return
	for ship in get_parent().get_children():
		if ship.get("player") in [1, 2] and ship.has_signal("sank"):
			var copy: Node3D = ship.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
			copy.water = ship.water
			spare_ships[ship.player] = copy


func _exit_tree() -> void:
	for copy in spare_ships.values():
		copy.free()  # never added to the tree, so nothing else frees them
	spare_ships.clear()
	if spare_sea:
		spare_sea.free()
		spare_sea = null
	if not Sea.is_extra(self) and voyage.is_empty():
		# The battle is over (or starting again): the extra seas go with it.
		split_screen().give_back_words(get_tree())
		for holder in extra_seas():
			holder.queue_free()
		homes.clear()
		travelling.clear()


func _ready() -> void:
	add_to_group("game_mode")  # how the debug panel and restart.gd find it
	set_water_frame(Transform2D.IDENTITY)  # a sea built afresh
	var extra := Sea.is_extra(self)
	if not extra and voyage.is_empty():
		out = {}  # a new battle
		camera_offsets.clear()
	var arriving: Dictionary = voyage.get("ships", {})
	for ship in Sea.nodes(self, "ships"):
		if not ship.player in [1, 2]:
			continue
		if extra or (voyage.has("ships") and is_person(ship.player)):
			# Only the ships sailing in.
			if arriving.has(ship.player):
				ship.restore_state(arriving[ship.player])
				watch(ship)
			else:
				ship.remove_from_group("ships")  # so nothing sees it this frame
				ship.queue_free()
			continue
		match seats[ship.player]:
			COMPUTER:
				make_computer_ship(ship)
				if arriving.has(ship.player):
					ship.restore_state(arriving[ship.player])  # followed a player here
				watch(ship)
			EMPTY:
				ship.remove_from_group("ships")  # so nothing sees it this frame
				ship.queue_free()
			_:
				watch(ship)
	for player in arriving:
		travelling.erase(player)
	end_voyage.call_deferred()  # once everything has read it
	if not extra:
		spare_sea_later()
	if extra:
		# Let the main sea's parts (high scores, quit prompts, split screen)
		# know about the ship that sailed in.
		get_tree().call_group.call_deferred(PLAYERS_CHANGED, "_on_players_changed")


func end_voyage() -> void:
	voyage = {}


## Takes `ship`'s player through `passage` to its seascape (see VOYAGES and
## SEPARATE SEAS in the header): the ship moves there under a picture of
## the old sea, which then dissolves into the new one.
func sail_through(passage: Dictionary, ship: Node3D) -> void:
	var player: int = ship.player
	if not voyage.is_empty() or travelling.has(player) \
			or not passage.to in Seascape.seascape_names():
		return  # already on the way, or it leads nowhere
	var here := Seascape.of(self)
	var my_holder := Sea.holder_of(self)
	# A first guess at where it leads, for how much of the screen fades. It's
	# worked out again once the screen is covered: the other player may have
	# sailed somewhere, sunk or joined meanwhile.
	var guess := sea_built_as(passage.to, my_holder) == null and main_sea_free(player)
	travelling[player] = true
	var half := player if split_screen().is_on(get_tree()) and not rebuild_main_alone(guess) else 0
	# The main sea changing seascape (swap_sea) needs no picture: nothing stops.
	var seamless := guess and my_holder == null
	var fade := VoyageFade.new(half, null if seamless else view_of(half))
	get_tree().root.add_child(fade)  # outlives this sea
	fade.dissolve(func():
		if not is_instance_valid(ship) or ship.sinking:
			travelling.erase(player)
			return  # sank or quit meanwhile
		var state: Dictionary = ship.carry_state()
		state["way"] = way_out(passage, ship)
		var scores := get_tree().get_first_node_in_group("high_scores")
		if scores:
			state["high_score"] = scores.watched.get(ship, {})
		var trip := {"to": passage.to, "from": here.built_name if is_instance_valid(here) else "",
			"side": passage.side, "ships": {player: state}}
		var meeting := sea_built_as(passage.to, my_holder)
		var rebuild_main := meeting == null and main_sea_free(player)
		if rebuild_main and my_holder == null:
			swap_sea(trip, ship, passage)
			return
		leave_sea(ship)
		if rebuild_main:
			trip["ships"].merge(follower_states(ship))
			voyage = trip
			homes.erase(player)
			close_if_empty(my_holder)
			get_tree().reload_current_scene()
			return
		if scores and not state["high_score"].is_empty():
			scores.carried[player] = state["high_score"]
		if meeting:
			meeting.receive(player, trip)
		else:
			open_sea(trip)
		close_if_empty(my_holder))


## The main sea sails on to `trip`'s seascape with `ship` (its only person)
## without being built again: see VOYAGES in the header. Everything that
## carries on (the ship, the computer's ship, their wakes and smoke, the
## camera, the water's pattern and rings) moves into the new sea's place
## (sea_crossing), so on screen nothing jumps.
func swap_sea(trip: Dictionary, ship: Node3D, passage: Dictionary) -> void:
	var main := get_parent()
	var plan := Seascape.read_seascape(Seascape.FOLDER + String(trip["to"]) + ".txt")
	var crossing := sea_crossing(passage, String(trip["from"]), plan, ship)
	var followers: Array[Node3D] = []
	for other in Sea.nodes(self, "ships"):
		if other != ship and other.player in [1, 2] and seats.get(other.player) == COMPUTER \
				and not other.sinking:
			followers.append(other)
	var carried: Array[Node3D] = [ship]
	carried.append_array(followers)

	# The old sea's own parts come out: its islands, land and walls into
	# `fading` (still, out of every group, nothing solid), the rest freed.
	var fresh: Node = spare_sea if spare_sea else load(MAIN_SCENE).instantiate()
	spare_sea = null
	var scene_parts := fresh.get_children().map(func(part): return part.name)
	var fading := Node3D.new()
	fading.name = "OldSea"
	fading.process_mode = Node.PROCESS_MODE_DISABLED  # no passages, no collisions
	var spots := {}  # PER_SEA name: a stand-in where it was among main's children
	for part_name in PER_SEA:
		var old := main.get_node_or_null(NodePath(part_name))
		if old == null:
			continue
		var spot := Node.new()
		old.add_sibling(spot)
		spots[part_name] = spot
		main.remove_child(old)  # its _exit_tree runs now, before the new one starts
		if part_name in FADE_OUT:
			leave_every_group(old)
			drop_scripts(old)  # only its looks are left: nothing runs as it goes
			fading.add_child(old)
		else:
			old.queue_free()
	# What the old sea made as it went (its other ships, bottles, tentacles,
	# cannonballs, splashes): gone with it, like when a scene is built again.
	for child in main.get_children():
		if child.name in scene_parts and not (child.get("player") in [1, 2]):
			continue  # one of the main scene's own parts (the ships are below)
		if child is Node3D and child in carried or child.is_in_group("split_screen") \
				or spots.values().has(child):
			continue
		main.remove_child(child)
		child.queue_free()

	# Into the new sea's place.
	for carried_ship in carried:
		carried_ship.global_transform = crossing * carried_ship.global_transform
		carried_ship.velocity = crossing.basis * carried_ship.velocity
		carried_ship.recoil = crossing.basis * carried_ship.recoil
		for helper in get_tree().get_nodes_in_group(AnchoredParticles.GROUP):
			if helper.belongs_to(carried_ship):
				helper.shift(crossing)
	for camera in cameras_on(main):
		camera.global_transform = crossing * camera.global_transform
	var water := main.get_node_or_null("WaterVolume")
	if water and water.has_method("move_impacts"):
		water.move_impacts(crossing)
	set_water_frame(water_frame * flat(crossing).affine_inverse())
	fading.transform = crossing  # the old islands stay where they were on screen
	main.add_child(fading)

	# The new sea's own parts, fresh, each where the old one was. Seascape
	# reads `voyage` as it's built: where from, and that the ships are here.
	voyage = {"to": trip["to"], "from": trip["from"], "side": trip["side"], "ships": {},
		"in_place": true}
	var parts := {}  # PER_SEA name: its fresh copy
	for part_name in PER_SEA:
		var part := fresh.get_node_or_null(NodePath(part_name))
		if part and spots.has(part_name):
			parts[part_name] = part
	for part_name in parts:
		repoint(parts[part_name], fresh, main, parts)
	# The islands, land and walls now; the hazards and story one a frame after
	# (bringing in their ships takes a moment), so the game never stops.
	var built: Array[Node] = []
	for part_name in parts:
		if not part_name in FADE_OUT:
			continue
		var part: Node = parts[part_name]
		part.visible = false  # until it fades in
		built.append(part)
		put_in(part, fresh, spots[part_name], main)
	end_voyage.call_deferred()
	var here := Seascape.of(self)
	for follower in followers:
		bring_follower(follower, ship, crossing, here, trip)
		if follower.captain:
			follower.captain.target = null  # the old sea's ships have gone
			follower.captain.waypoint = Vector3.ZERO
			follower.captain.destination = null
	fade_seas(fading, built)
	respawn = true  # as in any new sea; the saved settings or story may change it
	for part_name in parts:
		if part_name in FADE_OUT:
			continue
		await get_tree().process_frame
		if not is_inside_tree():
			break  # the battle ended meanwhile
		if part_name == "Story":
			# The saved switches first (debug.gd), then the story, as when a
			# sea is built: what the story switches wins.
			var debug := Sea.first(self, "debug")
			if debug:
				debug.restore_saved()
		put_in(parts[part_name], fresh, spots[part_name], main)
	fresh.free()  # never in the game: the rest of the copy goes
	if not is_inside_tree():
		return
	travelling.erase(ship.player)
	spare_sea_later()  # ready for the next passage


# Makes the next spare_sea a moment from now, when nothing else is going on.
func spare_sea_later() -> void:
	await get_tree().create_timer(SPARE_SEA_DELAY, false).timeout
	if is_inside_tree() and spare_sea == null:
		spare_sea = load(MAIN_SCENE).instantiate()


# Moves `part` from the fresh copy `fresh` into `main`, where `spot` (a
# stand-in for the old part) is.
static func put_in(part: Node, fresh: Node, spot: Node, main: Node) -> void:
	fresh.remove_child(part)
	var owned := [part] + part.find_children("*", "", true, false).filter(
		func(found): return found.owner == fresh)
	for found in owned:
		found.owner = null  # set to the main scene once it's there
	spot.add_sibling(part)
	spot.queue_free()
	for found in owned:
		found.owner = main


# Where `follower` (the computer's ship) goes in the new sea `here`: where it
# was, moved like everything else, if that's open water inside the walls;
# otherwise beside `leader`, as when it follows a player to a sea built
# again (seascape.gd's place_follower).
func bring_follower(follower: Node3D, leader: Node3D, crossing: Transform3D, here: Seascape,
		trip: Dictionary) -> void:
	var half := Sea.half_size(self) - Seascape.ARRIVE_ROOM
	var spot := follower.global_position
	var inside := absf(spot.x) < half and absf(spot.z) < half
	if inside and here and Sea.has_room(here, spot, Seascape.ARRIVE_ROOM):
		return
	if here:
		here.place_follower(follower, leader, trip)
	for helper in get_tree().get_nodes_in_group(AnchoredParticles.GROUP):
		if helper.belongs_to(follower):
			helper.place_emitter()


# How a spot in this sea maps to the same spot in the next one, `plan`
# (seascape.gd's read_seascape), for a ship leaving through `passage` from
# the seascape `from`: the middle of the gap here lands on the middle of
# the passage back there (else the middle of the opposite wall), turned so
# sailing out of here is sailing in there. A ship that has sailed through
# the gap here (passage.gd) is just inside the one there; one that hasn't
# quite reached it is moved in a little (MIN_ARRIVE_DEPTH), as is anything
# else, so it isn't left outside the new sea. Shifted along that gap if
# `ship` would otherwise come in against its ends.
func sea_crossing(passage: Dictionary, from: String, plan: Dictionary, ship: Node3D) -> Transform3D:
	var back := {"kind": "wall", "side": Seascape.opposite_side(passage.side), "at": 0.0}
	for piece in plan.pieces:
		if piece.kind == "passage" and piece.to == from:
			back = piece
			break
	var out_here: Vector3 = Seascape.SIDES[passage.side]
	var out_there: Vector3 = Seascape.SIDES[back.side]
	var turn := out_here.signed_angle_to(-out_there, Vector3.UP)
	var gap_here := Seascape.passage_spot(passage, Sea.half_size(self))
	var gap_there := Seascape.passage_spot(back, plan.size / 2.0)
	var turned := Basis(Vector3.UP, turn)
	var short_of_wall := -(ship.global_position - gap_here).dot(out_here)
	var inset := maxf(0.0, short_of_wall + MIN_ARRIVE_DEPTH)
	if back.kind != "passage":
		inset = maxf(inset, Seascape.ARRIVE_DEPTH)  # no gap or seabed beyond: well inside
	var crossing := Transform3D(turned, gap_there - out_there * inset - turned * gap_here)
	var along := Seascape.along_wall(out_there)
	var across := (crossing * ship.global_position - gap_there).dot(along)
	var room: float = back.get("width", Seascape.PASSAGE_WIDTH) / 2.0 - Seascape.ARRIVE_ROOM
	crossing.origin += along * (clampf(across, -room, room) - across)
	return crossing


# The old sea's islands, land and walls (in `fading`) fade out as the new
# sea's (`built`) fade in, once the new walls are up.
func fade_seas(fading: Node3D, built: Array[Node]) -> void:
	await get_tree().physics_frame  # sea_walls.gd builds its walls after one
	await get_tree().physics_frame
	var tween := create_tween().set_parallel(true)
	for part in built:
		if not is_instance_valid(part):
			continue
		var shapes := geometry_in(part)
		for shape in shapes:
			shape.transparency = 1.0
		part.visible = true
		for shape in shapes:
			tween.tween_property(shape, "transparency", 0.0, SWAP_FADE_TIME)
	for shape in geometry_in(fading):
		tween.tween_property(shape, "transparency", 1.0, SWAP_FADE_TIME)
	tween.chain().tween_callback(fading.queue_free)


# Every mesh, label and the like under `node`, which can fade.
static func geometry_in(node: Node) -> Array[GeometryInstance3D]:
	var shapes: Array[GeometryInstance3D] = []
	for found in node.find_children("*", "GeometryInstance3D", true, false):
		shapes.append(found)
	return shapes


# The fresh copy's parts (`part`, from `fresh`) point at the copy's own water,
# seabed and so on (the scene's node links): point them at `main`'s instead,
# or at the fresh part itself (in `parts`, by name) if it's one of those.
static func repoint(part: Node, fresh: Node, main: Node, parts: Dictionary) -> void:
	for found in [part] + part.find_children("*", "", true, false):
		for property in found.get_property_list():
			if property.type != TYPE_OBJECT or not property.usage & PROPERTY_USAGE_STORAGE:
				continue
			var linked = found.get(property.name)
			if not (linked is Node) or not fresh.is_ancestor_of(linked):
				continue
			var path := fresh.get_path_to(linked)
			var first := String(path.get_name(0))
			if parts.has(first):
				var inside := String(path).substr(first.length() + 1)  # "" for the part itself
				found.set(property.name, parts[first] if inside.is_empty()
					else parts[first].get_node(NodePath(inside)))
			else:
				found.set(property.name, main.get_node_or_null(path))


# Takes the scripts off `node` and everything under it: a faded-out old sea
# is only looks, and its seascape's _exit_tree would otherwise forget the
# new sea's size when it goes.
static func drop_scripts(node: Node) -> void:
	for found in node.find_children("*", "", true, false) + [node]:
		if found.get_script():
			found.set_script(null)


# Takes `node` and everything under it out of every group, so nothing finds
# the old sea's seascape, islands or walls while they fade.
static func leave_every_group(node: Node) -> void:
	for found in [node] + node.find_children("*", "", true, false):
		for group in found.get_groups():
			if not String(group).begins_with("_"):  # Godot's own
				found.remove_from_group(group)


# The cameras showing the main sea: its own, and a split screen half's.
func cameras_on(main: Node) -> Array[Camera3D]:
	var found: Array[Camera3D] = []
	var world := (main as Node3D).get_world_3d()
	for camera in get_tree().root.find_children("*", "Camera3D", true, false):
		if camera.get_world_3d() == world and not Sea.is_extra(camera):
			found.append(camera)
	return found


# `move` seen from above: (x, z) in, (x, z) out.
static func flat(move: Transform3D) -> Transform2D:
	return Transform2D(Vector2(move.basis.x.x, move.basis.x.z), Vector2(move.basis.z.x, move.basis.z.z),
		Vector2(move.origin.x, move.origin.z))


# Tells this sea's water where to draw its pattern from (water.gdshader's frame).
func set_water_frame(frame: Transform2D) -> void:
	water_frame = frame
	for mesh_name in WATER_MESHES:
		var mesh := get_parent().get_node_or_null(NodePath(mesh_name)) as MeshInstance3D
		var material := mesh.get_surface_override_material(0) as ShaderMaterial if mesh else null
		if material:
			material.set_shader_parameter("frame_x", frame.x)
			material.set_shader_parameter("frame_z", frame.y)
			material.set_shader_parameter("frame_origin", frame.origin)


# The computer's ship (a COMPUTER seat) still afloat in this sea follows
# `leader` to the new seascape: {its player: its carry_state, marked as a
# follower}, for seascape.gd's place_arrivals to put beside `leader`.
func follower_states(leader: Node3D) -> Dictionary:
	var states := {}
	for other in Sea.nodes(self, "ships"):
		if other != leader and other.player in [1, 2] and seats.get(other.player) == COMPUTER \
				and not other.sinking:
			var state: Dictionary = other.carry_state()
			state["follows"] = leader.player
			states[other.player] = state
	return states


# How `ship` is sailing out through `passage`, for seascape.gd's
# place_arrival to carry on: the wall's way out, its place across the gap,
# its heading, and where its camera is from it.
func way_out(passage: Dictionary, ship: Node3D) -> Dictionary:
	var wall_out: Vector3 = Seascape.SIDES[passage.side]
	var gap := Seascape.passage_spot(passage, Sea.half_size(self))
	var way := {"out": wall_out, "rotation": ship.rotation.y,
		"lateral": (ship.global_position - gap).dot(Seascape.along_wall(wall_out))}
	var camera := camera_of(ship.player)
	if camera:
		way["camera"] = camera.global_position - ship.global_position
	return way


# The camera following `player`'s ship: their half's, or the main one.
func camera_of(player: int) -> Camera3D:
	var view := view_of(player if split_screen().is_on(get_tree()) else 0)
	return view.get_camera_3d() if view else null


# What's on screen in `half` (1 or 2, a split screen half; 0: all of it).
func view_of(half: int) -> Viewport:
	if half == 0:
		return get_tree().root
	var split := get_tree().get_first_node_in_group("split_screen")
	return split.views.get(half) if split else get_tree().root


# True if the whole screen should fade as the main sea is built again: when
# it's the only sea there is (nobody's in an extra one).
func rebuild_main_alone(rebuild_main: bool) -> bool:
	return rebuild_main and extra_seas().is_empty()


# The game mode of a sea, other than the one held by `except` (null: the
# main sea), built in `seascape` with a player in it; or null.
func sea_built_as(seascape: String, except: Node) -> GameMode:
	for other in [1, 2]:
		var holder := home_of(other)
		if not is_person(other) or holder == except or travelling.has(other):
			continue
		var mode := game_mode_of(holder)
		var built := Seascape.of(mode) if mode else null
		if built and built.built_name == seascape:
			return mode
	return null


# True if nobody but `player` is in the main sea (so it can be built again
# somewhere else) and nobody's entering initials, which would be lost. A
# player whose ship has sunk there counts: they sail again where they sank.
func main_sea_free(player: int) -> bool:
	for other in [1, 2]:
		if other != player and is_person(other) and home_of(other) == null:
			return false
	var scores := get_tree().get_first_node_in_group("high_scores")
	return scores == null or scores.entering.is_empty()



## The extra sea `player` is in (its holder), or null for the main sea.
static func home_of(player: int) -> Node:
	var holder: Node = homes.get(player)
	if is_instance_valid(holder) and not holder.is_queued_for_deletion():
		return holder
	return null


## Every extra sea's holder still open.
func extra_seas() -> Array[Node]:
	var open: Array[Node] = []
	for holder in get_tree().get_nodes_in_group(Sea.EXTRA_SEAS):
		if not holder.is_queued_for_deletion():
			open.append(holder)
	return open


## The game mode of the sea held by `holder` (null: the main sea).
func game_mode_of(holder: Node) -> GameMode:
	for mode in get_tree().get_nodes_in_group("game_mode"):
		if Sea.holder_of(mode) == holder and not mode.is_queued_for_deletion():
			return mode
	return null


# `ship` leaves this sea for another, quietly (it isn't sinking).
func leave_sea(ship: Node3D) -> void:
	var scores := get_tree().get_first_node_in_group("high_scores")
	if scores:
		scores.watched.erase(ship)
	ship.remove_from_group("ships")
	ship.queue_free()


# Closes the extra sea held by `holder` if no player is in it any more
# (`leaving` is on the way out).
# Static, so it still works from a timer after this sea has gone.
static func close_if_empty(holder: Node, leaving := 0) -> void:
	if not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	for other in [1, 2]:
		if other != leaving and is_person(other) and homes.get(other) == holder:
			return
	if homes.get(leaving) == holder:
		homes.erase(leaving)
	var tree := holder.get_tree()
	split_screen().give_back_words(tree, holder)
	holder.queue_free()
	var others_open := tree.get_nodes_in_group(Sea.EXTRA_SEAS).any(
		func(other): return not other.is_queued_for_deletion())
	if not others_open and GameMode.player_count() < 2:
		split_screen().set_on(tree, false)  # back to one view


# A player left from the sea held by `holder` a moment ago: it closes
# unless they've joined again meanwhile (and sailed back into it).
static func close_after_leaving(holder: Node, player: int) -> void:
	close_if_empty(holder, 0 if is_person(player) else player)


## Builds an extra sea for the ship sailing in on `trip` ({to, from, side,
## ships}): a copy of the main scene in a 3D world of its own, which split
## screen shows in that player's half.
func open_sea(trip: Dictionary) -> void:
	var holder := SubViewport.new()
	holder.own_world_3d = true
	holder.size = Vector2i(2, 2)  # never shown itself: the split screen draws its world
	holder.render_target_update_mode = SubViewport.UPDATE_DISABLED
	holder.audio_listener_enable_3d = false
	holder.add_to_group(Sea.EXTRA_SEAS)
	var battle: Node = load(MAIN_SCENE).instantiate()
	for part in MAIN_ONLY:
		var node := battle.get_node_or_null(part)
		if node:
			battle.remove_child(node)
			node.free()
	own_looks(battle)
	for player in trip["ships"]:
		homes[player] = holder
	voyage = trip  # read as the sea is built, then cleared
	get_tree().root.add_child(holder)  # outlives the main scene being built again
	holder.add_child(battle)
	split_screen().set_on(get_tree(), true)


# split_screen.gd, loaded when needed rather than named: naming it here
# would make every script that names GameMode load the wind and audio too.
static func split_screen() -> GDScript:
	return load("res://scripts/split_screen.gd")


# Gives an extra sea its own sky, fog and water looks: every copy of the
# main scene shares the ones saved in it, so a storm (storm.gd) or a change
# of sky in one sea would show in the other.
static func own_looks(battle: Node) -> void:
	var world := battle.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world and world.environment:
		world.environment = world.environment.duplicate(true)
	for mesh_name in ["Water", "FarWater"]:
		var mesh := battle.get_node_or_null(mesh_name) as MeshInstance3D
		if mesh and mesh.get_surface_override_material(0):
			mesh.set_surface_override_material(0, mesh.get_surface_override_material(0).duplicate())


## `player`'s ship sails in on `trip` ({to, from, side, ships}) from another
## sea, keeping its damage and effects.
func receive(player: int, trip: Dictionary) -> void:
	var ship := new_ship(player)
	var seascape := Seascape.of(self)
	if seascape:
		# Side by side with any ship already there (the other player's, say).
		for step in [0, 1, -1, 2, -2, 3, -3]:
			seascape.place_arrival(ship, trip["from"], trip["side"], step, 1,
				trip["ships"][player].get("way", {}))
			if Sea.is_away_from_ships(self, ship.position, Seascape.ARRIVE_SPACING):
				break
	get_parent().add_child(ship)
	ship.restore_state(trip["ships"][player])
	watch(ship)
	var holder := Sea.holder_of(self)
	if holder:
		homes[player] = holder
	else:
		homes.erase(player)
	travelling.erase(player)
	get_tree().call_group(PLAYERS_CHANGED, "_on_players_changed")


# A new ship for `player`, copied from the spare, at its starting height.
func new_ship(player: int) -> Node3D:
	var ship: Node3D = spare_ships[player].duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
	ship.water = spare_ships[player].water
	ship.recoil_kick = current_knockback(ship.recoil_kick)
	return ship


## The old sea's last picture over the screen (or one player's half of it:
## `half` 1 or 2) while a player changes seas, then dissolving away. It sits on the
## root, so it outlives the old sea.
class VoyageFade extends CanvasLayer:
	# The old sea's last picture dissolves into the new sea over this long,
	# while the ship sails straight on.
	const DISSOLVE_TIME := 0.8
	# Frames to wait for the new sea to be built and drawn before dissolving.
	const BUILD_FRAMES := 3
	var picture := TextureRect.new()

	func _init(half := 0, view: Viewport = null) -> void:
		layer = 20  # over everything but the quit message
		# The old sea as it looks right now (none without a screen: the
		# headless tests), in the player's half or the whole screen.
		var drawn := view != null and DisplayServer.get_name() != "headless"
		var shot: Image = view.get_texture().get_image() if drawn else null
		if shot:
			picture.texture = ImageTexture.create_from_image(shot)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		if half != 0:
			picture.anchor_left = 0.0 if half == 1 else 0.5
			picture.anchor_right = 0.5 if half == 1 else 1.0
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)

	# Runs `then` (the change of sea) at once under the old sea's picture,
	# then dissolves the picture into the new sea.
	func dissolve(then: Callable) -> void:
		await get_tree().process_frame  # not mid-physics (a passage calls this)
		then.call()
		for frame in BUILD_FRAMES:
			await get_tree().process_frame
		var tween := create_tween().set_parallel(true)
		tween.tween_property(picture, "modulate:a", 0.0, DISSOLVE_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.chain().tween_callback(queue_free)


# 1 and 2 bring a player in when let go (see the header). Not marked as
# handled: exit.gd needs 1 and 2 too. Only the main sea listens.
func _input(event: InputEvent) -> void:
	if Sea.is_extra(self):
		return
	var key := event as InputEventKey
	if key == null or key.echo or not key.physical_keycode in [KEY_1, KEY_2]:
		return
	var number := 1 if key.physical_keycode == KEY_1 else 2
	if key.pressed:
		if key_down == 0:
			key_down = number
			combo = false
		elif number != key_down:
			combo = true  # both held: that's the quit combo
	elif number == key_down:
		key_down = 0
		if not combo:
			join(number)


## Sails a new ship in for `player` if they have none afloat (never joined,
## or sunk, unless `respawn` is off). If the computer is sailing their ship,
## it's sent away.
func join(player: int) -> void:
	var scores := get_tree().get_first_node_in_group("high_scores")
	if scores and scores.entering.has(player):
		return  # entering their initials first (high_scores.gd)
	if travelling.has(player):
		return
	var afloat := ship_afloat(player)
	if afloat and afloat.captain:
		send_away(afloat)
	elif afloat or (out.has(player) and not respawn):
		return
	# A player sails again in the sea they were last in.
	var mode := game_mode_of(home_of(player))
	if mode and mode != self:
		mode.sail_in(player)
	else:
		sail_in(player)


## Sails a new ship in from the edge of this sea for `player`.
func sail_in(player: int) -> void:
	if not spare_ships.has(player):
		return
	var ship := new_ship(player)
	var height: float = ship.position.y  # the float height it was made with
	var entry := Sea.find_entry(get_parent(), Sea.players_middle(self), CLEARANCE, AWAY_FROM_SHIPS)
	if entry.is_empty():
		ship.position.y = height  # no room by any wall: its starting spot
	else:
		ship.position = entry.spot + Vector3.UP * height
		ship.rotation.y = Sea.facing(entry.inward)
	get_parent().add_child(ship)
	seats[player] = PLAYER
	watch(ship)
	get_tree().call_group(PLAYERS_CHANGED, "_on_players_changed")


# The computer's `ship` gives up its seat: it stops fighting, sails to the
# nearest edge of the sea and slips under there, out of the battle.
func send_away(ship: Node3D) -> void:
	ship.player = 0  # nobody's now, so its player can join
	var captain: ComputerCaptain = ship.captain
	captain.peaceful = true  # never fires or fights back again
	captain.target = null
	captain.cruise_throttle = 1.0  # full sail away
	var edge := Sea.find_entry(ship, ship.global_position, CLEARANCE, 0.0)
	if not edge.is_empty():
		captain.destination = edge.spot
		captain.hold_at_destination = true
		var edge_reach := maxf(absf(edge.spot.x), absf(edge.spot.z)) - LEAVE_REACHED
		var waited := 0.0
		while is_instance_valid(ship) and not ship.sinking and waited < LEAVE_TIME \
				and maxf(absf(ship.position.x), absf(ship.position.z)) < edge_reach:
			await get_tree().physics_frame
			waited += get_physics_process_delta_time()
	if not is_instance_valid(ship) or ship.sinking:
		return  # sunk on the way: it's tidied up like any sunk ship
	slip_under(ship)


# `ship` leaves the battle where it is, sinking quietly out of sight.
func slip_under(ship: Node3D) -> void:
	ship.remove_from_group("ships")  # gone as far as everything else knows
	var under := create_tween()
	under.tween_property(ship, "position:y", ship.position.y - LEAVE_SINK_DEPTH, LEAVE_SINK_TIME)
	under.tween_callback(ship.queue_free)


## `player` quits (restart.gd's quit prompt): a ship still afloat slips
## under, its high rank offered first (high_scores.gd), and the seat empties.
## Once nobody's left playing, restart.gd goes back to the start menu.
func leave(player: int) -> void:
	var ship := ship_afloat(player)
	if ship:
		var scores := get_tree().get_first_node_in_group("high_scores")
		if scores:
			scores.record(ship)
		slip_under(ship)
	seats[player] = EMPTY
	out.erase(player)
	var holder := home_of(player)
	if holder:
		# Their extra sea closes once its ship has slipped under.
		get_tree().create_timer(LEAVE_SINK_TIME, false).timeout.connect(close_after_leaving.bind(holder, player))
	someone_left = true
	get_tree().call_group(PLAYERS_CHANGED, "_on_players_changed")


## `player`'s ship that's still afloat, or null.
func ship_afloat(player: int) -> Node3D:
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == player and not ship.sinking:
			return ship
	return null


# The cannon knockback the other ships have now (the debug panel may have
# changed it), else the debug panel's saved setting, else `fallback`.
func current_knockback(fallback: float) -> float:
	var other := Sea.first(self, "ships")
	if other:
		return other.recoil_kick
	return saved_setting("debug", "cannon knockback", fallback)


# Notes a player's own ship sinking (see `out`), and removes the ship once
# it has gone under, so sunk ships don't pile up in a battle that never ends.
func watch(ship: Node3D) -> void:
	ship.sank.connect(func():
		if ship.player in [1, 2] and ship.captain == null:
			out[ship.player] = true
		await get_tree().create_timer(ship.sink_time + TIDY_DELAY, false).timeout
		if is_instance_valid(ship):
			ship.queue_free())


# Hands `ship` to the computer: its ship file's settings and a captain.
func make_computer_ship(ship: Node3D) -> void:
	ship.ship_file = ComputerCaptain.SHIP_FILE
	var settings: Dictionary = ship.apply_ship_file()
	ship.cannon_power = settings.get("cannon power", ship.cannon_power)
	if settings.has("color"):
		ship.sail_color = settings["color"]
		ship.paint_sails()
	var captain := ComputerCaptain.new()
	captain.personality = settings.get("personality", captain.personality)
	if computer_personality != "":
		captain.personality = computer_personality  # picked in the debug panel
	ship.add_child(captain)
	ship.captain = captain


# Whether to open full screen: as left last time (fullscreen.gd saves it).
# Never saved: full screen in an exported game, windowed from the editor.
# Never on the web, where a browser only allows it after a click or key.
static func wants_fullscreen() -> bool:
	if OS.has_feature("web"):
		return false
	return saved_setting("view", "fullscreen", not OS.has_feature("editor"))


# Whether the start menu starts a battle with nobody playing after its
# countdown (start_menu.gd). Off unless the debug panel's Attract mode is on.
const ATTRACT_KEY := "attract mode"
static func attract_mode() -> bool:
	return bool(saved_setting("debug", ATTRACT_KEY, false))


# A setting saved between launches, or `default` if it was never saved.
static func saved_setting(section: String, key: String, default: Variant) -> Variant:
	var settings := ConfigFile.new()
	# Check first: get_value() complains about a missing key when the default
	# is null (debug.gd's "nothing saved" marker).
	if settings.load(SETTINGS_FILE) != OK or not settings.has_section_key(section, key):
		return default
	return settings.get_value(section, key)


# Saves a setting for next time, keeping the others in the file.
static func save_setting(section: String, key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_FILE)  # fine if it isn't there yet
	settings.set_value(section, key, value)
	var error := settings.save(SETTINGS_FILE)
	if error != OK:
		push_warning("Couldn't save settings to %s (error %d)." % [SETTINGS_FILE, error])


# The computer's captain, or null (no computer-sailed player ship).
static func computer_captain(tree: SceneTree) -> ComputerCaptain:
	for ship in tree.get_nodes_in_group("ships"):
		if ship.captain is ComputerCaptain and ship.player > 0:
			return ship.captain
	return null

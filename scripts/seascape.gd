class_name Seascape
extends Node3D
## The sea's size, its islands and rocks, and where the players' ships
## start, read from a seascape file in seascapes/ and built when the battle
## starts.
##
## HOW TO USE
##   On a Node3D in the main scene, above SeaWalls (which builds the walls
##   from the size set here). It reads seascapes/<seascape>.txt (see
##   seascapes/begin.txt for how a file is written), resizes the seabed and
##   water to the file's "sea size", adds each island and rock as a child,
##   and moves Player 1's and 2's ships to the file's "start" lines (else
##   they stay where main.tscn has them). It must come after the ships in
##   the scene, so they're set up first. To make a new sea, copy begin.txt and change it; the debug
##   panel's "Seascape" list then offers it.
##
## PASSAGES
##   "passage north cove" leaves a gap in the north wall that leads to
##   seascapes/cove.txt (passage.gd). A player's ship sailing into it takes
##   that player there (GameMode.sail_through), in a sea of their own if the
##   other player stays behind. Ships arrive through the new sea's passage
##   back, else through the middle of the opposite wall. When the main sea
##   itself changes seascape (GameMode.swap_sea), a new Seascape node is
##   built in place of the old one, with the ships already sailing in.

## Which seascape to build: a file name in seascapes/, without ".txt".
## Empty: the playing story's seascape if it has one (story.gd), otherwise
## the one picked in the debug panel (GameMode.seascape_name).
@export var seascape := ""

## Resized to the sea: the seabed (whose collision stops ships at the edge),
## the water surface, and the water that makes things float (WaterVolume).
@export var seabed: MeshInstance3D
@export var water: MeshInstance3D
@export var water_volume: Area3D

## The seascape this sea was built in.
var built_name := ""
## This sea's passages: [{kind: "passage", side, to, at, width}]. Read by
## sea_walls.gd to leave the gaps.
var passages: Array = []
## True if this sea was built by sailing through a passage.
var voyaged := false
## The seascape the ships sailed here from, or "" if not voyaged.
var came_from := ""

const FOLDER := "res://seascapes/"
const StoryScript := preload("res://scripts/story.gd")  # for a story's seascape
const LandScript := preload("res://scripts/land.gd")
const DEFAULT_SEASCAPE := "begin"
const PIECES := {
	"island": preload("res://scenes/island.tscn"),
	"rock a": preload("res://scenes/rock_a.tscn"),
	"rock b": preload("res://scenes/rock_b.tscn"),
	"rock c": preload("res://scenes/rock_c.tscn"),
}
## Where the players' ships start: "start 1 x z turn" and "start 2 ...".
const START_KINDS := ["start 1", "start 2"]
## Which way each wall faces out from the middle, by the name a passage uses
## (north is up the screen, -z), plus other names for the same sides.
const SIDES := {"north": Vector3(0, 0, -1), "south": Vector3(0, 0, 1),
	"east": Vector3(1, 0, 0), "west": Vector3(-1, 0, 0)}
const SIDE_NAMES := {"up": "north", "top": "north", "down": "south", "bottom": "south",
	"right": "east", "left": "west"}
## A passage's width when its line doesn't say.
const PASSAGE_WIDTH := 12.0
const MIN_PASSAGE_WIDTH := 6.0
## How far inside the wall ships arrive through a passage.
const ARRIVE_DEPTH := 6.0
## Arriving ships side by side, this far apart.
const ARRIVE_SPACING := 4.0
# Open water a ship needs all round where it sails in (see open_spot_near).
const ARRIVE_ROOM := 2.0
# A carried heading is kept only if it points at least this much into the
# sea (the cosine of its angle from straight in: 0.34 is about 70 degrees).
const COME_IN_AT_LEAST := 0.34
const PassageScript := preload("res://scripts/passage.gd")
# How high each sits: an island's beach and a rock's foot both rest on the
# seabed, but the island's model is built from the water line down.
const ISLAND_HEIGHT := 0.0
const ROCK_HEIGHT := -1.5
# Smallest and largest sea a file may ask for, in units across.
const MIN_SIZE := 40.0
const MAX_SIZE := 400.0
# Waves need this many points per unit across the water's surface.
const WAVE_POINTS_PER_UNIT := 2.5


# Picks the seascape, sizes the sea to it, and builds its land, islands and rocks.
func _ready() -> void:
	add_to_group("seascape")
	var picked := seascape
	voyaged = GameMode.voyage.has("to") and GameMode.voyage["to"] in seascape_names()
	if voyaged:
		picked = GameMode.voyage["to"]  # sailed here through a passage
		came_from = GameMode.voyage.get("from", "")
	# Built where the old sea was, with the ships already sailing in
	# (game_mode.gd's swap_sea): they're left where they are.
	var ships_in_place: bool = voyaged and GameMode.voyage.get("in_place", false)
	if picked == "" and GameMode.story:
		picked = StoryScript.story_seascape(GameMode.story_name)
	if picked == "":
		picked = GameMode.seascape_name
	if not picked in seascape_names():
		picked = DEFAULT_SEASCAPE  # the one picked last time has gone
	built_name = picked
	var path := FOLDER + picked + ".txt"
	var plan := read_seascape(path)
	Sea.half_sizes[Sea.world_of(self)] = plan.size / 2.0
	resize_sea(plan.size)
	passages = []
	for piece in plan.pieces:
		if piece.kind == "passage":
			passages.append(piece)
			var marker := PassageScript.new()
			marker.passage = piece
			add_child(marker)
			continue
		if piece.kind == "land":
			add_land(piece.shore)
			continue
		if piece.kind in START_KINDS:
			if not ships_in_place:
				place_ship(piece)
			continue
		if absf(piece.x) > plan.size / 2.0 or absf(piece.z) > plan.size / 2.0:
			push_warning("%s: a %s at %s, %s is outside a sea %s across." % [path, piece.kind, piece.x, piece.z, plan.size])
		add_piece(piece)
	if voyaged and not ships_in_place:
		place_arrivals(GameMode.voyage)


func _exit_tree() -> void:
	Sea.half_sizes.erase(Sea.world_of(self))


## The seascape `node`'s sea was built from (its Seascape node), or null.
static func of(node: Node) -> Seascape:
	return Sea.first(node, "seascape") as Seascape


## Where a passage's gap is in a sea `half` from the middle to each wall:
## the middle of the gap, on the wall line.
static func passage_spot(passage: Dictionary, half: float) -> Vector3:
	var out: Vector3 = SIDES[passage.side]
	return out * half + along_wall(out) * passage.at


## The direction along a wall facing `out`: x for north and south, z for
## east and west (the way a passage's "at" is measured).
static func along_wall(out: Vector3) -> Vector3:
	return Vector3(absf(out.z), 0.0, absf(out.x))


# Ships sailing in from another seascape: through the passage that leads
# back there, else the middle of the wall opposite the one they left by.
# They come in side by side, facing into the sea. The computer's ship
# following a player (game_mode.gd's follower_states) comes in beside them.
func place_arrivals(voyage: Dictionary) -> void:
	var states: Dictionary = voyage["ships"]
	var arriving: Array = states.keys().filter(func(player): return not states[player].has("follows"))
	arriving.sort()
	var placed := {}  # player: their ship, once placed
	for ship in Sea.nodes(self, "ships"):
		var index := arriving.find(ship.player)
		if index >= 0:
			place_arrival(ship, voyage["from"], voyage["side"], index, arriving.size(),
				states[ship.player].get("way", {}))
			placed[ship.player] = ship
	for ship in Sea.nodes(self, "ships"):
		if states.has(ship.player) and states[ship.player].has("follows"):
			place_follower(ship, placed.get(states[ship.player]["follows"]), voyage)


## Puts the computer's ship `ship` beside `leader` (just placed by
## place_arrival), on the side of the gap with more room, facing the same
## way. With no leader, it comes in as a ship of its own would.
func place_follower(ship: Node3D, leader: Node3D, voyage: Dictionary) -> void:
	if leader == null:
		place_arrival(ship, voyage["from"], voyage["side"])
		return
	var back := passage_back(voyage["from"], voyage["side"])
	var out: Vector3 = SIDES[back.side]
	var along := along_wall(out)
	var middle := passage_spot(back, Sea.half_size(self))
	var lateral := (leader.position - middle).dot(along)
	var side := -1.0 if lateral > 0.0 else 1.0  # toward the middle of the gap
	var spot := open_spot_near(leader.position + along * side * ARRIVE_SPACING, out,
		[leader.position])
	ship.position.x = spot.x
	ship.position.z = spot.z
	ship.rotation.y = leader.rotation.y


## Puts `ship` where ships sail in from the seascape `from`, having left it
## by its `side` wall: number `index` of `count` coming in side by side.
## `way` (from game_mode.gd's sail_through: the wall's `out`, the ship's
## `lateral` place across the gap, its `rotation` and the `camera` offset)
## carries on the way it came: the same place across the gap and heading,
## and its camera in the same spot behind it, so nothing jumps.
func place_arrival(ship: Node3D, from: String, side: String, index := 0, count := 1,
		way := {}) -> void:
	var back := passage_back(from, side)
	var out: Vector3 = SIDES[back.side]
	var middle := passage_spot(back, Sea.half_size(self)) - out * ARRIVE_DEPTH
	var offset := (index - (count - 1) / 2.0) * ARRIVE_SPACING
	var heading := Sea.facing(-out)
	if not way.is_empty():
		# The turn from the way it sailed out to the way in here (none when
		# the passage back is in the opposite wall, as it usually is).
		var turn: float = (way["out"] as Vector3).signed_angle_to(-out, Vector3.UP)
		var half_gap: float = back.get("width", PASSAGE_WIDTH) / 2.0 - ARRIVE_ROOM
		offset += clampf(way["lateral"], -half_gap, half_gap) \
			* along_wall(way["out"]).rotated(Vector3.UP, turn).dot(along_wall(out))
		var carried: float = way["rotation"] + turn
		# Only while it's still heading in (not along the wall, say).
		if Vector3.FORWARD.rotated(Vector3.UP, carried).dot(-out) > COME_IN_AT_LEAST:
			heading = carried
		if way.has("camera"):
			GameMode.camera_offsets[ship.player] = (way["camera"] as Vector3).rotated(Vector3.UP, turn)
	var spot := open_spot_near(middle + along_wall(out) * offset, out)
	ship.position.x = spot.x
	ship.position.z = spot.z
	ship.rotation.y = heading


## The passage ships sail in by from the seascape `from`, having left it by
## its `side` wall: the one leading back there, else the middle of the
## opposite wall.
func passage_back(from: String, side: String) -> Dictionary:
	for passage in passages:
		if passage.to == from:
			return passage
	return {"side": opposite_side(side), "at": 0.0}


## `spot` if a ship has room there, else the nearest spot that does a little
## further in or along the wall (a seascape may have a rock or a bank right
## inside its passage). `out` points out through the wall. Places nearer
## than ARRIVE_SPACING to any of `avoid` (ships already there) are skipped.
func open_spot_near(spot: Vector3, out: Vector3, avoid: Array = []) -> Vector3:
	var along := along_wall(out)
	var tries: Array[Vector3] = []
	for deeper in [0.0, 3.0, 6.0, 9.0, 12.0]:  # never nearer the wall (it'd sail back)
		for sideways in [0.0, 3.0, -3.0, 6.0, -6.0, 9.0, -9.0]:
			tries.append(spot - out * deeper + along * sideways)
	tries.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(spot) < b.distance_to(spot))
	for place in tries:
		if avoid.any(func(other: Vector3): return Sea.flat_distance(other, place) < ARRIVE_SPACING):
			continue
		if Sea.has_room(self, place, ARRIVE_ROOM):
			return place
	return spot  # nowhere better: as the seascape says


static func opposite_side(side: String) -> String:
	return {"north": "south", "south": "north", "east": "west", "west": "east"}[side]


## Every seascape there is: the .txt files in seascapes/, sorted.
static func seascape_names() -> PackedStringArray:
	var names := PackedStringArray()
	for file_name in DirAccess.get_files_at(FOLDER):
		if file_name.get_extension() == "txt":
			names.append(file_name.get_basename())
	names.sort()
	return names


# Stretches the seabed, its collision, the water and the water volume to a
# square `size` across. Each gets its own copy of its mesh or shape, so the
# main scene's saved ones stay as they are. Nothing changes if the sea is
# that size already (the next seascape is usually the same size: building
# the water's fine mesh again would hold up the game for a moment).
func resize_sea(size: float) -> void:
	var water_plane := water.mesh as PlaneMesh if water else null
	if water_plane and water_plane.size == Vector2(size, size):
		return
	if seabed:
		var box := seabed.mesh.duplicate() as BoxMesh
		box.size = Vector3(size, box.size.y, size)
		seabed.mesh = box
		resize_collision(seabed, size)
	if water:
		var plane := water.mesh.duplicate() as PlaneMesh
		plane.size = Vector2(size, size)
		plane.subdivide_width = roundi(size * WAVE_POINTS_PER_UNIT)
		plane.subdivide_depth = plane.subdivide_width
		water.mesh = plane
	if water_volume:
		resize_collision(water_volume, size)


# Gives each box collision shape under `node` its own copy, `size` across.
func resize_collision(node: Node, size: float) -> void:
	for collision in node.find_children("*", "CollisionShape3D"):
		var shape := collision.shape.duplicate() as BoxShape3D
		shape.size = Vector3(size, shape.size.y, size)
		collision.shape = shape


# Moves the player's ship named by a "start" piece there, turned its way
# (clockwise from above, like the pieces). Its height is left alone.
func place_ship(piece: Dictionary) -> void:
	var player := int(String(piece.kind).right(1))
	for ship in Sea.nodes(self, "ships"):
		if ship.player == player:
			ship.position.x = piece.x
			ship.position.z = piece.z
			ship.rotation.y = deg_to_rad(-piece.turn)


# Adds a stretch of land shaped by its shoreline (land.gd).
func add_land(shore: PackedVector2Array) -> void:
	var land := LandScript.new()
	land.shore = shore
	add_child(land)


# Adds one island or rock. An island only grows wider (its hill keeps its
# height); a rock grows all over.
func add_piece(piece: Dictionary) -> void:
	var node: Node3D = PIECES[piece.kind].instantiate()
	var size: float = piece.size
	var is_island: bool = piece.kind == "island"
	node.position = Vector3(piece.x, ISLAND_HEIGHT if is_island else ROCK_HEIGHT, piece.z)
	node.rotation.y = deg_to_rad(-piece.turn)  # the file turns clockwise from above
	node.scale = Vector3(size, 1.0 if is_island else size, size)
	add_child(node)


# Reads a seascape file: "sea size <width>" once, then one
# "kind x z [turn] [size]" per island or rock, "start 1 x z [turn]" (and
# "start 2") for the ships, or "land x z x z ..." per stretch of land;
# # starts a note. Returns {size, pieces: [{kind, x, z, turn, size} or
# {kind: "land", shore}]}; a start is a piece of kind "start 1" or "start 2". Lines it can't read are
# skipped with a warning that names the line.
static func read_seascape(path: String) -> Dictionary:
	var plan := {"size": Sea.DEFAULT_SIZE, "pieces": [] as Array[Dictionary]}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("No seascape at %s: the sea is empty." % path)
		return plan
	var number := 0
	# Inside a "land" ... "end" block: its numbers so far, and its first line.
	var land_numbers := PackedStringArray()
	var land_line := 0
	while not file.eof_reached():
		number += 1
		var line := file.get_line().get_slice("#", 0).strip_edges().to_lower()
		if line.is_empty():
			continue
		var words := line.split(" ", false)
		if land_line > 0:
			if line == "end":
				add_shore(plan, land_numbers, path, land_line)
				land_line = 0
			else:
				land_numbers.append_array(words)
			continue
		if line == "land":
			land_numbers = PackedStringArray()
			land_line = number
			continue
		if line.begins_with("sea size"):
			if words.size() == 3 and words[2].is_valid_float():
				plan.size = clampf(words[2].to_float(), MIN_SIZE, MAX_SIZE)
			else:
				push_warning("%s line %d: expected 'sea size' and a number, like 'sea size 180'." % [path, number])
			continue
		if words[0] == "land":
			add_shore(plan, words.slice(1), path, number)
			continue
		if words[0] == "passage":
			add_passage(plan, words, path, number)
			continue
		# "rock a" and "start 1" are two words; join them so every kind is one.
		if words[0] in ["rock", "start"] and words.size() > 1:
			words[1] = words[0] + " " + words[1]
			words.remove_at(0)
		var kind := words[0]
		var known := PIECES.has(kind) or kind in START_KINDS
		if not known or words.size() < 3 or not words[1].is_valid_float() or not words[2].is_valid_float():
			push_warning("%s line %d: expected 'island x z turn size', 'rock a x z turn size' or 'start 1 x z turn'." % [path, number])
			continue
		plan.pieces.append({
			"kind": kind,
			"x": words[1].to_float(),
			"z": words[2].to_float(),
			"turn": words[3].to_float() if words.size() > 3 else 0.0,
			"size": maxf(words[4].to_float(), 0.1) if words.size() > 4 else 1.0,
		})
	if land_line > 0:
		push_warning("%s line %d: a land with no 'end'; ended it at the end of the file." % [path, land_line])
		add_shore(plan, land_numbers, path, land_line)
	return plan


# Adds a passage to `plan` from "passage <side> <seascape> [at] [width]",
# or warns.
static func add_passage(plan: Dictionary, words: PackedStringArray, path: String, number: int) -> void:
	var side: String = SIDE_NAMES.get(words[1], words[1]) if words.size() > 1 else ""
	var numbers_ok: bool = Array(words.slice(3)).all(func(word): return word.is_valid_float())
	if words.size() < 3 or not SIDES.has(side) or not numbers_ok:
		push_warning("%s line %d: expected 'passage <north, south, east or west> <seascape> [at] [width]', like 'passage north cove'." % [path, number])
		return
	plan.pieces.append({
		"kind": "passage",
		"side": side,
		"to": words[2],
		"at": words[3].to_float() if words.size() > 3 else 0.0,
		"width": maxf(words[4].to_float(), MIN_PASSAGE_WIDTH) if words.size() > 4 else PASSAGE_WIDTH,
	})


# Adds a land to `plan` from its shore's numbers, or warns.
static func add_shore(plan: Dictionary, numbers: PackedStringArray, path: String, number: int) -> void:
	var shore := read_shore(numbers)
	if shore.size() < 3:
		push_warning("%s line %d: land needs at least 3 points, each an x and a z." % [path, number])
	else:
		plan.pieces.append({"kind": "land", "shore": shore})


# Pairs of numbers as (x, z) points. Empty if any word isn't a number or
# one is left over.
static func read_shore(numbers: PackedStringArray) -> PackedVector2Array:
	var shore := PackedVector2Array()
	if numbers.size() % 2 == 1:
		return shore
	for i in range(0, numbers.size(), 2):
		if not numbers[i].is_valid_float() or not numbers[i + 1].is_valid_float():
			return PackedVector2Array()
		shore.append(Vector2(numbers[i].to_float(), numbers[i + 1].to_float()))
	return shore

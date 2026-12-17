class_name Seascape
extends Node3D
## The sea's size and its islands and rocks, read from a seascape file in
## seascapes/ and built when the battle starts.
##
## HOW TO USE
##   On a Node3D in the main scene, above SeaWalls (which builds the walls
##   from the size set here). It reads seascapes/<seascape>.txt (see
##   seascapes/begin.txt for how a file is written), resizes the seabed and
##   water to the file's "sea size", and adds each island and rock as a
##   child. To make a new sea, copy begin.txt and change it; the debug
##   panel's "Seascape" list then offers it.

## Which seascape to build: a file name in seascapes/, without ".txt".
## Empty: the playing story's seascape if it has one (story.gd), otherwise
## the one picked in the debug panel (GameMode.seascape_name).
@export var seascape := ""

## Resized to the sea: the seabed (whose collision stops ships at the edge),
## the water surface, and the water that makes things float (WaterVolume).
@export var seabed: MeshInstance3D
@export var water: MeshInstance3D
@export var water_volume: Area3D

## The seascape this battle was built in.
static var built_name := ""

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
	var picked := seascape
	if picked == "" and GameMode.story:
		picked = StoryScript.story_seascape(GameMode.story_name)
	if picked == "":
		picked = GameMode.seascape_name
	if not picked in seascape_names():
		picked = DEFAULT_SEASCAPE  # the one picked last time has gone
	built_name = picked
	var path := FOLDER + picked + ".txt"
	var plan := read_seascape(path)
	Sea.half_size = plan.size / 2.0
	resize_sea(plan.size)
	for piece in plan.pieces:
		if piece.kind == "land":
			add_land(piece.shore)
			continue
		if absf(piece.x) > Sea.half_size or absf(piece.z) > Sea.half_size:
			push_warning("%s: a %s at %s, %s is outside a sea %s across." % [path, piece.kind, piece.x, piece.z, plan.size])
		add_piece(piece)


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
# main scene's saved ones stay as they are.
func resize_sea(size: float) -> void:
	if seabed:
		var box := seabed.mesh.duplicate() as BoxMesh
		box.size = Vector3(size, box.size.y, size)
		seabed.mesh = box
		for collision in seabed.find_children("*", "CollisionShape3D"):
			var shape := collision.shape.duplicate() as BoxShape3D
			shape.size = Vector3(size, shape.size.y, size)
			collision.shape = shape
	if water:
		var plane := water.mesh.duplicate() as PlaneMesh
		plane.size = Vector2(size, size)
		plane.subdivide_width = roundi(size * WAVE_POINTS_PER_UNIT)
		plane.subdivide_depth = plane.subdivide_width
		water.mesh = plane
	if water_volume:
		for collision in water_volume.find_children("*", "CollisionShape3D"):
			var shape := collision.shape.duplicate() as BoxShape3D
			shape.size = Vector3(size, shape.size.y, size)
			collision.shape = shape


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
# "kind x z [turn] [size]" per island or rock, or "land x z x z ..." per
# stretch of land; # starts a note. Returns {size, pieces: [{kind, x, z,
# turn, size} or {kind: "land", shore}]}. Lines it can't read are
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
		# "rock a" is two words; join them so every kind is one.
		if words[0] == "rock" and words.size() > 1:
			words[1] = "rock " + words[1]
			words.remove_at(0)
		var kind := words[0]
		if not PIECES.has(kind) or words.size() < 3 or not words[1].is_valid_float() or not words[2].is_valid_float():
			push_warning("%s line %d: expected 'island x z turn size' or 'rock a x z turn size'." % [path, number])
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

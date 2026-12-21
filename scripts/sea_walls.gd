extends Node3D
## Placeholder walls round the edge of the sea: grey boxes whose inner faces
## sit Sea.half_size() from the middle. Ships already can't pass the edge (no
## seabed beyond it); the walls show where it is and stop cannonballs.
## Where land reaches the edge (a coast, seascape.gd) the wall leaves a gap,
## so it doesn't run across the land, and at each passage to another
## seascape (seascape.gd's passages, passage.gd).
##
## HOW TO USE
##   On a Node3D in the main scene; builds the walls on start. To move them,
##   change the "sea size" in the seascape file (seascapes/begin.txt).

## How tall the walls stand above the water.
@export var height := 1.5
## How thick they are.
@export var thickness := 1.0
## Wall colour.
@export var color := Color(0.5, 0.5, 0.5)
## How see-through the walls are: 0 = solid, 1 = invisible.
@export_range(0.0, 1.0) var see_through := 0.5

# Reaches below the seabed (-1.5) so there's no gap underneath.
const BOTTOM := -1.8
# Each wall is checked for land in pieces this long.
const PIECE_LENGTH := 2.0
# How far inside the wall to look for land.
const LOOK_INSIDE := 1.0

var material := StandardMaterial3D.new()


func _ready() -> void:
	material.albedo_color = Color(color, 1.0 - see_through)
	if see_through > 0.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Wait for the islands and land (seascape.gd) to become solid, so the
	# rays that look for land can hit them.
	await get_tree().physics_frame
	for side in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		build_side(side)


# One side's wall: a box for each run of open water along it.
func build_side(side: Vector3) -> void:
	var along := Vector3(absf(side.z), 0.0, absf(side.x))  # runs along the wall
	var length := (Sea.half_size(self) + thickness) * 2.0  # overlap at the corners
	var pieces := ceili(length / PIECE_LENGTH)
	var piece_length := length / pieces
	var start := -length / 2.0
	var reach := Sea.half_size(self) - LOOK_INSIDE  # look just inside the wall, off the corners
	var run_start := -1  # first piece of the run of open water so far
	for i in pieces + 1:
		var open := false
		if i < pieces:
			var offset := start + (i + 0.5) * piece_length
			var inside := side * reach + along * clampf(offset, -reach, reach)
			open = Sea.is_open_water(self, inside) and not in_passage(side, offset)
		if open and run_start < 0:
			run_start = i
		elif not open and run_start >= 0:
			# The run ends: wall it, from its first piece to the one before this.
			add_wall(side, along, start + run_start * piece_length, start + i * piece_length)
			run_start = -1


# True if `offset` along the wall facing `side` is in a passage's gap.
func in_passage(side: Vector3, offset: float) -> bool:
	var seascape := Seascape.of(self)
	for passage in (seascape.passages if seascape else []):
		if Seascape.SIDES[passage.side].is_equal_approx(side) \
				and absf(offset - passage.at) < passage.width / 2.0:
			return true
	return false


# A stretch of wall on `side`, from `from` to `to` along it.
func add_wall(side: Vector3, along: Vector3, from: float, to: float) -> void:
	var size := along * (to - from) + side.abs() * thickness + Vector3.UP * (height - BOTTOM)
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	wall.mesh.size = size
	wall.material_override = material
	var middle := Sea.half_size(self) + thickness / 2.0
	wall.position = side * middle + along * (from + to) / 2.0 + Vector3.UP * (BOTTOM + height) / 2.0
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	wall.add_child(body)
	add_child(wall)

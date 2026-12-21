extends Node3D
## A stretch of land of any shape, built from the points of its shoreline: a
## sloping sand beach, a flat sandy strip, grass inland and a scattering of
## low hills, in the same low-poly look as island.tscn.
##
## Ships' depth check (boat.gd) stops them at the beach; cannonballs bounce off.
##
## HOW TO USE
##   seascape.gd makes one for each "land" line in a seascape file:
##       var land := preload("res://scripts/land.gd").new()
##       land.shore = PackedVector2Array([Vector2(x, z), ...])
##       add_child(land)
##   The points go round the land's edge in order, either way round, and the
##   shape closes itself. For a coastline, take the last points out past the
##   wall so the land runs off the edge of the sea.

## The shoreline: (x, z) points round the edge of the land, at the water line.
var shore := PackedVector2Array()

# Heights, matching island.tscn: the beach rises from below the seabed (-1.5)
# to a flat top just above the water.
const BEACH_BOTTOM := -1.6
const BEACH_TOP := 0.5
const GRASS_TOP := 0.52  # a hair above the sand, so the two never flicker
## How far out the beach slopes, from the top of the beach to the seabed.
const BEACH_SLOPE := 1.6
## Width of the flat sand between the shore and the grass.
const SAND_WIDTH := 3.0
## Hills: one tried every HILL_SPACING units, kept HILL_MARGIN inside the grass.
const HILL_SPACING := 13.0
const HILL_MARGIN := 5.0
## Hills further than this outside the sea aren't worth drawing.
const HILL_REACH := 70.0
# A corner's offset is capped at this many times the offset, so a sharp
# point doesn't shoot off into a long spike.
const MAX_MITER := 3.0

const SAND := Color(0.93, 0.83, 0.6)
const GRASS := Color(0.36, 0.6, 0.3)


func _ready() -> void:
	if shore.size() < 3:
		push_warning("Land needs at least 3 shore points; got %d." % shore.size())
		return
	# Work counter-clockwise (seen from above with z down the screen), so
	# "outward" is the same side all the way round.
	if signed_area(shore) < 0.0:
		shore.reverse()
	add_mesh(beach_triangles(), SAND)
	add_mesh(flat_triangles([shore], BEACH_TOP), SAND)
	var grass_areas := Geometry2D.offset_polygon(shore, -SAND_WIDTH)
	add_mesh(flat_triangles(grass_areas, GRASS_TOP), GRASS)
	add_hills(grass_areas)


# The beach's slope: a strip from the shore, at BEACH_TOP, out and down to
# the seabed, BEACH_SLOPE further out.
func beach_triangles() -> PackedVector3Array:
	var outer := offset_corners(shore, BEACH_SLOPE)
	var triangles := PackedVector3Array()
	var count := shore.size()
	for i in count:
		var next := (i + 1) % count
		var a := Vector3(shore[i].x, BEACH_TOP, shore[i].y)
		var b := Vector3(shore[next].x, BEACH_TOP, shore[next].y)
		var c := Vector3(outer[next].x, BEACH_BOTTOM, outer[next].y)
		var d := Vector3(outer[i].x, BEACH_BOTTOM, outer[i].y)
		triangles.append_array([a, b, c, a, c, d])
	return triangles


# Flat ground covering `areas` (polygons) at `height`.
func flat_triangles(areas: Array, height: float) -> PackedVector3Array:
	var triangles := PackedVector3Array()
	for area: PackedVector2Array in areas:
		var corners := Geometry2D.triangulate_polygon(area)
		for index in corners:
			triangles.append(Vector3(area[index].x, height, area[index].y))
	return triangles


# Adds `triangles` as a flat-shaded mesh of one colour, with collision.
# The land has no overhangs, so every face is lit as facing up, and both
# sides are drawn and solid whichever way round its corners went.
func add_mesh(triangles: PackedVector3Array, color: Color) -> void:
	if triangles.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		var normal := (b - a).cross(c - a).normalized()
		if normal.y < 0.0:
			normal = -normal
		tool.set_normal(normal)  # one per face: flat, like the islands
		tool.add_vertex(a)
		tool.add_vertex(b)
		tool.add_vertex(c)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = material
	add_child(part)
	add_collision(part.mesh)


# Makes `mesh` solid, from above and below.
func add_collision(mesh: Mesh) -> void:
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	var body := StaticBody3D.new()
	body.add_child(collision)
	add_child(body)


# Low grassy hills spread over the grass, each a little different. The same
# shore always gets the same hills.
func add_hills(grass_areas: Array) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(shore)
	var hill_mesh := CylinderMesh.new()  # the islands' hill (island.tscn)
	hill_mesh.top_radius = 1.2
	hill_mesh.bottom_radius = 4.2
	hill_mesh.height = 2.6
	hill_mesh.radial_segments = 8
	hill_mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = GRASS
	material.roughness = 1.0
	hill_mesh.material = material
	# One solid shape for every hill (each is scaled by its node); hills
	# outside the sea can't be reached, so they're left without one. This
	# keeps a new sea quick to build (game_mode.gd's swap_sea).
	var hill_shape := hill_mesh.create_trimesh_shape()
	var half := Sea.half_size(self)
	var steps := int((half + HILL_REACH) / HILL_SPACING)
	var inner_areas := []
	for area in grass_areas:
		inner_areas.append_array(Geometry2D.offset_polygon(area, -HILL_MARGIN))
	for x in range(-steps, steps + 1):
		for z in range(-steps, steps + 1):
			var jitter := Vector2(random.randf_range(-0.4, 0.4), random.randf_range(-0.4, 0.4))
			var spot := (Vector2(x, z) + jitter) * HILL_SPACING
			if not inner_areas.any(func(area): return Geometry2D.is_point_in_polygon(spot, area)):
				continue
			var hill := MeshInstance3D.new()
			hill.mesh = hill_mesh
			var size := random.randf_range(1.0, 2.2)
			hill.scale = Vector3(size, random.randf_range(0.8, 1.6), size)
			hill.position = Vector3(spot.x, GRASS_TOP + hill_mesh.height * hill.scale.y / 2.0 - 0.1, spot.y)
			hill.rotation.y = random.randf() * TAU
			add_child(hill)
			if absf(spot.x) < half + HILL_SPACING and absf(spot.y) < half + HILL_SPACING:
				var collision := CollisionShape3D.new()
				collision.shape = hill_shape
				var body := StaticBody3D.new()
				body.add_child(collision)
				hill.add_child(body)


# Each corner of `points` (counter-clockwise) moved `distance` outward,
# halfway between its two edges' outward directions.
func offset_corners(points: PackedVector2Array, distance: float) -> PackedVector2Array:
	var moved := PackedVector2Array()
	var count := points.size()
	for i in count:
		var before := points[(i - 1 + count) % count]
		var here := points[i]
		var after := points[(i + 1) % count]
		var out_before := outward(before, here)
		var out_after := outward(here, after)
		var middle := (out_before + out_after).normalized()
		if middle == Vector2.ZERO:
			middle = out_before  # the shore doubles straight back on itself
		# Further at a corner, so both edges end up `distance` away.
		var stretch := minf(1.0 / maxf(middle.dot(out_before), 0.01), MAX_MITER)
		moved.append(here + middle * distance * stretch)
	return moved


# The outward direction of the edge from `a` to `b` on a counter-clockwise shape.
func outward(a: Vector2, b: Vector2) -> Vector2:
	var along := (b - a).normalized()
	return Vector2(along.y, -along.x)


# Positive when the points go counter-clockwise.
static func signed_area(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		total += a.x * b.y - b.x * a.y
	return total / 2.0

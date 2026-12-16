class_name Sea
## Small helpers for finding open water, shared by everything that has to
## pick a spot on the sea: bottles (bottle_spawner.gd), the kraken and its
## tentacle (kraken.gd, tentacle.gd) and the whirlpool (whirlpool.gd).
##
## Nothing to add to a scene: call them from any node, e.g.
##     if Sea.has_room(self, spot, 2.0): ...
## (the node is only needed to reach the physics world and the ships).
##
## The ships have their own, stricter check under the hull (is_deep_water in
## boat.gd), which uses the water level and their own minimum depth.

## The size of the sea: a square this far from its middle to each wall
## (sea_walls.gd builds the walls on that line). In main.tscn the Ground,
## its collision shape, the Water and the WaterVolume are all
## 2 x HALF_SIZE across to match: change them together.
const HALF_SIZE := 90.0
## Things that pick a random spot on the sea (bottles, the whirlpool,
## waterspouts, the French ship, the computer's cruising) keep at least this
## far inside the walls.
const EDGE_MARGIN := 8.0
## So they pick spots within this distance of the middle.
const SPOT_EXTENT := HALF_SIZE - EDGE_MARGIN

## The open seabed is 1.5 below the water. Anything shallower than this is
## the island's beach or a rock.
const OPEN_WATER_DEPTH := 1.4
## Rays look down from this high to this deep, which covers everything
## from the tops of the rocks to the seabed.
const RAY_TOP := 10.0
const RAY_BOTTOM := -20.0
## A ray may pass through this many floating things (bottles, cannonballs)
## before giving up.
const MAX_FLOATING_IN_THE_WAY := 4


## True if `spot` is over open sea: looks straight down for the seabed and
## checks it's deep enough. Floating things (cannonballs, bottles) are
## looked past; off the edge of the world counts as not open water.
static func is_open_water(node: Node3D, spot: Vector3) -> bool:
	var space := node.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(spot.x, RAY_TOP, spot.z), Vector3(spot.x, RAY_BOTTOM, spot.z))
	for attempt in MAX_FLOATING_IN_THE_WAY + 1:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return false  # off the edge of the world
		if hit.collider is RigidBody3D:
			query.exclude = query.exclude + [hit.rid]  # something floating: look past it
			continue
		return hit.position.y < -OPEN_WATER_DEPTH
	return false


## True if `spot` is open water AND so are eight points in a ring
## `clearance` away from it, so whatever goes there isn't hugging a rock
## or the beach.
static func has_room(node: Node3D, spot: Vector3, clearance: float) -> bool:
	if not is_open_water(node, spot):
		return false
	for i in 8:
		var angle := TAU * i / 8.0
		if not is_open_water(node, spot + Vector3(sin(angle), 0.0, cos(angle)) * clearance):
			return false
	return true


## True if every ship is at least `distance` away from `spot`, measured flat
## on the water (heights are ignored).
static func is_away_from_ships(node: Node, spot: Vector3, distance: float) -> bool:
	for ship: Node3D in node.get_tree().get_nodes_in_group("ships"):
		if flat_distance(ship.global_position, spot) < distance:
			return false
	return true


## Distance between two points seen from above (heights are ignored).
static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

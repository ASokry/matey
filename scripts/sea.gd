class_name Sea
## The sea's size and helpers for picking a spot of open water (bottles,
## kraken, whirlpool, storm). Ships use their own stricter check
## (is_deep_water in boat.gd).
##
## HOW TO USE
##   Nothing to add to a scene; call from any node, e.g.
##       if Sea.has_room(self, spot, 2.0): ...
##   (the node is only needed to reach the physics world and the ships).

## The sea is a square this far from its middle to each wall (sea_walls.gd).
## In main.tscn the Ground, its collision, the Water and the WaterVolume are
## 2 x HALF_SIZE across to match: change them together.
const HALF_SIZE := 90.0
## Random spots on the sea keep at least this far inside the walls.
const EDGE_MARGIN := 8.0
## So random spots are within this distance of the middle.
const SPOT_EXTENT := HALF_SIZE - EDGE_MARGIN

## The open seabed is 1.5 below the water; shallower is beach or rock.
const OPEN_WATER_DEPTH := 1.4
## Rays look down from this high to this deep (rock tops to seabed).
const RAY_TOP := 10.0
const RAY_BOTTOM := -20.0
## Floating things (bottles, cannonballs) a ray may look past before giving up.
const MAX_FLOATING_IN_THE_WAY := 4


## True if the seabed straight below `spot` is deep enough. Floating things
## are looked past; off the edge of the world counts as not open water.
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


## True if `spot` and eight points in a ring `clearance` around it are all
## open water, so whatever goes there isn't hugging a rock or the beach.
static func has_room(node: Node3D, spot: Vector3, clearance: float) -> bool:
	if not is_open_water(node, spot):
		return false
	for i in 8:
		var angle := TAU * i / 8.0
		if not is_open_water(node, spot + Vector3(sin(angle), 0.0, cos(angle)) * clearance):
			return false
	return true


## True if every ship is at least `distance` from `spot`, measured flat.
static func is_away_from_ships(node: Node, spot: Vector3, distance: float) -> bool:
	for ship: Node3D in node.get_tree().get_nodes_in_group("ships"):
		if flat_distance(ship.global_position, spot) < distance:
			return false
	return true


## Distance between two points seen from above (heights are ignored).
static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

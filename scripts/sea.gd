class_name Sea
## The sea's size and helpers for picking a spot of open water (bottles,
## kraken, whirlpool, storm), and for where a new ship sails in from the
## edge (French ship, Royal fleet). Ships use their own stricter check
## (is_deep_water in boat.gd).
##
## HOW TO USE
##   Nothing to add to a scene; call from any node, e.g.
##       if Sea.has_room(self, spot, 2.0): ...
##   (the node is only needed to reach the physics world and the ships).

## The sea's width when a seascape file doesn't say (seascapes/begin.txt).
const DEFAULT_SIZE := 180.0
## Random spots on the sea keep at least this far inside the walls.
const EDGE_MARGIN := 8.0

## The sea is a square this far from its middle to each wall (sea_walls.gd).
## Set by seascape.gd from the seascape file's "sea size" as each battle
## starts, before the walls are built.
static var half_size := DEFAULT_SIZE / 2.0


## The open seabed is 1.5 below the water; shallower is beach or rock.
const OPEN_WATER_DEPTH := 1.4
## Rays look down from this high to this deep (rock tops to seabed).
const RAY_TOP := 10.0
const RAY_BOTTOM := -20.0
## Floating things (bottles, cannonballs) a ray may look past before giving up.
const MAX_FLOATING_IN_THE_WAY := 4


## How far from the middle a random spot on the sea may be, so it keeps
## EDGE_MARGIN inside the walls.
static func spot_extent() -> float:
	return half_size - EDGE_MARGIN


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


# =============================================================================
# SAILING IN FROM THE EDGE
# =============================================================================

# Spots along each wall are tried this far apart, this far inside it.
const ENTRY_STEP := 3.0
const ENTRY_INSIDE := 5.0
const WALLS := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]


## Where a new ship can sail in: the spot just inside a wall nearest `near`
## with `room` of open water round it and no ship within `away`. Returns
## {spot, inward (the way into the sea), side (the wall, as a direction out
## of the sea)}, or {} if there's none. `sides` limits which walls (empty:
## all four).
static func find_entry(node: Node3D, near: Vector3, room: float, away: float, sides: Array = []) -> Dictionary:
	var best := {}
	var best_distance := INF
	for side: Vector3 in (sides if not sides.is_empty() else WALLS):
		var along := Vector3(absf(side.z), 0.0, absf(side.x))
		var reach := half_size - ENTRY_INSIDE
		var offset := -reach
		while offset <= reach:
			var spot := side * reach + along * offset
			offset += ENTRY_STEP
			var distance := flat_distance(spot, near)
			if distance >= best_distance:
				continue
			if has_room(node, spot, room) and is_away_from_ships(node, spot, away):
				best = {"spot": spot, "inward": -side, "side": side}
				best_distance = distance
	return best


## The turn (rotation.y) that points a ship's bow (-Z) along `direction`.
static func facing(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## The middle of the players' ships still afloat (the middle of the sea if none).
static func players_middle(node: Node) -> Vector3:
	var total := Vector3.ZERO
	var count := 0
	for ship in node.get_tree().get_nodes_in_group("ships"):
		if ship.player > 0 and not ship.sinking:
			total += ship.global_position
			count += 1
	if count == 0:
		return Vector3.ZERO
	total /= count
	total.y = 0.0
	return total

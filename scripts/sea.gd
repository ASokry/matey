class_name Sea
## The sea's size, plus helpers for finding open water (bottles, kraken,
## whirlpool, storm, computer captains) and where a new ship sails in from
## the edge. Ships keep afloat by their own stricter check (boat.gd).
##
## HOW TO USE
##   Nothing to add to a scene; call from any node, e.g.
##       if Sea.has_room(self, spot, 2.0): ...
##   (the node is only used to reach the physics world and the ships).
##
## SEPARATE SEAS
##   With two players in different seascapes, each sea is a whole battle of
##   its own (game_mode.gd): the main scene, plus an extra copy in its own
##   3D world. Everything in a sea finds the ships, kraken, wind and the rest
##   of ITS sea with nodes() and first() instead of the whole scene tree.

## The sea's width when a seascape file doesn't say (seascapes/begin.txt).
const DEFAULT_SIZE := 180.0
## Random spots on the sea keep at least this far inside the walls.
const EDGE_MARGIN := 8.0

## The open seabed is 1.5 below the water; seabed shallower than this is
## beach or rock.
const OPEN_WATER_DEPTH := 1.4
## Rays look down from this high to this deep (rock tops to seabed).
const RAY_TOP := 10.0
const RAY_BOTTOM := -20.0
## Floating things (bottles, cannonballs) a ray may look past before giving up.
const MAX_FLOATING_IN_THE_WAY := 4

## Distance from the middle of each sea to its walls (sea_walls.gd), by its
## 3D world. Set by seascape.gd from the seascape file's "sea size" before
## the walls are built.
static var half_sizes := {}


## The group of extra seas' holders (game_mode.gd), each a SubViewport with
## a 3D world of its own.
const EXTRA_SEAS := "extra_seas"


## The 3D world `node` is in: each sea has its own.
static func world_of(node: Node) -> World3D:
	var viewport := node.get_viewport() if node.is_inside_tree() else null
	return viewport.find_world_3d() if viewport else null


## Every node in `group` in the same sea as `node`.
static func nodes(node: Node, group: StringName) -> Array[Node]:
	var world := world_of(node)
	var found: Array[Node] = []
	for other in node.get_tree().get_nodes_in_group(group):
		if world_of(other) == world:
			found.append(other)
	return found


## The first node in `group` in the same sea as `node`, or null.
static func first(node: Node, group: StringName) -> Node:
	var world := world_of(node)
	for other in node.get_tree().get_nodes_in_group(group):
		if world_of(other) == world:
			return other
	return null


## The holder of the extra sea `node` is in, or null in the main sea.
static func holder_of(node: Node) -> SubViewport:
	var viewport := node.get_viewport() if node.is_inside_tree() else null
	if viewport and viewport.is_in_group(EXTRA_SEAS):
		return viewport as SubViewport
	return null


## True if `node` is in an extra sea, not the main scene's.
static func is_extra(node: Node) -> bool:
	return holder_of(node) != null


## The top node of `node`'s sea (its copy of the main scene), where effects
## such as splashes are added.
static func scene_of(node: Node) -> Node:
	var holder := holder_of(node)
	if holder and holder.get_child_count() > 0:
		return holder.get_child(0)
	return node.get_tree().current_scene


## Distance from the middle of `node`'s sea to each wall.
static func half_size(node: Node) -> float:
	return half_sizes.get(world_of(node), DEFAULT_SIZE / 2.0)


## How far from the middle a random spot on `node`'s sea may be, so it
## keeps EDGE_MARGIN inside the walls.
static func spot_extent(node: Node) -> float:
	return half_size(node) - EDGE_MARGIN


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
	for ship: Node3D in nodes(node, "ships"):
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
	var reach := half_size(node) - ENTRY_INSIDE
	for side: Vector3 in (sides if not sides.is_empty() else WALLS):
		var along := Vector3(absf(side.z), 0.0, absf(side.x))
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
	for ship in nodes(node, "ships"):
		if ship.player > 0 and not ship.sinking:
			total += ship.global_position
			count += 1
	if count == 0:
		return Vector3.ZERO
	total /= count
	total.y = 0.0
	return total

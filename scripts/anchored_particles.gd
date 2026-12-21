class_name AnchoredParticles
extends Node
## Keeps a ship's particles (its foam trail, damage smoke and flames) where
## they were let go, like world-space particles, but lets the whole lot be
## moved at once: when the main sea is swapped for the next seascape
## (game_mode.gd's swap_sea), the ship and everything round it move into
## the new sea's place, and the trail behind it goes with them instead of
## being left in the old spot.
##
## How: the particles become local to their own node, which stays put in the
## world (top level); each frame the emitter's spot is set to where it
## would be on the ship (the process material's emission offset).
##
## HOW TO USE
##   AnchoredParticles.anchor(particles) once the particles are in the tree
##   (boat.gd does its Trail, damage_look.gd its smoke and flames). To move
##   them: shift(transform), or GameMode's swap_sea does it for its ships.

## The group every helper is in, so a swap can find a ship's particles.
const GROUP := "anchored_particles"
# Big enough for any sea (seascape.gd's MAX_SIZE is 400 across): the
# particles' node never moves with the ship, so its box has to cover them all.
const SEEN_BOX := AABB(Vector3(-2000, -50, -2000), Vector3(4000, 100, 4000))

var particles: GPUParticles3D
## The node the particles came from (the ship, or its damage look): they're
## let go where it carries them.
var follow: Node3D
# Where the emitter sat on `follow` before it was anchored.
var spot_on_follow := Vector3.ZERO


## Anchors `particles` (in the tree) where they are, and returns the helper.
static func anchor(new_particles: GPUParticles3D) -> AnchoredParticles:
	var helper := AnchoredParticles.new()
	helper.particles = new_particles
	helper.follow = new_particles.get_parent() as Node3D
	helper.spot_on_follow = new_particles.position
	var scale := new_particles.global_basis.get_scale()  # flames are drawn smaller
	if new_particles.process_material:
		new_particles.process_material = new_particles.process_material.duplicate()  # its own offset
	new_particles.local_coords = true
	new_particles.top_level = true
	new_particles.global_transform = Transform3D(Basis.from_scale(scale), Vector3.ZERO)
	new_particles.visibility_aabb = SEEN_BOX
	helper.add_to_group(GROUP)
	new_particles.add_child(helper)
	helper.place_emitter()
	return helper


func _process(_delta: float) -> void:
	place_emitter()


# Lets the next particles go where the emitter would be on the ship now.
func place_emitter() -> void:
	var material := particles.process_material as ParticleProcessMaterial
	if material == null or not is_instance_valid(follow):
		return
	var spot := follow.global_transform * spot_on_follow
	material.emission_shape_offset = particles.global_transform.affine_inverse() * spot


## Moves the particles already let go (and the emitter) by `move`.
func shift(move: Transform3D) -> void:
	particles.global_transform = move * particles.global_transform
	place_emitter()


## True if these particles belong to `ship` (its own, or its damage look's).
func belongs_to(ship: Node) -> bool:
	return is_instance_valid(follow) and (follow == ship or ship.is_ancestor_of(follow))

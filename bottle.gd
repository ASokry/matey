extends RigidBody3D
## A message in a bottle, bobbing on the water. The first ship to touch it
## picks it up and is repaired by one hit, even past full health (see
## heal() in boat.gd).
##
## FLOATING
##   Nothing special is needed: the WaterVolume pushes physics objects up
##   while they're under the surface, so the bottle floats like cannonballs do.
##
## STANDING OUT
##   So players notice it from the battle camera, the bottle has a beam of
##   golden light rising straight up from it and a warm glow on the water,
##   both gently pulsing. The beam stays upright however the bottle rolls.
##
## PICKING IT UP
##   A ship's hitbox notices the bottle touching it and calls pick_up().
##
## HOW TO USE
##   bottle.tscn is the finished bottle; bottle_spawner.gd drops one into the
##   sea during the game.

## How many hits of damage it repairs.
@export var repair := 1

# The "+1" that floats up when it's picked up: how far it rises and how
# long it takes.
const POPUP_RISE := 1.5
const POPUP_TIME := 1.2

# The light beam and glow (see STANDING OUT above).
const BEAM_COLOR := Color(1.0, 0.85, 0.3)
const BEAM_HEIGHT := 8.0
const BEAM_WIDTH := 0.3
const GLOW_ENERGY := 2.0
const GLOW_RANGE := 3.0
# Seconds for one pulse, bright to dim and back.
const PULSE_TIME := 1.6

var taken := false
var beam: MeshInstance3D
var glow: OmniLight3D


func _ready() -> void:
	add_to_group("pickups")
	make_beacon()


# Keep the beam and glow standing straight up over the bottle while it bobs
# and rolls (they don't turn with it; see make_beacon).
func _process(_delta: float) -> void:
	beam.global_position = global_position + Vector3.UP * (BEAM_HEIGHT / 2.0)
	glow.global_position = global_position + Vector3.UP * 0.5


# Builds the beam of light and the glow, and sets them pulsing.
func make_beacon() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # lit or not, same colour
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD  # adds light: looks like a glow
	material.albedo_color = Color(BEAM_COLOR, 0.5)
	var mesh := CylinderMesh.new()
	mesh.top_radius = BEAM_WIDTH * 0.3  # fades to a point at the top
	mesh.bottom_radius = BEAM_WIDTH
	mesh.height = BEAM_HEIGHT
	mesh.radial_segments = 8
	mesh.material = material
	beam = MeshInstance3D.new()
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level = true  # positioned by hand in _process, never tilted
	add_child(beam)

	glow = OmniLight3D.new()
	glow.light_color = BEAM_COLOR
	glow.light_energy = GLOW_ENERGY
	glow.omni_range = GLOW_RANGE
	glow.top_level = true
	add_child(glow)

	# Pulse: dim to half and back, forever (until it's picked up).
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(material, "albedo_color:a", 0.2, PULSE_TIME / 2.0)
	pulse.parallel().tween_property(glow, "light_energy", GLOW_ENERGY * 0.4, PULSE_TIME / 2.0)
	pulse.tween_property(material, "albedo_color:a", 0.5, PULSE_TIME / 2.0)
	pulse.parallel().tween_property(glow, "light_energy", GLOW_ENERGY, PULSE_TIME / 2.0)


# Shows or hides the beam and glow (the debug panel's "Bottle beacon" switch).
func set_beacon(on: bool) -> void:
	beam.visible = on
	glow.visible = on


# A ship has touched the bottle: repair it and remove the bottle.
func pick_up(ship: Node3D) -> void:
	if taken:
		return  # both ships touched it in the same moment: first one wins
	taken = true
	ship.heal(repair)
	show_popup(ship)
	Audio.play_sfx_3d("pickup", ship.global_position)
	queue_free()


# A green "+1" rising above the ship and fading out.
func show_popup(ship: Node3D) -> void:
	var label := Label3D.new()
	label.text = "+%d" % repair
	label.font_size = 96
	label.outline_size = 16
	label.modulate = Color(0.4, 1.0, 0.4)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED  # always faces the camera
	label.no_depth_test = true  # never hidden behind the sails
	get_parent().add_child(label)
	label.global_position = ship.global_position + Vector3.UP * 2.0
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + POPUP_RISE, POPUP_TIME)
	tween.tween_property(label, "modulate:a", 0.0, POPUP_TIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

extends RigidBody3D
## A message in a bottle bobbing on the water. The first ship to touch it
## (its hitbox calls pick_up) gets the bottle's effect:
##   RED    heal   : repairs one hit, with no maximum (spare health).
##   BLUE   speed  : doubles top speed for 30 seconds. Another one doubles
##                  it again and restarts the clock.
##   YELLOW shield : blocks every hit at first, then fewer and fewer as its
##                  30 seconds run out. Another one restarts it.
## Speed and shield make the ship glow in that colour (add_effect in boat.gd).
## bottle_spawner.gd drops them about 4 red to 2 blue to 1 yellow.
##
## It floats with no code (the WaterVolume pushes it up). An optional pulsing
## beam and glow in its colour stay upright as it rolls.
##
## HOW TO USE
##   bottle.tscn is the finished bottle; bottle_spawner.gd drops them in.

## The three kinds of bottle (see above).
enum Kind { HEAL, SPEED, SHIELD }

## Which kind this bottle is. Set before it's added to the scene.
@export var kind := Kind.HEAL
## How many hits of damage a red bottle repairs.
@export var repair := 1
## How long a blue or yellow bottle's effect lasts, in seconds.
@export var effect_time := 30.0

# Per kind: colour, effect name for boat.gd's add_effect (heal is instant, so
# none) and popup text.
const KIND_COLORS := [Color(1.0, 0.22, 0.18), Color(0.25, 0.55, 1.0), Color(1.0, 0.85, 0.2)]
const KIND_EFFECTS := ["", "speed", "shield"]
const KIND_POPUPS := ["+%d", "SPEED x%d!", "SHIELD!"]
# A red bottle gives the ship a quick red glow, this long, as it heals.
const HEAL_GLOW_TIME := 1.0
# How strongly the bottle model is tinted its colour (0 = not at all).
const BOTTLE_TINT := 0.6

# The popup that floats up on pickup: how far it rises and how long it takes.
const POPUP_RISE := 1.5
const POPUP_TIME := 1.2

# The beam and glow.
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
	tint_bottle()
	make_beacon()


func _process(_delta: float) -> void:
	if beam.visible:
		place_beacon()


# Keeps the beam and glow over the bottle (they're top_level, so they don't
# roll with it).
func place_beacon() -> void:
	beam.global_position = global_position + Vector3.UP * (BEAM_HEIGHT / 2.0)
	glow.global_position = global_position + Vector3.UP * 0.5


# Builds the beam of light and the glow, and sets them pulsing.
func make_beacon() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# See-through colour, not additive: additive washes out over the bright sea.
	material.albedo_color = Color(color(), 0.5)
	var mesh := CylinderMesh.new()
	mesh.top_radius = BEAM_WIDTH * 0.3  # fades to a point at the top
	mesh.bottom_radius = BEAM_WIDTH
	mesh.height = BEAM_HEIGHT
	mesh.radial_segments = 8
	mesh.material = material
	beam = MeshInstance3D.new()
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level = true  # placed by place_beacon(), never tilted
	add_child(beam)

	glow = OmniLight3D.new()
	glow.light_color = color()
	glow.light_energy = GLOW_ENERGY
	glow.omni_range = GLOW_RANGE
	glow.top_level = true
	add_child(glow)

	# Pulse dim and back, until it's picked up.
	var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	pulse.tween_property(material, "albedo_color:a", 0.25, PULSE_TIME / 2.0)
	pulse.parallel().tween_property(glow, "light_energy", GLOW_ENERGY * 0.4, PULSE_TIME / 2.0)
	pulse.tween_property(material, "albedo_color:a", 0.55, PULSE_TIME / 2.0)
	pulse.parallel().tween_property(glow, "light_energy", GLOW_ENERGY, PULSE_TIME / 2.0)


# Shows or hides the beam and glow (the debug panel's "Bottle beacon" switch).
func set_beacon(on: bool) -> void:
	beam.visible = on
	glow.visible = on
	if on:
		place_beacon()


# This kind's colour.
func color() -> Color:
	return KIND_COLORS[kind]


# Tints the model its kind's colour, on its own copy of each material so
# other bottles keep theirs.
func tint_bottle() -> void:
	var tint := Color.WHITE.lerp(color(), BOTTLE_TINT)
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var tinted := material.duplicate() as StandardMaterial3D
			tinted.albedo_color = tint
			part.set_surface_override_material(surface, tinted)


# A ship touched the bottle: give it the effect and remove the bottle.
func pick_up(ship: Node3D) -> void:
	if taken:
		return  # two ships touched it at once: first one wins
	taken = true
	match kind:
		Kind.HEAL:
			ship.heal(repair)
			ship.add_effect("repair", HEAL_GLOW_TIME, color())  # just a quick glow
		_:
			ship.add_effect(KIND_EFFECTS[kind], effect_time, color())
	show_popup(ship)
	Ranks.award(ship, "bottle")
	Audio.play_sfx_3d("pickup", ship.global_position)
	queue_free()


# "+1", "SPEED x2!" (x4 for two...) or "SHIELD!" in the bottle's colour,
# rising and fading above the ship.
func show_popup(ship: Node3D) -> void:
	var label := Label3D.new()
	var text: String = KIND_POPUPS[kind]
	match kind:
		Kind.HEAL:
			text = text % repair
		Kind.SPEED:
			var stacks: int = ship.effects.get("speed", {}).get("stacks", 1)  # none if sinking
			text = text % roundi(pow(ship.speed_boost, stacks))
	label.text = text
	label.font_size = 96
	label.outline_size = 16
	label.modulate = color()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED  # always faces the camera
	label.no_depth_test = true  # never hidden behind the sails
	get_parent().add_child(label)
	label.global_position = ship.global_position + Vector3.UP * 2.0
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + POPUP_RISE, POPUP_TIME)
	tween.tween_property(label, "modulate:a", 0.0, POPUP_TIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

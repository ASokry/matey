extends Node3D
## A passage to another seascape: a gap in the wall (sea_walls.gd leaves it
## open) between two striped posts, with the name of where it leads above.
## A player's own ship sailing into the gap takes that player there
## (GameMode.sail_through). Computer ships never go through.
##
## HOW TO USE
##   seascape.gd adds one for each "passage" line in a seascape file and
##   sets `passage` ({side, to, at, width}).

## How far inside the wall a ship has to come to sail through.
const TRIGGER_DEPTH := 3.0
const POST_HEIGHT := 4.0
const POST_RADIUS := 0.3
const POST_COLORS := [Color(0.85, 0.15, 0.1), Color(0.95, 0.95, 0.9)]
const STRIPES := 4
const SIGN_HEIGHT := 5.5
const GOLD := Color(1.0, 0.85, 0.3)

## {side, to, at, width}, from the seascape file (seascape.gd).
var passage: Dictionary

var out: Vector3  # the way the wall faces, out of the sea
var along: Vector3  # along the wall
# Ships that have sailed through already: {ship: true}.
var used := {}


func _ready() -> void:
	out = Seascape.SIDES[passage.side]
	along = Seascape.along_wall(out)
	position = Seascape.passage_spot(passage, Sea.half_size(self))
	if not passage.to in Seascape.seascape_names():
		push_warning("A passage leads to '%s', but there's no seascapes/%s.txt." % [passage.to, passage.to])
	for end in [-1.0, 1.0]:
		add_post(along * end * passage.width / 2.0)
	var label := Label3D.new()
	label.text = "To " + String(passage.to).capitalize()
	label.position = Vector3.UP * SIGN_HEIGHT - out * 1.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 96
	label.pixel_size = 0.01
	label.modulate = GOLD
	label.outline_size = 24
	label.outline_modulate = Color.BLACK
	add_child(label)


# A striped post standing in the water at `offset` from the gap's middle.
func add_post(offset: Vector3) -> void:
	var stripe_height := POST_HEIGHT / STRIPES
	for i in STRIPES:
		var stripe := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = POST_RADIUS
		mesh.bottom_radius = POST_RADIUS
		mesh.height = stripe_height
		var paint := StandardMaterial3D.new()
		paint.albedo_color = POST_COLORS[i % POST_COLORS.size()]
		mesh.material = paint
		stripe.mesh = mesh
		stripe.position = offset - out * POST_RADIUS + Vector3.UP * (stripe_height * (i + 0.5) - 1.0)
		add_child(stripe)


# Watches for a player's own ship coming into the gap.
func _physics_process(_delta: float) -> void:
	for ship in Sea.nodes(self, "ships"):
		if not GameMode.is_person(ship.player) or ship.captain != null or ship.sinking \
				or used.has(ship):
			continue
		var from_gap: Vector3 = ship.global_position - position
		var depth := -from_gap.dot(out)  # how far inside the wall
		if depth < TRIGGER_DEPTH and absf(from_gap.dot(along)) < passage.width / 2.0:
			used[ship] = true
			Sea.first(self, "game_mode").sail_through(passage, ship)
			return

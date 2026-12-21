extends Node3D
## A passage to another seascape: a gap in the wall (sea_walls.gd leaves it
## open).
## A player's own ship sailing out into the gap takes that player there
## (GameMode.sail_through); one sailing in through it (just arrived) doesn't.
## Computer ships never go through.
##
## HOW TO USE
##   seascape.gd adds one for each "passage" line in a seascape file and
##   sets `passage` ({side, to, at, width}).

## How far inside the wall a ship has to come to sail through: about on the
## wall line, so when the main sea swaps seascapes (game_mode.gd's swap_sea)
## the gap here and the gap there line up. (The wall's ends can stick into
## the gap a little, and stop a ship right on the line.)
const TRIGGER_DEPTH := 0.5
## A strip of seabed this long reaches out beyond the gap, so a ship can sail
## right through it (ships stop where there's no seabed, boat.gd).
const APRON_LENGTH := 6.0
# The seabed's top (main.tscn's Ground: a box 1 high at -2).
const SEABED_TOP := -1.5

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
	add_apron()


# The strip of seabed beyond the gap (APRON_LENGTH): solid, never seen.
func add_apron() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (along * passage.width + out * APRON_LENGTH + Vector3.UP * 1.0).abs()
	shape.shape = box
	body.add_child(shape)
	body.position = out * APRON_LENGTH / 2.0 + Vector3.UP * (SEABED_TOP - 0.5)
	add_child(body)


# Watches for a player's own ship coming into the gap.
func _physics_process(_delta: float) -> void:
	for ship in Sea.nodes(self, "ships"):
		if not GameMode.is_person(ship.player) or ship.captain != null or ship.sinking \
				or used.has(ship):
			continue
		if ship.velocity.dot(out) <= 0.0 and -ship.global_basis.z.dot(out) <= 0.0:
			continue  # neither moving nor facing out (just sailed in through it, say)
		var from_gap: Vector3 = ship.global_position - position
		var depth := -from_gap.dot(out)  # how far inside the wall
		if depth < TRIGGER_DEPTH and absf(from_gap.dot(along)) < passage.width / 2.0:
			used[ship] = true
			Sea.first(self, "game_mode").sail_through(passage, ship)
			return

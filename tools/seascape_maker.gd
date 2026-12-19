extends Control
## Seascape Maker: builds and edits seascapes (seascapes/*.txt) on a
## top-down map. Islands and rocks are outlined from their real models, land
## is drawn as land.gd builds it, and files are read with seascape.gd's own
## reader, so what it writes is a normal seascape file.
##
## HOW TO USE
##   Run tools/seascape_maker.tscn in the editor (Run Current Scene), or:
##     /Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/seascape_maker.tscn
##   The debug menu's "Open the Seascape Maker" button also opens it.
##   Pick a tool (Pick, Island, Rock A/B/C, Land, Ship 1/2 start, Passage),
##   edit the map, then Save. Each ship has one start: placing it again moves
##   it, and deleting it puts the ship back at its usual spot (drawn faintly).
##   A passage is a gap in a wall leading to another seascape: it sticks to
##   the nearest wall, and the Picked panel sets where it leads and its width.
##   "Save and play" starts a battle in it; "Back to the game" starts one in
##   the sea picked before.
##   It writes to seascapes/, so run it from the project, not an export.
##
## KEYS (with the map focused)
##   Q / E turn the picked piece, [ / ] resize it, Delete removes it (or the
##   picked land point). Enter finishes land, Esc cancels. Cmd/Ctrl+Z undoes.

const MapScript := preload("res://tools/seascape_map.gd")
const LandScript := preload("res://scripts/land.gd")
const FOLDER := "res://seascapes"
const MAIN_SCENE := "res://scenes/main.tscn"
# Written under the top notes; skipped when the file is opened.
const MADE_WITH := "Made with the Seascape Maker (tools/seascape_maker.tscn)."
const TITLE := "SEASCAPE: "
# Written under MADE_WITH on every save (and skipped when reading notes back).
const BY_HAND := "How to write one by hand: see begin.txt (islands and rocks) and coast.txt (land)."

## Island and rock kinds (seascape.gd's PIECES), in the order they're written.
const PIECE_KINDS := ["island", "rock a", "rock b", "rock c"]
## The ships' start kinds (seascape.gd), where each starts without one
## (main.tscn), and the gap to keep between a start and any piece's edge.
const START_KINDS := Seascape.START_KINDS
const DEFAULT_STARTS := {"start 1": Vector2(-4, 0), "start 2": Vector2(0, 0)}
const START_CLEARANCE := 4.0
## Passages (seascape.gd): the turn each side's passage is drawn at, so its
## outline points into the sea, and how deep the drawn gap is.
const PASSAGE := "passage"
const PASSAGE_TURNS := {"north": 0.0, "east": 90.0, "south": 180.0, "west": -90.0}
const PASSAGE_DEPTH := 4.0
const WIDTH_STEP := 2.0  # passage width per [ or ]
## A ship from above, bow up (-z), for drawing and picking a start.
const SHIP_OUTLINE := [Vector2(0, -1.8), Vector2(0.6, -0.8), Vector2(0.6, 1.5),
	Vector2(-0.6, 1.5), Vector2(-0.6, -0.8)]
const TURN_STEP := 15.0  # degrees, for Q and E
const SIZE_STEP := 0.1  # for [ and ]
const MIN_PIECE_SIZE := 0.3
const MAX_PIECE_SIZE := 4.0
const COPY_OFFSET := Vector2(8, 8)  # where Copy puts the copy
const MAX_UNDO := 100
const ROCK_HINT := "Click the map to place rocks. Right-click or Esc goes back to Pick."
const HINTS := {
	"select": "Click an island, rock, land or ship start to pick it, and drag to move it. Q and E turn it, [ and ] size it, and Delete removes it.\nOn picked land, drag its points, double-click its edge to add a point, and right-click a point to remove it.\nDrag empty sea or right-drag to look around, and use the wheel to zoom. Hold Shift for fine steps.",
	"island": "Click the map to place islands. Right-click or Esc goes back to Pick.",
	"rock a": ROCK_HINT,
	"rock b": ROCK_HINT,
	"rock c": ROCK_HINT,
	"start 1": "Click the map to put Player 1's ship there. Q and E turn it; it faces up at first.",
	"start 2": "Click the map to put Player 2's ship there. Q and E turn it; it faces up at first.",
	"passage": "Click by a wall to put a passage to another seascape there. It sticks to the nearest wall. Pick where it leads and its width under Picked; [ and ] change the width.",
	"land": "Click round the shore, either way round. To finish, click the first point or press Enter. Right-click or Backspace takes off the last point, and Esc gives up.\nFor a coastline, take points out past the walls so the land runs off the edge of the sea (zoom out).",
}

# The seascape, in seascape.gd's read_seascape form: islands and rocks are
# {kind, x, z, turn, size}, land is {kind: "land", shore}.
var sea_size: float = Sea.DEFAULT_SIZE
var pieces: Array = []
var selected := -1  # the picked piece's index, or -1
var selected_point := -1  # the picked point of picked land, or -1
var tool := "select"  # "select", a PIECE_KINDS kind, or "land"
var new_shore := PackedVector2Array()  # the land being drawn
var outlines := {}  # kind -> top-down outline at size 1, turn 0
var undo_stack: Array = []
var opened_name := ""  # the seascape opened from seascapes/, or "" for a new one
var changed := false  # anything not saved yet
var picked_seascape := 0  # the Open list's pick, restored if a switch is cancelled
var on_confirm := Callable()  # run when the confirm dialog's OK is pressed
var updating := false  # true while code fills the fields, so it isn't an edit

var map: Control
var seascape_picker: OptionButton
var name_edit: LineEdit
var notes_edit: TextEdit
var size_box: SpinBox
var tool_buttons := {}
var hint: Label
var picked_title: Label
var x_box: SpinBox
var z_box: SpinBox
var turn_box: SpinBox
var piece_size_box: SpinBox
var passage_row: Control  # "Leads to" and width, shown for a passage
var passage_to: OptionButton
var passage_width: SpinBox
var picked_buttons: HBoxContainer
var checks: Label
var status: Label
var confirm: ConfirmationDialog


func _ready() -> void:
	measure_pieces()
	build_ui()
	refresh_seascape_picker()
	new_seascape()
	set_tool("select")


# =============================================================================
# THE SEASCAPE
# =============================================================================

func new_seascape() -> void:
	opened_name = ""
	name_edit.text = ""
	notes_edit.text = ""
	sea_size = Sea.DEFAULT_SIZE
	pieces = []
	undo_stack.clear()
	after_load()
	set_status("A new, empty sea. Add islands, rocks and land, give it a name, then Save.")


func open_seascape(sea_name: String) -> void:
	var path := path_of(sea_name)
	if not FileAccess.file_exists(path):
		set_status("Can't open %s." % path, true)
		return
	var plan := Seascape.read_seascape(path)  # the game's own reader
	opened_name = sea_name
	name_edit.text = sea_name
	sea_size = plan["size"]
	pieces = []
	for piece: Dictionary in plan["pieces"]:
		pieces.append(piece.duplicate(true))
	sync_passages()
	notes_edit.text = read_notes(path)
	undo_stack.clear()
	after_load()
	refresh_seascape_picker()
	set_status("Opened %s. Notes among the pieces aren't kept when it's saved; the notes at the top are." % path)


# The comment lines at the top of the file, minus the title and MADE_WITH.
func read_notes(path: String) -> String:
	var notes := PackedStringArray()
	var file := FileAccess.open(path, FileAccess.READ)
	while file and not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line == "":
			if not notes.is_empty():
				notes.append("")
			continue
		if not line.begins_with("#"):
			break
		var note := line.trim_prefix("#")
		note = note.substr(1) if note.begins_with(" ") else note
		if note.to_upper().begins_with(TITLE) or note == MADE_WITH or note == BY_HAND:
			continue
		notes.append(note)
	return "\n".join(notes).strip_edges()


# After a new or opened seascape: nothing picked, panel and map refilled.
func after_load() -> void:
	selected = -1
	selected_point = -1
	new_shore = PackedVector2Array()
	show_sea_size()
	map.fit_view()  # does nothing until the map has a size
	refresh()
	changed = false


# The whole file: title and notes, sea size, land, islands, then rocks.
func seascape_text() -> String:
	var lines := PackedStringArray()
	var sea_name := clean_name(name_edit.text)
	lines.append("# " + TITLE + (sea_name.to_upper() if sea_name != "" else "NEW"))
	if notes_edit.text.strip_edges() != "":
		for note in notes_edit.text.strip_edges().split("\n"):
			lines.append(("# " + note).strip_edges())
	lines.append("#")
	lines.append("# " + MADE_WITH)
	lines.append("# " + BY_HAND)
	lines.append("")
	lines.append("sea size " + number_text(sea_size))
	for kind: String in START_KINDS:
		var start := start_index(kind)
		if start >= 0:
			var piece: Dictionary = pieces[start]
			lines.append("%s %6s %6s %6s" % [kind, number_text(piece["x"]), number_text(piece["z"]),
				number_text(piece["turn"])])
	var wrote_passage := false
	for piece: Dictionary in pieces:
		if piece["kind"] == PASSAGE:
			if not wrote_passage:
				lines.append("")
				wrote_passage = true
			lines.append("passage %-5s %-10s %6s %6s" % [piece["side"], piece["to"],
				number_text(piece["at"]), number_text(piece["width"])])
	for piece: Dictionary in pieces:
		if piece["kind"] == "land":
			lines.append("")
			lines.append("land")
			for point: Vector2 in piece["shore"]:
				lines.append("  %6s %6s" % [number_text(point.x), number_text(point.y)])
			lines.append("end")
	# Islands, then all the rocks, each group after a blank line.
	var group := ""
	for kind: String in PIECE_KINDS:
		for piece: Dictionary in pieces:
			if piece["kind"] != kind:
				continue
			var piece_group := "island" if kind == "island" else "rock"
			if piece_group != group:
				lines.append("")
				group = piece_group
			lines.append("%-7s %6s %6s %6s  %s" % [kind, number_text(piece["x"]), number_text(piece["z"]),
				number_text(piece["turn"]), number_text(piece["size"])])
	return "\n".join(lines) + "\n"


func save(then_play: bool) -> void:
	finish_land()
	var sea_name := clean_name(name_edit.text)
	if sea_name == "":
		set_status("Give the seascape a name first.", true)
		return
	name_edit.text = sea_name
	var write := func() -> void: write_seascape(sea_name, then_play)
	if sea_name != opened_name and FileAccess.file_exists(path_of(sea_name)):
		ask("There's already a seascape called \"%s\". Replace it?" % sea_name, write)
	else:
		write.call()


func write_seascape(sea_name: String, then_play: bool) -> void:
	var file := FileAccess.open(path_of(sea_name), FileAccess.WRITE)
	if file == null:
		set_status("Can't write %s (%s). Run the Seascape Maker from the project, not an export."
			% [path_of(sea_name), error_string(FileAccess.get_open_error())], true)
		return
	file.store_string(seascape_text())
	file.close()
	opened_name = sea_name
	changed = false
	refresh_seascape_picker()
	set_status("Saved %s." % path_of(sea_name))
	if then_play:
		# A battle in this sea, for this run only (not saved). Story mode
		# off, since a story could pick another sea.
		GameMode.story = false
		GameMode.seascape_name = sea_name
		get_tree().change_scene_to_file(MAIN_SCENE)


# Leaves for a battle, asking first if there are changes not saved.
func back_to_game() -> void:
	var go := func() -> void: get_tree().change_scene_to_file(MAIN_SCENE)
	if changed:
		ask("This seascape has changes that aren't saved. Leave anyway?", go)
	else:
		go.call()


# =============================================================================
# EDITING (called by the map, seascape_map.gd, and the side panel)
# =============================================================================

func set_tool(new_tool: String) -> void:
	if tool == "land" and new_tool != "land":
		finish_land()
	tool = new_tool
	for key: String in tool_buttons:
		tool_buttons[key].set_pressed_no_signal(key == tool)
	hint.text = HINTS[tool]
	map.queue_redraw()


func pick(index: int) -> void:
	selected = index
	selected_point = -1
	refresh_picked()
	map.queue_redraw()


func pick_point(index: int) -> void:
	selected_point = index
	refresh_picked()
	map.queue_redraw()


## The island or rock under `world`, else the land, else -1. Later pieces
## are on top, so they're tried first.
func piece_at(world: Vector2) -> int:
	for i in range(pieces.size() - 1, -1, -1):
		if pieces[i]["kind"] != "land" and Geometry2D.is_point_in_polygon(world, outline_of(pieces[i])):
			return i
	for i in range(pieces.size() - 1, -1, -1):
		if pieces[i]["kind"] == "land" and Geometry2D.is_point_in_polygon(world, pieces[i]["shore"]):
			return i
	return -1


## The point of the picked land within `reach` of `world`, or -1.
func point_near(world: Vector2, reach: float) -> int:
	if not is_land(selected):
		return -1
	var shore: PackedVector2Array = pieces[selected]["shore"]
	var best := -1
	var best_distance := INF
	for i in shore.size():
		var distance := shore[i].distance_to(world)
		if distance <= reach and distance < best_distance:
			best = i
			best_distance = distance
	return best


## Adds a point on the picked land's edge nearest `world` (within `reach`),
## picks it and returns its index; -1 if no edge is that near.
func insert_point_near(world: Vector2, reach: float) -> int:
	if not is_land(selected):
		return -1
	var shore: PackedVector2Array = pieces[selected]["shore"]
	for i in shore.size():
		var next := shore[(i + 1) % shore.size()]
		var on_edge := Geometry2D.get_closest_point_to_segment(world, shore[i], next)
		if on_edge.distance_to(world) <= reach:
			remember()
			shore.insert(i + 1, on_edge.snapped(Vector2.ONE))
			pieces[selected]["shore"] = shore
			selected_point = i + 1
			edited()
			return i + 1
	return -1


# An island or rock's middle, or a land's first point.
func piece_position(index: int) -> Vector2:
	var piece: Dictionary = pieces[index]
	if piece["kind"] == "land":
		return piece["shore"][0]
	return Vector2(piece["x"], piece["z"])


# Moves the picked piece (a whole land moves with its first point).
func move_selected_to(where: Vector2) -> void:
	if selected < 0:
		return
	var piece: Dictionary = pieces[selected]
	if piece["kind"] == "land":
		var shift := where - piece_position(selected)
		var shore: PackedVector2Array = piece["shore"]
		for i in shore.size():
			shore[i] += shift
		piece["shore"] = shore
	elif piece["kind"] == PASSAGE:
		snap_passage(piece, where)
	else:
		piece["x"] = where.x
		piece["z"] = where.y
	edited()


func move_point(where: Vector2) -> void:
	if is_land(selected) and selected_point >= 0:
		var shore: PackedVector2Array = pieces[selected]["shore"]
		shore[selected_point] = where
		pieces[selected]["shore"] = shore
		edited()


# A drag is one undo step; a click that moved nothing drops it again.
func start_drag() -> void:
	remember()


func end_drag(moved: bool) -> void:
	if not moved and not undo_stack.is_empty():
		undo_stack.pop_back()


func add_piece(kind: String, where: Vector2) -> void:
	remember()
	var start := start_index(kind) if kind in START_KINDS else -1
	if start >= 0:  # one start per ship: move it
		pieces[start]["x"] = where.x
		pieces[start]["z"] = where.y
		selected = start
		selected_point = -1
		edited()
		return
	if kind == PASSAGE:
		var passage := {"kind": PASSAGE, "side": "north", "to": default_passage_target(),
			"at": 0.0, "width": Seascape.PASSAGE_WIDTH}
		snap_passage(passage, where)
		pieces.append(passage)
	else:
		pieces.append({"kind": kind, "x": where.x, "z": where.y, "turn": 0.0, "size": 1.0})
	selected = pieces.size() - 1
	selected_point = -1
	edited()


## Adds a point to the land being drawn; clicking the first point finishes it.
func add_shore_point(where: Vector2, reach: float) -> void:
	if new_shore.size() >= 3 and where.distance_to(new_shore[0]) <= reach:
		finish_land()
		return
	new_shore.append(where)
	map.queue_redraw()


## Turns the land being drawn into a piece, or drops it if under 3 points.
func finish_land() -> void:
	if new_shore.size() >= 3:
		remember()
		pieces.append({"kind": "land", "shore": new_shore})
		selected = pieces.size() - 1
		selected_point = -1
		new_shore = PackedVector2Array()
		edited()
		set_tool("select")
	elif not new_shore.is_empty():
		new_shore = PackedVector2Array()
		set_status("Land needs at least 3 points; that one was dropped.", true)
	map.queue_redraw()


# Right-click: with Land, removes the last point drawn; with an island or
# rock tool, goes back to Pick; with Pick, removes the land point clicked.
func right_click(world: Vector2, reach: float) -> void:
	if tool == "land":
		if not new_shore.is_empty():
			new_shore.remove_at(new_shore.size() - 1)
			map.queue_redraw()
		return
	if tool != "select":
		set_tool("select")
		return
	var point := point_near(world, reach)
	if point >= 0:
		selected_point = point
		delete_picked()


## Removes the picked land point, or else the picked piece.
func delete_picked() -> void:
	if selected < 0:
		return
	remember()
	if is_land(selected) and selected_point >= 0:
		var shore: PackedVector2Array = pieces[selected]["shore"]
		if shore.size() <= 3:
			undo_stack.pop_back()
			set_status("Land needs at least 3 points. To remove the whole land, pick it and press Delete.", true)
			return
		shore.remove_at(selected_point)
		pieces[selected]["shore"] = shore
		selected_point = -1
	else:
		pieces.remove_at(selected)
		selected = -1
	edited()


func copy_picked() -> void:
	if selected < 0:
		return
	if is_start(selected):
		set_status("Each ship has just one start: drag it, or click with its tool, to move it.", true)
		return
	remember()
	var copy: Dictionary = pieces[selected].duplicate(true)
	if copy["kind"] == "land":
		var shore: PackedVector2Array = copy["shore"]
		for i in shore.size():
			shore[i] += COPY_OFFSET
		copy["shore"] = shore
	elif copy["kind"] == PASSAGE:
		snap_passage(copy, Vector2(copy["x"], copy["z"]) + COPY_OFFSET)
	else:
		copy["x"] += COPY_OFFSET.x
		copy["z"] += COPY_OFFSET.y
	pieces.append(copy)
	selected = pieces.size() - 1
	selected_point = -1
	edited()


func turn_picked(degrees: float) -> void:
	if selected >= 0 and not is_land(selected) and not is_passage(selected):
		remember()
		pieces[selected]["turn"] = wrapf(pieces[selected]["turn"] + degrees, -180.0, 180.0)
		edited()


func size_picked(by: float) -> void:
	if is_passage(selected):
		remember()
		var passage: Dictionary = pieces[selected]
		passage["width"] = clampf(passage["width"] + signf(by) * WIDTH_STEP, Seascape.MIN_PASSAGE_WIDTH, sea_size)
		snap_passage(passage, Vector2(passage["x"], passage["z"]))
		edited()
	elif selected >= 0 and not is_land(selected) and not is_start(selected):
		remember()
		pieces[selected]["size"] = clampf(pieces[selected]["size"] + by, MIN_PIECE_SIZE, MAX_PIECE_SIZE)
		edited()


# Pushes a copy of the seascape onto the undo stack.
func remember() -> void:
	var copy: Array = []
	for piece: Dictionary in pieces:
		var piece_copy := piece.duplicate(true)
		if piece.has("shore"):
			var shore: PackedVector2Array = piece["shore"]
			piece_copy["shore"] = shore.duplicate()
		copy.append(piece_copy)
	undo_stack.append({"size": sea_size, "pieces": copy})
	if undo_stack.size() > MAX_UNDO:
		undo_stack.pop_front()


func undo() -> void:
	if undo_stack.is_empty():
		set_status("Nothing to undo.")
		return
	var last: Dictionary = undo_stack.pop_back()
	sea_size = last["size"]
	pieces = last["pieces"]
	selected = -1
	selected_point = -1
	show_sea_size()
	edited()


# Puts sea_size in its box without counting it as an edit.
func show_sea_size() -> void:
	updating = true
	size_box.value = sea_size
	updating = false


# After any change: marks it unsaved, then refresh().
func edited() -> void:
	changed = true
	sync_passages()  # they stay on the walls when the sea is resized
	refresh()


# Refills the side panel and checks, and redraws the map.
func refresh() -> void:
	if selected >= pieces.size():
		selected = -1
	refresh_picked()
	refresh_checks()
	map.queue_redraw()


func is_land(index: int) -> bool:
	return index >= 0 and index < pieces.size() and pieces[index]["kind"] == "land"


func is_passage(index: int) -> bool:
	return index >= 0 and index < pieces.size() and pieces[index]["kind"] == PASSAGE


## Puts `passage` on the wall nearest `where`, centred as near `where` as
## its width allows, and works out where it's drawn.
func snap_passage(passage: Dictionary, where: Vector2) -> void:
	if absf(where.y) >= absf(where.x):
		passage["side"] = "north" if where.y < 0.0 else "south"
		passage["at"] = where.x
	else:
		passage["side"] = "west" if where.x < 0.0 else "east"
		passage["at"] = where.y
	passage["at"] = roundf(passage["at"])
	place_passage(passage)


# Works out a passage's x, z and turn (where it's drawn and picked) from
# its side and place along the wall, keeping its gap within the wall.
func place_passage(passage: Dictionary) -> void:
	var reach := maxf(sea_size / 2.0 - passage["width"] / 2.0, 0.0)
	passage["at"] = clampf(passage["at"], -reach, reach)
	var out: Vector3 = Seascape.SIDES[passage["side"]]
	var spot: Vector3 = out * sea_size / 2.0 + Seascape.along_wall(out) * passage["at"]
	passage["x"] = spot.x
	passage["z"] = spot.z
	passage["turn"] = PASSAGE_TURNS[passage["side"]]
	passage["size"] = 1.0


func sync_passages() -> void:
	for piece: Dictionary in pieces:
		if piece["kind"] == PASSAGE:
			place_passage(piece)


# Where a new passage leads at first: the first other seascape.
func default_passage_target() -> String:
	for sea in Seascape.seascape_names():
		if sea != clean_name(name_edit.text):
			return sea
	return ""


func is_start(index: int) -> bool:
	return index >= 0 and index < pieces.size() and pieces[index]["kind"] in START_KINDS


## The index of the `kind` start ("start 1" or "start 2"), or -1 if unplaced.
func start_index(kind: String) -> int:
	for i in pieces.size():
		if pieces[i]["kind"] == kind:
			return i
	return -1


## Where each ship starts: its placed start, else its usual spot.
func ship_starts() -> Array[Vector2]:
	var starts: Array[Vector2] = []
	for kind: String in START_KINDS:
		var start := start_index(kind)
		starts.append(piece_position(start) if start >= 0 else DEFAULT_STARTS[kind])
	return starts


# =============================================================================
# OUTLINES AND CHECKS
# =============================================================================

# Outlines each island and rock from above: the convex hull of its model's
# vertices, at size 1 and turn 0.
func measure_pieces() -> void:
	for kind: String in PIECE_KINDS:
		var scene: PackedScene = Seascape.PIECES[kind]
		var piece := scene.instantiate()
		var corners := PackedVector2Array()
		for part in piece.find_children("*", "MeshInstance3D", true, false):
			var mesh_part := part as MeshInstance3D
			if mesh_part.mesh == null:
				continue
			var to_piece := Transform3D.IDENTITY
			var node: Node = mesh_part
			while node != piece:
				to_piece = (node as Node3D).transform * to_piece
				node = node.get_parent()
			for corner in mesh_part.mesh.get_faces():
				var placed := to_piece * corner
				corners.append(Vector2(placed.x, placed.z))
		var outline := Geometry2D.convex_hull(corners)
		if outline.size() > 1:
			outline.remove_at(outline.size() - 1)  # the hull repeats its first point
		outlines[kind] = outline
		piece.free()
	for kind: String in START_KINDS:
		outlines[kind] = PackedVector2Array(SHIP_OUTLINE)


## An island or rock's outline on the sea (x, z), turned and sized as the
## game builds it (seascape.gd's add_piece).
func outline_of(piece: Dictionary) -> PackedVector2Array:
	if piece["kind"] == PASSAGE:  # the gap, reaching into the sea
		var half_width: float = piece["width"] / 2.0
		var gap := PackedVector2Array([Vector2(-half_width, -1.0), Vector2(half_width, -1.0),
			Vector2(half_width, PASSAGE_DEPTH), Vector2(-half_width, PASSAGE_DEPTH)])
		var turned := PackedVector2Array()
		for point in gap:
			turned.append(Vector2(piece["x"], piece["z"]) + point.rotated(deg_to_rad(piece["turn"])))
		return turned
	var placed := PackedVector2Array()
	var middle := Vector2(piece["x"], piece["z"])
	var turn := deg_to_rad(piece["turn"])
	for point: Vector2 in outlines.get(piece["kind"], PackedVector2Array()):
		placed.append(middle + (point * piece["size"]).rotated(turn))
	return placed


# Fills the Checks label with problems worth fixing before playing.
func refresh_checks() -> void:
	var found := PackedStringArray()
	var half := sea_size / 2.0
	var outside := 0
	var on_start := 0
	var starts := ship_starts()
	for start: Vector2 in starts:
		if absf(start.x) > half or absf(start.y) > half:
			found.append("A ship's start is outside the walls.")
	var names := Seascape.seascape_names()
	for piece: Dictionary in pieces:
		if piece["kind"] == PASSAGE:
			if not piece["to"] in names:
				found.append("A passage leads to '%s', which isn't a seascape." % piece["to"])
			elif piece["to"] == clean_name(name_edit.text):
				found.append("A passage leads to this same seascape.")
			var out: Vector3 = Seascape.SIDES[piece["side"]]
			var inside := Vector2(piece["x"], piece["z"]) - Vector2(out.x, out.z) * Seascape.ARRIVE_DEPTH
			for other: Dictionary in pieces:
				if other["kind"] == "land" and Geometry2D.is_point_in_polygon(inside, other["shore"]):
					found.append("A passage to %s opens onto land, so ships can't reach it." % piece["to"])
	for piece: Dictionary in pieces:
		if piece["kind"] in START_KINDS or piece["kind"] == PASSAGE:
			continue
		if piece["kind"] == "land":
			var shore: PackedVector2Array = piece["shore"]
			if Geometry2D.triangulate_polygon(shore).is_empty():
				found.append("A land's shore crosses itself (drawn in red), so it can't be built.")
			for start: Vector2 in starts:
				if Geometry2D.is_point_in_polygon(start, shore):
					on_start += 1
			continue
		if absf(piece["x"]) > half or absf(piece["z"]) > half:
			outside += 1
		var outline := outline_of(piece)
		for start: Vector2 in starts:
			if distance_to_outline(start, outline) < START_CLEARANCE:
				on_start += 1
				break
	if outside > 0:
		found.append("%d island(s) or rock(s) outside the walls." % outside)
	if on_start > 0:
		found.append("Something is on or right by a ship's start (the circles round the ships).")
	checks.text = "\n".join(found) if not found.is_empty() else "No problems found."
	checks.modulate = Color(1, 0.75, 0.4) if not found.is_empty() else Color(0.7, 1, 0.7)


# How far `point` is from the edge of `outline` (0 if it's inside).
func distance_to_outline(point: Vector2, outline: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(point, outline):
		return 0.0
	var nearest := INF
	for i in outline.size():
		var on_edge := Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])
		nearest = minf(nearest, point.distance_to(on_edge))
	return nearest


# =============================================================================
# THE SIDE PANEL
# =============================================================================

# Fills the Picked fields from the picked piece (or point).
func refresh_picked() -> void:
	updating = true
	var has_piece := selected >= 0 and selected < pieces.size()
	var land := is_land(selected)
	var has_point := land and selected_point >= 0
	x_box.get_parent().visible = has_piece and (not land or has_point)
	var passage := is_passage(selected)
	turn_box.get_parent().visible = has_piece and not land and not passage
	passage_row.visible = passage
	var start := is_start(selected)
	piece_size_box.visible = not start  # a ship's start has no size
	piece_size_box.get_parent().get_child(piece_size_box.get_index() - 1).visible = not start
	picked_buttons.visible = has_piece
	if not has_piece:
		picked_title.text = "Nothing picked"
	elif land:
		var shore: PackedVector2Array = pieces[selected]["shore"]
		picked_title.text = "Land, %d points" % shore.size()
		if has_point:
			picked_title.text += " (point %d picked)" % (selected_point + 1)
			x_box.value = shore[selected_point].x
			z_box.value = shore[selected_point].y
	else:
		var piece: Dictionary = pieces[selected]
		picked_title.text = "Player %s's ship start" % String(piece["kind"]).right(1) if start \
			else String(piece["kind"]).capitalize()
		if passage:
			picked_title.text = "Passage in the %s wall" % piece["side"]
			passage_to.clear()
			for sea in Seascape.seascape_names():
				passage_to.add_item(sea)
				if sea == piece["to"]:
					passage_to.select(passage_to.item_count - 1)
			passage_width.max_value = sea_size
			passage_width.value = piece["width"]
		x_box.value = piece["x"]
		z_box.value = piece["z"]
		turn_box.value = piece["turn"]
		piece_size_box.value = piece["size"]
	updating = false


func _on_field_changed(_value: float) -> void:
	if updating or selected < 0:
		return
	remember()
	if is_land(selected):
		if selected_point >= 0:
			var shore: PackedVector2Array = pieces[selected]["shore"]
			shore[selected_point] = Vector2(x_box.value, z_box.value)
			pieces[selected]["shore"] = shore
	elif is_passage(selected):
		var passage: Dictionary = pieces[selected]
		passage["width"] = passage_width.value
		snap_passage(passage, Vector2(x_box.value, z_box.value))
	else:
		var piece: Dictionary = pieces[selected]
		piece["x"] = x_box.value
		piece["z"] = z_box.value
		piece["turn"] = turn_box.value
		piece["size"] = piece_size_box.value
	edited()


func _on_passage_to_picked(index: int) -> void:
	if updating or not is_passage(selected):
		return
	remember()
	pieces[selected]["to"] = passage_to.get_item_text(index)
	edited()


func _on_size_changed(value: float) -> void:
	if updating:
		return
	remember()
	sea_size = value
	edited()


func refresh_seascape_picker() -> void:
	seascape_picker.clear()
	seascape_picker.add_item("New seascape")
	picked_seascape = 0
	for sea in Seascape.seascape_names():
		seascape_picker.add_item(sea)
		if sea == opened_name:
			picked_seascape = seascape_picker.item_count - 1
	seascape_picker.select(picked_seascape)


func _on_seascape_picked(index: int) -> void:
	var go := func() -> void:
		picked_seascape = index
		seascape_picker.select(index)
		if index == 0:
			new_seascape()
		else:
			open_seascape(seascape_picker.get_item_text(index))
	seascape_picker.select(picked_seascape)  # until it's done (or cancelled)
	if changed:
		ask("This seascape has changes that aren't saved. Throw them away?", go)
	else:
		go.call()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_Z and (key.ctrl_pressed or key.meta_pressed):
		undo()
	elif key.keycode == KEY_ESCAPE:
		new_shore = PackedVector2Array()  # drop any land being drawn
		set_tool("select")
		pick(-1)
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] and tool == "land":
		finish_land()
	elif key.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		if tool == "land":
			right_click(Vector2.ZERO, 0.0)
		else:
			delete_picked()
	elif key.keycode == KEY_Q:
		turn_picked(-TURN_STEP)
	elif key.keycode == KEY_E:
		turn_picked(TURN_STEP)
	elif key.keycode == KEY_BRACKETLEFT:
		size_picked(-SIZE_STEP)
	elif key.keycode == KEY_BRACKETRIGHT:
		size_picked(SIZE_STEP)
	else:
		return
	get_viewport().set_input_as_handled()


# =============================================================================
# SMALL HELPERS
# =============================================================================

func path_of(sea_name: String) -> String:
	return FOLDER.path_join(sea_name + ".txt")


# A safe file name: lower case, spaces as underscores.
func clean_name(text: String) -> String:
	var clean := ""
	for character in text.strip_edges().to_lower().replace(" ", "_"):
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") or character in "_-":
			clean += character
	return clean


# 12.0 -> "12", 0.95 -> "1" (tenths at most), -0.0 -> "0".
func number_text(value: float) -> String:
	var tenths := snappedf(value, 0.1)
	if is_equal_approx(tenths, roundf(tenths)):
		return str(int(roundf(tenths)))
	return String.num(tenths, 1)


func set_status(text: String, warning := false) -> void:
	status.text = text
	status.modulate = Color(1, 0.75, 0.4) if warning else Color.WHITE


func ask(question: String, action: Callable) -> void:
	on_confirm = action
	confirm.dialog_text = question
	confirm.popup_centered()


# =============================================================================
# BUILDING THE SCREEN
# =============================================================================

# A side panel on the left, the map filling the rest.
func build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font_size = 20
	var background := ColorRect.new()
	background.color = Color(0.08, 0.12, 0.18)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 470
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	scroll.add_child(margin)
	var panel := VBoxContainer.new()
	panel.add_theme_constant_override("separation", 6)
	margin.add_child(panel)

	heading(panel, "Seascape")
	seascape_picker = labelled(panel, "Open", OptionButton.new()) as OptionButton
	seascape_picker.item_selected.connect(_on_seascape_picked)
	name_edit = labelled(panel, "Name (the file in seascapes/)", LineEdit.new()) as LineEdit
	name_edit.placeholder_text = "my_sea"
	name_edit.text_changed.connect(func(_text): changed = true)
	notes_edit = labelled(panel, "Notes (written at the top of the file)", TextEdit.new()) as TextEdit
	notes_edit.custom_minimum_size.y = 80
	notes_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notes_edit.placeholder_text = "What this sea is like."
	notes_edit.text_changed.connect(func(): changed = true)
	size_box = labelled(panel, "Sea size (wall to wall, %d to %d)" % [Seascape.MIN_SIZE, Seascape.MAX_SIZE], SpinBox.new()) as SpinBox
	size_box.min_value = Seascape.MIN_SIZE
	size_box.max_value = Seascape.MAX_SIZE
	size_box.step = 10
	size_box.value_changed.connect(_on_size_changed)

	heading(panel, "Tools")
	var tool_grid := GridContainer.new()
	tool_grid.columns = 3
	panel.add_child(tool_grid)
	for entry in [["select", "Pick"], ["island", "Island"], ["land", "Land"],
			["rock a", "Rock A"], ["rock b", "Rock B"], ["rock c", "Rock C"],
			["start 1", "Ship 1 start"], ["start 2", "Ship 2 start"], [PASSAGE, "Passage"]]:
		var tool_button := Button.new()
		tool_button.text = entry[1]
		tool_button.toggle_mode = true
		tool_button.focus_mode = Control.FOCUS_NONE
		tool_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tool_button.pressed.connect(set_tool.bind(entry[0]))
		tool_grid.add_child(tool_button)
		tool_buttons[entry[0]] = tool_button
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.65)
	hint.add_theme_font_size_override("font_size", 16)
	panel.add_child(hint)

	heading(panel, "Picked")
	picked_title = Label.new()
	panel.add_child(picked_title)
	var place_row := HBoxContainer.new()
	panel.add_child(place_row)
	x_box = number_field(place_row, "x", -2000, 2000, 0.1)
	z_box = number_field(place_row, "z", -2000, 2000, 0.1)
	var shape_row := HBoxContainer.new()
	panel.add_child(shape_row)
	turn_box = number_field(shape_row, "turn", -180, 180, 5)
	piece_size_box = number_field(shape_row, "size", MIN_PIECE_SIZE, MAX_PIECE_SIZE, 0.1)
	var passage_box := HBoxContainer.new()
	passage_row = passage_box
	panel.add_child(passage_box)
	var to_label := Label.new()
	to_label.text = "leads to"
	passage_box.add_child(to_label)
	passage_to = OptionButton.new()
	passage_to.focus_mode = Control.FOCUS_NONE
	passage_to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	passage_to.item_selected.connect(_on_passage_to_picked)
	passage_box.add_child(passage_to)
	passage_width = number_field(passage_box, "width", Seascape.MIN_PASSAGE_WIDTH, Seascape.MAX_SIZE, 1)
	picked_buttons = HBoxContainer.new()
	panel.add_child(picked_buttons)
	button(picked_buttons, "Copy", copy_picked)
	button(picked_buttons, "Delete", delete_picked)

	heading(panel, "Checks")
	checks = Label.new()
	checks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(checks)

	var file_buttons := HBoxContainer.new()
	panel.add_child(file_buttons)
	button(file_buttons, "Undo", undo)
	button(file_buttons, "Show whole sea", func(): map.fit_view())
	button(file_buttons, "Back to the game", back_to_game)
	var save_buttons := HBoxContainer.new()
	panel.add_child(save_buttons)
	button(save_buttons, "Save", save.bind(false))
	button(save_buttons, "Save and play", save.bind(true))
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status)

	map = MapScript.new()
	map.maker = self
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(map)

	confirm = ConfirmationDialog.new()
	confirm.confirmed.connect(func(): on_confirm.call())
	add_child(confirm)


func heading(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	parent.add_child(label)


func labelled(parent: Control, text: String, control: Control) -> Control:
	var label := Label.new()
	label.text = text
	label.modulate = Color(1, 1, 1, 0.8)
	parent.add_child(label)
	parent.add_child(control)
	return control


# A small label and number box side by side, for the Picked fields.
func number_field(parent: Control, text: String, low: float, high: float, step: float) -> SpinBox:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	var box := SpinBox.new()
	box.min_value = low
	box.max_value = high
	box.step = step
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.value_changed.connect(_on_field_changed)
	parent.add_child(box)
	return box


func button(parent: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE  # keys stay with the map
	made.pressed.connect(action)
	parent.add_child(made)
	return made

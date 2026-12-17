extends Control
## Seascape Maker: builds seascapes (seascapes/*.txt) on a map of the sea
## seen from above, and edits the ones there are. Everything comes from the
## game: the islands and rocks are outlined from their own models, land is
## drawn the way land.gd builds it, and files are read with seascape.gd's
## own reader. The file it writes is a normal seascape the game builds as is.
##
## HOW TO USE
##   Open tools/seascape_maker.tscn in the Godot editor and run it with Run
##   Current Scene (Cmd+R on a Mac, F6 on Windows). Or from a terminal in the
##   project folder:
##     /Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/seascape_maker.tscn
##   The debug menu's "Open the Seascape Maker" button opens it from a battle.
##   Pick a tool on the left (Pick, Island, Rock A/B/C, Land), work on the
##   map, then Save. "Save and play" also starts a battle in it;
##   "Back to the game" starts one in the sea picked before.
##   It writes into the project's seascapes/ folder, so it only works run
##   from the project (exports leave tools/ out).
##
## KEYS (with the map clicked)
##   Q / E turn the picked piece, [ / ] shrink and grow it, Delete removes it
##   (or the picked land point). Enter finishes a land, Esc stops what's
##   going on. Cmd+Z (Ctrl+Z) undoes.

const MapScript := preload("res://tools/seascape_map.gd")
const LandScript := preload("res://scripts/land.gd")
const FOLDER := "res://seascapes"
const MAIN_SCENE := "res://scenes/main.tscn"
# Written under the notes at the top of a file, and skipped when it's opened.
const MADE_WITH := "Made with the Seascape Maker (tools/seascape_maker.tscn)."
const TITLE := "SEASCAPE: "

## The kinds of island and rock (seascape.gd's PIECES), in the order they're written.
const PIECE_KINDS := ["island", "rock a", "rock b", "rock c"]
## Where the two ships start (main.tscn), and the room to keep clear round
## each, from the edge of anything nearby.
const SHIP_STARTS := [Vector2(-4, 0), Vector2(0, 0)]
const START_CLEARANCE := 4.0
const TURN_STEP := 15.0  # degrees, for Q and E
const SIZE_STEP := 0.1  # for [ and ]
const MIN_PIECE_SIZE := 0.3
const MAX_PIECE_SIZE := 4.0
const COPY_OFFSET := Vector2(8, 8)  # where Copy puts the copy
const MAX_UNDO := 100
const HINTS := {
	"select": "Click an island, rock or land to pick it, and drag to move it. Q and E turn it, [ and ] size it, and Delete removes it.\nOn picked land, drag its points, double-click its edge to add a point, and right-click a point to remove it.\nDrag empty sea or right-drag to look around, and use the wheel to zoom. Hold Shift for fine steps.",
	"island": "Click the map to place islands. Right-click or Esc goes back to Pick.",
	"rock a": "Click the map to place rocks. Right-click or Esc goes back to Pick.",
	"rock b": "Click the map to place rocks. Right-click or Esc goes back to Pick.",
	"rock c": "Click the map to place rocks. Right-click or Esc goes back to Pick.",
	"land": "Click round the shore, either way round. To finish, click the first point or press Enter. Right-click or Backspace takes off the last point, and Esc gives up.\nFor a coastline, take points out past the walls so the land runs off the edge of the sea (zoom out).",
}

# The seascape being made, in seascape.gd's read_seascape form: islands and
# rocks are {kind, x, z, turn, size}, land is {kind: "land", shore}.
var sea_size: float = Sea.DEFAULT_SIZE
var pieces: Array = []
var selected := -1  # the picked piece's index, or -1
var selected_point := -1  # the picked point of picked land, or -1
var tool := "select"  # "select", a PIECE_KINDS kind, or "land"
var new_shore := PackedVector2Array()  # the land being drawn
var outlines := {}  # kind -> its outline seen from above, at size 1, turn 0
var undo_stack: Array = []
var opened_name := ""
var changed := false
var picked_seascape := 0  # the Open list's pick
var on_confirm := Callable()
var updating := false  # filling in the Picked fields, so don't treat it as an edit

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
	notes_edit.text = read_notes(path)
	undo_stack.clear()
	after_load()
	refresh_seascape_picker()
	set_status("Opened %s. Notes among the pieces aren't kept when it's saved; the notes at the top are." % path)


# The notes at the top of the file, before the first line that isn't one.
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
		if note.to_upper().begins_with(TITLE) or note == MADE_WITH:
			continue
		notes.append(note)
	return "\n".join(notes).strip_edges()


# After a new or opened seascape: nothing picked, panel and map refilled.
func after_load() -> void:
	selected = -1
	selected_point = -1
	new_shore = PackedVector2Array()
	updating = true
	size_box.value = sea_size
	updating = false
	if map.fitted or map.size.x > 0:
		map.fit_view()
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
	lines.append("# How to write one by hand: see begin.txt (islands and rocks) and coast.txt (land).")
	lines.append("")
	lines.append("sea size " + number_text(sea_size))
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
		# A battle in this sea, for this run only (nothing saved): story mode
		# off, since a story could set a different sea.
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
## sit on top, so they're tried first.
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


## Adds a point to the picked land's edge where `world` is (within
## `reach`), picks it, and returns its index; -1 if no edge is that near.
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


# Where a piece is: an island or rock's middle, or a land's first point.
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


# A drag remembers the seascape first, so it can be undone in one go;
# a click that didn't move anything forgets it again.
func start_drag() -> void:
	remember()


func end_drag(moved: bool) -> void:
	if not moved and not undo_stack.is_empty():
		undo_stack.pop_back()


func add_piece(kind: String, where: Vector2) -> void:
	remember()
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


## Turns the land being drawn into a piece (if it has 3 points or more).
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


# Right-click: drawing land, takes off its last point; with an island or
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
	remember()
	var copy: Dictionary = pieces[selected].duplicate(true)
	if copy["kind"] == "land":
		var shore: PackedVector2Array = copy["shore"]
		for i in shore.size():
			shore[i] += COPY_OFFSET
		copy["shore"] = shore
	else:
		copy["x"] += COPY_OFFSET.x
		copy["z"] += COPY_OFFSET.y
	pieces.append(copy)
	selected = pieces.size() - 1
	selected_point = -1
	edited()


func turn_picked(degrees: float) -> void:
	if selected >= 0 and not is_land(selected):
		remember()
		pieces[selected]["turn"] = wrapf(pieces[selected]["turn"] + degrees, -180.0, 180.0)
		edited()


func size_picked(by: float) -> void:
	if selected >= 0 and not is_land(selected):
		remember()
		pieces[selected]["size"] = clampf(pieces[selected]["size"] + by, MIN_PIECE_SIZE, MAX_PIECE_SIZE)
		edited()


# Saves the seascape as it is, for Undo.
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
	updating = true
	size_box.value = sea_size
	updating = false
	edited()


# After any change: redraw, refill the side panel, recheck.
func edited() -> void:
	changed = true
	refresh()


func refresh() -> void:
	if selected >= pieces.size():
		selected = -1
	refresh_picked()
	refresh_checks()
	map.queue_redraw()


func is_land(index: int) -> bool:
	return index >= 0 and index < pieces.size() and pieces[index]["kind"] == "land"


# =============================================================================
# OUTLINES AND CHECKS
# =============================================================================

# Measures each island and rock from above: the outline round all of its
# model's corners, at size 1 and turn 0.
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


## An island or rock's outline on the sea (x, z), turned and sized as the
## game builds it (seascape.gd's add_piece).
func outline_of(piece: Dictionary) -> PackedVector2Array:
	var placed := PackedVector2Array()
	var middle := Vector2(piece["x"], piece["z"])
	var turn := deg_to_rad(piece["turn"])
	for point: Vector2 in outlines.get(piece["kind"], PackedVector2Array()):
		placed.append(middle + (point * piece["size"]).rotated(turn))
	return placed


# Things worth knowing before playing it.
func refresh_checks() -> void:
	var found := PackedStringArray()
	var half := sea_size / 2.0
	var outside := 0
	var on_start := 0
	for piece: Dictionary in pieces:
		if piece["kind"] == "land":
			var shore: PackedVector2Array = piece["shore"]
			if Geometry2D.triangulate_polygon(shore).is_empty():
				found.append("A land's shore crosses itself (drawn in red), so it can't be built.")
			for start: Vector2 in SHIP_STARTS:
				if Geometry2D.is_point_in_polygon(start, shore):
					on_start += 1
			continue
		if absf(piece["x"]) > half or absf(piece["z"]) > half:
			outside += 1
		var outline := outline_of(piece)
		for start: Vector2 in SHIP_STARTS:
			if distance_to_outline(start, outline) < START_CLEARANCE:
				on_start += 1
				break
	if outside > 0:
		found.append("%d island(s) or rock(s) outside the walls." % outside)
	if on_start > 0:
		found.append("Something is on or right by the ships' start (the circles in the middle).")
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
	turn_box.get_parent().visible = has_piece and not land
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
		picked_title.text = String(piece["kind"]).capitalize()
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
	else:
		var piece: Dictionary = pieces[selected]
		piece["x"] = x_box.value
		piece["z"] = z_box.value
		piece["turn"] = turn_box.value
		piece["size"] = piece_size_box.value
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
		if tool == "land" and not new_shore.is_empty():
			new_shore = PackedVector2Array()
			map.queue_redraw()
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
			["rock a", "Rock A"], ["rock b", "Rock B"], ["rock c", "Rock C"]]:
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

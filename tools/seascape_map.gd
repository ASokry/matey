extends Control
## The Seascape Maker's map: the sea from above, x right and z down (as the
## game's camera starts). Draws the maker's seascape and turns mouse input
## into edits on it.
##
## Mouse: left to pick, drag and place; wheel to zoom; right or middle drag,
## or left drag on empty sea, to pan. Positions snap to whole units, or 0.1
## with Shift.

const OUTSIDE := Color(0.05, 0.09, 0.14)
const SEA := Color(0.13, 0.36, 0.52)
const GRID := Color(1, 1, 1, 0.06)
const AXIS := Color(1, 1, 1, 0.18)
const WALL := Color(0.85, 0.88, 0.9)
const SAND := Color(0.93, 0.83, 0.6)
const SAND_EDGE := Color(0.72, 0.6, 0.38)
const GRASS := Color(0.36, 0.6, 0.3)
const ROCK := Color(0.55, 0.55, 0.6)
const ROCK_EDGE := Color(0.32, 0.32, 0.36)
const PICKED := Color(1.0, 0.85, 0.2)
const BAD := Color(1.0, 0.3, 0.25)
const START := Color(1, 1, 1, 0.55)
const PASSAGE := Color(1.0, 0.8, 0.25)
# Each ship's start, in its sail colour (main.tscn).
const SHIP_COLORS := {"start 1": Color(0.95, 0.95, 0.9), "start 2": Color(0.25, 0.5, 1.0)}
const SHIP_EDGE := Color(0.1, 0.1, 0.12)
const GRID_STEP := 10.0  # units between grid lines
const HANDLE := 6.0  # half the size of a land point's square, in pixels
const GRAB := 10.0  # grab distance for points and edges, in pixels
const ZOOM_STEP := 1.15
const MIN_SCALE := 0.2  # pixels per unit
const MAX_SCALE := 60.0
const FONT_SIZE := 18

var maker: Node  # seascape_maker.gd
var view_center := Vector2.ZERO  # the sea point in the middle of the map
var view_scale := 4.0  # pixels per unit
var fitted := false  # zoomed to the whole sea at least once
# What a held mouse button is doing: "", "piece", "point" or "pan".
var dragging := ""
var drag_offset := Vector2.ZERO  # from the mouse to the dragged piece
var drag_moved := false  # moved more than 4 pixels since the press
var press_position := Vector2.ZERO
var mouse_world := Vector2.ZERO  # the sea point under the mouse
var mouse_inside := false


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	mouse_entered.connect(func(): mouse_inside = true)
	mouse_exited.connect(func(): mouse_inside = false; queue_redraw())
	resized.connect(func(): if not fitted: fit_view())


## Zooms to show the whole sea.
func fit_view() -> void:
	if size.x < 1 or size.y < 1:
		return
	fitted = true
	view_center = Vector2.ZERO
	view_scale = minf(size.x, size.y) * 0.92 / maker.sea_size
	queue_redraw()


# Sea point (x, z) to map pixel, and back.
func to_screen(point: Vector2) -> Vector2:
	return size / 2.0 + (point - view_center) * view_scale


func to_world(point: Vector2) -> Vector2:
	return view_center + (point - size / 2.0) / view_scale


func screen_points(points: PackedVector2Array) -> PackedVector2Array:
	var on_screen := PackedVector2Array()
	for point in points:
		on_screen.append(to_screen(point))
	return on_screen


# Whole units, or tenths with Shift held.
func snap(point: Vector2, fine: bool) -> Vector2:
	return point.snapped(Vector2.ONE * (0.1 if fine else 1.0))


# =============================================================================
# DRAWING
# =============================================================================

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), OUTSIDE)
	var half: float = maker.sea_size / 2.0
	var sea_rect := Rect2(to_screen(Vector2(-half, -half)), Vector2.ONE * maker.sea_size * view_scale)
	draw_rect(sea_rect, SEA)
	draw_grid(half)
	var pieces: Array = maker.pieces
	for i in pieces.size():  # land first, so islands and rocks draw on top
		if pieces[i]["kind"] == "land":
			draw_land(pieces[i], i == maker.selected)
	for i in pieces.size():
		if not pieces[i]["kind"] in ["land", maker.PASSAGE]:
			draw_piece(pieces[i], i == maker.selected, 1.0)
	draw_starts()
	draw_rect(sea_rect, WALL, false, 3.0)
	for i in pieces.size():  # passages over the wall they cut
		if pieces[i]["kind"] == maker.PASSAGE:
			draw_piece(pieces[i], i == maker.selected, 1.0)
	if mouse_inside and (maker.tool in maker.PIECE_KINDS or maker.tool in maker.START_KINDS):  # faint preview
		draw_piece({"kind": maker.tool, "x": mouse_world.x, "z": mouse_world.y, "turn": 0.0, "size": 1.0}, false, 0.5)
	if mouse_inside and maker.tool == maker.PASSAGE:
		var preview := {"kind": maker.PASSAGE, "to": "", "width": Seascape.PASSAGE_WIDTH}
		maker.snap_passage(preview, mouse_world)
		draw_piece(preview, false, 0.5)
	draw_new_shore()
	if mouse_inside:
		var where := "x %s   z %s" % [maker.number_text(mouse_world.x), maker.number_text(mouse_world.y)]
		draw_string(get_theme_default_font(), Vector2(12, size.y - 12), where,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


# Lines every GRID_STEP units, brighter through the centre.
func draw_grid(half: float) -> void:
	var value := -floorf(half / GRID_STEP) * GRID_STEP
	while value <= half:
		var color := AXIS if is_zero_approx(value) else GRID
		draw_line(to_screen(Vector2(value, -half)), to_screen(Vector2(value, half)), color)
		draw_line(to_screen(Vector2(-half, value)), to_screen(Vector2(half, value)), color)
		value += GRID_STEP


# Sand with grass inside, as land.gd builds it. A shore that crosses itself
# can't be filled, so it's drawn as a red line.
func draw_land(piece: Dictionary, picked: bool) -> void:
	var shore: PackedVector2Array = piece["shore"]
	var on_screen := screen_points(shore)
	var closed := closed_loop(on_screen)
	if Geometry2D.triangulate_polygon(shore).is_empty():
		draw_polyline(closed, BAD, 3.0)
	else:
		fill(on_screen, SAND)
		for grass in Geometry2D.offset_polygon(shore, -maker.LandScript.SAND_WIDTH):
			fill(screen_points(grass), GRASS)
		draw_polyline(closed, SAND_EDGE, 1.5)
	if picked:
		draw_polyline(closed, PICKED, 2.5)
		var half := Vector2.ONE * HANDLE
		for i in on_screen.size():
			var box := Rect2(on_screen[i] - half, half * 2.0)
			draw_rect(box, PICKED if i == maker.selected_point else Color.WHITE)
			draw_rect(box, Color.BLACK, false, 1.0)


# Fills a shape, skipping one that can't be triangulated (Godot would
# report an error).
func fill(points: PackedVector2Array, color: Color) -> void:
	if not Geometry2D.triangulate_polygon(points).is_empty():
		draw_colored_polygon(points, color)


# The points with the first repeated at the end, for an outline.
func closed_loop(points: PackedVector2Array) -> PackedVector2Array:
	var closed := points.duplicate()
	closed.append(points[0])
	return closed


# An island or rock, outlined from its real model (see maker.outline_of).
func draw_piece(piece: Dictionary, picked: bool, alpha: float) -> void:
	var outline: PackedVector2Array = screen_points(maker.outline_of(piece))
	if outline.size() < 3:
		return
	if piece["kind"] == maker.PASSAGE:
		# A gold gap in the wall, labelled with where it leads.
		fill(outline, Color(PASSAGE, 0.35 * alpha))
		draw_polyline(closed_loop(outline), PICKED if picked else Color(PASSAGE, alpha), 2.5 if picked else 1.5)
		if piece["to"] != "":
			var middle := Vector2.ZERO
			for point in outline:
				middle += point / outline.size()
			var text: String = "to " + piece["to"]
			var font := get_theme_default_font()
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			draw_string(font, middle + Vector2(-width / 2.0, FONT_SIZE / 3.0), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(PASSAGE, alpha))
		return
	if piece["kind"] in maker.START_KINDS:
		fill(outline, Color(SHIP_COLORS[piece["kind"]], alpha))
		draw_polyline(closed_loop(outline), PICKED if picked else Color(SHIP_EDGE, alpha), 2.5 if picked else 1.0)
		return
	var island: bool = piece["kind"] == "island"
	fill(outline, Color(SAND if island else ROCK, alpha))
	if island:
		# The grassy hill: the outline shrunk towards the middle.
		var middle := to_screen(Vector2(piece["x"], piece["z"]))
		var hill := PackedVector2Array()
		for point in outline:
			hill.append(middle + (point - middle) * 0.55)
		fill(hill, Color(GRASS, alpha))
	var edge_color := PICKED if picked else Color(SAND_EDGE if island else ROCK_EDGE, alpha)
	draw_polyline(closed_loop(outline), edge_color, 2.5 if picked else 1.0)


# Each ship's start: the clearance round it, its player number, and a faint
# ship at its usual spot if it has no start of its own.
func draw_starts() -> void:
	var starts: Array[Vector2] = maker.ship_starts()
	for i in starts.size():
		var kind: String = maker.START_KINDS[i]
		if maker.start_index(kind) < 0:
			draw_piece({"kind": kind, "x": starts[i].x, "z": starts[i].y, "turn": 0.0, "size": 1.0}, false, 0.35)
		var at := to_screen(starts[i])
		draw_arc(at, maker.START_CLEARANCE * view_scale, 0, TAU, 32, START, 1.5)
		draw_string(get_theme_default_font(), at + Vector2(-5, -maker.START_CLEARANCE * view_scale - 6),
			str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, START)


# The land being drawn: its points so far and a line to the mouse.
func draw_new_shore() -> void:
	var shore: PackedVector2Array = maker.new_shore
	if shore.is_empty():
		return
	var on_screen := screen_points(shore)
	if mouse_inside:
		on_screen.append(to_screen(mouse_world))
	if on_screen.size() > 1:
		draw_polyline(on_screen, PICKED, 2.0)
	for i in shore.size():  # the first point is bigger: click it to finish
		draw_circle(on_screen[i], HANDLE * (1.6 if i == 0 else 1.0), PICKED)


# =============================================================================
# THE MOUSE
# =============================================================================

func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion:
		mouse_world = to_world(motion.position)
		if motion.position.distance_to(press_position) > 4.0:
			drag_moved = true
		match dragging:
			"pan":
				view_center -= motion.relative / view_scale
			"piece":
				maker.move_selected_to(snap(mouse_world + drag_offset, motion.shift_pressed))
			"point":
				maker.move_point(snap(mouse_world, motion.shift_pressed))
		queue_redraw()
		return
	var button := event as InputEventMouseButton
	if button == null:
		return
	accept_event()
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if button.pressed:
				zoom_at(button.position, ZOOM_STEP)
		MOUSE_BUTTON_WHEEL_DOWN:
			if button.pressed:
				zoom_at(button.position, 1.0 / ZOOM_STEP)
		MOUSE_BUTTON_MIDDLE:
			dragging = "pan" if button.pressed else ""
		MOUSE_BUTTON_RIGHT:
			if button.pressed:
				press_position = button.position
				drag_moved = false
				dragging = "pan"
			else:
				dragging = ""
				if not drag_moved:
					maker.right_click(to_world(button.position), GRAB / view_scale)
		MOUSE_BUTTON_LEFT:
			if button.pressed:
				grab_focus()
				press_position = button.position
				drag_moved = false
				left_press(to_world(button.position), button.double_click, button.shift_pressed)
			else:
				if dragging in ["piece", "point"]:
					maker.end_drag(drag_moved)
				dragging = ""


# A left click: with Pick, grab a land point, a piece or empty sea (to pan);
# with Land, add a shore point; with an island or rock, place one.
func left_press(world: Vector2, double_click: bool, fine: bool) -> void:
	var reach := GRAB / view_scale
	match maker.tool:
		"select":
			if double_click and maker.insert_point_near(world, reach) >= 0:
				maker.start_drag()
				dragging = "point"
				return
			var point: int = maker.point_near(world, reach)
			if point >= 0:
				maker.pick_point(point)
				maker.start_drag()
				dragging = "point"
				return
			var hit: int = maker.piece_at(world)
			maker.pick(hit)
			if hit < 0:
				dragging = "pan"
				return
			maker.start_drag()
			dragging = "piece"
			drag_offset = maker.piece_position(hit) - world
		"land":
			maker.add_shore_point(snap(world, fine), reach)
		_:
			maker.add_piece(maker.tool, snap(world, fine))


# Zooms, keeping the sea point under `point` where it is.
func zoom_at(point: Vector2, factor: float) -> void:
	var before := to_world(point)
	view_scale = clampf(view_scale * factor, MIN_SCALE, MAX_SCALE)
	view_center += before - to_world(point)
	queue_redraw()

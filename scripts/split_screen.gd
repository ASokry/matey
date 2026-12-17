class_name SplitScreen
extends CanvasLayer
## Split screen: Player 1 on the left half, Player 2 on the right, each with a
## chase camera behind their ship (split_camera.gd).
##
## Each half is a SubViewport onto the same 3D world, with its own camera,
## wind arrow (turned to match that camera) and player label. The normal
## camera and wind arrow are switched off meanwhile and put back when split
## screen is switched off. Other UI (timers, debug panel, buttons) stays
## drawn over both halves.
##
## HOW TO USE
##   Call SplitScreen.set_on(get_tree(), true/false) (the debug panel's
##   "Split screen" switch does). Nothing goes in the main scene. It stays on
##   through Restart: debug.gd reads `remembered` and switches it back on.

## Survives Restart (a scene reload resets everything else); read by debug.gd.
static var remembered := false

# Pixels of black between the two halves.
const DIVIDER_WIDTH := 4
const DIVIDER_COLOR := Color.BLACK
# The player labels: size and how far in from the half's bottom-left corner.
const LABEL_FONT_SIZE := 20
const LABEL_MARGIN := 12.0

# wind.gd, for its WindArrow class.
const WindScript := preload("res://scripts/wind.gd")
const SplitCamera := preload("res://scripts/split_camera.gd")

# What was switched off, to put back afterwards.
var main_camera: Camera3D
var wind: Node
var wind_arrow_layer: CanvasLayer


## Switches split screen on or off in the running game.
static func set_on(tree: SceneTree, on: bool) -> void:
	remembered = on
	var existing := tree.get_first_node_in_group("split_screen") as SplitScreen
	if on and existing == null:
		tree.current_scene.add_child(SplitScreen.new())
	elif not on and existing != null:
		existing.turn_off()


## True if split screen is on right now.
static func is_on(tree: SceneTree) -> bool:
	return tree.get_first_node_in_group("split_screen") != null


func _ready() -> void:
	add_to_group("split_screen")
	layer = -1  # under every other screen item (timers, buttons, debug panel)
	hide_normal_view()
	build_halves()


# Removes split screen and puts the normal view back.
func turn_off() -> void:
	if is_instance_valid(main_camera):
		main_camera.process_mode = Node.PROCESS_MODE_INHERIT
		main_camera.current = true
	if is_instance_valid(wind):
		wind.show_arrow = true
	if is_instance_valid(wind_arrow_layer):
		wind_arrow_layer.visible = true
	queue_free()


# Switches off the normal camera and the normal wind arrow (each half gets
# its own of both).
func hide_normal_view() -> void:
	main_camera = get_viewport().get_camera_3d()
	if main_camera:
		main_camera.current = false
		main_camera.process_mode = Node.PROCESS_MODE_DISABLED  # stop it following
	wind = get_tree().get_first_node_in_group("wind")
	if wind and wind.show_arrow:
		# wind.gd keeps its arrow on a CanvasLayer of its own.
		for child in wind.get_children():
			if child is CanvasLayer:
				wind_arrow_layer = child
				child.visible = false
		# Also lets the kraken timer centre itself on the divider.
		wind.show_arrow = false


# Builds the two halves side by side, with a thin divider between.
func build_halves() -> void:
	# The divider is the black background showing through the gap.
	var background := ColorRect.new()
	background.color = DIVIDER_COLOR
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", DIVIDER_WIDTH)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)

	for player in [1, 2]:
		row.add_child(make_half(player))


# One half of the screen: a window into the 3D world with a chase camera on
# `player`'s ship, a wind arrow and a player label.
func make_half(player: int) -> SubViewportContainer:
	# The container shows the SubViewport and stretches it to fill the half.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # each takes half
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks go to the game's buttons

	# A SubViewport with no world of its own draws the main scene's 3D world.
	var view := SubViewport.new()
	# Same smoothing as the main window, so the halves look the same.
	view.msaa_3d = get_viewport().msaa_3d
	view.screen_space_aa = get_viewport().screen_space_aa
	container.add_child(view)

	var camera := SplitCamera.new() as Camera3D
	camera.ship = ship_for(player)
	view.add_child(camera)
	camera.current = true  # the camera for this half (each SubViewport has its own)

	# The wind arrow, drawn inside this half so it turns with this camera.
	if is_instance_valid(wind):
		view.add_child(WindScript.WindArrow.new(wind))

	view.add_child(make_label("PLAYER %d" % player))
	return container


# The ship that `player` sails, or null if there isn't one.
func ship_for(player: int) -> Node3D:
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == player:
			return ship
	return null


# A label in the bottom-left corner of a half.
func make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(LABEL_MARGIN))
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

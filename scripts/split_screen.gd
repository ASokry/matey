class_name SplitScreen
extends CanvasLayer
## Split screen: Player 1 on the left half, Player 2 on the right, each with a
## chase camera behind their ship (split_camera.gd).
##
## Each half is a SubViewport onto the 3D world of the sea its player is
## in (game_mode.gd's separate seas: usually the same one), with its own
## camera and its player's wind sock (turned to match that camera). The normal
## camera and wind socks are switched off meanwhile and put back when split
## screen is switched off. Other UI (timers, debug panel, buttons) stays
## drawn over both halves.
##
## HOW TO USE
##   Call SplitScreen.set_on(get_tree(), true/false) (the debug panel's
##   "Split screen" switch does). Nothing goes in the main scene. The start
##   menu sets `remembered` for a 2 player game, and debug.gd switches it on
##   as the battle starts, or when a second player joins.

## Survives loading a new scene (which resets everything else); read by debug.gd.
static var remembered := false

# Pixels of black between the two halves.
const DIVIDER_WIDTH := 4
const DIVIDER_COLOR := Color.BLACK

# wind.gd, for its WindSock class.
const WindScript := preload("res://scripts/wind.gd")
const SplitCamera := preload("res://scripts/split_camera.gd")

# Screen layers that never move to a half (an extra sea has no others).
const WHOLE_SCREEN := ["Restart", "Ranks", "HighScores", "Fullscreen", "Debug"]

# What was switched off, to put back afterwards.
var main_camera: Camera3D
# The row holding both halves (hidden until the cameras are placed).
var halves: HBoxContainer
var wind: Node
var wind_sock_layer: CanvasLayer
# Each half's SubViewport and the wind sock in it: {player: ...}.
var views := {}
var socks := {}
# The layer each half's sock is drawn on (see add_sock), or null.
var sock_overlay: CanvasLayer = null


## Switches split screen on or off in the running game.
static func set_on(tree: SceneTree, on: bool) -> void:
	var seas_apart := tree.get_nodes_in_group(Sea.EXTRA_SEAS).any(
		func(holder: Node) -> bool: return not holder.is_queued_for_deletion())
	if not on and seas_apart:
		return  # each player needs their half while they're in different seas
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
		wind.show_socks = true
	if is_instance_valid(wind_sock_layer):
		wind_sock_layer.visible = true
	queue_free()


# Switches off the normal camera and the normal wind socks (each half gets
# its own of both).
func hide_normal_view() -> void:
	main_camera = get_viewport().get_camera_3d()
	if main_camera:
		main_camera.current = false
		main_camera.process_mode = Node.PROCESS_MODE_DISABLED  # stop it following
	wind = Sea.first(self, "wind")  # the main sea's
	if wind and wind.show_socks:
		# wind.gd keeps its socks on a CanvasLayer of its own.
		for child in wind.get_children():
			if child is CanvasLayer:
				wind_sock_layer = child
				child.visible = false
		# Also lets the kraken timer centre itself on the divider.
		wind.show_socks = false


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
	row.visible = false  # until the chase cameras are in place (see _process)
	add_child(row)
	halves = row

	for player in [1, 2]:
		row.add_child(make_half(player))


# One half of the screen: a window into the 3D world with a chase camera on
# `player`'s ship and that player's wind sock.
func make_half(player: int) -> SubViewportContainer:
	# The container shows the SubViewport and stretches it to fill the half.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # each takes half
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE  # clicks go to the game's buttons

	# A SubViewport with no world of its own draws the main scene's 3D world
	# (show_seas() points it at an extra sea's instead).
	var view := SubViewport.new()
	view.audio_listener_enable_3d = true   # lets this half "hear" 3D sounds
	# Same smoothing as the main window, so the halves look the same.
	view.msaa_3d = get_viewport().msaa_3d
	view.screen_space_aa = get_viewport().screen_space_aa
	container.add_child(view)

	var camera := SplitCamera.new() as Camera3D
	camera.player = player
	view.add_child(camera)
	camera.current = true  # the camera for this half (each SubViewport has its own)

	views[player] = view
	add_sock(player, wind)
	return container


# The wind sock for `player`'s half, showing the wind of the sea that half
# shows and turning with its camera. It's drawn over that half on a layer of
# its own (wind.gd's SOCK_LAYER), so the 16-bit look (eight_bit.gd) leaves it
# sharp.
func add_sock(player: int, sea_wind) -> void:
	if is_instance_valid(socks.get(player)):
		socks[player].queue_free()
	socks.erase(player)
	if is_instance_valid(sea_wind):
		var sock = WindScript.WindSock.new(sea_wind, player, true)
		sock.camera_view = views[player]
		sock_area(player).add_child(sock)
		socks[player] = sock


# The patch of screen over `player`'s half that its sock is drawn in, on the
# socks' own layer. Made the first time.
func sock_area(player: int) -> Control:
	if sock_overlay == null:
		sock_overlay = CanvasLayer.new()
		sock_overlay.layer = WindScript.SOCK_LAYER
		sock_overlay.visible = false  # with the halves (see _process)
		add_child(sock_overlay)
	var area: Control = sock_overlay.get_node_or_null("Player%d" % player)
	if area == null:
		area = Control.new()
		area.name = "Player%d" % player
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.set_anchors_preset(Control.PRESET_FULL_RECT)
		# The same patch of screen as the half (the divider between them).
		if player == 1:
			area.anchor_right = 0.5
			area.offset_right = -SplitScreen.DIVIDER_WIDTH / 2.0
		else:
			area.anchor_left = 0.5
			area.offset_left = SplitScreen.DIVIDER_WIDTH / 2.0
		sock_overlay.add_child(area)
	return area


func _process(_delta: float) -> void:
	# Shows the halves only once both cameras have jumped to their ships, so
	# the first frame isn't the world seen from the wrong place.
	if is_instance_valid(halves) and not halves.visible:
		halves.visible = views.values().all(func(view): return view.get_camera_3d().placed)
	if sock_overlay and is_instance_valid(halves):
		sock_overlay.visible = halves.visible
	show_seas()
	show_sea_words()


# An extra sea's own words on screen (its story's, its kraken timer,
# banners) go in the half of a player in that sea, laid out to fit it. The
# main sea's stay over the whole screen, as ever.
func show_sea_words() -> void:
	for holder: SubViewport in get_tree().get_nodes_in_group(Sea.EXTRA_SEAS):
		if holder.get_child_count() == 0:
			continue
		var view: SubViewport = null
		for player in views:
			if GameMode.is_person(player) and GameMode.home_of(player) == holder:
				view = views[player]
				break
		if view and holder.size != view.size:
			holder.size = view.size  # the words lay themselves out in the holder's size
		var target: Viewport = view if view else holder  # holder: drawn where nobody sees
		for layer in sea_layers(holder.get_child(0)):
			if layer.custom_viewport != target:
				point_layer(layer, target)


# Gives each extra sea's words back to its own holder, before the halves
# they're drawn in go (split screen off, or the main sea built again), or
# before the sea itself closes.
static func give_back_words(tree: SceneTree, only_holder: Node = null) -> void:
	for holder in tree.get_nodes_in_group(Sea.EXTRA_SEAS):
		if holder.get_child_count() == 0 or (only_holder and holder != only_holder):
			continue
		for layer in sea_layers(holder.get_child(0)):
			if layer.custom_viewport != holder:
				layer.custom_viewport = holder


# Draws `layer` (an extra sea's words) in `target`, a half of the screen.
# The engine trips over a layer drawn in another viewport when either of them
# leaves the tree first (an error about "child_order_changed" when a sea
# closes, the main sea is built again, or the game quits), so whichever goes
# first sends the layer back to its own sea's viewport just before.
static func point_layer(layer: CanvasLayer, target: Viewport) -> void:
	var go_home := send_layer_home.bind(layer)
	if not layer.tree_exiting.is_connected(go_home):
		layer.tree_exiting.connect(go_home)
	if not target.tree_exiting.is_connected(go_home):
		target.tree_exiting.connect(go_home)
	layer.custom_viewport = target


static func send_layer_home(layer) -> void:  # untyped: it may be freed by now
	if not is_instance_valid(layer) or not (layer as Node).is_inside_tree():
		return
	var own := (layer as Node).get_viewport()
	if own and (layer as CanvasLayer).custom_viewport != own:
		(layer as CanvasLayer).custom_viewport = own


func _exit_tree() -> void:
	give_back_words(get_tree())


# A sea's own screen layers: the story's, the kraken timer's and banners'.
# Not its debug panel (never shown in an extra sea) nor its wind socks
# (each half has its own).
static func sea_layers(top: Node) -> Array[CanvasLayer]:
	var layers: Array[CanvasLayer] = []
	for child in top.get_children():
		if child is SplitScreen or String(child.name) in WHOLE_SCREEN:
			continue
		if child is CanvasLayer:
			layers.append(child)
		elif child.name != "Wind":
			for grandchild in child.get_children():
				if grandchild is CanvasLayer:
					layers.append(grandchild)
	return layers


# Points each half at the sea its player is in, and at that sea's wind.
func show_seas() -> void:
	for player in views:
		var view: SubViewport = views[player]
		var holder := GameMode.home_of(player) as SubViewport
		var world: World3D = holder.find_world_3d() if holder else null
		if view.world_3d == world:
			continue
		view.world_3d = world  # null: the main scene's
		for camera in view.get_children():
			if camera is Camera3D:
				camera.placed = false  # jump to the ship, not glide across the sea
		var sea_wind: Node = wind
		if holder and holder.get_child_count() > 0:
			sea_wind = Sea.first(holder.get_child(0), "wind")
		add_sock(player, sea_wind)

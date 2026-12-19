extends CanvasLayer
## The join prompt: a bar at the bottom of the screen telling players how to
## get into the battle, which never ends (see game_mode.gd):
##   "Press 1 or 2 to play"                when nobody is playing,
##   "Press 2 to play"                     for an empty seat,
##   "Player 1: press 1 to sail again"     a while after a player's ship sinks
##                                         (only with Player respawn on),
##   "Game over"                           with Player respawn off, once every
##                                         player is out; after `game_over_time`
##                                         it's back to the start menu
##                                         (after any high-score initials).
##   "Player 1: press 1 to sail again, F to quit"
##                                         also offers Quit (respawn off: just
##                                         "press F to quit"), and the other
##                                         player, still sailing, gets
##   "Player 2: hold K+L to quit"          (their two fire buttons, QUIT_HOLD s).
## Quit is offered once a person's ship has sunk (and its initials, if any,
## are in): the sunk player presses a fire button, the one still sailing
## holds both. Quitting leaves the battle (game_mode.gd's leave); once
## nobody's left playing, it's back to the start menu.
## Hidden while everyone who can play has a ship afloat. Pressing 1 or 2 is
## handled by game_mode.gd.
##
## Also gives the "win" rank points when a sinking leaves just one of the
## players' ships (1 and 2, the computer's included) afloat.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene. It finds the ships
##   by the "ships" group, and hears of new ones through GameMode's
##   PLAYERS_CHANGED group.

## Seconds to watch a ship go down before "sail again" appears.
@export var show_delay := 2.0
## Size of the text.
@export var font_size := 26
## Gap between the bar and the bottom of the screen, in pixels.
@export var bottom_margin := 24.0
## Seconds "Game over" shows before going back to the start menu.
@export var game_over_time := 4.0
## Seconds a player still sailing holds both fire buttons to quit.
@export var quit_hold := 1.0
## Where "Game over" and quitting go.
@export_file("*.tscn") var start_menu := "res://scenes/start_menu.tscn"

var bar: PanelContainer
var message: Label
# Players whose ship sank more than show_delay ago: {player: true}.
var sunk := {}
# Seconds "Game over" has been showing.
var game_over_for := 0.0
# Seconds each player has been offered Quit, and held both fire buttons:
# {player: float}.
var quit_shown := {}
var quit_held := {}

# A Quit press only counts once the offer has shown this long, so the fire
# press that finishes the initials panel doesn't also quit.
const QUIT_READY := 0.5
# The ships' keys (boat.gd), for naming the fire buttons in the prompt.
const KEYBOARD := preload("res://scripts/boat.gd").KEYBOARD


func _ready() -> void:
	add_to_group(GameMode.PLAYERS_CHANGED)
	build_screen()
	# Wait a frame so every ship has joined the "ships" group.
	await get_tree().process_frame
	if is_inside_tree():  # not if the battle was replaced meanwhile
		_on_players_changed()


# A player joined: listen to their new ship, and drop their "sail again".
# A person with no ship afloat (sailed in from another seascape without
# one) can sail again.
func _on_players_changed() -> void:
	for player in [1, 2]:
		if GameMode.is_person(player) and not players_afloat().any(func(ship): return ship.player == player):
			sunk[player] = true
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player > 0 and not ship.sank.is_connected(_on_ship_sank):
			ship.sank.connect(_on_ship_sank.bind(ship))
			sunk.erase(ship.player)
	for player in sunk.keys():
		if not GameMode.is_person(player):
			sunk.erase(player)  # quit (or never a person's)


# A player's ship (or the computer's) has taken its last hit.
func _on_ship_sank(ship: Node3D) -> void:
	var player: int = ship.player
	# The last player ship afloat in its sea wins (seas apart don't count).
	var afloat := players_afloat().filter(
		func(other): return Sea.world_of(other) == Sea.world_of(ship))
	if afloat.size() == 1:
		Ranks.award(afloat[0], "win")  # only a player's own ship has a rank
	await get_tree().create_timer(show_delay).timeout
	if not players_afloat().any(func(other): return other.player == player):
		sunk[player] = true  # not back already


func _process(delta: float) -> void:
	handle_quit(delta)
	var game_mode := get_tree().get_first_node_in_group("game_mode")
	if game_mode and game_mode.someone_left and GameMode.player_count() == 0 \
			and HighScores.entering.is_empty():
		set_process(false)  # everyone has quit
		get_tree().change_scene_to_file(start_menu)
		return
	var text := prompt_text()
	if is_game_over():
		text = "Game over"
		game_over_for += delta
		if game_over_for >= game_over_time:
			set_process(false)
			get_tree().change_scene_to_file(start_menu)
	else:
		game_over_for = 0.0  # someone joined meanwhile
	if text != message.text:
		message.text = text
		bar.reset_size()  # shrink to fit; it stays centred (grows both ways)
	bar.visible = text != ""


# What the bar says now, or "" for nothing.
func prompt_text() -> String:
	var game_mode := get_tree().get_first_node_in_group("game_mode")
	var respawn: bool = game_mode == null or game_mode.respawn
	var empty: Array[int] = []
	var lines: Array[String] = []
	for player in [1, 2]:
		var fire := key_name(player, "fire_left")
		match quit_offer(player):
			"sunk":
				if respawn:
					lines.append("Player %d: press %d to sail again, %s to quit" % [player, player, fire])
				else:
					lines.append("Player %d: press %s to quit" % [player, fire])
			"afloat":
				if quit_held.get(player, 0.0) > 0.0:
					lines.append("Player %d: quitting..." % player)
				else:
					lines.append("Player %d: hold %s+%s to quit" % [player, fire, key_name(player, "fire_right")])
		if GameMode.seats[player] == GameMode.EMPTY:
			empty.append(player)
	if empty.size() == 2:
		lines.push_front("Press 1 or 2 to play")
	elif empty.size() == 1:
		lines.push_front("Press %d to play" % empty[0])
	return "     ".join(lines)


# What Quit `player` is offered: "sunk" (their ship sank; press a fire
# button), "afloat" (another player's sank; hold both), or "" (none).
func quit_offer(player: int) -> String:
	if not GameMode.is_person(player) or HighScores.entering.has(player):
		return ""
	if sunk.has(player):
		return "sunk"
	var sailing := players_afloat().any(func(ship): return ship.player == player)
	for other in [1, 2]:
		if sailing and other != player and GameMode.is_person(other) and sunk.has(other):
			return "afloat"
	return ""


# Quits a player who presses (sunk) or holds (afloat) their fire buttons.
func handle_quit(delta: float) -> void:
	for player in [1, 2]:
		var offer := quit_offer(player)
		if offer == "":
			quit_shown.erase(player)
			quit_held.erase(player)
			continue
		quit_shown[player] = quit_shown.get(player, 0.0) + delta
		if quit_shown[player] < QUIT_READY:
			continue
		var left := "p%d_fire_left" % player
		var right := "p%d_fire_right" % player
		var quit := false
		if offer == "sunk":
			quit = Input.is_action_just_pressed(left) or Input.is_action_just_pressed(right)
		elif Input.is_action_pressed(left) and Input.is_action_pressed(right):
			quit_held[player] = quit_held.get(player, 0.0) + delta
			quit = quit_held[player] >= quit_hold
		else:
			quit_held.erase(player)
		if quit:
			sunk.erase(player)
			quit_shown.erase(player)
			quit_held.erase(player)
			get_tree().get_first_node_in_group("game_mode").leave(player)


# The keyboard key for `player`'s `control` (boat.gd), e.g. "F".
func key_name(player: int, control: String) -> String:
	return OS.get_keycode_string(KEYBOARD[player][control][0])


# True with Player respawn off once everyone playing has sunk and can't
# sail again (a battle nobody joined never ends).
func is_game_over() -> bool:
	var game_mode := get_tree().get_first_node_in_group("game_mode")
	if game_mode == null or game_mode.respawn or GameMode.player_count() == 0:
		return false
	if not HighScores.entering.is_empty():
		return false  # let them finish their initials
	for player in [1, 2]:
		if GameMode.is_person(player) and not sunk.has(player):
			return false
	return true


# The players' ships (1 and 2, the computer's included) still afloat.
func players_afloat() -> Array:
	return get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.player > 0 and not ship.sinking)


# Builds the bar in code: the prompt centred at the bottom of the screen.
func build_screen() -> void:
	bar = PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN  # grows up from the bottom
	bar.position.y -= bottom_margin
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.hide()
	add_child(bar)

	message = Label.new()
	message.add_theme_font_size_override("font_size", font_size)
	message.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 6)
	bar.add_child(message)

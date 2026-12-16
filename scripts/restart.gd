extends CanvasLayer
## The end of a battle: once a ship sinks, says who won and shows a Restart
## button that starts the whole game over.
##
## HOW TO USE
##   Add a CanvasLayer node to the main scene and put this script on it.
##   It finds every ship by itself (the "ships" group, see boat.gd), so there
##   is nothing to connect up. Only the players' ships count: the computer's
##   French ship (french_ship.gd, player 0) sinking doesn't end the battle,
##   except in a 1 player game (game_mode.gd), where it's the opponent.
##
## PRESSING RESTART
##   Click it, or press Enter or Space, or the A / Cross button on a
##   controller (the button is selected as soon as it appears). Restarting
##   reloads the main scene, so everything goes back to how it started.

## Seconds to wait after a ship starts sinking before the button appears,
## so you get to watch her go down first.
@export var show_delay := 2.0
## Size of the text.
@export var font_size := 32

var message: Label
var button: Button


func _ready() -> void:
	build_screen()
	# Wait one frame, so every ship has finished setting up and joined the
	# "ships" group before we look for them.
	await get_tree().process_frame
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player > 0:  # the computer's French ship doesn't count...
			ship.sank.connect(_on_ship_sank)
	# ...except in a 1 player game, where it's your opponent (game_mode.gd).
	var spawner := get_tree().get_first_node_in_group("french_ship_spawner")
	if GameMode.players == 1 and spawner:
		spawner.ship_sank.connect(_on_ship_sank)


# A ship has taken its last hit.
func _on_ship_sank() -> void:
	if button.visible:
		return  # already showing (e.g. a second ship sank in the meantime)
	await get_tree().create_timer(show_delay).timeout
	message.text = winner_text()
	message.show()
	button.show()
	button.grab_focus()  # so Enter / Space / controller A press it


# "Player 1 wins!", or a draw if nobody is left afloat.
# Only the players' ships count, never the computer's French ship, except
# in a 1 player game: then it's you against it.
func winner_text() -> String:
	if GameMode.players == 1:
		var you := get_tree().get_nodes_in_group("ships").filter(
			func(ship): return ship.player == 1 and not ship.sinking)
		if you.is_empty():
			return "Your ship sank! Game over."
		return "You sank the French ship! You win!"
	var afloat := get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.player > 0 and not ship.sinking)
	if afloat.size() == 1:
		return "Player %d wins!" % afloat[0].player
	if afloat.is_empty():
		return "Both ships sank! It's a draw."
	return "A ship went down!"  # more than two ships: the battle goes on


# Starts the battle over: reloads the main scene from scratch.
func restart() -> void:
	get_tree().reload_current_scene()


# Builds the message and button in code (hidden until a ship sinks):
# centred on screen, message above button.
func build_screen() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)

	message = Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", font_size)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 8)
	message.hide()
	box.add_child(message)

	button = Button.new()
	button.text = "  Restart  "
	button.add_theme_font_size_override("font_size", font_size)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(restart)
	button.hide()
	box.add_child(button)

extends CanvasLayer
## End of battle: when a player's ship sinks, says who won and shows a
## Restart button (click, Enter, Space or controller A) that reloads the
## main scene.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene. It finds the ships
##   by the "ships" group. Only players 1 and 2 count: the French ship
##   (player 0) sinking doesn't end the battle.

## Seconds to watch a ship go down before the button appears.
@export var show_delay := 2.0
## Size of the text.
@export var font_size := 32

var message: Label
var button: Button


func _ready() -> void:
	build_screen()
	# Wait a frame so every ship has joined the "ships" group.
	await get_tree().process_frame
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player > 0:  # the French ship doesn't count
			ship.sank.connect(_on_ship_sank)


# A ship has taken its last hit.
func _on_ship_sank() -> void:
	if button.visible:
		return  # already showing (e.g. a second ship sank in the meantime)
	await get_tree().create_timer(show_delay).timeout
	message.text = winner_text()
	message.show()
	button.show()
	button.grab_focus()  # so Enter / Space / controller A press it


# "Player 1 wins!", a draw, or (1 player) whether you beat the computer.
func winner_text() -> String:
	var afloat := get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.player > 0 and not ship.sinking)
	if GameMode.players == 1:
		if afloat.is_empty():
			return "Both ships sank! It's a draw."
		if afloat.size() == 1 and afloat[0].player == 1:
			return "You sank the computer's ship! You win!"
		return "Your ship sank! Game over."
	if afloat.size() == 1:
		return "Player %d wins!" % afloat[0].player
	if afloat.is_empty():
		return "Both ships sank! It's a draw."
	return "A ship went down!"  # more than two ships: the battle goes on


# Reloads the main scene from scratch.
func restart() -> void:
	get_tree().reload_current_scene()


# Builds the message and button in code, centred and hidden until a sinking.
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

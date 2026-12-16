extends CanvasLayer
## Closes the game when the 1 and 2 keys are held down together, from
## anywhere: the start menu, the middle of a battle, after a sinking, in full
## screen ...
##
## On desktop the game window closes. In a web browser a page can't close its
## own tab, so the game stops and says it's safe to close the tab.
##
## HOW TO USE
##   It's an autoload: Project > Project Settings > Globals > Autoload lists
##   it as "Exit", so Godot keeps it running in every scene. Nothing to add
##   to any scene. Other screens that react to "any key" (the start menu)
##   leave 1 and 2 alone, so they don't get in the way of the combo.

## The keys to hold together. These are the 1 and 2 on the top row of the
## keyboard (not the number pad).
const EXIT_KEYS := [KEY_1, KEY_2]


func _ready() -> void:
	layer = 10  # draw the goodbye message above everything else


# _input (not _unhandled_input) sees every key first, so the combo works
# even while a button such as Restart has the keyboard.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if not key.physical_keycode in EXIT_KEYS:
		return
	# This key just went down: are all the others already held?
	for code in EXIT_KEYS:
		if not Input.is_physical_key_pressed(code):
			return
	get_viewport().set_input_as_handled()
	exit_game()


func exit_game() -> void:
	if OS.has_feature("web"):
		show_goodbye()
		# Let the message draw before the engine stops.
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()


# Web only: a message over a dark screen, since the tab stays open.
func show_goodbye() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var label := Label.new()
	label.text = "Thanks for playing!\nYou can close this tab now."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(label)

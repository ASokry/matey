extends CanvasLayer
## Quits the game when 1 and 2 are held together, from any screen.
## In a browser, which can't close its own tab, it stops the game and says
## the tab can be closed.
##
## HOW TO USE
##   It's the "Exit" autoload (Project Settings > Globals > Autoload), so it
##   runs in every scene. Other scripts must leave 1 and 2 unhandled.

## The keys to hold together (top-row 1 and 2, not the number pad).
const EXIT_KEYS := [KEY_1, KEY_2]


func _ready() -> void:
	layer = 10  # draw the goodbye message above everything else
	process_mode = Node.PROCESS_MODE_ALWAYS  # 1 + 2 quits even while paused (debug.gd's Pause)


# _input (not _unhandled_input) sees every key first, so the combo works
# even while a button has the keyboard.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode not in EXIT_KEYS:
		return
	# This key just went down: are the others already held?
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

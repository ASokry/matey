extends CanvasLayer
## Switches the game between a window and full screen.
##
## HOW TO SWITCH
##   Press F11, or click the small square button in the top-right
##   corner. Press again (or Esc in a web browser) to go back to a window.
##   Works on desktop and in the web build. A browser only allows full screen
##   right after a key press or click, which is exactly when this asks for it.
##
## REMEMBERED
##   Full screen or not is saved (GameMode.save_setting), and the game opens
##   the same way next time. Not in a browser, which only allows full screen
##   after a click or key press.
##
## HOW TO USE
##   Add a CanvasLayer node to the main scene and put this script on it.

## Keys that switch full screen on and off. (F used to be here too, but it's
## now Player 1's fire-left key. F11 doesn't work on most Macs, where it
## shows the desktop: use the button there.)
const KEYS := [KEY_F11]
## How far the button sits in from the top-right corner, in pixels.
const MARGIN := 12.0

var button: Button


func _ready() -> void:
	button = Button.new()
	button.text = "⛶"  # the "full screen" symbol
	button.tooltip_text = "Full screen (F)"
	button.add_theme_font_size_override("font_size", 22)
	# Don't let the button keep keyboard focus after a click; otherwise Space
	# or Enter would press it again later.
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.pressed.connect(toggle)
	add_child(button)
	# Open the way it was left last time.
	if GameMode.saved_setting("view", "fullscreen", false) and not is_fullscreen() \
			and not OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


# Key presses the rest of the game didn't use.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode in KEYS:
		toggle()
		get_viewport().set_input_as_handled()


# Full screen if we're in a window; back to a window if we're full screen.
func toggle() -> void:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	GameMode.save_setting("view", "fullscreen", is_fullscreen())


func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

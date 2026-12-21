extends CanvasLayer
## Switches between a window and full screen: press F11 or click the button
## in the top-right corner (Esc also leaves full screen in a browser).
## The choice is saved and restored at launch, except in a browser, which
## only allows full screen right after a click or key press.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene.

## Keys that switch full screen. Not F: it's Player 1's fire-left key.
## (Most Macs use F11 to show the desktop; use the button there.)
const KEYS := [KEY_F11]
## How far the button sits in from the top-right corner, in pixels.
const MARGIN := 12.0

var button: Button


func _ready() -> void:
	button = Button.new()
	button.text = "⛶"  # the "full screen" symbol
	button.tooltip_text = "Full screen (F11)"
	button.add_theme_font_size_override("font_size", 22)
	# No keyboard focus, or Space and Enter would press it again later.
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.pressed.connect(toggle)
	add_child(button)
	if GameMode.wants_fullscreen() and not is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	ScreenShape.apply_saved(get_tree())  # also when the battle is run on its own


# Only keys the rest of the game didn't use.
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

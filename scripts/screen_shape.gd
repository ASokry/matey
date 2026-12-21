class_name ScreenShape
## The shape of the game's picture: widescreen (16:9, the normal one) or
## 4:3 for an arcade monitor.
##
## WIDESCREEN  Laid out for 1920 x 1080 and stretched to fill any window,
##             showing more or less at the sides to match its shape.
## 4:3         Laid out for 1280 x 960 and kept exactly 4:3: it fills a 4:3
##             monitor, and on a wider one it has black bars at the sides
##             (just as it will look on the cabinet). In a window, the window
##             itself turns 4:3.
##
## HOW TO USE
##   The debug panel's "4:3 arcade screen" switch calls set_four_by_three().
##   The choice is saved ("view", "four by three") and put back at launch
##   (start_menu.gd calls apply_saved()).

const WIDE_SIZE := Vector2i(1920, 1080)
const ARCADE_SIZE := Vector2i(1280, 960)


## True if the saved choice is 4:3.
static func is_four_by_three() -> bool:
	return GameMode.saved_setting("view", "four by three", false)


## Puts back the saved shape (at launch).
static func apply_saved(tree: SceneTree) -> void:
	apply(tree, is_four_by_three())


## Switches to 4:3 (`on`) or widescreen, and saves the choice.
static func set_four_by_three(tree: SceneTree, on: bool) -> void:
	GameMode.save_setting("view", "four by three", on)
	apply(tree, on)


## Switches the picture to 4:3 (`on`) or widescreen, without saving.
static func apply(tree: SceneTree, on: bool) -> void:
	var window := tree.root
	var size := ARCADE_SIZE if on else WIDE_SIZE
	window.content_scale_size = size
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP if on \
		else Window.CONTENT_SCALE_ASPECT_EXPAND
	tree.call_group("eight_bit", "apply_look")  # its pixel grid follows the shape (eight_bit.gd)
	# A window (not full screen, not a browser) takes the new shape itself,
	# keeping its height and centred where it was.
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var old_size := DisplayServer.window_get_size()
	var new_size := Vector2i(roundi(old_size.y * float(size.x) / size.y), old_size.y)
	if new_size == old_size:
		return
	var centre := DisplayServer.window_get_position() + old_size / 2
	DisplayServer.window_set_size(new_size)
	DisplayServer.window_set_position(centre - new_size / 2)

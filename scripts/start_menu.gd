extends Control
## The start menu: the game's title and one Play button.
##
## Made for an arcade cabinet, so no mouse is needed. Pressing ANY key or
## controller button starts the game (the arcade buttons and joystick send
## keys, so they all count). The Play button is also already selected, so
## Enter / Space / the A button press it too.
##
## HOW TO USE
##   1. Set this scene (start_menu.tscn) as the main scene:
##      Project > Project Settings > Application > Run > Main Scene.
##   2. Press Play (F5) and the menu appears first. Starting the game loads
##      main.tscn. Restart on the end screen only reloads main.tscn, so it
##      goes straight back into a battle, not to this menu.

## The scene that holds the game.
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
## The big title text.
@export var title := "MATEY"
## Size of the title and of the button text.
@export var title_size := 96
@export var button_size := 48
## Hide the mouse pointer (nobody has a mouse on the cabinet).
@export var hide_mouse := false

var button: Button
var started := false


func _ready() -> void:
	# Fullscreen when running as an exported game, but stay windowed while
	# playtesting from the Godot editor.
	if not OS.has_feature("editor"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	
	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	build_screen()
	button.grab_focus()  # so Enter / Space / controller A press it


# Any key or controller button starts the game.
func _input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo  # ignore a held key repeating
		# Except 1 and 2: holding both quits the game (exit.gd), so pressing
		# one of them on its way to the combo mustn't start a battle.
		if event.physical_keycode in [KEY_1, KEY_2]:
			pressed = false
	elif event is InputEventJoypadButton:
		pressed = event.pressed
	if pressed:
		get_viewport().set_input_as_handled()
		start_game()


func start_game() -> void:
	if started:
		return  # two presses at once would load the game twice
	started = true
	print(game_scene)
	get_tree().change_scene_to_file(game_scene)


# Builds the screen in code: dark sea-blue background, with the title above
# the Play button in the middle.
func build_screen() -> void:
	var background := ColorRect.new()
	background.color = Color(0.05, 0.12, 0.25)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 48)
	add_child(box)

	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", title_size)
	heading.add_theme_color_override("font_outline_color", Color.BLACK)
	heading.add_theme_constant_override("outline_size", 12)
	box.add_child(heading)

	button = Button.new()
	button.text = "  Play  "
	button.add_theme_font_size_override("font_size", button_size)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(start_game)
	box.add_child(button)

extends Control
## The start menu: the game's title and two buttons. It waits here until
## someone picks one.
##
## Made for an arcade cabinet, so no mouse is needed:
##   1 key : single player (you against a ship the computer sails, set up
##           from ships/computer.txt, see game_mode.gd)
##   2 key : 2 players, the normal game: Player 1 against Player 2, in split
##           screen
##   (Story mode is switched on from the debug panel during a battle.)
##   Or move between the buttons (arrow keys, joystick) and press Enter,
##   Space or the controller's A button.
## If nobody picks within "Countdown" seconds (5), the normal 2 player game
## starts by itself. Any other key or button starts the countdown over.
##
## THE 1 AND 2 KEYS
##   Holding 1 and 2 together quits the game (exit.gd). So a choice is made
##   when the key is LET GO, and only if the other one wasn't pressed in the
##   meantime: going for the quit combo never starts a game.
##
## HOW TO USE
##   1. Set this scene (start_menu.tscn) as the main scene:
##      Project > Project Settings > Application > Run > Main Scene.
##   2. Press Play (F5) and the menu appears first. Starting the game loads
##      main.tscn. Restart on the end screen only reloads main.tscn, so it
##      goes straight back into a battle (with the same number of players),
##      not to this menu.

## The scene that holds the game.
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
## The big title text.
@export var title := "MATEY"
## Size of the title and of the button text.
@export var title_size := 96
@export var button_size := 48
## Hide the mouse pointer (nobody has a mouse on the cabinet).
@export var hide_mouse := false
## Seconds to wait for a choice before starting a 2 player game.
@export var countdown := 5.0

var one_button: Button
var two_button: Button
var countdown_label: Label
var started := false
# Seconds left before a 2 player game starts by itself.
var time_left := 0.0
# The 1 or 2 key being held down (0 = neither), and whether the other one
# was pressed too while it was down (the quit combo, not a choice).
var key_down := 0
var combo := false


func _ready() -> void:
	# Full screen or not as it was left last time (fullscreen.gd saves it).
	# Never changed yet: full screen when running as an exported game, but
	# windowed while playtesting from the Godot editor.
	if GameMode.saved_setting("view", "fullscreen", not OS.has_feature("editor")):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	
	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	build_screen()
	two_button.grab_focus()  # so Enter / Space / controller A pick 2 players
	time_left = countdown


# Counts down, and starts a 2 player game when time's up.
func _process(delta: float) -> void:
	if started:
		return
	time_left -= delta
	if time_left <= 0.0:
		start_game(2)
		return
	countdown_label.text = "2 players starting in %d..." % ceili(time_left)


# The 1 and 2 keys pick a mode when let go (see THE 1 AND 2 KEYS above).
# Anything else pressed starts the countdown over (someone's there and
# choosing); the buttons handle Enter, Space and the A button themselves.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.physical_keycode in [KEY_1, KEY_2]:
		# Not marked as handled: exit.gd must still see 1 and 2 for the quit
		# combo.
		var number := 1 if key.physical_keycode == KEY_1 else 2
		if key.pressed and not key.echo:
			if key_down == 0:
				key_down = number
				combo = false
			elif number != key_down:
				combo = true  # both held: that's the quit combo
		elif not key.pressed and number == key_down:
			key_down = 0
			if not combo:
				start_game(number)
		return
	var pressed: bool = (key != null and key.pressed and not key.echo) \
		or (event is InputEventJoypadButton and event.pressed)
	if pressed:
		time_left = countdown


# Starts the battle: 1 = single player, 2 = 2 players (the normal game, in
# split screen). See game_mode.gd.
func start_game(choice: int) -> void:
	if started:
		return  # two presses at once would load the game twice
	started = true
	GameMode.players = choice
	SplitScreen.remembered = GameMode.players == 2  # switched on as the battle starts
	get_tree().change_scene_to_file(game_scene)


# Builds the screen in code: dark sea-blue background, with the title, the
# two buttons side by side, and the countdown, in the middle.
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

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	one_button = make_button("  single player  [1]  ", 1)
	buttons.add_child(one_button)
	two_button = make_button("  2 Players  [2]  ", 2)
	buttons.add_child(two_button)

	countdown_label = Label.new()
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.add_theme_font_size_override("font_size", roundi(button_size / 2.0))
	box.add_child(countdown_label)


# A big button that starts game mode `choice` (see start_game).
func make_button(text: String, choice: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", button_size)
	button.pressed.connect(start_game.bind(choice))
	return button

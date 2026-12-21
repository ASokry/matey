extends Control
## The start menu: the title, two buttons and the high-score table
## (high_scores.gd), built for an arcade cabinet.
##   1 key : single player, against the computer (see game_mode.gd)
##   2 key : 2 players in split screen
##   Or pick a button with the arrows or joystick and press Enter, Space or A.
## It waits for a pick. Only in attract mode (the debug panel's Attract mode
## switch, saved between launches) does it count down: after "Countdown"
## seconds with no pick, the battle starts with nobody playing, and players
## join from there with 1 or 2. Any other key or button restarts the countdown.
##
## Holding 1 and 2 together quits (exit.gd), so a choice is made when the key
## is let go, and only if the other wasn't pressed meanwhile.
##
## HOW TO USE
##   start_menu.tscn is the main scene (Project Settings > Application > Run).
##   It loads main.tscn, and the battle never comes back here.

## The scene that holds the game.
@export_file("*.tscn") var game_scene := "res://scenes/main.tscn"
## The big title text.
@export var title := "MATEY"
## Size of the title text.
@export var title_size := 96
## Size of the button text.
@export var button_size := 48
## Hide the mouse pointer (the cabinet has no mouse).
@export var hide_mouse := false
## Size of the high-score table's text.
@export var table_size := 24
## In attract mode: seconds to wait for a choice before starting with nobody
## playing.
@export var countdown := 5.0

var two_button: Button
var countdown_label: Label
var started := false
# Counting down to a battle with nobody playing (attract mode).
var attract := false
# Seconds left before the battle starts by itself, with nobody playing.
var time_left := 0.0
# The 1 or 2 key being held down (0 = neither), and whether the other one
# was pressed too while it was down (the quit combo, not a choice).
var key_down := 0
var combo := false


func _ready() -> void:
	if GameMode.wants_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	ScreenShape.apply_saved(get_tree())  # widescreen or the 4:3 arcade screen

	if hide_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	build_screen()
	# Loads the battle in the background while the menu is up, so picking a
	# mode doesn't freeze on a long load.
	ResourceLoader.load_threaded_request(game_scene)
	two_button.grab_focus()  # so Enter / Space / controller A pick 2 players
	attract = GameMode.attract_mode()
	time_left = countdown
	if not attract:
		countdown_label.text = "Press 1 or 2 to play"


# In attract mode, counts down and starts the battle with nobody playing when
# time's up.
func _process(delta: float) -> void:
	if started or not attract:
		return
	time_left -= delta
	if time_left <= 0.0:
		start_game(0)
		return
	countdown_label.text = "Setting sail in %d..." % ceili(time_left)


# 1 and 2 pick a mode when let go (see the header). Any other key or
# controller button restarts the countdown; the buttons handle Enter, Space and A.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.physical_keycode in [KEY_1, KEY_2]:
		# Not marked as handled: exit.gd needs 1 and 2 for the quit combo.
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


# Starts the battle: 0 = nobody playing yet, 1 = single player (against the
# computer), 2 = 2 players (see game_mode.gd).
func start_game(choice: int) -> void:
	if started:
		return  # two presses at once would load the game twice
	started = true
	match choice:
		0: GameMode.seats = {1: GameMode.EMPTY, 2: GameMode.EMPTY}
		1: GameMode.seats = {1: GameMode.PLAYER, 2: GameMode.COMPUTER}
		_: GameMode.seats = {1: GameMode.PLAYER, 2: GameMode.PLAYER}
	SplitScreen.remembered = choice == 2  # switched on as the battle starts
	countdown_label.text = "Loading..."
	await get_tree().process_frame  # lets "Loading..." show before any wait
	# Waits for the background load if it isn't finished (usually it is).
	var packed := ResourceLoader.load_threaded_get(game_scene) as PackedScene
	if packed:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(game_scene)


# Builds the screen in code: sea-blue background, then title, buttons,
# countdown and high scores in the middle.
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
	box.add_theme_constant_override("separation", 32)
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
	var one_button := make_button("  single player  [1]  ", 1)
	buttons.add_child(one_button)
	two_button = make_button("  2 Players  [2]  ", 2)
	buttons.add_child(two_button)

	countdown_label = Label.new()
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.add_theme_font_size_override("font_size", roundi(button_size / 2.0))
	box.add_child(countdown_label)

	box.add_child(HighScores.Table.new(HighScores.load_table(), -1, table_size))


# A big button that starts game mode `choice` (see start_game).
func make_button(text: String, choice: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", button_size)
	button.pressed.connect(start_game.bind(choice))
	return button

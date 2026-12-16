class_name GameMode
extends Node
## One player or two: chosen on the start menu (start_menu.gd), and set up
## here when the battle starts.
##
##   2 players: Player 1 against Player 2, in split screen (the normal game).
##   1 player : Player 1 against the computer. Player 2's ship stays, but
##              the computer sails it: it gets a captain
##              (computer_captain.gd), set up from the ship file
##              ships/computer.txt (top speed, cannon power, colour and
##              personality). Sink it to win.
##
## HOW TO USE
##   Add a Node to the main scene and put this script on it. The choice is
##   kept in GameMode.players (a static variable), so it lasts through
##   Restart and only changes on the start menu.
##
## SAVED SETTINGS
##   A few debug picks are saved between launches in SETTINGS_FILE (on this
##   computer, or in the browser for the web build): so far, the computer
##   ship's personality, story mode and which story, and the debug panel's
##   switches and sliders (debug.gd), plus full screen (fullscreen.gd).
##   save_setting() writes one; saved_setting() reads it.
##   Delete the file to go back to the defaults.

## Where settings are saved between launches. "user://" is the game's own
## folder on this computer (on a Mac: ~/Library/Application Support/Godot/
## app_userdata/matey/).
const SETTINGS_FILE := "user://settings.cfg"

## How many people are playing: 1 or 2. Set by the start menu.
static var players := 2
## True while story mode is on: a story plays during the battle
## (story.gd). Switched on and off from the debug panel.
static var story: bool = saved_setting("story", "on", false)
## Which story plays: the name of a file in the stories/ folder, without
## ".txt". Picked from the debug panel.
static var story_name: String = saved_setting("story", "name", "normal")
## The computer ship's personality ("aggressive", "friendly" or
## "explorer"), picked from the debug panel; "" = the one in the ship file.
## Saved between launches (see SAVED SETTINGS).
static var computer_personality: String = saved_setting("computer", "personality", "")


func _ready() -> void:
	if players != 1:
		return
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == 2:
			make_computer_ship(ship)


# Hands Player 2's ship to the computer: settings from the ship file, and a
# captain to sail it.
func make_computer_ship(ship: Node3D) -> void:
	var settings := ComputerCaptain.read_ship_file()
	ship.move_speed = settings.get("top speed", ship.move_speed)
	ship.cannon_power = settings.get("cannon power", ship.cannon_power)
	if settings.has("color"):
		ship.sail_color = settings["color"]
		ship.paint_sails()
	var captain := ComputerCaptain.new()
	captain.personality = settings.get("personality", captain.personality)
	if computer_personality != "":
		captain.personality = computer_personality  # picked in the debug panel
	ship.add_child(captain)
	ship.captain = captain


# A setting saved between launches, or `default` if it was never saved.
static func saved_setting(section: String, key: String, default: Variant) -> Variant:
	var settings := ConfigFile.new()
	# Check it's there first: ConfigFile complains about a missing setting
	# when the default is null (debug.gd's "nothing saved" marker).
	if settings.load(SETTINGS_FILE) != OK or not settings.has_section_key(section, key):
		return default
	return settings.get_value(section, key)


# Saves a setting for next time, keeping the others in the file.
static func save_setting(section: String, key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_FILE)  # fine if it isn't there yet
	settings.set_value(section, key, value)
	var error := settings.save(SETTINGS_FILE)
	if error != OK:
		push_warning("Couldn't save settings to %s (error %d)." % [SETTINGS_FILE, error])


# The computer's captain, or null (a 2 player game).
static func computer_captain(tree: SceneTree) -> ComputerCaptain:
	for ship in tree.get_nodes_in_group("ships"):
		if ship.captain is ComputerCaptain and ship.player > 0:
			return ship.captain
	return null

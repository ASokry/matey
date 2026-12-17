class_name GameMode
extends Node
## One player or two (picked on the start menu), set up as the battle starts,
## plus the settings saved between launches.
##
##   2 players: Player 1 against Player 2, in split screen.
##   1 player : Player 2's ship is sailed by the computer (computer_captain.gd),
##              set up from ships/computer.txt. Sink it to win.
##
## HOW TO USE
##   Put this script on a Node in the main scene. The choice lives in the
##   static GameMode.players, so it outlives the start menu that sets it.
##
## SAVED SETTINGS
##   save_setting() and saved_setting() write and read SETTINGS_FILE (browser
##   storage on the web). Used by the debug panel, story mode and full screen.
##   Delete the file to go back to the defaults.

## Where settings are saved. On a Mac, user:// is
## ~/Library/Application Support/Godot/app_userdata/matey/.
const SETTINGS_FILE := "user://settings.cfg"

## How many people are playing: 1 or 2. Set by the start menu.
static var players := 2
## True while story mode is on (story.gd). Switched from the debug panel.
static var story: bool = saved_setting("story", "on", false)
## Which story plays: a file name in stories/, without ".txt".
static var story_name: String = saved_setting("story", "name", "normal")
## Which seascape the battle is fought in (seascape.gd): a file name in
## seascapes/, without ".txt". Picked in the debug panel.
static var seascape_name: String = saved_setting("sea", "seascape", "begin")
## The computer ship's personality, picked in the debug panel; "" = the one
## in the ship file.
static var computer_personality: String = saved_setting("computer", "personality", "")


func _ready() -> void:
	if players != 1:
		return
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == 2:
			make_computer_ship(ship)


# Hands Player 2's ship to the computer: ship file settings and a captain.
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


# Whether to open full screen: as left last time (fullscreen.gd saves it).
# Never saved: full screen in an exported game, windowed from the editor.
# Never on the web, where a browser only allows it after a click or key.
static func wants_fullscreen() -> bool:
	if OS.has_feature("web"):
		return false
	return saved_setting("view", "fullscreen", not OS.has_feature("editor"))


# A setting saved between launches, or `default` if it was never saved.
static func saved_setting(section: String, key: String, default: Variant) -> Variant:
	var settings := ConfigFile.new()
	# Check first: get_value() complains about a missing key when the default
	# is null (debug.gd's "nothing saved" marker).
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

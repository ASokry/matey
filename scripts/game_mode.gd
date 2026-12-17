class_name GameMode
extends Node
## Who sails each of the two players' ships, and players joining mid-battle,
## plus the settings saved between launches.
##
## SEATS
##   Player 1 and Player 2 each have a seat, which is one of:
##     PLAYER   : a person sails it.
##     COMPUTER : the computer sails it (computer_captain.gd), set up from
##                ships/computer.txt.
##     EMPTY    : no ship.
##   The start menu fills them: 2 = both players; 1 = Player 1 against the
##   computer; nobody picking = both empty, and the sea carries on without
##   them. The battle never ends. Pressing 1 or 2 when that player has no
##   ship afloat (never joined, or sunk) sails a new one in from the edge of
##   the sea, and that seat becomes PLAYER. A sunk player keeps their rank.
##   A seat stays empty until its player presses their button.
##
##   Like the start menu, a press counts when the key is let go, and not if
##   the other key went down meanwhile: 1 and 2 together quit (exit.gd).
##
## HOW TO USE
##   Put this script on a Node in the main scene, after the players' ships.
##   Scripts that care when a player joins put themselves in the
##   PLAYERS_CHANGED group and get _on_players_changed() called.
##
## SAVED SETTINGS
##   save_setting() and saved_setting() write and read SETTINGS_FILE (browser
##   storage on the web). Used by the debug panel, story mode and full screen.
##   Delete the file to go back to the defaults.

## Where settings are saved. On a Mac, user:// is
## ~/Library/Application Support/Godot/app_userdata/matey/.
const SETTINGS_FILE := "user://settings.cfg"

const PLAYER := "player"
const COMPUTER := "computer"
const EMPTY := "empty"
## The group told (via _on_players_changed) when a player joins.
const PLAYERS_CHANGED := "players_changed"

# A new ship comes in from the edge with this much open water round it, at
# least AWAY_FROM_SHIPS from the others (as the French ship does).
const CLEARANCE := 3.0
const AWAY_FROM_SHIPS := 10.0
# Seconds after a sunk ship has gone under before it's removed.
const TIDY_DELAY := 1.0

## Each seat: {1: PLAYER/COMPUTER/EMPTY, 2: ...}. Set by the start menu;
## static so it outlives the start menu.
static var seats := {1: PLAYER, 2: PLAYER}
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

# A fresh, unused copy of each player's ship, to build new ones from:
# {player: Node3D}. Taken before the ships set themselves up.
var spare_ships := {}
# The 1 or 2 key being held down (0 = neither), and whether the other one
# was pressed too while it was down (the quit combo, not a join).
var key_down := 0
var combo := false


## How many people are playing (seats set to PLAYER): 0, 1 or 2.
static func player_count() -> int:
	return seats.values().count(PLAYER)


## True if a person sails `player`'s ship (1 or 2; 0, the French ship, never).
static func is_person(player: int) -> bool:
	return seats.get(player) == PLAYER


# Runs before the ships' _ready (the whole scene enters the tree before any
# of it is ready), so the copies have nothing added at runtime.
func _enter_tree() -> void:
	if not spare_ships.is_empty():
		return
	for ship in get_parent().get_children():
		if ship.get("player") in [1, 2] and ship.has_signal("sank"):
			var copy: Node3D = ship.duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
			copy.water = ship.water
			spare_ships[ship.player] = copy


func _exit_tree() -> void:
	for copy in spare_ships.values():
		copy.free()  # never added to the tree, so nothing else frees them
	spare_ships.clear()


func _ready() -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		if not ship.player in [1, 2]:
			continue
		match seats[ship.player]:
			COMPUTER:
				make_computer_ship(ship)
				watch(ship)
			EMPTY:
				ship.remove_from_group("ships")  # so nothing sees it this frame
				ship.queue_free()
			_:
				watch(ship)


# 1 and 2 bring a player in when let go (see the header). Not marked as
# handled: exit.gd needs 1 and 2 too.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo or not key.physical_keycode in [KEY_1, KEY_2]:
		return
	var number := 1 if key.physical_keycode == KEY_1 else 2
	if key.pressed:
		if key_down == 0:
			key_down = number
			combo = false
		elif number != key_down:
			combo = true  # both held: that's the quit combo
	elif number == key_down:
		key_down = 0
		if not combo:
			join(number)


## Sails a new ship in for `player` if they have none afloat (never joined,
## or sunk). Does nothing while the computer sails their ship.
func join(player: int) -> void:
	if ship_afloat(player) or not spare_ships.has(player):
		return
	var ship: Node3D = spare_ships[player].duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION)
	ship.water = spare_ships[player].water
	var height: float = ship.position.y  # the float height it was made with
	var entry := Sea.find_entry(get_parent(), Sea.players_middle(self), CLEARANCE, AWAY_FROM_SHIPS)
	if entry.is_empty():
		ship.position.y = height  # no room by any wall: its starting spot
	else:
		ship.position = entry.spot + Vector3.UP * height
		ship.rotation.y = Sea.facing(entry.inward)
	ship.recoil_kick = current_knockback(ship.recoil_kick)
	get_parent().add_child(ship)
	seats[player] = PLAYER
	watch(ship)
	get_tree().call_group(PLAYERS_CHANGED, "_on_players_changed")


## `player`'s ship that's still afloat, or null.
func ship_afloat(player: int) -> Node3D:
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == player and not ship.sinking:
			return ship
	return null


# The cannon knockback the other ships have now (the debug panel may have
# changed it), else the debug panel's saved setting, else `fallback`.
func current_knockback(fallback: float) -> float:
	var other := get_tree().get_first_node_in_group("ships")
	if other:
		return other.recoil_kick
	return saved_setting("debug", "cannon knockback", fallback)


# Removes `ship` once it has sunk and gone under, so sunk ships don't pile up
# in a battle that never ends.
func watch(ship: Node3D) -> void:
	ship.sank.connect(func():
		await get_tree().create_timer(ship.sink_time + TIDY_DELAY).timeout
		if is_instance_valid(ship):
			ship.queue_free())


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


# The computer's captain, or null (no computer-sailed player ship).
static func computer_captain(tree: SceneTree) -> ComputerCaptain:
	for ship in tree.get_nodes_in_group("ships"):
		if ship.captain is ComputerCaptain and ship.player > 0:
			return ship.captain
	return null

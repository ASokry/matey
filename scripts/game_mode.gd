class_name GameMode
extends Node
## One player or two: chosen on the start menu (start_menu.gd), and set up
## here when the battle starts.
##
##   2 players: Player 1 against Player 2, in split screen (the normal game).
##   1 player : Player 1 against the computer. Player 2's ship is taken out
##              and the French ship (french_ship.gd) is switched on as the
##              opponent: it starts out peaceful, then hoists the Jolly Roger
##              and comes for you. Sink it to win.
##
## HOW TO USE
##   Add a Node to the main scene and put this script on it. The choice is
##   kept in GameMode.players (a static variable), so it lasts through
##   Restart and only changes on the start menu.

## How many people are playing: 1 or 2. Set by the start menu.
static var players := 2
## True while story mode is on: a story plays during the battle
## (story.gd). Switched on and off from the debug panel.
static var story := false
## Which story plays: the name of a file in the stories/ folder, without
## ".txt". Picked from the debug panel.
static var story_name := "normal"


func _ready() -> void:
	if players != 1:
		return
	# Player 2's ship leaves straight away, before the camera, the restart
	# screen and the rest look for ships.
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player == 2:
			ship.remove_from_group("ships")
			ship.queue_free()
	# The French ship needs the sea's rocks and island in place to find open
	# water, so wait a moment before bringing it in.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var spawner := get_tree().get_first_node_in_group("french_ship_spawner")  # french_ship_spawner.gd
	if spawner:
		spawner.enabled = true

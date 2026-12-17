extends CanvasLayer
## The join prompt: a bar at the bottom of the screen telling players how to
## get into the battle, which never ends (see game_mode.gd):
##   "Press 1 or 2 to play"                when nobody is playing,
##   "Press 2 to play"                     for an empty seat,
##   "Player 1: press 1 to sail again"     a while after a player's ship sinks.
## Hidden while everyone who can play has a ship afloat. Pressing the button
## is handled by game_mode.gd.
##
## Also gives the "win" rank points when a sinking leaves just one of the
## players' ships (1 and 2, the computer's included) afloat.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene. It finds the ships
##   by the "ships" group, and hears of new ones through GameMode's
##   PLAYERS_CHANGED group.

## Seconds to watch a ship go down before "sail again" appears.
@export var show_delay := 2.0
## Size of the text.
@export var font_size := 26
## Gap between the bar and the bottom of the screen, in pixels.
@export var bottom_margin := 24.0

var bar: PanelContainer
var message: Label
# Players whose ship sank more than show_delay ago: {player: true}.
var sunk := {}


func _ready() -> void:
	add_to_group(GameMode.PLAYERS_CHANGED)
	build_screen()
	# Wait a frame so every ship has joined the "ships" group.
	await get_tree().process_frame
	_on_players_changed()


# A player joined: listen to their new ship, and drop their "sail again".
func _on_players_changed() -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player > 0 and not ship.sank.is_connected(_on_ship_sank):
			ship.sank.connect(_on_ship_sank.bind(ship))
			sunk.erase(ship.player)


# A player's ship (or the computer's) has taken its last hit.
func _on_ship_sank(ship: Node3D) -> void:
	var player: int = ship.player
	var afloat := players_afloat()
	if afloat.size() == 1:
		Ranks.award(afloat[0], "win")  # only a player's own ship has a rank
	await get_tree().create_timer(show_delay).timeout
	message.text = winner_text()
	message.show()
	button.show()
	button.grab_focus()  # so Enter / Space / controller A press it
	# A fanfare for the winner of a 2 player match (not a draw, and not a
	# computer match). The file goes in audio/sfx/fanfare.ogg (or .wav/.mp3).
	if GameMode.players == 2:
		Audio.play_sfx("fanfare")
	if not players_afloat().any(func(other): return other.player == player):
		sunk[player] = true  # not back already


func _process(_delta: float) -> void:
	var text := prompt_text()
	if text != message.text:
		message.text = text
		bar.reset_size()  # shrink to fit; it stays centred (grows both ways)
	bar.visible = text != ""


# What the bar says now, or "" for nothing.
func prompt_text() -> String:
	var empty: Array[int] = []
	var lines: Array[String] = []
	for player in [1, 2]:
		if GameMode.seats[player] == GameMode.EMPTY:
			empty.append(player)
		elif GameMode.is_person(player) and sunk.has(player):
			lines.append("Player %d: press %d to sail again" % [player, player])
	if empty.size() == 2:
		lines.push_front("Press 1 or 2 to play")
	elif empty.size() == 1:
		lines.push_front("Press %d to play" % empty[0])
	return "     ".join(lines)


# The players' ships (1 and 2, the computer's included) still afloat.
func players_afloat() -> Array:
	return get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.player > 0 and not ship.sinking)


# Builds the bar in code: the prompt centred at the bottom of the screen.
func build_screen() -> void:
	bar = PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN  # grows up from the bottom
	bar.position.y -= bottom_margin
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.hide()
	add_child(bar)

	message = Label.new()
	message.add_theme_font_size_override("font_size", font_size)
	message.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 6)
	bar.add_child(message)

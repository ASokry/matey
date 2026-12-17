extends CanvasLayer
## End of battle: when a player's ship sinks, says who won and "Press player
## 1 button to continue" in a bar at the bottom of the screen, out of the way.
## The game carries on meanwhile, so the winner can keep sailing. The player 1
## button (the 1 key on the arcade cabinet) goes back to the start screen to
## pick the next battle.
##
## 1 counts when it's let go, and not if 2 was pressed meanwhile: holding
## 1 and 2 together is the quit combo (exit.gd), as on the start screen.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene. It finds the ships
##   by the "ships" group. Only players 1 and 2 count: the French ship
##   (player 0) sinking doesn't end the battle.

## Where pressing 1 goes.
@export_file("*.tscn") var start_scene := "res://scenes/start_menu.tscn"
## Seconds to watch a ship go down before the prompt appears.
@export var show_delay := 2.0
## Size of the text.
@export var font_size := 26
## Gap between the bar and the bottom of the screen, in pixels.
@export var bottom_margin := 24.0

var bar: PanelContainer
var message: Label
# True once a player's ship has sunk: the end is shown (and won) only once.
var ended := false
# The 1 key went down while the prompt was up, and whether 2 was pressed
# too before it was let go (the quit combo, not "continue").
var one_down := false
var combo := false


func _ready() -> void:
	build_screen()
	# Wait a frame so every ship has joined the "ships" group.
	await get_tree().process_frame
	for ship in get_tree().get_nodes_in_group("ships"):
		if ship.player > 0:  # the French ship doesn't count
			ship.sank.connect(_on_ship_sank)


# A ship has taken its last hit.
func _on_ship_sank() -> void:
	if ended:
		return  # already ending (e.g. a second ship sank in the meantime)
	ended = true
	await get_tree().create_timer(show_delay).timeout
	message.text = winner_text()
	bar.show()
	var afloat := players_afloat()
	if afloat.size() == 1:
		Ranks.award(afloat[0], "win")  # only a player's own ship has a rank


# While the prompt is up, letting go of 1 goes back to the start screen
# (see the header). Not marked as handled: exit.gd needs 1 and 2 too.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not bar.visible or key == null or key.echo:
		return
	if key.physical_keycode == KEY_1:
		if key.pressed:
			one_down = true
			combo = false
		elif one_down and not combo:
			get_tree().change_scene_to_file(start_scene)
	elif key.physical_keycode == KEY_2 and key.pressed and one_down:
		combo = true


# The players' ships (1 and 2, the computer's included) still afloat.
func players_afloat() -> Array:
	return get_tree().get_nodes_in_group("ships").filter(
		func(ship): return ship.player > 0 and not ship.sinking)


# "Player 1 wins!", a draw, or (1 player) whether you beat the computer.
func winner_text() -> String:
	var afloat := players_afloat()
	if GameMode.players == 1:
		if afloat.is_empty():
			return "Both ships sank! It's a draw."
		if afloat.size() == 1 and afloat[0].player == 1:
			return "You sank the computer's ship! You win!"
		return "Your ship sank! Game over."
	if afloat.size() == 1:
		return "Player %d wins!" % afloat[0].player
	if afloat.is_empty():
		return "Both ships sank! It's a draw."
	return "A ship went down!"  # more than two ships: the battle goes on


# Builds the bar in code: the result and the prompt side by side, centred at
# the bottom of the screen, hidden until a sinking.
func build_screen() -> void:
	bar = PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN  # grows up from the bottom
	bar.position.y -= bottom_margin
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.hide()
	add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	bar.add_child(row)

	message = add_text(row, Color.WHITE)
	add_text(row, Color(1.0, 0.85, 0.3)).text = "Press player 1 button to continue"


# Adds an outlined label to `row` in `color`.
func add_text(row: HBoxContainer, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	row.add_child(label)
	return label

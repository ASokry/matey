extends CanvasLayer
## Debug mode: a small panel for testing, opened and closed with the 1 key.
##
## WHAT'S ON IT
##   Every on/off switch below starts OFF; turn on what you want to test.
##
##   Split screen : both players on one display, side by side, each with a
##                 camera chasing their own ship (split_screen.gd). Unlike
##                 the other settings, this one stays on through Restart.
##   Wind        : switches the wind on and off (see wind.gd). Off = ships
##                 sail at full speed in every direction, no sideways drift.
##   Wind speed  : how strong the wind is ("Strength" in wind.gd), shown as a
##                 percentage. 100% is normal; 0% is a flat calm (sails do
##                 nothing); 200% is a gale (ships sail twice as fast).
##   Cannon knockback : how hard each shot shoves the firing ship sideways
##                 ("Recoil Kick" in boat.gd), for every ship. 0 = none;
##                 the game starts at 2.5.
##   Bottles     : messages in bottles on or off (bottle_spawner.gd). On =
##                 a bottle drops in every "Bottle time" seconds, up to "Max
##                 bottles" in the sea at once (then the next waits until one
##                 is picked up). Off = no new ones; any out there stay.
##   Bottle time : seconds between bottles. Changing it takes effect
##                 straight away; 30 at the start.
##   Max bottles : the most bottles in the sea at once, 1 to 10; 3 at the
##                 start. Lowering it doesn't remove bottles already out
##                 there; new ones just wait until there's room.
##   Bottle beacon : the bottles' beam of light and glow, on or off
##                 (bottle.gd). Changes the ones already out there too.
##   Kraken      : the kraken on or off (kraken.gd). Off pauses its countdown
##                 and sends any tentacle that's up back under; on carries
##                 the countdown on from where it paused. Beating a tentacle
##                 switches it off by itself, and this switch follows.
##   Kraken slayer : on = the ship that deals a kraken tentacle its last
##                 blow (a shot or a ram) gets red sails ("Slayer Sails" in
##                 kraken.gd).
##                 Off = no reward, and any red sails go back to normal.
##   Whirlpool   : the whirlpool on or off (whirlpool.gd). On: it appears in
##                 open water away from the ships and drags things round.
##                 Off: it fades away.
##   Middle radius : how close to the whirlpool's middle a ship must be to
##                 be dragged under and damaged ("Middle Radius" in
##                 whirlpool.gd), 0.5 to 4; 1.5 at the start.
##
## Use the mouse on the panel. Its controls never take the keyboard, so both
## players keep sailing while it's open (the arrow keys included). Each time it opens, it
## reads the game's current settings, so it always shows what's in play.
## Settings last until the game restarts (Restart reloads everything).
##
## THE 1 KEY AND THE EXIT COMBO
##   Holding 1 and 2 together quits the game (exit.gd). Pressing 1 with 2
##   already held is left to that, so it doesn't open this panel.
##
## HOW TO USE
##   Add a CanvasLayer node to the main scene and put this script on it.
##
## ADDING A CONTROL
##   1. A variable for it under "The controls" below.
##   2. A line in build_panel() using add_switch() or add_slider().
##   3. Its handler under "What each control does".
##   4. A few lines in refresh() so it shows the game's current value.
##   5. A line in the list at the top of this file.

## The key that opens and closes the panel (the 1 on the top row).
const TOGGLE_KEY := KEY_1

# Slider ranges.
const MIN_WIND := 0.0          # wind speed: 1.0 = normal wind, 2.0 = double
const MAX_WIND := 2.0
const MIN_KNOCKBACK := 0.0     # cannon knockback, in units per second of shove
const MAX_KNOCKBACK := 10.0
const MIN_BOTTLE_TIME := 1.0   # bottle time, in seconds
const MAX_BOTTLE_TIME := 120.0
const MIN_MAX_BOTTLES := 1     # max bottles
const MAX_MAX_BOTTLES := 10
const MIN_MIDDLE := 0.5        # whirlpool middle radius, in units
const MAX_MIDDLE := 4.0

# Panel layout, in pixels.
const PANEL_POSITION := Vector2(12, 12)  # from the top-left corner
const PADDING := 10                      # inside the panel's edge
const ROW_GAP := 8                       # between rows, and within a row
const SLIDER_WIDTH := 160
const NUMBER_WIDTH := 48                 # room for the number after a slider

var panel: PanelContainer
# The controls, in the order they appear on the panel.
var split_toggle: CheckButton
var wind_toggle: CheckButton
var speed_slider: HSlider
var knockback_slider: HSlider
var bottles_toggle: CheckButton
var bottle_time_slider: HSlider
var max_bottles_slider: HSlider
var beacon_toggle: CheckButton
var kraken_toggle: CheckButton
var slayer_toggle: CheckButton
var whirlpool_toggle: CheckButton
var middle_slider: HSlider
# The number shown after each slider: {slider: its Label}.
var number_labels := {}


func _ready() -> void:
	layer = 5  # above the game's own buttons
	build_panel()
	panel.hide()
	# Split screen stays on through Restart: put it back once the rest of the
	# reloaded scene (the ships especially) has set itself up.
	if SplitScreen.remembered:
		SplitScreen.set_on.call_deferred(get_tree(), true)


# While the panel is open, keep the Kraken switch in step with the game:
# the kraken switches itself off when a tentacle is beaten.
func _process(_delta: float) -> void:
	if not panel.visible:
		return
	var kraken := find_kraken()
	if kraken and kraken_toggle.button_pressed != kraken.enabled:
		kraken_toggle.set_pressed_no_signal(kraken.enabled)


# The 1 key opens and closes the panel.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode != TOGGLE_KEY:
		return
	if Input.is_physical_key_pressed(KEY_2):
		return  # 2 is held: that's the exit combo, not us
	get_viewport().set_input_as_handled()
	if panel.visible:
		panel.hide()
	else:
		refresh()
		panel.show()


# =============================================================================
# FINDING WHAT THE CONTROLS CHANGE
# Each part of the game is found by its group, so this panel works even if
# some of them are missing from the scene (their controls are greyed out).
# =============================================================================

func find_wind() -> Node:
	return get_tree().get_first_node_in_group("wind")            # wind.gd

func find_spawner() -> Node:
	return get_tree().get_first_node_in_group("bottle_spawner")  # bottle_spawner.gd

func find_kraken() -> Node:
	return get_tree().get_first_node_in_group("kraken")          # kraken.gd

func find_whirlpool() -> Node:
	return get_tree().get_first_node_in_group("whirlpool")       # whirlpool.gd


# Makes the controls match the game as it is right now (run each time the
# panel opens). set_..._no_signal changes a control without setting anything
# in the game.
func refresh() -> void:
	split_toggle.set_pressed_no_signal(SplitScreen.is_on(get_tree()))

	var wind := find_wind()
	wind_toggle.disabled = wind == null
	speed_slider.editable = wind != null
	if wind:
		wind_toggle.set_pressed_no_signal(wind.enabled)
		speed_slider.set_value_no_signal(wind.strength)
		show_speed(wind.strength)

	var ship := get_tree().get_first_node_in_group("ships")  # boat.gd
	knockback_slider.editable = ship != null
	if ship:
		knockback_slider.set_value_no_signal(ship.recoil_kick)
		show_knockback(ship.recoil_kick)

	var spawner := find_spawner()
	bottles_toggle.disabled = spawner == null
	bottle_time_slider.editable = spawner != null
	max_bottles_slider.editable = spawner != null
	beacon_toggle.disabled = spawner == null
	if spawner:
		bottles_toggle.set_pressed_no_signal(spawner.enabled)
		bottle_time_slider.set_value_no_signal(spawner.bottle_time)
		show_bottle_time(spawner.bottle_time)
		max_bottles_slider.set_value_no_signal(spawner.max_bottles)
		show_max_bottles(spawner.max_bottles)
		beacon_toggle.set_pressed_no_signal(spawner.beacon)

	var kraken := find_kraken()
	kraken_toggle.disabled = kraken == null
	slayer_toggle.disabled = kraken == null
	if kraken:
		kraken_toggle.set_pressed_no_signal(kraken.enabled)
		slayer_toggle.set_pressed_no_signal(kraken.slayer_sails)

	var whirlpool := find_whirlpool()
	whirlpool_toggle.disabled = whirlpool == null
	middle_slider.editable = whirlpool != null
	if whirlpool:
		whirlpool_toggle.set_pressed_no_signal(whirlpool.enabled)
		middle_slider.set_value_no_signal(whirlpool.middle_radius)
		show_middle(whirlpool.middle_radius)


# =============================================================================
# WHAT EACH CONTROL DOES (in panel order)
# =============================================================================

# --- View ---

func _on_split_toggled(on: bool) -> void:
	SplitScreen.set_on(get_tree(), on)


# --- Wind ---

func _on_wind_toggled(on: bool) -> void:
	var wind := find_wind()
	if wind:
		wind.enabled = on


func _on_speed_changed(value: float) -> void:
	var wind := find_wind()
	if wind:
		wind.strength = value
	show_speed(value)


func show_speed(value: float) -> void:
	show_number(speed_slider, "%d%%" % roundi(value * 100.0))


# --- Cannons (every ship) ---

func _on_knockback_changed(value: float) -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		ship.recoil_kick = value
	show_knockback(value)


func show_knockback(value: float) -> void:
	show_number(knockback_slider, "%.1f" % value)


# --- Bottles: all four controls change the bottle spawner's settings ---

func set_spawner(setting: String, value: Variant) -> void:
	var spawner := find_spawner()
	if spawner:
		spawner.set(setting, value)


func _on_bottles_toggled(on: bool) -> void:
	set_spawner("enabled", on)


func _on_bottle_time_changed(value: float) -> void:
	set_spawner("bottle_time", value)
	show_bottle_time(value)


func show_bottle_time(value: float) -> void:
	show_number(bottle_time_slider, "%d s" % roundi(value))


func _on_max_bottles_changed(value: float) -> void:
	set_spawner("max_bottles", roundi(value))
	show_max_bottles(value)


func show_max_bottles(value: float) -> void:
	show_number(max_bottles_slider, "%d" % roundi(value))


func _on_beacon_toggled(on: bool) -> void:
	set_spawner("beacon", on)


# --- Kraken ---

func _on_kraken_toggled(on: bool) -> void:
	var kraken := find_kraken()
	if kraken:
		kraken.enabled = on


func _on_slayer_toggled(on: bool) -> void:
	var kraken := find_kraken()
	if kraken:
		kraken.slayer_sails = on


# --- Whirlpool ---

func _on_whirlpool_toggled(on: bool) -> void:
	var whirlpool := find_whirlpool()
	if whirlpool:
		whirlpool.enabled = on


func _on_middle_changed(value: float) -> void:
	var whirlpool := find_whirlpool()
	if whirlpool:
		whirlpool.middle_radius = value
	show_middle(value)


func show_middle(value: float) -> void:
	show_number(middle_slider, "%.1f" % value)


# =============================================================================
# BUILDING THE PANEL
# =============================================================================

# Builds the panel in code: a box in the top-left corner holding a title
# and then one row per control, top to bottom.
func build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = PANEL_POSITION
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, PADDING)
	panel.add_child(margin)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_GAP)
	margin.add_child(rows)

	var title := Label.new()
	title.text = "DEBUG  (press 1 to close)"
	rows.add_child(title)

	split_toggle = add_switch(rows, "Split screen", _on_split_toggled)
	wind_toggle = add_switch(rows, "Wind", _on_wind_toggled)
	speed_slider = add_slider(rows, "Wind speed", MIN_WIND, MAX_WIND, 0.1, _on_speed_changed)
	knockback_slider = add_slider(rows, "Cannon knockback", MIN_KNOCKBACK, MAX_KNOCKBACK, 0.5, _on_knockback_changed)
	bottles_toggle = add_switch(rows, "Bottles", _on_bottles_toggled)
	bottle_time_slider = add_slider(rows, "Bottle time", MIN_BOTTLE_TIME, MAX_BOTTLE_TIME, 1.0, _on_bottle_time_changed)
	max_bottles_slider = add_slider(rows, "Max bottles", MIN_MAX_BOTTLES, MAX_MAX_BOTTLES, 1.0, _on_max_bottles_changed)
	beacon_toggle = add_switch(rows, "Bottle beacon", _on_beacon_toggled)
	kraken_toggle = add_switch(rows, "Kraken", _on_kraken_toggled)
	slayer_toggle = add_switch(rows, "Kraken slayer", _on_slayer_toggled)
	whirlpool_toggle = add_switch(rows, "Whirlpool", _on_whirlpool_toggled)
	middle_slider = add_slider(rows, "Middle radius", MIN_MIDDLE, MAX_MIDDLE, 0.1, _on_middle_changed)


# Adds an on/off switch labelled `text`; `on_toggled(on)` runs when it's
# flipped.
func add_switch(rows: VBoxContainer, text: String, on_toggled: Callable) -> CheckButton:
	var switch := CheckButton.new()
	switch.text = text
	switch.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	switch.toggled.connect(on_toggled)
	rows.add_child(switch)
	return switch


# Adds a row: a label, a slider from `low` to `high` in steps of `step`,
# and the slider's number after it (set with show_number).
# `on_changed(value)` runs when the slider moves.
func add_slider(rows: VBoxContainer, text: String, low: float, high: float, step: float, on_changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	rows.add_child(row)

	var label := Label.new()
	label.text = text
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # line the sliders up on the right
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE  # the arrow keys keep sailing
	slider.value_changed.connect(on_changed)
	row.add_child(slider)

	var number := Label.new()
	number.custom_minimum_size = Vector2(NUMBER_WIDTH, 0)
	row.add_child(number)
	number_labels[slider] = number
	return slider


# Sets the number shown after `slider`.
func show_number(slider: HSlider, text: String) -> void:
	number_labels[slider].text = text

extends CanvasLayer
## Debug panel for testing. Press 1 to open or close it, then use the mouse:
## its controls never take the keyboard, so both players keep sailing.
## Each time it opens it reads the game's current settings.
##
## CONTROLS (switches start off, except Bottles)
##   Split screen     both players side by side (split_screen.gd). Kept through
##                    Restart; greyed out in a 1 player game.
##   Computer         the computer ship's personality (computer_captain.gd);
##                    "from file" uses ships/computer.txt. Greyed out with 2 players.
##   Story mode       plays the picked story (story.gd). On: from the top. Off:
##                    stops where it is. Kept through Restart, which starts it over.
##   Story            which story: every .txt file in stories/ ("normal" at first).
##   Wind             wind on or off (wind.gd). Off = full speed every way.
##   Wind speed       wind strength: 100% normal, 0% flat calm, 200% gale.
##   Cannon knockback sideways shove per shot, for every ship (boat.gd).
##   Bottles          message bottles drop in now and then (bottle_spawner.gd).
##   Bottle time      average seconds between bottles.
##   Max bottles      most bottles at sea at once (1 to 10).
##   Bottle beacon    the bottles' coloured beams of light (bottle.gd).
##   Kraken           the kraken (kraken.gd). Off pauses its countdown.
##   Kraken slayer    red sails for whoever lands the last blow on a tentacle.
##   Whirlpool        the whirlpool (whirlpool.gd).
##   Middle radius    how near its middle a ship is dragged under (0.5 to 4).
##   Storm            a storm that builds a stage every 12 s (storm.gd).
##   Storm severity   how far it builds: 1 rain, 2 winds, 3 lightning, 4 waterspouts.
##   French ship      a third ship the computer sails (french_ship_spawner.gd).
##   The Kraken and French ship switch themselves off when beaten or sunk;
##   the panel follows.
##
## SAVED BETWEEN LAUNCHES
##   Every switch and slider changed here is saved (GameMode.save_setting)
##   and put back as each battle starts. Not saved: Split screen (the start
##   menu decides it), changes a story makes, and switches that flip themselves.
##
## The 1 key is ignored while 2 is held: 1 + 2 is the quit combo (exit.gd).
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene.
##   To add a control: a variable under "The controls", a line in build_panel()
##   (add_switch, add_slider or add_choice), its handler, a few lines in
##   refresh(), and a line in the list above.

## The key that opens and closes the panel (the 1 on the top row).
const TOGGLE_KEY := KEY_1
# For the names of the storm's stages.
const StormScript := preload("res://scripts/storm.gd")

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
var scroller: ScrollContainer
# The controls, in the order they appear on the panel.
var split_toggle: CheckButton
var computer_list: OptionButton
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
var french_toggle: CheckButton
var storm_toggle: CheckButton
var story_toggle: CheckButton
var story_list: OptionButton
var severity_slider: HSlider
# The number shown after each slider: {slider: its Label}.
var number_labels := {}
# The controls whose settings are saved between launches:
# {control: [its name in the settings file, its handler]}.
var saved_controls := {}


func _ready() -> void:
	layer = 5  # above the game's own buttons
	add_to_group("debug")  # how story mode (story.gd) finds the panel
	build_panel()
	panel.hide()
	# Split screen stays on through Restart: put it back once the ships are set up.
	if SplitScreen.remembered and GameMode.players == 2:
		SplitScreen.set_on.call_deferred(get_tree(), true)
	restore_saved()


# While open, keep the Kraken and French ship switches in step: each can
# switch itself off (a beaten tentacle, a sunk ship).
func _process(_delta: float) -> void:
	if not panel.visible:
		return
	var kraken := find_kraken()
	if kraken and kraken_toggle.button_pressed != kraken.enabled:
		kraken_toggle.set_pressed_no_signal(kraken.enabled)
	var french := find_french()
	if french and french_toggle.button_pressed != french.enabled:
		french_toggle.set_pressed_no_signal(french.enabled)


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
# Found by group, so a part missing from the scene just greys out its controls.
# =============================================================================

func find_wind() -> Node:
	return get_tree().get_first_node_in_group("wind")            # wind.gd

func find_spawner() -> Node:
	return get_tree().get_first_node_in_group("bottle_spawner")  # bottle_spawner.gd

func find_kraken() -> Node:
	return get_tree().get_first_node_in_group("kraken")          # kraken.gd

func find_whirlpool() -> Node:
	return get_tree().get_first_node_in_group("whirlpool")       # whirlpool.gd

func find_story() -> Node:
	return get_tree().get_first_node_in_group("story")           # story.gd

func find_storm() -> Node:
	return get_tree().get_first_node_in_group("storm")           # storm.gd

func find_french() -> Node:
	return get_tree().get_first_node_in_group("french_ship_spawner")  # french_ship_spawner.gd


# Makes the controls match the game (runs each time the panel opens).
# set_..._no_signal changes a control without touching the game.
func refresh() -> void:
	split_toggle.set_pressed_no_signal(SplitScreen.is_on(get_tree()))
	split_toggle.disabled = GameMode.players == 1  # only one ship to show

	var captain := GameMode.computer_captain(get_tree())
	computer_list.disabled = captain == null
	# Item 0 is the ship file's choice; the rest are the personalities in order.
	var from_file: String = ComputerCaptain.read_ship_file().get("personality", "aggressive")
	computer_list.set_item_text(0, "from file (%s)" % from_file)
	computer_list.select(ComputerCaptain.PERSONALITIES.find(GameMode.computer_personality) + 1)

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

	var story := find_story()
	story_toggle.disabled = story == null
	story_toggle.set_pressed_no_signal(GameMode.story)
	story_list.disabled = story == null
	story_list.clear()
	if story:
		for story_name in story.story_names():
			story_list.add_item(story_name)
			if story_name == GameMode.story_name:
				story_list.select(story_list.item_count - 1)

	var storm := find_storm()
	storm_toggle.disabled = storm == null
	severity_slider.editable = storm != null
	if storm:
		storm_toggle.set_pressed_no_signal(storm.enabled)
		severity_slider.set_value_no_signal(storm.severity)
		show_severity(storm.severity)

	var french := find_french()
	french_toggle.disabled = french == null
	if french:
		french_toggle.set_pressed_no_signal(french.enabled)


# =============================================================================
# WHAT EACH CONTROL DOES (in panel order)
# =============================================================================

# --- View ---

func _on_split_toggled(on: bool) -> void:
	SplitScreen.set_on(get_tree(), on)


func _on_computer_picked(index: int) -> void:
	# Item 0 is "from file": no pick of our own.
	GameMode.computer_personality = "" if index == 0 else ComputerCaptain.PERSONALITIES[index - 1]
	GameMode.save_setting("computer", "personality", GameMode.computer_personality)
	var captain := GameMode.computer_captain(get_tree())
	if captain:
		if GameMode.computer_personality == "":
			captain.personality = ComputerCaptain.read_ship_file().get("personality", "aggressive")
		else:
			captain.personality = GameMode.computer_personality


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


# --- Story ---

func _on_story_toggled(on: bool) -> void:
	var story := find_story()
	if story == null:
		return
	if on:
		story.start()
	else:
		story.stop()
	GameMode.save_setting("story", "on", on)


func _on_story_picked(index: int) -> void:
	GameMode.story_name = story_list.get_item_text(index)
	GameMode.save_setting("story", "name", GameMode.story_name)
	var story := find_story()
	if story and GameMode.story:
		story.start()  # already playing one: switch to this one, from the top


# --- Storm ---

func _on_storm_toggled(on: bool) -> void:
	var storm := find_storm()
	if storm:
		storm.enabled = on


func _on_severity_changed(value: float) -> void:
	var storm := find_storm()
	if storm:
		storm.severity = int(value)
	show_severity(value)


# "3 lightning": the number and what that level goes up to.
func show_severity(value: float) -> void:
	var names: Array = StormScript.STAGE_NAMES
	show_number(severity_slider, "%d %s" % [int(value), names[int(value)]])


# --- French ship ---

func _on_french_toggled(on: bool) -> void:
	var french := find_french()
	if french:
		french.enabled = on


# =============================================================================
# SAVED BETWEEN LAUNCHES
# =============================================================================

# Saves `control`'s value under `key` whenever it's changed on the panel.
# Stories call the handlers directly, not the controls, so they're never saved.
func remember(control: Control, key: String, handler: Callable) -> void:
	saved_controls[control] = [key, handler]
	var save := func(value: Variant) -> void: GameMode.save_setting("debug", key, value)
	if control is CheckButton:
		control.toggled.connect(save)
	elif control is HSlider:
		control.value_changed.connect(save)


# Puts back every saved setting as each battle starts. Waits two physics
# frames first so the rocks and islands are in place for anything that needs
# open water (the French ship, the whirlpool).
func restore_saved() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for control in saved_controls:
		var key: String = saved_controls[control][0]
		var value: Variant = GameMode.saved_setting("debug", key, null)
		if value != null:
			saved_controls[control][1].call(value)


# =============================================================================
# BUILDING THE PANEL
# =============================================================================

# Builds the panel in code: a box in the top-left corner, a title, then one
# row per control.
func build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = PANEL_POSITION
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, PADDING)
	panel.add_child(margin)

	# The rows scroll when the panel is taller than the window.
	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroller)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_GAP)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(rows)
	fit_to_window.call_deferred()
	get_viewport().size_changed.connect(fit_to_window)

	var title := Label.new()
	title.text = "DEBUG  (press 1 to close)"
	rows.add_child(title)

	split_toggle = add_switch(rows, "Split screen", _on_split_toggled)
	computer_list = add_choice(rows, "Computer", _on_computer_picked)
	computer_list.add_item("from file")
	for personality in ComputerCaptain.PERSONALITIES:
		computer_list.add_item(personality)
	story_toggle = add_switch(rows, "Story mode", _on_story_toggled)
	story_list = add_choice(rows, "Story", _on_story_picked)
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
	storm_toggle = add_switch(rows, "Storm", _on_storm_toggled)
	severity_slider = add_slider(rows, "Storm severity", 1, 4, 1.0, _on_severity_changed)
	french_toggle = add_switch(rows, "French ship", _on_french_toggled)

	# Saved between launches (see remember). Split screen isn't: the start
	# menu decides it. Story mode, Story and Computer save themselves.
	remember(wind_toggle, "wind", _on_wind_toggled)
	remember(speed_slider, "wind speed", _on_speed_changed)
	remember(knockback_slider, "cannon knockback", _on_knockback_changed)
	remember(bottles_toggle, "bottles", _on_bottles_toggled)
	remember(bottle_time_slider, "bottle time", _on_bottle_time_changed)
	remember(max_bottles_slider, "max bottles", _on_max_bottles_changed)
	remember(beacon_toggle, "bottle beacon", _on_beacon_toggled)
	remember(kraken_toggle, "kraken", _on_kraken_toggled)
	remember(slayer_toggle, "kraken slayer", _on_slayer_toggled)
	remember(whirlpool_toggle, "whirlpool", _on_whirlpool_toggled)
	remember(middle_slider, "middle radius", _on_middle_changed)
	remember(storm_toggle, "storm", _on_storm_toggled)
	remember(severity_slider, "storm severity", _on_severity_changed)
	remember(french_toggle, "french ship", _on_french_toggled)


# Makes the panel as tall as its rows, but no taller than the window.
func fit_to_window() -> void:
	var room := get_viewport().get_visible_rect().size.y - PANEL_POSITION.y * 2.0 - PADDING * 2.0
	var rows := scroller.get_child(0) as Control
	scroller.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)
	# Room for the scroll bar beside the rows, so it doesn't cover them.
	var bar := scroller.get_v_scroll_bar().get_combined_minimum_size().x + ROW_GAP
	scroller.custom_minimum_size.x = rows.get_combined_minimum_size().x + bar
	panel.reset_size()


# Adds an on/off switch; `on_toggled(on)` runs when it's flipped.
func add_switch(rows: VBoxContainer, text: String, on_toggled: Callable) -> CheckButton:
	var switch := CheckButton.new()
	switch.text = text
	switch.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	switch.toggled.connect(on_toggled)
	rows.add_child(switch)
	return switch


# Adds a label and a drop-down list; `on_picked(index)` runs on a pick.
func add_choice(rows: VBoxContainer, text: String, on_picked: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	rows.add_child(row)
	var label := Label.new()
	label.text = text
	row.add_child(label)
	var list := OptionButton.new()
	list.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(on_picked)
	row.add_child(list)
	return list


# Adds a label, a slider and the number after it (see show_number);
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

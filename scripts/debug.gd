extends CanvasLayer
## Debug mode: a small panel for testing, opened and closed with the 1 key.
##
## WHAT'S ON IT
##   Every on/off switch below starts OFF (except Bottles, which starts ON);
##   turn on what you want to test.
##
##   Split screen : both players on one display, side by side, each with a
##                 camera chasing their own ship (split_screen.gd). It
##                 stays on through Restart (so does Story mode).
##                 Greyed out in a 1 player game (game_mode.gd).
##   Computer    : the personality of the ship the computer sails in a 1
##                 player game (computer_captain.gd): aggressive (hunts you),
##                 friendly (sails beside you, fights back only when hit) or
##                 explorer (roams and picks up bottles, fights back only
##                 when hit). "from file" uses the one in ships/computer.txt.
##                 A change takes effect at once and is saved for next time
##                 (GameMode.save_setting).
##                 Greyed out in a 2 player game.
##   Story mode  : plays the story picked below (story.gd): a list of
##                 plain-English lines that switch these settings on and off
##                 over time. On: starts it from the top. Off: stops it where it is
##                 (what it switched on stays on). Like Split screen, it
##                 stays on through Restart, which starts it over.
##   Story       : which story Story mode plays: every .txt file in the
##                 stories/ folder, by name ("normal" at the start). Picking
##                 another while Story mode is on starts that one from the
##                 top. Kept through Restart.
##   Wind        : switches the wind on and off (see wind.gd). Off = ships
##                 sail at full speed in every direction, no sideways drift.
##   Wind speed  : how strong the wind is ("Strength" in wind.gd), shown as a
##                 percentage. 100% is normal; 0% is a flat calm (ships make
##                 only their own half speed); 200% is a gale (the wind's
##                 half counts double: up to one and a half times as fast).
##   Cannon knockback : how hard each shot shoves the firing ship sideways
##                 ("Recoil Kick" in boat.gd), for every ship. 0 = none;
##                 the game starts at 2.5.
##   Bottles     : messages in bottles on or off (bottle_spawner.gd); ON at
##                 the start. On = a bottle drops in at random times, about
##                 every "Bottle time" seconds, up to "Max
##                 bottles" in the sea at once (then the next waits until one
##                 is picked up). Off = no new ones; any out there stay.
##   Bottle time : average seconds between bottles (each gap is random, half
##                 to one and a half times this). Changing it takes effect
##                 straight away; 30 at the start.
##   Max bottles : the most bottles in the sea at once, 1 to 10; 3 at the
##                 start. Lowering it doesn't remove bottles already out
##                 there; new ones just wait until there's room.
##   Bottle beacon : the bottles' beams of light and glow (in each bottle's
##                 colour: red heal, blue speed, yellow shield), on or off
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
##   French ship : a third ship the computer sails (french_ship.gd, brought
##                 in by french_ship_spawner.gd). On: it appears away from
##                 the players flying French colours and cruises about,
##                 ignoring them; 30 seconds later it hoists the Jolly Roger
##                 and hunts the nearest player. It takes 10 hits to sink.
##                 Off: it's removed. Once it sinks it switches itself off,
##                 and this switch follows.
##   Storm       : a storm on or off (storm.gd). On: it builds up a stage
##                 every 12 seconds, as far as "Storm severity": clouds and
##                 rain, then swirling winds (it takes over the wind), then
##                 lightning (now and then hitting a ship for 1 hit), then
##                 waterspouts (a caught ship is thrown across the sea and
##                 takes 1 hit). Off: the sky clears and the wind goes back.
##   Storm severity : how far the storm builds, 1 (clouds and rain) to 4
##                 (waterspouts); 4 at the start. Lowering it calms the storm
##                 down to that stage straight away.
##   Master / Music / Ambience / Sound effects volume : the loudness of each
##                 audio channel (audio_manager.gd, the Audio autoload), 0% to
##                 100%. Music is the background tune, Ambience the waves and
##                 rain, Sound effects the cannons, hits, splashes and so on.
##                 Master is everything together. Starts at the values in
##                 audio_manager.gd (START_VOLUMES); changes are saved.
##   Middle radius : how close to the whirlpool's middle a ship must be to
##                 be dragged under and damaged ("Middle Radius" in
##                 whirlpool.gd), 0.5 to 4; 1.5 at the start.
##
## Use the mouse on the panel. Its controls never take the keyboard, so both
## players keep sailing while it's open (the arrow keys included). Each time it opens, it
## reads the game's current settings, so it always shows what's in play.
## SAVED BETWEEN LAUNCHES
##   Every switch and slider you change here is saved (GameMode.save_setting)
##   and put back as each battle starts: after Restart, and the next time
##   the game is launched. Split screen isn't (the start menu decides it).
##   Changes a story makes aren't saved, and neither are switches that flip
##   themselves (the kraken when beaten, the French ship when it sinks).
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
##   2. A line in build_panel() using add_switch(), add_slider() or
##      add_choice() (a drop-down list).
##   3. Its handler under "What each control does".
##   4. A few lines in refresh() so it shows the game's current value.
##   5. A line in the list at the top of this file.

## The key that opens and closes the panel (the 1 on the top row).
const TOGGLE_KEY := KEY_1
# The storm's script, for the names of its stages.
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

# The audio channels with a volume slider.
const VOLUME_SLIDERS := ["Master", "Music", "Ambience", "SFX"]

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
var master_slider: HSlider
var music_slider: HSlider
var ambience_slider: HSlider
var sfx_slider: HSlider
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
	# Split screen stays on through Restart: put it back once the rest of the
	# reloaded scene (the ships especially) has set itself up.
	if SplitScreen.remembered and GameMode.players == 2:
		SplitScreen.set_on.call_deferred(get_tree(), true)
	restore_saved()


# While the panel is open, keep the Kraken and French ship switches in step
# with the game: each switches itself off (the kraken when a tentacle is
# beaten, the French ship when it sinks).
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

func find_story() -> Node:
	return get_tree().get_first_node_in_group("story")           # story.gd

func find_storm() -> Node:
	return get_tree().get_first_node_in_group("storm")           # storm.gd

func find_french() -> Node:
	return get_tree().get_first_node_in_group("french_ship_spawner")  # french_ship_spawner.gd


# Makes the controls match the game as it is right now (run each time the
# panel opens). set_..._no_signal changes a control without setting anything
# in the game.
func refresh() -> void:
	split_toggle.set_pressed_no_signal(SplitScreen.is_on(get_tree()))
	split_toggle.disabled = GameMode.players == 1  # only one ship to show

	var captain := GameMode.computer_captain(get_tree())
	computer_list.disabled = captain == null
	# The first item is the ship file's own choice; the rest are the
	# personalities, in order.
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

	for bus_name in VOLUME_SLIDERS:
		var slider := volume_slider(bus_name)
		var volume: float = Audio.get_volume(bus_name)
		slider.set_value_no_signal(volume)
		show_volume(slider, volume)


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


# --- Audio volume (the Audio autoload, audio_manager.gd) ---

# The sliders' channels: {channel name in audio_manager.gd: slider name}.
func volume_slider(bus_name: String) -> HSlider:
	return {"Master": master_slider, "Music": music_slider,
			"Ambience": ambience_slider, "SFX": sfx_slider}[bus_name]


func _on_master_changed(value: float) -> void:
	set_volume("Master", value)

func _on_music_changed(value: float) -> void:
	set_volume("Music", value)

func _on_ambience_changed(value: float) -> void:
	set_volume("Ambience", value)

func _on_sfx_changed(value: float) -> void:
	set_volume("SFX", value)


func set_volume(bus_name: String, value: float) -> void:
	Audio.set_volume(bus_name, value)
	show_volume(volume_slider(bus_name), value)


func show_volume(slider: HSlider, value: float) -> void:
	show_number(slider, "%d%%" % roundi(value * 100.0))


# =============================================================================
# SAVED BETWEEN LAUNCHES
# =============================================================================

# Marks `control` as one whose setting is saved: each time you change it on
# the panel, its new value goes into the settings file under `key`
# (GameMode.save_setting). Changes a story makes call the handlers directly,
# not the controls, so they're never saved.
func remember(control: Control, key: String, handler: Callable) -> void:
	saved_controls[control] = [key, handler]
	var save := func(value: Variant) -> void: GameMode.save_setting("debug", key, value)
	if control is CheckButton:
		control.toggled.connect(save)
	elif control is HSlider:
		control.value_changed.connect(save)


# Puts back every saved setting, as if it had just been changed on the
# panel. Runs as each battle starts (including after Restart). Waits two
# physics frames first, like game_mode.gd, so the sea's rocks and islands are
# in place for anything that needs open water (the French ship, the
# whirlpool).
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

	# The rows scroll (mouse wheel, or drag the bar) when the panel is taller
	# than the window.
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
	master_slider = add_slider(rows, "Master volume", 0.0, 1.0, 0.05, _on_master_changed)
	music_slider = add_slider(rows, "Music volume", 0.0, 1.0, 0.05, _on_music_changed)
	ambience_slider = add_slider(rows, "Ambience volume", 0.0, 1.0, 0.05, _on_ambience_changed)
	sfx_slider = add_slider(rows, "Sound effects volume", 0.0, 1.0, 0.05, _on_sfx_changed)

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
	remember(master_slider, "master volume", _on_master_changed)
	remember(music_slider, "music volume", _on_music_changed)
	remember(ambience_slider, "ambience volume", _on_ambience_changed)
	remember(sfx_slider, "sfx volume", _on_sfx_changed)


# Makes the panel as tall as its rows, but no taller than the window
# (then its rows scroll).
func fit_to_window() -> void:
	var room := get_viewport().get_visible_rect().size.y - PANEL_POSITION.y * 2.0 - PADDING * 2.0
	var rows := scroller.get_child(0) as Control
	scroller.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)
	# Room for the scroll bar beside the rows, so it doesn't cover them.
	var bar := scroller.get_v_scroll_bar().get_combined_minimum_size().x + ROW_GAP
	scroller.custom_minimum_size.x = rows.get_combined_minimum_size().x + bar
	panel.reset_size()


# Adds an on/off switch labelled `text`; `on_toggled(on)` runs when it's
# flipped.
func add_switch(rows: VBoxContainer, text: String, on_toggled: Callable) -> CheckButton:
	var switch := CheckButton.new()
	switch.text = text
	switch.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	switch.toggled.connect(on_toggled)
	rows.add_child(switch)
	return switch


# Adds a row: a label and a drop-down list (its items are filled in by
# refresh). `on_picked(index)` runs when an item is picked.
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

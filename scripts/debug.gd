extends CanvasLayer
## Debug panel for testing. Press 3 to open or close it, then use the mouse:
## its controls never take the keyboard, so both players keep sailing.
## Each time it opens it reads the game's current settings.
##
## CONTROLS, top to bottom
##   Reset all        Wind and Player respawn on, every other switch off
##                    (Story mode and Mute too),
##                    the game sliders back to their defaults (volumes stay),
##                    Computer back to "from file". Leaves split screen,
##                    Damage display, Health pips and the seascape.
##   GAME
##   Pause            freezes the game (ships, cannonballs, weather, story,
##                    timers) until switched off; the panel and the 1 + 2 exit
##                    keep working. Not saved. Reset all and leaving the
##                    battle let it go on.
##   Computer         the computer ship's personality (computer_captain.gd);
##                    "from file" uses ships/computer.txt. Greyed out with no computer ship.
##   Player respawn   sunk players can press their button to sail again
##                    (game_mode.gd). Off: they're out, and when everyone is,
##                    "Game over" and back to the start menu (restart.gd).
##   Attract mode     On: the start menu counts down and, with no pick, starts
##                    a battle nobody is playing (a demo for passers-by). Off:
##                    it waits for 1 or 2. Saved for the next launch; Reset
##                    all leaves it.
##   Story mode       plays the picked story (story.gd). On: from the top. Off:
##                    stops where it is. Kept for the next battle, which starts it over.
##   Story            which story: every .txt file in stories/ ("normal" at first).
##   Story Maker      leaves the battle for the Story Maker (tools/story_maker.tscn).
##   Clear high scores  puts the high-score table back to its famous
##                    captains (high_scores.gd). Click
##                    twice: the first click asks. Reset all leaves the scores.
##   SHIPS
##   Cannon knockback sideways shove per shot, for every ship (boat.gd).
##   French ship      a third ship the computer sails, in from the edge (french_ship_spawner.gd).
##   Royal fleet      the Royal Battle Fleet of King Louis XIV (royal_fleet.gd):
##                    one royal ship sails in and stops, then 4 to 8 more.
##   Pirate fleet     a few ships under the Jolly Roger, hunting the players
##                    from the start (pirate_fleet.gd).
##   High scorers     a captain from the high ranks table sails in, with an
##                    escort of 3 if an admiral (high_scorers.gd).
##   WEATHER
##   Wind / speed     wind on or off (wind.gd); 100% normal, 0% calm, 200% gale.
##   Storm / severity a storm that builds a stage every 12 s (storm.gd), up to
##                    1 rain, 2 winds, 3 lightning, 4 waterspouts.
##   SEA
##   Seascape         which sea to fight in: every .txt file in seascapes/
##                    (seascape.gd). Picking one starts a new battle there.
##                    Reset all leaves it. Greyed out while a playing story
##                    sets the sea (a "seascape" line, story.gd).
##   Seascape Maker   leaves the battle for the Seascape Maker (tools/seascape_maker.tscn).
##   (The two maker buttons only show when run from the project: exports
##   leave tools/ out.)
##   Whirlpool        the whirlpool (whirlpool.gd).
##   Kraken           the kraken (kraken.gd). Off pauses its countdown. The ship
##                    that beats a tentacle always gets red sails.
##   BOTTLES          bottles on or off (bottle_spawner.gd), the average seconds
##                    between them, the most at sea at once, and their beams.
##   VIEW & SOUND
##   Mute             silences everything (the Master bus), whatever the volumes.
##   Volumes          Master, Music, Ambience and Sound effects, 0-100%
##                    (audio_manager.gd).
##   Damage display   smoke, settling and hit-point pips on every ship
##                    (damage_look.gd). Reset all leaves it.
##   Comic style      marker colours and ink outlines over the picture
##                    (comic_style.gd). Reset all leaves it.
##   Original look    the first comic look: darker dots, the game's own
##                    colours, no flat marker shades (comic_style.gd).
##                    Reset all leaves it.
##   16-bit           big pixels and 16-bit colours over the whole screen
##                    (eight_bit.gd). Reset all leaves it.
##   4:3 arcade screen  the picture laid out for, and kept to, a 4:3 arcade
##                    monitor instead of widescreen (screen_shape.gd).
##                    Saved for the next launch. Reset all leaves it.
##   Health pips      just the hit-point pips above every ship (damage_look.gd);
##                    Damage display off hides them too. Reset all leaves it.
##   Split screen     both players side by side (split_screen.gd). The start
##                    menu turns it on for 2 players, and so does a second
##                    player joining; greyed out with fewer than 2 playing.
##   The Kraken, French ship, Royal fleet and Pirate fleet switch themselves off when
##   beaten or sunk; the panel follows.
##
## SAVED BETWEEN LAUNCHES
##   Every switch and slider changed here is saved (GameMode.save_setting)
##   and put back as each battle starts. Not saved: Split screen (the start
##   menu decides it), changes a story makes, and switches that flip themselves.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene.
##   To add a control: a variable under "The controls", a line in build_panel()
##   (add_switch, add_slider or add_choice), its handler, a few lines in
##   refresh(), and a line in the list above.

## The key that opens and closes the panel (the 3 on the top row).
const TOGGLE_KEY := KEY_3
# The tools the panel can open.
const STORY_MAKER := "res://tools/story_maker.tscn"
const SEASCAPE_MAKER := "res://tools/seascape_maker.tscn"
# For the names of the storm's stages.
const StormScript := preload("res://scripts/storm.gd")
const StoryScript := preload("res://scripts/story.gd")  # a story's seascape

# Slider ranges.
const MIN_WIND := 0.0          # wind speed: 1.0 = normal wind, 2.0 = double
const MAX_WIND := 2.0
const MIN_KNOCKBACK := 0.0     # cannon knockback, in units per second of shove
const MAX_KNOCKBACK := 10.0
const MIN_BOTTLE_TIME := 1.0   # bottle time, in seconds
const MAX_BOTTLE_TIME := 120.0
const MIN_MAX_BOTTLES := 1     # max bottles
const MAX_MAX_BOTTLES := 10
const MIN_SEVERITY := 1        # storm severity: the stage it builds up to
const MAX_SEVERITY := 4

# What Reset all puts the sliders back to. Keep these the same as the game's
# own starting values (boat.gd, wind.gd, storm.gd, bottle_spawner.gd).
const DEFAULT_KNOCKBACK := 3.5
const DEFAULT_WIND := 1.0       # 100%
const DEFAULT_SEVERITY := 4     # waterspouts, as storm.gd starts
const DEFAULT_BOTTLE_TIME := 5.0
const DEFAULT_MAX_BOTTLES := 10

# The volume sliders: {bus name in audio_manager.gd: label}.
const VOLUME_NAMES := {"Master": "Master volume", "Music": "Music volume",
	"Ambience": "Ambience volume", "SFX": "Sound effects volume"}

# Panel layout, in pixels.
const PANEL_POSITION := Vector2(12, 12)  # from the top-left corner
const PADDING := 10                      # inside the panel's edge
const ROW_GAP := 6                       # between rows, and within a row
const SLIDER_WIDTH := 160
const NUMBER_WIDTH := 48                 # room for the number after a slider
const HEADING_COLOR := Color(1.0, 0.8, 0.4)

var panel: PanelContainer
var scroller: ScrollContainer
# The controls, in the order they appear on the panel.
var pause_toggle: CheckButton
var computer_list: OptionButton
var respawn_toggle: CheckButton
var attract_toggle: CheckButton
var story_toggle: CheckButton
var story_list: OptionButton
var seascape_list: OptionButton
var knockback_slider: HSlider
var french_toggle: CheckButton
var royal_fleet_toggle: CheckButton
var pirate_fleet_toggle: CheckButton
var high_scorers_toggle: CheckButton
var wind_toggle: CheckButton
var speed_slider: HSlider
var storm_toggle: CheckButton
var severity_slider: HSlider
var whirlpool_toggle: CheckButton
var kraken_toggle: CheckButton
var bottles_toggle: CheckButton
var bottle_time_slider: HSlider
var max_bottles_slider: HSlider
var beacon_toggle: CheckButton
var mute_toggle: CheckButton
var damage_toggle: CheckButton
var comic_toggle: CheckButton
var original_look_toggle: CheckButton
var eight_bit_toggle: CheckButton
var four_by_three_toggle: CheckButton
var pips_toggle: CheckButton
var split_toggle: CheckButton
# A volume slider per audio bus: {bus name in audio_manager.gd: HSlider}.
var volume_sliders := {}
# The number shown after each slider: {slider: its Label}.
var number_labels := {}
# What Reset all sets each slider to: {slider: value}.
var slider_defaults := {}
# The controls whose settings are saved between launches:
# {control: [its name in the settings file, its handler]}.
var saved_controls := {}


func _ready() -> void:
	layer = 7  # above the game's own buttons, the 16-bit look (eight_bit.gd), wind socks and ranks
	add_to_group("debug")  # how story mode (story.gd) finds the panel
	add_to_group(GameMode.PLAYERS_CHANGED)
	build_panel()
	panel.hide()
	if Sea.is_extra(self):
		# An extra sea's panel is never seen: it's only there for the story
		# (story.gd) and to apply the saved settings to this sea.
		visible = false
		set_process_unhandled_input(false)
		restore_saved()
		return
	# The panel (and its Pause switch) keeps working while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The start menu asked for split screen: switch it on once the ships are set up.
	if SplitScreen.remembered and GameMode.player_count() == 2:
		SplitScreen.set_on.call_deferred(get_tree(), true)
	restore_saved()


# A player joined (game_mode.gd): with two people playing, split the screen.
func _on_players_changed() -> void:
	if Sea.is_extra(self):
		return
	if GameMode.player_count() == 2 and not SplitScreen.is_on(get_tree()):
		SplitScreen.set_on(get_tree(), true)
	if panel.visible:
		refresh()


# While open, keep the switches in step with what they switch: some switch
# themselves off (a beaten tentacle, a sunk ship or fleet), and a story
# switches things on and off as it plays.
func _process(_delta: float) -> void:
	if not panel.visible:
		return
	var spawner := find_spawner()
	var game_mode := find_game_mode()
	var pairs := [
		[kraken_toggle, find_kraken(), "enabled"],
		[french_toggle, find_french(), "enabled"],
		[royal_fleet_toggle, find_royal_fleet(), "enabled"],
		[pirate_fleet_toggle, find_pirate_fleet(), "enabled"],
		[high_scorers_toggle, find_high_scorers(), "enabled"],
		[wind_toggle, find_wind(), "enabled"],
		[storm_toggle, find_storm(), "enabled"],
		[whirlpool_toggle, find_whirlpool(), "enabled"],
		[bottles_toggle, spawner, "enabled"],
		[beacon_toggle, spawner, "beacon"],
		[respawn_toggle, game_mode, "respawn"],
		[comic_toggle, find_comic(), "enabled"],
		[original_look_toggle, find_comic(), "original_look"],
		[eight_bit_toggle, find_eight_bit(), "enabled"],
		[pause_toggle, get_tree(), "paused"],
	]
	for pair in pairs:
		var toggle: BaseButton = pair[0]
		if pair[1] and toggle.button_pressed != bool(pair[1].get(pair[2])):
			toggle.set_pressed_no_signal(pair[1].get(pair[2]))
	var split_on := SplitScreen.is_on(get_tree())
	if split_toggle.button_pressed != split_on:
		split_toggle.set_pressed_no_signal(split_on)


# The 3 key opens and closes the panel.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode != TOGGLE_KEY:
		return
	get_viewport().set_input_as_handled()
	if panel.visible:
		panel.hide()
	else:
		refresh()
		panel.show()
		fit_to_window.call_deferred()  # the rows may have changed size since last time


# =============================================================================
# FINDING WHAT THE CONTROLS CHANGE
# Found by group, so a part missing from the scene just greys out its controls.
# =============================================================================

func find_wind() -> Node:
	return Sea.first(self, "wind")            # wind.gd

func find_spawner() -> Node:
	return Sea.first(self, "bottle_spawner")  # bottle_spawner.gd

func find_kraken() -> Node:
	return Sea.first(self, "kraken")          # kraken.gd

func find_whirlpool() -> Node:
	return Sea.first(self, "whirlpool")       # whirlpool.gd

func find_story() -> Node:
	return Sea.first(self, "story")           # story.gd

func find_storm() -> Node:
	return Sea.first(self, "storm")           # storm.gd

func find_comic() -> Node:
	return get_tree().get_first_node_in_group("comic_style")  # comic_style.gd (main scene only)


func find_eight_bit() -> Node:
	return get_tree().get_first_node_in_group("eight_bit")  # eight_bit.gd (main scene only)

func find_french() -> Node:
	return Sea.first(self, "french_ship_spawner")  # french_ship_spawner.gd

func find_royal_fleet() -> Node:
	return Sea.first(self, "royal_fleet_spawner")  # royal_fleet.gd

func find_pirate_fleet() -> Node:
	return Sea.first(self, "pirate_fleet_spawner")  # pirate_fleet.gd


func find_high_scorers() -> Node:
	return Sea.first(self, "high_scorers_spawner")  # high_scorers.gd

func find_game_mode() -> Node:
	return Sea.first(self, "game_mode")       # game_mode.gd


# Makes the controls match the game (runs each time the panel opens).
# set_..._no_signal changes a control without touching the game.
func refresh() -> void:
	# --- Game ---
	pause_toggle.set_pressed_no_signal(get_tree().paused)
	var captain := GameMode.computer_captain(get_tree())
	computer_list.disabled = captain == null
	# Item 0 is the ship file's choice; the rest are the personalities in order.
	var from_file: String = ComputerCaptain.read_ship_file().get("personality", "aggressive")
	computer_list.set_item_text(0, "from file (%s)" % from_file)
	computer_list.select(ComputerCaptain.PERSONALITIES.find(GameMode.computer_personality) + 1)

	var game_mode := find_game_mode()
	respawn_toggle.disabled = game_mode == null
	if game_mode:
		respawn_toggle.set_pressed_no_signal(game_mode.respawn)
	attract_toggle.set_pressed_no_signal(GameMode.attract_mode())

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

	# --- Ships ---
	var ship := Sea.first(self, "ships")  # boat.gd
	knockback_slider.editable = ship != null
	if ship:
		knockback_slider.set_value_no_signal(ship.recoil_kick)
		show_knockback(ship.recoil_kick)

	var french := find_french()
	french_toggle.disabled = french == null
	if french:
		french_toggle.set_pressed_no_signal(french.enabled)
	var fleet := find_royal_fleet()
	royal_fleet_toggle.disabled = fleet == null
	if fleet:
		royal_fleet_toggle.set_pressed_no_signal(fleet.enabled)
	var pirates := find_pirate_fleet()
	pirate_fleet_toggle.disabled = pirates == null
	if pirates:
		pirate_fleet_toggle.set_pressed_no_signal(pirates.enabled)
	var scorers := find_high_scorers()
	high_scorers_toggle.disabled = scorers == null
	if scorers:
		high_scorers_toggle.set_pressed_no_signal(scorers.enabled)

	# --- Weather ---
	var wind := find_wind()
	wind_toggle.disabled = wind == null
	speed_slider.editable = wind != null
	if wind:
		wind_toggle.set_pressed_no_signal(wind.enabled)
		speed_slider.set_value_no_signal(wind.strength)
		show_speed(wind.strength)

	var storm := find_storm()
	storm_toggle.disabled = storm == null
	severity_slider.editable = storm != null
	if storm:
		storm_toggle.set_pressed_no_signal(storm.enabled)
		severity_slider.set_value_no_signal(storm.severity)
		show_severity(storm.severity)

	# --- Sea ---
	refresh_seascape_list()
	var whirlpool := find_whirlpool()
	whirlpool_toggle.disabled = whirlpool == null
	if whirlpool:
		whirlpool_toggle.set_pressed_no_signal(whirlpool.enabled)

	var kraken := find_kraken()
	kraken_toggle.disabled = kraken == null
	if kraken:
		kraken_toggle.set_pressed_no_signal(kraken.enabled)

	# --- Bottles ---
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

	# --- View & sound ---
	# Master at 0 mutes the bus too (audio_manager.gd); that isn't the switch.
	mute_toggle.set_pressed_no_signal(AudioServer.is_bus_mute(0) and Audio.get_volume("Master") > 0.0)
	damage_toggle.set_pressed_no_signal(GameMode.show_damage)
	var comic := find_comic()
	comic_toggle.disabled = comic == null
	original_look_toggle.disabled = comic == null
	if comic:
		comic_toggle.set_pressed_no_signal(comic.enabled)
		original_look_toggle.set_pressed_no_signal(comic.original_look)
	four_by_three_toggle.set_pressed_no_signal(ScreenShape.is_four_by_three())
	var eight_bit := find_eight_bit()
	eight_bit_toggle.disabled = eight_bit == null
	if eight_bit:
		eight_bit_toggle.set_pressed_no_signal(eight_bit.enabled)
	pips_toggle.set_pressed_no_signal(GameMode.show_pips)
	split_toggle.set_pressed_no_signal(SplitScreen.is_on(get_tree()))
	split_toggle.disabled = GameMode.player_count() < 2  # one ship to show at most

	for bus_name in volume_sliders:
		var volume: float = Audio.get_volume(bus_name)
		volume_sliders[bus_name].set_value_no_signal(volume)
		show_volume(bus_name, volume)


# =============================================================================
# WHAT EACH CONTROL DOES (in panel order)
# =============================================================================

# Reset all: wind and respawn on, every other switch off, every slider at its default.
# Changing the controls themselves runs their handlers and saves the new
# values, just as clicking them would. Story mode goes first, so a playing
# story can't switch anything back on.
func _on_reset_pressed() -> void:
	refresh()  # start from what the game is doing now
	var switches: Array[CheckButton] = [story_toggle, french_toggle, royal_fleet_toggle,
		pirate_fleet_toggle, high_scorers_toggle,
		storm_toggle, whirlpool_toggle, kraken_toggle, bottles_toggle, beacon_toggle,
		mute_toggle]
	for switch in switches:
		switch.button_pressed = false
	wind_toggle.button_pressed = true
	respawn_toggle.button_pressed = true
	for slider: HSlider in slider_defaults:
		slider.value = slider_defaults[slider]
	computer_list.select(0)
	_on_computer_picked(0)
	pause_toggle.button_pressed = false


# Leaving the battle (a maker tool, a new seascape, the start menu) never
# leaves the game paused.
func _exit_tree() -> void:
	if not Sea.is_extra(self) and get_tree().paused:
		get_tree().paused = false


# --- Game ---

# Pauses the whole game; the panel runs regardless (process_mode in _ready).
func _on_pause_toggled(on: bool) -> void:
	get_tree().paused = on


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


func _on_respawn_toggled(on: bool) -> void:
	var game_mode := find_game_mode()
	if game_mode:
		game_mode.respawn = on


# Read by the start menu at launch (start_menu.gd), not by the battle.
func _on_attract_toggled(on: bool) -> void:
	GameMode.save_setting("debug", GameMode.ATTRACT_KEY, on)


func _on_story_toggled(on: bool) -> void:
	var story := find_story()
	if story == null:
		return
	if on:
		story.start()
	else:
		story.stop()
	GameMode.save_setting("story", "on", on)
	refresh_seascape_list()


func _on_story_picked(index: int) -> void:
	GameMode.story_name = story_list.get_item_text(index)
	GameMode.save_setting("story", "name", GameMode.story_name)
	var story := find_story()
	if story and GameMode.story:
		story.start()  # already playing one: switch to this one, from the top
	refresh_seascape_list()


# --- Ships ---

func _on_knockback_changed(value: float) -> void:
	for ship in Sea.nodes(self, "ships"):
		ship.recoil_kick = value
	show_knockback(value)


func show_knockback(value: float) -> void:
	show_number(knockback_slider, "%.1f" % value)


func _on_french_toggled(on: bool) -> void:
	var french := find_french()
	if french:
		french.enabled = on


func _on_high_scorers_toggled(on: bool) -> void:
	var scorers := find_high_scorers()
	if scorers:
		scorers.enabled = on


# Story only (story.gd's "friendly captains on"): the high scorers sail
# beside the players instead of hunting them.
func _on_friendly_captains_toggled(on: bool) -> void:
	var scorers := find_high_scorers()
	if scorers:
		scorers.friendly = on


# Story only ("summon admirals 2"): admirals from the high ranks table sail
# in, each with an escort.
func _on_summon_admirals(count: float) -> void:
	var scorers := find_high_scorers()
	if scorers:
		scorers.summon_admirals(roundi(count))
		high_scorers_toggle.set_pressed_no_signal(scorers.enabled)


func _on_royal_fleet_toggled(on: bool) -> void:
	var fleet := find_royal_fleet()
	if fleet:
		fleet.enabled = on


func _on_pirate_fleet_toggled(on: bool) -> void:
	var pirates := find_pirate_fleet()
	if pirates:
		pirates.enabled = on


## Whether the switch a story setting's `handler` works is on now (story.gd's
## "wait until" lines), or null if it isn't a switch with something to ask.
func switch_state(handler: String):
	var places := {
		"_on_kraken_toggled": [find_kraken(), "enabled"],
		"_on_french_toggled": [find_french(), "enabled"],
		"_on_royal_fleet_toggled": [find_royal_fleet(), "enabled"],
		"_on_pirate_fleet_toggled": [find_pirate_fleet(), "enabled"],
		"_on_high_scorers_toggled": [find_high_scorers(), "enabled"],
		"_on_wind_toggled": [find_wind(), "enabled"],
		"_on_storm_toggled": [find_storm(), "enabled"],
		"_on_whirlpool_toggled": [find_whirlpool(), "enabled"],
		"_on_bottles_toggled": [find_spawner(), "enabled"],
		"_on_beacon_toggled": [find_spawner(), "beacon"],
		"_on_respawn_toggled": [find_game_mode(), "respawn"],
	}
	if handler == "_on_split_toggled":
		return SplitScreen.is_on(get_tree())
	if not places.has(handler) or places[handler][0] == null:
		return null
	return bool(places[handler][0].get(places[handler][1]))


# --- Weather ---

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


# --- Sea ---

# Shows the sea this battle is in. A playing story set in a seascape decides
# the sea, so the list is greyed out meanwhile.
func refresh_seascape_list() -> void:
	seascape_list.clear()
	for seascape_name in Seascape.seascape_names():
		seascape_list.add_item(seascape_name)
		if Seascape.of(self) and seascape_name == Seascape.of(self).built_name:
			seascape_list.select(seascape_list.item_count - 1)
	var story_sets_sea := GameMode.story and StoryScript.story_seascape(GameMode.story_name) != ""
	seascape_list.disabled = story_sets_sea
	seascape_list.tooltip_text = "Set by the story" if story_sets_sea else ""


# A new seascape needs a new battle: the islands and walls are built as one
# starts. Split screen and the debug settings carry over.
func _on_seascape_picked(index: int) -> void:
	GameMode.seascape_name = seascape_list.get_item_text(index)
	GameMode.save_setting("sea", "seascape", GameMode.seascape_name)
	get_tree().reload_current_scene()


func _on_whirlpool_toggled(on: bool) -> void:
	var whirlpool := find_whirlpool()
	if whirlpool:
		whirlpool.enabled = on


# Stories only ("summon tentacles 3"; story.gd): `count` tentacles up now.
func _on_summon_tentacles(count: float) -> void:
	var kraken := find_kraken()
	if kraken:
		kraken.summon(roundi(count))
		kraken_toggle.set_pressed_no_signal(true)


func _on_kraken_toggled(on: bool) -> void:
	var kraken := find_kraken()
	if kraken:
		kraken.enabled = on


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


# --- View & sound ---

# Bus 0 is Master, which every other bus feeds.
func _on_mute_toggled(on: bool) -> void:
	AudioServer.set_bus_mute(0, on)


func _on_damage_toggled(on: bool) -> void:
	GameMode.show_damage = on  # each ship's damage_look.gd checks it


func _on_comic_toggled(on: bool) -> void:
	var comic := find_comic()
	if comic:
		comic.enabled = on


func _on_original_look_toggled(on: bool) -> void:
	var comic := find_comic()
	if comic:
		comic.original_look = on


func _on_four_by_three_toggled(on: bool) -> void:
	ScreenShape.set_four_by_three(get_tree(), on)  # saves it too


func _on_eight_bit_toggled(on: bool) -> void:
	var eight_bit := find_eight_bit()
	if eight_bit:
		eight_bit.enabled = on


func _on_pips_toggled(on: bool) -> void:
	GameMode.show_pips = on  # each ship's damage_look.gd checks it


func _on_split_toggled(on: bool) -> void:
	if Sea.is_extra(self):
		return  # an extra sea's story can't switch the screen
	if on and GameMode.player_count() < 2:
		return  # one player: no empty half (it splits when a second joins)
	SplitScreen.set_on(get_tree(), on)


# A volume slider moved (bound to its bus in build_panel).
func set_volume(value: float, bus_name: String) -> void:
	Audio.set_volume(bus_name, value)  # also unmutes a bus above 0
	if bus_name == "Master" and mute_toggle.button_pressed:
		AudioServer.set_bus_mute(0, true)  # Mute still wins
	show_volume(bus_name, value)


func show_volume(bus_name: String, value: float) -> void:
	show_number(volume_sliders[bus_name], "%d%%" % roundi(value * 100.0))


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

# Builds the panel in code: a box in the top-left corner, a title row with
# the Reset button, then the controls in headed groups.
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

	var title_row := HBoxContainer.new()
	rows.add_child(title_row)
	var title := Label.new()
	title.text = "DEBUG  (3 closes)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var reset := Button.new()
	reset.text = "Reset all"
	reset.tooltip_text = "Wind and Player respawn on, everything else off, sliders back to their defaults"
	reset.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	reset.pressed.connect(_on_reset_pressed)
	title_row.add_child(reset)

	add_heading(rows, "Game")
	pause_toggle = add_switch(rows, "Pause", _on_pause_toggled)
	computer_list = add_choice(rows, "Computer", _on_computer_picked)
	computer_list.add_item("from file")
	for personality in ComputerCaptain.PERSONALITIES:
		computer_list.add_item(personality)
	respawn_toggle = add_switch(rows, "Player respawn", _on_respawn_toggled)
	attract_toggle = add_switch(rows, "Attract mode", _on_attract_toggled)
	story_toggle = add_switch(rows, "Story mode", _on_story_toggled)
	story_list = add_choice(rows, "Story", _on_story_picked)
	add_tool_button(rows, "Open the Story Maker", STORY_MAKER)
	add_clear_scores_button(rows)

	add_heading(rows, "Ships")
	knockback_slider = add_slider(rows, "Cannon knockback", MIN_KNOCKBACK, MAX_KNOCKBACK, 0.5, _on_knockback_changed)
	french_toggle = add_switch(rows, "French ship", _on_french_toggled)
	royal_fleet_toggle = add_switch(rows, "Royal fleet", _on_royal_fleet_toggled)
	pirate_fleet_toggle = add_switch(rows, "Pirate fleet", _on_pirate_fleet_toggled)
	high_scorers_toggle = add_switch(rows, "High scorers", _on_high_scorers_toggled)

	add_heading(rows, "Weather")
	wind_toggle = add_switch(rows, "Wind", _on_wind_toggled)
	speed_slider = add_slider(rows, "Wind speed", MIN_WIND, MAX_WIND, 0.1, _on_speed_changed)
	storm_toggle = add_switch(rows, "Storm", _on_storm_toggled)
	severity_slider = add_slider(rows, "Storm severity", MIN_SEVERITY, MAX_SEVERITY, 1.0, _on_severity_changed)

	add_heading(rows, "Sea")
	seascape_list = add_choice(rows, "Seascape", _on_seascape_picked)
	add_tool_button(rows, "Open the Seascape Maker", SEASCAPE_MAKER)
	whirlpool_toggle = add_switch(rows, "Whirlpool", _on_whirlpool_toggled)
	kraken_toggle = add_switch(rows, "Kraken", _on_kraken_toggled)

	add_heading(rows, "Bottles")
	bottles_toggle = add_switch(rows, "Bottles", _on_bottles_toggled)
	bottle_time_slider = add_slider(rows, "Bottle time", MIN_BOTTLE_TIME, MAX_BOTTLE_TIME, 1.0, _on_bottle_time_changed)
	max_bottles_slider = add_slider(rows, "Max bottles", MIN_MAX_BOTTLES, MAX_MAX_BOTTLES, 1.0, _on_max_bottles_changed)
	beacon_toggle = add_switch(rows, "Bottle beacon", _on_beacon_toggled)

	add_heading(rows, "View & sound")
	mute_toggle = add_switch(rows, "Mute", _on_mute_toggled)
	for bus_name in VOLUME_NAMES:
		volume_sliders[bus_name] = add_slider(rows, VOLUME_NAMES[bus_name], 0.0, 1.0, 0.05,
			set_volume.bind(bus_name))
	damage_toggle = add_switch(rows, "Damage display", _on_damage_toggled)
	comic_toggle = add_switch(rows, "Comic style", _on_comic_toggled)
	original_look_toggle = add_switch(rows, "Original look", _on_original_look_toggled)
	eight_bit_toggle = add_switch(rows, "16-bit", _on_eight_bit_toggled)
	four_by_three_toggle = add_switch(rows, "4:3 arcade screen", _on_four_by_three_toggled)
	pips_toggle = add_switch(rows, "Health pips", _on_pips_toggled)
	split_toggle = add_switch(rows, "Split screen", _on_split_toggled)

	slider_defaults = {
		knockback_slider: DEFAULT_KNOCKBACK,
		speed_slider: DEFAULT_WIND,
		severity_slider: DEFAULT_SEVERITY,
		bottle_time_slider: DEFAULT_BOTTLE_TIME,
		max_bottles_slider: DEFAULT_MAX_BOTTLES,
	}

	# Saved between launches (see remember). Split screen isn't: the start
	# menu decides it. Story mode, Story, Computer and Seascape save themselves.
	remember(respawn_toggle, "player respawn", _on_respawn_toggled)
	remember(knockback_slider, "cannon knockback", _on_knockback_changed)
	remember(french_toggle, "french ship", _on_french_toggled)
	remember(royal_fleet_toggle, "royal fleet", _on_royal_fleet_toggled)
	remember(pirate_fleet_toggle, "pirate fleet", _on_pirate_fleet_toggled)
	remember(high_scorers_toggle, "high scorers", _on_high_scorers_toggled)
	remember(wind_toggle, "wind", _on_wind_toggled)
	remember(speed_slider, "wind speed", _on_speed_changed)
	remember(storm_toggle, "storm", _on_storm_toggled)
	remember(severity_slider, "storm severity", _on_severity_changed)
	remember(whirlpool_toggle, "whirlpool", _on_whirlpool_toggled)
	remember(kraken_toggle, "kraken", _on_kraken_toggled)
	remember(bottles_toggle, "bottles", _on_bottles_toggled)
	remember(bottle_time_slider, "bottle time", _on_bottle_time_changed)
	remember(max_bottles_slider, "max bottles", _on_max_bottles_changed)
	remember(beacon_toggle, "bottle beacon", _on_beacon_toggled)
	for bus_name in volume_sliders:
		var key: String = "sfx volume" if bus_name == "SFX" else bus_name.to_lower() + " volume"
		remember(volume_sliders[bus_name], key, set_volume.bind(bus_name))
	remember(mute_toggle, "mute", _on_mute_toggled)  # after Master volume, so Mute wins
	remember(damage_toggle, "damage display", _on_damage_toggled)
	remember(comic_toggle, "comic style", _on_comic_toggled)
	remember(original_look_toggle, "original look", _on_original_look_toggled)
	remember(eight_bit_toggle, "eight bit", _on_eight_bit_toggled)
	remember(pips_toggle, "health pips", _on_pips_toggled)


# Makes the panel as tall as its rows, but no taller than the window.
func fit_to_window() -> void:
	var room := get_viewport().get_visible_rect().size.y - PANEL_POSITION.y * 2.0 - PADDING * 2.0
	var rows := scroller.get_child(0) as Control
	scroller.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, room)
	# Room for the scroll bar beside the rows, so it doesn't cover them.
	var bar := scroller.get_v_scroll_bar().get_combined_minimum_size().x + ROW_GAP
	scroller.custom_minimum_size.x = rows.get_combined_minimum_size().x + bar
	panel.reset_size()


# Adds a group heading: a coloured label with a line under it.
func add_heading(rows: VBoxContainer, text: String) -> void:
	var heading := Label.new()
	heading.text = text.to_upper()
	heading.add_theme_color_override("font_color", HEADING_COLOR)
	rows.add_child(heading)
	rows.add_child(HSeparator.new())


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


# Adds "Clear high scores". It takes two clicks: the first asks, and it goes
# back to asking if the second doesn't come within CONFIRM_TIME seconds.
func add_clear_scores_button(rows: VBoxContainer) -> void:
	const ASK := "Clear high scores"
	const CONFIRM := "Click again to clear high scores"
	const CONFIRM_TIME := 3.0
	var clear := Button.new()
	clear.text = ASK
	clear.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	clear.pressed.connect(func():
		if clear.text == CONFIRM:
			HighScores.clear()
			clear.text = "High scores cleared"
		else:
			clear.text = CONFIRM
		get_tree().create_timer(CONFIRM_TIME).timeout.connect(func():
			if is_instance_valid(clear):
				clear.text = ASK))
	rows.add_child(clear)


# Adds a button that leaves the battle for a tool scene, if the tool is
# there (exports leave tools/ out, so there it adds nothing).
func add_tool_button(rows: VBoxContainer, text: String, scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		return
	var tool_button := Button.new()
	tool_button.text = text
	tool_button.focus_mode = Control.FOCUS_NONE  # keep the keyboard for sailing
	tool_button.pressed.connect(func(): get_tree().change_scene_to_file(scene_path))
	rows.add_child(tool_button)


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

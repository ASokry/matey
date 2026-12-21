extends CanvasLayer
## Story mode: plays a story during a battle, one line at a time. Each line
## works a debug panel control (debug.gd), waits, or shows a message, so the
## panel always shows what the story has done.
##
## ON AND OFF
##   The debug panel's "Story mode" switch (GameMode.story). On: plays from
##   the top. Off: stops where it is; whatever it switched on stays on. It
##   stays on for the next battle, which plays it again from the top.
##
## STORIES
##   Each story is a .txt file in stories/, named after the file
##   (stories/normal.txt is "normal"). Pick one in the panel's "Story" list.
##
## PARTS
##   A story can go from seascape to seascape. "in river" on a line of its
##   own starts the part played in the river: a battle there (sailed into
##   through a passage, or set there) plays from the line after it, up to
##   the next part. Elsewhere it plays from the top up to the first part.
##   "repeat" goes back to the start of the part.
##   "in coast from cove" is a part played only by ships that sailed into the
##   coast from the cove, so a story can tell a way out from a way back. It
##   beats a plain "in coast" part, which plays for ships from anywhere else
##   (and a battle set in the coast). With no part for the sea at all, it
##   plays from the top.
##
## WRITING A STORY
##   Plain English, one thing per line; case and full stops don't matter.
##   Anything after a # is a note and is skipped.
##
##     20                     wait 20 seconds
##     wait 20 seconds        the same
##     storm on               switch something on ("storm" alone does too)
##     turn off the storm     ...or off
##     kraken on for 30       on, then off again 30 seconds later (the story
##                            carries straight on meanwhile). Only a number
##                            after "for" is a time: "bottles every 10" just
##                            switches bottles on
##     storm severity 3       set a slider
##     say Beware the kraken! show a message for a few seconds
##     wait until pirate fleet sunk
##                            wait until a switch is that way (here, until the
##                            pirate fleet has switched itself off, every
##                            pirate sunk); "until kraken beaten" too
##     repeat                 start again from the top
##     seascape coast         set the story in a seascape (seascapes/coast.txt)
##     in river               the part played in the river (see PARTS)
##     in coast from cove     ...in the coast, sailing in from the cove
##
##   A number is seconds, except for a slider, where it's the slider's value
##   (wind speed is a percentage: "wind speed 150").
##   Switches: split screen, wind, bottles, bottle beacon, kraken,
##   whirlpool, storm, french ship, royal fleet (also "french fleet"),
##   pirate fleet (pirate_fleet.gd; "pirates" alone is the French ship),
##   high scorers (also "famous captains"; high_scorers.gd), player respawn
##   (also "respawn").
##   Sliders: wind speed, cannon knockback, bottle time, max bottles,
##   storm severity (1-4). Most have other names too (see SETTINGS).
##   "summon tentacles 3" brings 3 kraken tentacles up at once, right away
##   (1-8; kraken.gd), and switches the kraken on.
##   "summon admirals 2" brings in 2 admirals from the high ranks table,
##   each with an escort (high_scorers.gd); "friendly captains on" makes the
##   high scorers sail beside the players instead of hunting them.
##   "rank up player 1" moves Player 1 up one rank (ranks.gd), "rank up
##   player 2" Player 2, "rank up both players" (or "players 1 and 2", or no
##   number) both; any other number is skipped with a warning. Put it at the
##   end of a story to reward finishing it. Each player is rewarded once per
##   story per game (until the game is quit), however often the story plays
##   again (repeat, sailing to another sea, a new battle), and only by the
##   story in their own sea. Only a seat a person is playing; "promote"
##   works too.
##   Off words: off, no, stop, end, disable, remove, hide, calm, clear, leave,
##   sunk, gone, beaten, defeated, over.
##   Anything else switches on.
##   A line it doesn't understand is skipped with a warning in Godot's Output.
##
## SEASCAPES
##   A "seascape" line sets the whole story in that sea, wherever the line is
##   (put it at the top). Sailing through a passage to another sea (seascape.gd)
##   takes the story along: it plays from the top there. While the story is on, it beats the debug panel's
##   Seascape pick. Starting a story set somewhere else starts a new battle
##   there, and the story plays from the top. A story without one is played
##   in whatever sea the battle has.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene. For exported games,
##   Project > Export > Resources > "Filters to export non-resource files"
##   must include stories/*.txt.

## The folder the stories are in. Which one plays is GameMode.story_name.
@export_dir var stories_folder := "res://stories"
## For testing: play this file instead of the picked story (leave empty).
@export_file("*.txt") var story_file := ""
## How long a "say" message stays up, in seconds.
@export var message_time := 4.0
## Size of the message text.
@export var font_size := 34

# Played when none has been picked, or the picked one has gone.
const DEFAULT_STORY := "normal"
# Words that mean "switch it off" (anything else means on).
const OFF_WORDS := ["off", "no", "stop", "stops", "end", "ends", "disable", "remove",
	"hide", "calm", "calms", "clear", "clears", "leave", "leaves",
	"sunk", "sank", "gone", "beaten", "defeated", "over"]
# Words that start a message, and words that mean wait.
const SAY_WORDS := ["say", "show message", "message", "tell"]
const WAIT_WORDS := ["wait", "pause"]
const SEASCAPE_WORDS := ["seascape", "set in"]
const RANK_UP_WORDS := ["rank up", "promote"]
# Words that start a line waiting for a switch: "wait until pirate fleet sunk".
const UNTIL_WORDS := ["wait until", "wait till", "until", "till"]
# How often a "wait until" line looks again, in seconds.
const UNTIL_CHECK := 0.5
# Words that start a seascape's part: "in river".
const PART_WORDS := ["in", "at"]
# The stories folder for the static story_seascape(), which can't read the export.
const DEFAULT_FOLDER := "res://stories"

# Everything a story can change: its names, the debug panel handler it calls
# (debug.gd), and for a slider, its [lowest, highest] value and an optional
# scale applied after clamping.
const SETTINGS := [
	# Switches
	{"names": ["split screen", "split"], "handler": "_on_split_toggled"},
	{"names": ["wind"], "handler": "_on_wind_toggled"},
	{"names": ["bottles", "bottle"], "handler": "_on_bottles_toggled"},
	{"names": ["bottle beacon", "bottle beacons", "beacons", "beacon"], "handler": "_on_beacon_toggled"},
	{"names": ["kraken", "tentacle"], "handler": "_on_kraken_toggled"},
	{"names": ["whirlpool"], "handler": "_on_whirlpool_toggled"},
	{"names": ["storm"], "handler": "_on_storm_toggled"},
	{"names": ["french ship", "french", "pirate ship", "pirates", "pirate"], "handler": "_on_french_toggled"},
	{"names": ["pirate fleet", "pirate ships", "pirate fleets"], "handler": "_on_pirate_fleet_toggled"},
	{"names": ["royal fleet", "royal battle fleet", "french fleet", "battle fleet", "fleet", "king louis", "louis"], "handler": "_on_royal_fleet_toggled"},
	{"names": ["high scorers", "high scorer", "high ranks", "high rank", "famous captains", "famous captain", "captains"], "handler": "_on_high_scorers_toggled"},
	{"names": ["friendly captains", "friendly high scorers", "friendly admirals", "friendly"], "handler": "_on_friendly_captains_toggled"},
	{"names": ["player respawn", "respawn", "respawning", "sail again"], "handler": "_on_respawn_toggled"},
	# Sliders
	{"names": ["wind speed", "wind strength"], "handler": "_on_speed_changed", "slider": [0.0, 200.0], "scale": 0.01},
	{"names": ["cannon knockback", "knockback", "recoil"], "handler": "_on_knockback_changed", "slider": [0.0, 10.0]},
	{"names": ["bottle time"], "handler": "_on_bottle_time_changed", "slider": [1.0, 120.0]},
	{"names": ["max bottles", "most bottles"], "handler": "_on_max_bottles_changed", "slider": [1.0, 10.0]},
	{"names": ["storm severity", "severity"], "handler": "_on_severity_changed", "slider": [1.0, 4.0]},
	# Actions: done once, like a slider without a slider ("summon tentacles 3").
	{"names": ["summon tentacles", "summon tentacle", "summon"], "handler": "_on_summon_tentacles", "slider": [1.0, 8.0]},
	{"names": ["summon admirals", "summon admiral"], "handler": "_on_summon_admirals", "slider": [1.0, 4.0]},
]

var debug: Node = null
# Who a story's "rank up" has rewarded this game: {"story:player": true}.
# Static, like the ranks (ranks.gd), so it lasts until the game is quit.
static var rewarded := {}
# Counts up each time the story starts or stops. A story that's playing
# gives up as soon as this changes (it was stopped, or started over).
var run := 0
var message: Label
var message_tween: Tween = null
# Compiled once: the first number in a line, and anything that isn't part of a word.
var number_regex := RegEx.create_from_string("\\d*\\.?\\d+")  # 5, 2.5 and .5
var non_word_regex := RegEx.create_from_string("[^a-z0-9.]")


func _ready() -> void:
	layer = 4  # over the game, under the debug panel
	add_to_group("story")  # how the debug panel finds it
	build_message()
	if GameMode.story:
		# On from the last battle: play from the top once the scene (and split
		# screen) has set itself up.
		await get_tree().physics_frame
		await get_tree().physics_frame
		start(true)


# Plays the story from the top (stopping it first if it's already going).
# `at_battle_start`: called as the battle starts. A battle that sailed in
# through a passage (seascape.gd) stays in its sea, whatever the story's.
func start(at_battle_start := false) -> void:
	GameMode.story = true
	run += 1
	debug = Sea.first(self, "debug")  # debug.gd
	if debug == null:
		push_warning("Story: no debug panel in the scene, so the story can't change anything.")
		return
	var sea := story_seascape(GameMode.story_name)
	var here := Seascape.of(self)
	var built: String = here.built_name if here else ""
	var sailed_in: bool = here != null and here.voyaged
	if Sea.is_extra(self):
		sea = ""  # an extra sea (game_mode.gd) is always where its player sailed
	if sea != "" and sea != built and not (at_battle_start and sailed_in):
		# Set somewhere else: a new battle there, which plays the story from
		# the top (story mode stays on).
		get_tree().reload_current_scene.call_deferred()
		return
	play(read_story(), run)


## The seascape `story_name` is set in (its first "seascape" line), or ""
## if it has none, or names one that isn't in seascapes/ (with a warning).
static func story_seascape(story_name: String) -> String:
	var file := FileAccess.open(DEFAULT_FOLDER.path_join(story_name + ".txt"), FileAccess.READ)
	if file == null:
		return ""
	while not file.eof_reached():
		var line := file.get_line().split("#")[0].strip_edges().to_lower()
		for opening in SEASCAPE_WORDS:
			if line.begins_with(opening + " "):
				var sea := line.substr(opening.length()).strip_edges()
				if sea in Seascape.seascape_names():
					return sea
				push_warning("Story %s: there's no seascape called '%s' in seascapes/." % [story_name, sea])
				return ""
	return ""


# Stops the story where it is, and takes down any message.
func stop() -> void:
	GameMode.story = false
	run += 1
	if message_tween:
		message_tween.kill()
	message.hide()


# The names of all the stories in the folder, sorted ("normal", "storm", ...).
func story_names() -> PackedStringArray:
	var names := PackedStringArray()
	for file_name in DirAccess.get_files_at(stories_folder):
		if file_name.get_extension() == "txt":
			names.append(file_name.get_basename())
	names.sort()
	return names


# The story's lines, with their line numbers: [[number, text], ...].
func read_story() -> Array:
	var path := story_file if story_file != "" else stories_folder.path_join(GameMode.story_name + ".txt")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null and story_file == "" and GameMode.story_name != DEFAULT_STORY:
		# The story picked last time has gone (renamed or deleted): play the
		# default one instead, and pick it from now on.
		push_warning("Story: can't open %s; playing \"%s\" instead." % [path, DEFAULT_STORY])
		GameMode.story_name = DEFAULT_STORY
		GameMode.save_setting("story", "name", DEFAULT_STORY)
		return read_story()
	if file == null:
		push_warning("Story: can't open %s." % path)
		return []
	var lines := []
	var number := 0
	while not file.eof_reached():
		number += 1
		var line := file.get_line().split("#")[0].strip_edges()  # drop notes
		if line != "":
			lines.append([number, line])
	return lines


# Plays the lines in order, until `run` changes: this seascape's part (see
# PARTS), or from the top if it has none, up to the next part.
func play(lines: Array, this_run: int) -> void:
	var part_start := start_of_part(lines)
	var index := part_start
	var waited := false  # since the top of the part (see "repeat")
	while index < lines.size():
		var number: int = lines[index][0]
		var line: String = lines[index][1]
		index += 1
		var words := words_of(line)
		var amount = number_in(line)
		if starts_with_any(words, ["repeat", "again"]):
			if not waited:
				push_warning("Story line %d: 'repeat' with no waiting would never end; stopping." % number)
				return
			index = part_start
			waited = false
		elif part_sea(words) != "":
			return  # the next seascape's part: it plays when the ships sail there
		elif starts_with_any(words, SEASCAPE_WORDS):
			pass  # read before the battle is built (story_seascape)
		elif starts_with_any(words, SAY_WORDS):
			say(text_after_first_word(line))
		elif starts_with_any(words, RANK_UP_WORDS):
			rank_up(words, number)
		elif starts_with_any(words, UNTIL_WORDS):
			waited = true
			await wait_until(words, number, this_run)
			if run != this_run:
				return  # stopped (or started over) while waiting
		elif is_wait_line(words, amount):
			waited = true
			await get_tree().create_timer(amount, false).timeout
			if run != this_run:
				return  # stopped (or started over) while waiting
		elif not do_setting(words, amount, this_run):
			push_warning("Story line %d: don't understand '%s'; skipped." % [number, line])


# Promotes the players a "rank up" line names (see WRITING A STORY): once
# per player per story this game, and only those in this sea.
func rank_up(words: PackedStringArray, line_number: int) -> void:
	var players := rank_up_players(words)
	if players.is_empty():
		push_warning("Story line %d: 'rank up' is for player 1 or 2; skipped." % line_number)
		return
	var story := story_file if story_file != "" else GameMode.story_name
	for player in players:
		var key := "%s:%d" % [story, player]
		if rewarded.has(key) or GameMode.seats.get(player) != GameMode.PLAYER:
			continue  # already rewarded, or nobody playing that seat
		if GameMode.home_of(player) != Sea.holder_of(self):
			continue  # in another sea: that sea's story rewards them
		rewarded[key] = true
		Ranks.promote_player(get_tree(), player)


## The players a "rank up" line names: the 1 and 2 in it, or both if it has
## no number. Empty if it names any other number.
static func rank_up_players(words: PackedStringArray) -> Array[int]:
	var players: Array[int] = []
	for word in words:
		if not word.is_valid_int():
			continue
		var player := word.to_int()
		if player not in [1, 2]:
			return []
		if player not in players:
			players.append(player)
	if players.is_empty():
		return [1, 2]
	players.sort()
	return players


# Waits until the switch a "wait until" line names is the way it says
# (on, or off with an off word), looking every UNTIL_CHECK seconds. Gives up
# at once if the story stops, or if the line names nothing it can ask about.
func wait_until(words: PackedStringArray, line_number: int, this_run: int) -> void:
	var setting := find_setting(words)
	if setting.is_empty() or setting.has("slider") or debug.switch_state(setting["handler"]) == null:
		push_warning("Story line %d: 'until' needs a switch it can watch (pirate fleet, kraken, ...); skipped." % line_number)
		return
	var on := not Array(words).any(func(word): return word in OFF_WORDS)
	while run == this_run and is_instance_valid(debug) and debug.switch_state(setting["handler"]) != on:
		await get_tree().create_timer(UNTIL_CHECK, false).timeout


# Where this sea's part of the story starts: just after its "in <seascape>
# from <where the ships came from>" line, else its plain "in <seascape>"
# line, else the top.
func start_of_part(lines: Array) -> int:
	var here := Seascape.of(self)
	if here == null:
		return 0
	var plain := -1
	for i in lines.size():
		var words := words_of(lines[i][1])
		if part_sea(words) != here.built_name:
			continue
		var from := part_from(words)
		if from != "" and from == here.came_from:
			return i + 1
		if from == "" and plain < 0:
			plain = i + 1
	return maxi(plain, 0)


## The seascape a part line starts the part for ("in river", "at river" or
## "in coast from cove"), or "" if `words` aren't one.
func part_sea(words: PackedStringArray) -> String:
	var names := Seascape.seascape_names()
	if words.size() < 2 or words[0] not in PART_WORDS or words[1] not in names:
		return ""
	if words.size() == 2 or (words.size() == 4 and words[2] == "from" and words[3] in names):
		return words[1]
	return ""


## The seascape a part is for ships coming from ("in coast from cove" ->
## "cove"), or "" for a plain part (or a line that isn't one).
func part_from(words: PackedStringArray) -> String:
	if part_sea(words) != "" and words.size() == 4:
		return words[3]
	return ""


# True for a line that just waits: "20", "20 seconds" or "wait 20".
func is_wait_line(words: PackedStringArray, amount) -> bool:
	if amount == null:
		return false
	if words.size() == 1 or starts_with_any(words, WAIT_WORDS):
		return true
	return words.size() == 2 and words[1] in ["s", "sec", "secs", "second", "seconds"]


# Switches or sets the setting named in `words`. False if it names none.
func do_setting(words: PackedStringArray, amount, this_run: int) -> bool:
	var setting := find_setting(words)
	if setting.is_empty():
		return false
	var handler: String = setting["handler"]
	if setting.has("slider"):
		if amount == null:
			return false  # a slider needs a number
		var low: float = setting["slider"][0]
		var high: float = setting["slider"][1]
		var value: float = clampf(amount, low, high) * setting.get("scale", 1.0)
		debug.call(handler, value)
		return true
	var on := true
	for word in words:
		if word in OFF_WORDS:
			on = false
			break
	debug.call(handler, on)
	var duration = duration_in(words)
	if duration != null:
		# "storm on for 30": switch it back the other way after that long,
		# without holding up the story (unless the story is stopped first).
		get_tree().create_timer(duration, false).timeout.connect(
			func(): if run == this_run and is_instance_valid(debug): debug.call(handler, not on))
	return true


# The setting whose name appears in `words` (numbers left out). The longest
# name wins, so "wind speed 150" is the slider, not the wind switch, and
# "summon 3 tentacles" summons rather than switching the kraken on.
func find_setting(words: PackedStringArray) -> Dictionary:
	var named := Array(words).filter(func(word): return not word.is_valid_float())
	var line := " " + " ".join(named) + " "
	var best := {}
	var best_length := 0
	for setting in SETTINGS:
		for setting_name: String in setting["names"]:
			if line.contains(" " + setting_name + " ") and setting_name.length() > best_length:
				best = setting
				best_length = setting_name.length()
	return best


# The line in lower case, split into words, punctuation dropped
# ("Turn ON the storm!" -> ["turn", "on", "the", "storm"]).
func words_of(line: String) -> PackedStringArray:
	var clean := non_word_regex.sub(line.to_lower(), " ", true)
	# Full stops only count inside numbers ("2.5"), not at the end of a word.
	var words := PackedStringArray()
	for word in clean.split(" ", false):
		word = word.trim_prefix(".").trim_suffix(".")
		if word != "":
			words.append(word)
	return words


## The number just after "for" ("storm on for 30" -> 30), or null: how long
## a switch stays that way. Other numbers on a switch line are ignored.
func duration_in(words: PackedStringArray):
	var at := words.find("for")
	if at >= 0 and at + 1 < words.size() and words[at + 1].is_valid_float():
		return words[at + 1].to_float()
	return null


# The first number in the line ("wait 2.5 seconds" -> 2.5), or null.
func number_in(line: String):
	var found := number_regex.search(line)
	if found == null:
		return null
	return found.get_string().to_float()


# True if the words begin with any of `starts` (each one or more whole words).
func starts_with_any(words: PackedStringArray, starts: Array) -> bool:
	var line := " ".join(words) + " "
	return starts.any(func(prefix: String): return line.begins_with(prefix + " "))


# The message in a say line: what comes after its say word ("say", "show
# message", ...), or after its first word, without surrounding quotes.
func text_after_first_word(line: String) -> String:
	var start := line.find(" ")
	var lower := line.to_lower()
	for word: String in SAY_WORDS:
		if lower.begins_with(word + " ") and word.length() > start:
			start = word.length()
	var text := line.substr(start + 1).strip_edges() if start >= 0 else ""
	return text.trim_prefix("\"").trim_suffix("\"")


# =============================================================================
# MESSAGES
# =============================================================================

# Shows `text` at the top of the screen for "Message Time" seconds.
func say(text: String) -> void:
	if message_tween:
		message_tween.kill()
	message.text = text
	message.modulate.a = 1.0
	message.show()
	message_tween = create_tween()
	message_tween.tween_interval(message_time)
	message_tween.tween_property(message, "modulate:a", 0.0, 0.6)
	message_tween.tween_callback(message.hide)


# The label "say" lines use: big outlined text, centred near the top.
func build_message() -> void:
	message = Label.new()
	message.add_theme_font_size_override("font_size", font_size)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 10)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	message.position.y = 150  # below the wind and kraken dials and other banners
	message.hide()
	add_child(message)

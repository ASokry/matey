class_name HighScores
extends CanvasLayer
## Arcade high scores: the best TABLE_SIZE scores, kept between launches in
## user://high_scores.cfg. Each row shows the player's initials, their ship
## and their rank. The most hit points the ship reached is saved too, but
## not shown. Rows go by rank, highest
## first; the score (never shown) breaks ties.
##
## THE SCORE
##   The rank points (ranks.gd) a player earned with one ship, from the
##   moment it sailed in until it sank. Ranks carry on between ships; scores
##   don't.
##
## ENTERING INITIALS
##   When a player's own ship sinks (or they quit while it's afloat) with a
##   rank and score that make the table (and a score above 0), a panel opens in that player's half of the screen:
##                 player 1      player 2
##     letter      W / S         Up / Down      (hold to run through them)
##     move        A / D         Left / Right
##     next        F or G        K or L         (on the last letter: done)
##   The same moves on the arcade sticks and controllers. After ENTRY_TIME
##   seconds the initials are saved as they stand. The table then shows for
##   TABLE_TIME seconds with the new row lit up. While a player enters their
##   initials they can't sail again (game_mode.gd) and "Game over" waits
##   (restart.gd).
##
## FAMOUS CAPTAINS
##   Until anyone sets a score (and again after "Clear high scores" in the
##   debug panel) the table holds DEFAULT_TABLE: famous captains to beat.
##
## HOW TO USE
##   Put this script on a CanvasLayer in the main scene; it finds the
##   players' ships through GameMode's PLAYERS_CHANGED group. The start menu
##   shows the table with HighScores.Table.new(HighScores.load_table()).

const SAVE_FILE := "user://high_scores.cfg"
## The starting table: famous captains, best first, with their own sail colours.
const DEFAULT_TABLE := [
	{"initials": "ZHE", "score": 100, "hp": 12, "rank": 12, "player": 2, "color": "ffd24a"},  # Zheng He
	{"initials": "MDR", "score": 200, "hp": 9, "rank": 11, "player": 1, "color": "ff8c1a"},  # Michiel de Ruyter
	{"initials": "CHS", "score": 80, "hp": 7, "rank": 11, "player": 2, "color": "c0392b"},  # Ching Shih
	{"initials": "NEL", "score": 250, "hp": 10, "rank": 10, "player": 1, "color": "ffffff"},  # Horatio Nelson
	{"initials": "DRK", "score": 120, "hp": 8, "rank": 10, "player": 1, "color": "ffffff"},  # Francis Drake
	{"initials": "GOM", "score": 60, "hp": 7, "rank": 8, "player": 1, "color": "2e8b57"},  # Grace O'Malley
	{"initials": "JPJ", "score": 160, "hp": 8, "rank": 7, "player": 2, "color": "3f7fff"},  # John Paul Jones
	{"initials": "COK", "score": 45, "hp": 6, "rank": 7, "player": 1, "color": "ffffff"},  # James Cook
	{"initials": "BLI", "score": 15, "hp": 5, "rank": 5, "player": 1, "color": "ffffff"},  # William Bligh
	{"initials": "BBD", "score": 30, "hp": 6, "rank": 4, "player": 2, "color": "2a2a2a"},  # Blackbeard
]
## The famous captains' names, by their initials in DEFAULT_TABLE: what
## their ships sail under when they come into the battle (high_scorers.gd).
const CAPTAIN_NAMES := {"ZHE": "Zheng He", "MDR": "Michiel de Ruyter",
	"CHS": "Ching Shih", "NEL": "Horatio Nelson", "DRK": "Francis Drake",
	"GOM": "Grace O'Malley", "JPJ": "John Paul Jones", "COK": "James Cook",
	"BLI": "William Bligh", "BBD": "Blackbeard"}
const TABLE_SIZE := 10
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
## Seconds to enter initials before they're saved as they stand.
const ENTRY_TIME := 30.0
## Seconds the table shows after initials are entered.
const TABLE_TIME := 6.0
## Seconds to watch the ship go down before the panel opens.
const SHOW_DELAY := 2.0
const GOLD := Color(1.0, 0.85, 0.3)
const PANEL_COLOR := Color(0.04, 0.08, 0.18, 0.92)

## Players entering initials right now: {player: true}. Static, so
## game_mode.gd and restart.gd can check it.
static var entering := {}
# Their entries, waiting to go in the table: {player: entry}.
static var pending := {}
# The initials each player last entered, offered again next time.
static var last_initials := {1: "AAA", 2: "AAA"}

# Each player ship being watched: {ship: {"start": rank points when it
# sailed in, "best_hp": most hit points it has had}}. Static: a ship in an
# extra sea (game_mode.gd) carries on while the main sea is built again.
static var watched := {}
# The left and right halves of the screen, for player 1's and 2's panels.
var halves := {}
# What was being watched on each player's ship before it sailed through a
# passage (GameMode.voyage), so its score carries on: {player: {...}}.
var carried := {}


# =============================================================================
# THE SAVED TABLE (static: the start menu reads it too)
# =============================================================================

## The saved scores, best first: an array of {"initials", "score", "hp",
## "rank", "player", "color"} dictionaries.
static func load_table() -> Array:
	var file := ConfigFile.new()
	if file.load(SAVE_FILE) != OK:
		return DEFAULT_TABLE.duplicate(true)  # nobody has set a score yet
	var table = file.get_value("scores", "table", [])
	if not table is Array:
		return DEFAULT_TABLE.duplicate(true)
	table.sort_custom(beats)  # tables saved before rank order came in
	return table


## True if `entry` goes above `other`: a higher rank, or the same rank and
## a higher score.
static func beats(entry: Dictionary, other: Dictionary) -> bool:
	if entry["rank"] != other["rank"]:
		return entry["rank"] > other["rank"]
	return entry["score"] > other["score"]


## True if `entry` would make the table.
## `ahead`: entries still having their initials typed in, which will be in
## the table first (both players sinking at once can't both take the last row).
static func qualifies(entry: Dictionary, ahead: Array = []) -> bool:
	var table := load_table()
	for other: Dictionary in ahead:
		table = with_entry(table, other)
	return entry["score"] > 0 and (table.size() < TABLE_SIZE or beats(entry, table[-1]))


## Puts the famous captains back (the debug panel's "Clear high scores").
static func clear() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_FILE))


## Adds `entry` below any it doesn't beat, and saves. Returns its row (0 = best),
## or -1 if it didn't make the table after all.
static func add(entry: Dictionary) -> int:
	var table := with_entry(load_table(), entry)
	var file := ConfigFile.new()
	file.set_value("scores", "table", table)
	file.save(SAVE_FILE)
	return table.find(entry)


# `table` with `entry` put in below any it doesn't beat, cut to TABLE_SIZE.
static func with_entry(table: Array, entry: Dictionary) -> Array:
	var placed := table.duplicate()
	var row := placed.size()
	for i in placed.size():
		if beats(entry, placed[i]):
			row = i
			break
	placed.insert(row, entry)
	placed.resize(mini(placed.size(), TABLE_SIZE))
	return placed


# =============================================================================
# WATCHING THE SHIPS
# =============================================================================

func _ready() -> void:
	layer = 3  # over the join bar and rank patches, under the debug panel
	add_to_group("high_scores")
	for player in GameMode.voyage.get("ships", {}):
		var watching: Dictionary = GameMode.voyage["ships"][player].get("high_score", {})
		if not watching.is_empty():
			carried[player] = watching.duplicate()
	add_to_group(GameMode.PLAYERS_CHANGED)
	for ship in watched.keys():
		if is_instance_valid(ship) and ship.is_inside_tree() and not ship.sinking:
			listen(ship)  # still sailing, in an extra sea
		else:
			watched.erase(ship)
	for player in [1, 2]:
		var half := CenterContainer.new()
		half.set_anchors_preset(Control.PRESET_FULL_RECT)
		half.anchor_left = 0.0 if player == 1 else 0.5
		half.anchor_right = 0.5 if player == 1 else 1.0
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(half)
		halves[player] = half
	# Wait a frame so every ship (and the computer's captain) is set up.
	await get_tree().process_frame
	if is_inside_tree():  # not if the battle was replaced meanwhile
		_on_players_changed()


func _exit_tree() -> void:
	entering.clear()  # the battle is going away mid-entry
	pending.clear()


# Starts watching each player's new ship; a player sailing again also
# closes their table if it's still up.
func _on_players_changed() -> void:
	for ship in get_tree().get_nodes_in_group("ships"):
		if Ranks.is_ranked(ship) and not ship.sinking and not watched.has(ship):
			watched[ship] = {"start": Ranks.points_of(ship.player), "best_hp": hp_of(ship)}
			if carried.has(ship.player):  # sailed in from another seascape
				watched[ship] = carried[ship.player]
				carried.erase(ship.player)
			listen(ship)
			for old in halves[ship.player].get_children():
				old.queue_free()


# Records `ship`'s high score when it sinks.
func listen(ship: Node3D) -> void:
	if not ship.sank.is_connected(record):
		ship.sank.connect(record.bind(ship))


# Keeps each ship's best hit points (red bottles can raise it past full).
func _process(_delta: float) -> void:
	for ship in watched.keys():
		if not is_instance_valid(ship):
			watched.erase(ship)
		elif not ship.sinking:
			watched[ship]["best_hp"] = maxi(watched[ship]["best_hp"], hp_of(ship))


func hp_of(ship: Node3D) -> int:
	return ship.max_hits - ship.hits


## A player's ship is done: it sank, or its player quit (game_mode.gd's
## leave). If its score makes the table, the player enters their initials
## SHOW_DELAY seconds later, once it has gone down.
func record(ship: Node3D) -> void:
	var watching: Dictionary = watched.get(ship, {})
	watched.erase(ship)
	var player: int = ship.player
	if watching.is_empty() or player not in [1, 2]:
		return
	var entry := {
		"initials": last_initials[player],
		"score": Ranks.points_of(player) - watching["start"],
		"hp": watching["best_hp"],
		"rank": Ranks.rank_of(player),
		"player": player,
		"color": ship.sail_color.to_html(false),
	}
	if not qualifies(entry, pending.values()):
		return
	pending[player] = entry
	entering[player] = true  # from now, so "sail again" never flashes up
	# A tween, not a timer: it dies with this node if the battle is replaced.
	create_tween().tween_callback(open_entry.bind(entry)).set_delay(SHOW_DELAY)


func open_entry(entry: Dictionary) -> void:
	var panel := InitialsEntry.new(entry)
	panel.finished.connect(_on_initials_entered.bind(panel))
	halves[entry["player"]].add_child(panel)


# Saves the score, then shows the table in the player's half for a while.
func _on_initials_entered(entry: Dictionary, panel: Control) -> void:
	var player: int = entry["player"]
	last_initials[player] = entry["initials"]
	var row := add(entry)
	panel.queue_free()
	entering.erase(player)
	pending.erase(player)
	var table := Table.new(load_table(), row, 24)
	var frame := framed(table)
	halves[player].add_child(frame)
	var fade := frame.create_tween()
	fade.tween_interval(TABLE_TIME)
	fade.tween_property(frame, "modulate:a", 0.0, 0.5)
	fade.tween_callback(frame.queue_free)


## `content` in a dark rounded panel.
static func framed(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = GOLD
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return panel


## A blocky monospaced font for initials and scores (the default font where
## the system has none, as in a browser).
static func arcade_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Courier New", "Menlo", "Consolas", "monospace"])
	font.font_weight = 700
	return font


## A label in the arcade style: outlined, `color`, and monospaced if `mono`.
static func make_label(text: String, size: int, color := Color.WHITE, mono := false) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(size / 6, 2))
	if mono:
		label.add_theme_font_override("font", arcade_font())
	return label


# =============================================================================
# THE INITIALS PANEL
# =============================================================================

## Three letter boxes, run with the player's own stick and fire buttons (see
## the header). Sends `finished` with the entry, its initials filled in.
class InitialsEntry extends PanelContainer:
	signal finished(entry: Dictionary)

	const LETTER_SIZE := 72
	const HOLD_DELAY := 0.4  # seconds holding up or down before letters run
	const HOLD_REPEAT := 0.1  # seconds between letters while they run
	const HINTS := {
		1: "W S  letter     A D  move     F  next",
		2: "Up Down  letter     Left Right  move     K  next",
	}

	var entry: Dictionary
	var player: int
	var letters: Array[int] = []  # an index into LETTERS for each box
	var slot := 0  # the box being set
	var boxes: Array[Label] = []
	var time_left := ENTRY_TIME
	var timer_label: Label
	var held := 0.0  # seconds up or down has been held
	var blink := 0.0

	func _init(new_entry: Dictionary) -> void:
		entry = new_entry
		player = entry["player"]
		for letter in str(entry["initials"]).rpad(3, "A").left(3):
			letters.append(maxi(LETTERS.find(letter), 0))
		build()

	func build() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = PANEL_COLOR
		style.border_color = GOLD
		style.set_border_width_all(3)
		style.set_corner_radius_all(12)
		style.set_content_margin_all(28)
		add_theme_stylebox_override("panel", style)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 14)
		add_child(column)
		column.add_child(HighScores.make_label("NEW HIGH RANK!", 44, GOLD))
		column.add_child(HighScores.make_label("Player %d" % player, 30, Color.WHITE, true))

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		for i in 3:
			var box := HighScores.make_label("", LETTER_SIZE, Color.WHITE, true)
			box.custom_minimum_size = Vector2(LETTER_SIZE * 1.1, LETTER_SIZE * 1.4)
			var back := StyleBoxFlat.new()
			back.bg_color = Color(0, 0, 0, 0.5)
			back.set_corner_radius_all(6)
			box.add_theme_stylebox_override("normal", back)
			row.add_child(box)
			boxes.append(box)

		column.add_child(HighScores.make_label(HINTS[player], 22, Color(0.8, 0.85, 1.0)))
		timer_label = HighScores.make_label("", 22, Color(0.8, 0.85, 1.0))
		column.add_child(timer_label)
		show_letters()

	func _process(delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			finish()
			return
		timer_label.text = "%d" % ceili(time_left)

		var step := 0
		if pressed("forward"):
			step = 1
		elif pressed("back"):
			step = -1
		# Holding up or down runs through the letters.
		if held_down("forward") or held_down("back"):
			held += delta
			if held >= HOLD_DELAY:
				held -= HOLD_REPEAT
				step = 1 if held_down("forward") else -1
		else:
			held = 0.0
		if step != 0:
			letters[slot] = posmod(letters[slot] + step, LETTERS.length())

		if pressed("left"):
			slot = maxi(slot - 1, 0)
		elif pressed("right"):
			slot = mini(slot + 1, 2)
		elif pressed("fire_left") or pressed("fire_right"):
			if slot == 2:
				finish()
				return
			slot += 1

		blink += delta
		show_letters()

	# The boxes' letters, the one being set in gold and blinking.
	func show_letters() -> void:
		var lit := fmod(blink, 0.5) < 0.35
		for i in 3:
			boxes[i].text = LETTERS[letters[i]]
			var color := GOLD if i == slot else Color.WHITE
			if i == slot and not lit:
				color = GOLD.darkened(0.5)
			boxes[i].add_theme_color_override("font_color", color)

	func finish() -> void:
		set_process(false)
		var initials := ""
		for index in letters:
			initials += LETTERS[index]
		entry["initials"] = initials
		finished.emit(entry)

	func pressed(control: String) -> bool:
		var action := "p%d_%s" % [player, control]
		return InputMap.has_action(action) and Input.is_action_just_pressed(action)

	func held_down(control: String) -> bool:
		var action := "p%d_%s" % [player, control]
		return InputMap.has_action(action) and Input.is_action_pressed(action)


# =============================================================================
# THE TABLE
# =============================================================================

## The high-score table: a title and a row for each place (highest rank
## first; the scores aren't shown), empty places
## shown as dashes. Row `highlight` (if any) is lit up in gold.
class Table extends VBoxContainer:
	const PLACES := ["1ST", "2ND", "3RD", "4TH", "5TH", "6TH", "7TH", "8TH", "9TH", "10TH"]
	const HEADINGS := ["", "NAME", "SHIP", "RANK"]
	const DIM := Color(0.75, 0.8, 0.9)

	func _init(scores: Array, highlight := -1, font_size := 26) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 10)
		add_child(HighScores.make_label("HIGH RANKS", roundi(font_size * 1.5), GOLD))

		var grid := GridContainer.new()
		grid.columns = HEADINGS.size()
		grid.add_theme_constant_override("h_separation", font_size)
		grid.add_theme_constant_override("v_separation", roundi(font_size * 0.25))
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(grid)
		for heading in HEADINGS:
			grid.add_child(HighScores.make_label(heading, roundi(font_size * 0.7), DIM))

		var icon_size := Vector2(font_size * 1.9, font_size * 1.5)
		for place in TABLE_SIZE:
			var color := GOLD if place == highlight else Color.WHITE
			var cells: Array[Control] = [HighScores.make_label(PLACES[place], font_size, DIM, true)]
			if place < scores.size():
				var score: Dictionary = scores[place]
				var ship := ShipIcon.new()
				ship.sail = Color.from_string(str(score.get("color", "ffffff")), Color.WHITE)
				ship.custom_minimum_size = icon_size
				cells.append_array([
					HighScores.make_label(str(score.get("initials", "???")), font_size, color, true),
					ship,
					rank_patch(int(score.get("rank", 0)), icon_size.y),
				])
			else:  # an empty place: dashes, and no ship or patch
				var dash := DIM.darkened(0.4)
				cells.append_array([
					HighScores.make_label("---", font_size, dash, true),
					HighScores.make_label("", font_size),
					HighScores.make_label("", font_size),
				])
			for cell in cells:
				grid.add_child(cell)
			if place == highlight:
				for cell in cells:  # a slow glow on the new row
					var glow := cell.create_tween().set_loops()
					glow.tween_property(cell, "modulate", Color(1.4, 1.4, 1.4), 0.4)
					glow.tween_property(cell, "modulate", Color.WHITE, 0.4)

	# The rank's cloth patch (ranks.gd), `side` pixels square.
	func rank_patch(rank: int, side: float) -> Control:
		rank = clampi(rank, 0, Ranks.TOP_RANK)
		var patch := Ranks.Patch.new()
		patch.custom_minimum_size = Vector2(side, side)
		patch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		patch.show_icon(load(Ranks.ICON_FILE % [rank + 1, Ranks.RANK_NAMES[rank]]))
		return patch


## A little ship seen side on: brown hull, mast, and sails and flag in `sail`.
class ShipIcon extends Control:
	const HULL := Color(0.45, 0.27, 0.13)
	const WOOD := Color(0.3, 0.18, 0.08)
	const OUTLINE := Color(0, 0, 0, 0.7)

	var sail := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var at := func(x: float, y: float) -> Vector2: return Vector2(w * x, h * y)
		# Masts first, so the sails sit over them.
		draw_line(at.call(0.38, 0.06), at.call(0.38, 0.66), WOOD, 2.0)
		draw_line(at.call(0.62, 0.14), at.call(0.62, 0.66), WOOD, 2.0)
		for sail_box in [[0.22, 0.14, 0.54, 0.56], [0.48, 0.22, 0.76, 0.58]]:
			var left: float = sail_box[0]
			var top: float = sail_box[1]
			var right: float = sail_box[2]
			var bottom: float = sail_box[3]
			var cloth := PackedVector2Array([at.call(left, top), at.call(right, top),
				at.call(right + 0.04, bottom), at.call(left + 0.04, bottom)])
			draw_colored_polygon(cloth, sail)
			cloth.append(cloth[0])
			draw_polyline(cloth, OUTLINE, 1.0, true)
		draw_colored_polygon(PackedVector2Array([at.call(0.38, 0.0), at.call(0.5, 0.05),
			at.call(0.38, 0.1)]), sail)  # the flag
		var hull := PackedVector2Array([at.call(0.02, 0.6), at.call(0.98, 0.6),
			at.call(0.82, 0.95), at.call(0.16, 0.95)])
		draw_colored_polygon(hull, HULL)
		hull.append(hull[0])
		draw_polyline(hull, OUTLINE, 1.0, true)

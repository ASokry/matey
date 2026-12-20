extends Control
## Story Maker: writes stories (stories/*.txt) by picking from lists. The
## switches and sliders come from story.gd's SETTINGS, the seas from
## seascapes/. It writes a normal story file the game plays as is.
##
## HOW TO USE
##   Run tools/story_maker.tscn in the editor (Run Current Scene), or:
##     /Applications/Godot.app/Contents/MacOS/Godot --path . res://tools/story_maker.tscn
##   The debug menu's "Open the Story Maker" button also opens it.
##   Open or start a story, add steps, then Save. "Save and play" starts a
##   battle with the story; "Back to the game" starts one without.
##   It writes to stories/, so run it from the project, not an export.
##   Re-export the game to include new stories.

const StoryScript := preload("res://scripts/story.gd")
const STORIES_FOLDER := "res://stories"
const MAIN_SCENE := "res://scenes/main.tscn"
# Written under the top notes; skipped when the file is opened.
const MADE_WITH := "Made with the Story Maker (tools/story_maker.tscn)."
const REPEAT_WORDS := ["repeat", "again"]

# Step kinds, in the order the Kind list shows them.
enum Kind { WAIT, SAY, ON, OFF, ON_FOR, OFF_FOR, SLIDER, RANK_UP, LINE }
const KIND_NAMES := {
	Kind.WAIT: "Wait",
	Kind.SAY: "Show a message",
	Kind.ON: "Switch on",
	Kind.OFF: "Switch off",
	Kind.ON_FOR: "Switch on for a while",
	Kind.OFF_FOR: "Switch off for a while",
	Kind.SLIDER: "Set a slider",
	Kind.RANK_UP: "Rank up a player",
	Kind.LINE: "Any other line",
}
const KIND_HINTS := {
	Kind.WAIT: "The story waits this long before its next step. Without waits, everything happens at once.",
	Kind.SAY: "Shows the message at the top of the screen for a few seconds. The story carries straight on.",
	Kind.ON: "Switches it on, like its switch in the debug menu.",
	Kind.OFF: "Switches it off, like its switch in the debug menu.",
	Kind.ON_FOR: "Switches it on, and off again after this long. The story doesn't wait for it.",
	Kind.OFF_FOR: "Switches it off, and on again after this long. The story doesn't wait for it.",
	Kind.SLIDER: "Sets the slider, like its slider in the debug menu. The number is kept within the slider's range.",
	Kind.RANK_UP: "Moves the player up one rank, as beating the kraken does. Put it last, to reward finishing the story. Each player once per story per game, and only a player who is playing.",
	Kind.LINE: "Written into the file exactly as typed, for anything the lists don't cover.",
}
# Who a Rank up step promotes: the Who list, and the line each one writes.
const RANK_UP_WHO := {"player 1": "rank up player 1", "player 2": "rank up player 2",
	"both players": "rank up both players"}
# Sliders that move in steps other than 1.
const SLIDER_STEPS := {"wind speed": 5.0, "cannon knockback": 0.1}
# A slider's starting value when picked (the debug menu's defaults).
const SLIDER_DEFAULTS := {"wind speed": 100.0, "cannon knockback": 3.5,
	"bottle time": 30.0, "max bottles": 3.0, "storm severity": 2.0}
const DEFAULT_WAIT := 20.0
const DEFAULT_WHILE := 30.0
const MAX_SECONDS := 3600.0

# The story being made. Each step: {"kind": Kind, "thing": a setting's name,
# "amount": seconds or a slider value, "text": a message or a whole line}.
var steps: Array[Dictionary] = []
var opened_name := ""  # the story opened from stories/, or "" for a new one
var changed := false  # anything not saved yet
var picked_story := 0  # the Open list's pick, restored if a switch is cancelled
var on_confirm := Callable()  # run when the confirm dialog's OK is pressed

var story_picker: OptionButton
var name_edit: LineEdit
var notes_edit: TextEdit
var seascape_picker: OptionButton
var step_list: ItemList
var repeat_check: CheckBox
var kind_picker: OptionButton
var thing_label: Label
var thing_picker: OptionButton
var amount_label: Label
var amount_box: SpinBox
var text_label: Label
var text_edit: LineEdit
var hint: Label
var preview: TextEdit
var status: Label
var confirm: ConfirmationDialog


func _ready() -> void:
	build_ui()
	refresh_story_picker()
	refresh_seascape_picker()
	show_kind(Kind.WAIT, true)
	new_story()


# =============================================================================
# THE STORY
# =============================================================================

func new_story() -> void:
	opened_name = ""
	steps.clear()
	name_edit.text = ""
	notes_edit.text = ""
	seascape_picker.select(0)
	repeat_check.button_pressed = false
	refresh()
	changed = false
	set_status("A new story. Add steps, give it a name, then Save.")


# Loads stories/<story_name>.txt. Top notes go into Notes; notes among the
# steps are dropped.
func open_story(story_name: String) -> void:
	var file := FileAccess.open(path_of(story_name), FileAccess.READ)
	if file == null:
		set_status("Can't open %s." % path_of(story_name), true)
		return
	new_story()
	opened_name = story_name
	name_edit.text = story_name
	var notes := PackedStringArray()
	var in_notes := true  # still before the first step
	var strange := PackedStringArray()
	var parser := StoryScript.new()  # reads lines the way the game does
	while not file.eof_reached():
		var raw := file.get_line().strip_edges()
		var line := raw.split("#")[0].strip_edges()
		if in_notes and line == "" and raw.begins_with("#"):
			var note := raw.trim_prefix("#")
			note = note.substr(1) if note.begins_with(" ") else note
			# The title is written again on saving (with spaces or underscores).
			var title := note.to_upper().replace("_", " ")
			if note != MADE_WITH and title != story_name.to_upper().replace("_", " "):
				notes.append(note)
			continue
		if line == "":
			continue
		in_notes = false
		var step := step_from_line(parser, line)
		if step.has("seascape"):
			var sea: String = step["seascape"]
			var index := seascape_index(sea)
			if index > 0:
				seascape_picker.select(index)
				continue
			step = {"kind": Kind.LINE, "text": line}  # unknown seascape
		if step["kind"] == Kind.LINE and not words_match(line, REPEAT_WORDS) \
				and parser.part_sea(parser.words_of(line)) == "" \
				and not parser.starts_with_any(parser.words_of(line), StoryScript.UNTIL_WORDS):
			# "in river" and "wait until ..." are kept as written, and aren't strange
			strange.append(line)
		steps.append(step)
	parser.free()
	# A final repeat becomes the Repeat box; anywhere else it stays a line.
	if not steps.is_empty() and steps[-1]["kind"] == Kind.LINE \
			and words_match(steps[-1]["text"], REPEAT_WORDS):
		steps.pop_back()
		repeat_check.button_pressed = true
	while not notes.is_empty() and notes[-1].strip_edges() == "":
		notes.remove_at(notes.size() - 1)
	while not notes.is_empty() and notes[0].strip_edges() == "":
		notes.remove_at(0)
	notes_edit.text = "\n".join(notes)
	refresh()
	changed = false
	refresh_story_picker()  # picks this story in the Open list
	var message := "Opened %s. Notes in between the steps aren't kept when it's saved." % path_of(story_name)
	if not strange.is_empty():
		message += "\nNot understood, kept as written: " + ", ".join(strange)
	set_status(message, not strange.is_empty())


# A story line as a step, read as story.gd's play() reads it. A seascape
# line returns {"seascape": name} instead.
func step_from_line(parser: Node, line: String) -> Dictionary:
	var words: PackedStringArray = parser.words_of(line)
	var amount = parser.number_in(line)
	var lower := line.to_lower()
	for opening: String in StoryScript.SEASCAPE_WORDS:
		if lower.begins_with(opening + " "):
			return {"seascape": lower.substr(opening.length()).strip_edges()}
	if parser.starts_with_any(words, StoryScript.SAY_WORDS):
		return {"kind": Kind.SAY, "text": parser.text_after_first_word(line)}
	if parser.starts_with_any(words, StoryScript.RANK_UP_WORDS):
		var players: Array[int] = StoryScript.rank_up_players(words)
		if players.is_empty():
			return {"kind": Kind.LINE, "text": line}  # names another player
		var who := "both players" if players.size() == 2 else "player %d" % players[0]
		return {"kind": Kind.RANK_UP, "thing": who}
	if parser.starts_with_any(words, StoryScript.UNTIL_WORDS):
		return {"kind": Kind.LINE, "text": line}  # "wait until pirate fleet sunk": kept as written
	if parser.is_wait_line(words, amount):
		return {"kind": Kind.WAIT, "amount": amount}
	var setting: Dictionary = parser.find_setting(words)
	if setting.is_empty() or parser.starts_with_any(words, REPEAT_WORDS):
		return {"kind": Kind.LINE, "text": line}
	var thing: String = setting["names"][0]
	if setting.has("slider"):
		if amount == null:
			return {"kind": Kind.LINE, "text": line}
		return {"kind": Kind.SLIDER, "thing": thing, "amount": amount}
	var on := true
	for word in words:
		if word in StoryScript.OFF_WORDS:
			on = false
			break
	var duration = parser.duration_in(words)
	if duration != null:
		return {"kind": Kind.ON_FOR if on else Kind.OFF_FOR, "thing": thing, "amount": duration}
	if amount != null:
		return {"kind": Kind.LINE, "text": line}  # a number that isn't a time: kept as written
	return {"kind": Kind.ON if on else Kind.OFF, "thing": thing}


# The whole file: notes, seascape, steps (a blank line after each wait),
# then repeat.
func story_text() -> String:
	var lines := PackedStringArray()
	var story_name := clean_name(name_edit.text)
	lines.append("# " + (story_name.to_upper() if story_name != "" else "NEW STORY"))
	if notes_edit.text.strip_edges() != "":
		lines.append("#")
		for note in notes_edit.text.strip_edges().split("\n"):
			lines.append(("# " + note).strip_edges())
	lines.append("#")
	lines.append("# " + MADE_WITH)
	lines.append("")
	if seascape_picker.selected > 0:
		lines.append("seascape " + seascape_picker.get_item_text(seascape_picker.selected))
		lines.append("")
	for step in steps:
		lines.append(line_of(step))
		if step["kind"] == Kind.WAIT:
			lines.append("")
	if repeat_check.button_pressed:
		lines.append("repeat")
	while lines[-1] == "":
		lines.remove_at(lines.size() - 1)
	return "\n".join(lines) + "\n"


# A step as the line the game reads.
func line_of(step: Dictionary) -> String:
	var thing: String = step.get("thing", "")
	var amount := number_text(step.get("amount", 0.0))
	match step["kind"]:
		Kind.WAIT:
			return amount
		Kind.SAY:
			var text: String = step.get("text", "")
			return "say " + text.replace("#", "")  # a # would cut the message short
		Kind.ON:
			return thing + " on"
		Kind.OFF:
			return thing + " off"
		Kind.ON_FOR:
			return "%s on for %s" % [thing, amount]
		Kind.OFF_FOR:
			return "%s off for %s" % [thing, amount]
		Kind.SLIDER:
			return "%s %s" % [thing, amount]
		Kind.RANK_UP:
			return RANK_UP_WHO.get(thing, "rank up both players")
	return step.get("text", "")


# A step as the Steps list shows it.
func describe(step: Dictionary) -> String:
	var thing: String = step.get("thing", "")
	var amount := number_text(step.get("amount", 0.0))
	match step["kind"]:
		Kind.WAIT:
			return "Wait %s s" % amount
		Kind.SAY:
			return "Say \"%s\"" % step.get("text", "")
		Kind.ON:
			return "%s on" % thing.capitalize()
		Kind.OFF:
			return "%s off" % thing.capitalize()
		Kind.ON_FOR:
			return "%s on for %s s" % [thing.capitalize(), amount]
		Kind.OFF_FOR:
			return "%s off for %s s" % [thing.capitalize(), amount]
		Kind.SLIDER:
			return "%s = %s" % [thing.capitalize(), amount]
		Kind.RANK_UP:
			return "Rank up %s" % thing
	return "Line: " + str(step.get("text", ""))


# Saves to stories/, asking first before replacing another story.
func save(then_play: bool) -> void:
	var story_name := clean_name(name_edit.text)
	if story_name == "":
		set_status("Give the story a name first.", true)
		return
	name_edit.text = story_name
	if repeat_check.button_pressed and not steps.any(func(step): return step["kind"] == Kind.WAIT):
		set_status("A story that repeats needs at least one wait, or it would never end.", true)
		return
	var write := func() -> void: write_story(story_name, then_play)
	if story_name != opened_name and FileAccess.file_exists(path_of(story_name)):
		ask("There's already a story called \"%s\". Replace it?" % story_name, write)
	else:
		write.call()


func write_story(story_name: String, then_play: bool) -> void:
	var file := FileAccess.open(path_of(story_name), FileAccess.WRITE)
	if file == null:
		set_status("Can't write %s (%s). Run the Story Maker from the project, not an export."
			% [path_of(story_name), error_string(FileAccess.get_open_error())], true)
		return
	file.store_string(story_text())
	file.close()
	opened_name = story_name
	changed = false
	refresh_story_picker()
	set_status("Saved %s." % path_of(story_name))
	if then_play:
		# Story mode with this story, for this run only (not saved).
		GameMode.story = true
		GameMode.story_name = story_name
		get_tree().change_scene_to_file(MAIN_SCENE)


# Leaves for a battle, asking first if there are changes not saved.
func back_to_game() -> void:
	var go := func() -> void: get_tree().change_scene_to_file(MAIN_SCENE)
	if changed:
		ask("This story has changes that aren't saved. Leave anyway?", go)
	else:
		go.call()


# =============================================================================
# THE STEPS
# =============================================================================

# The step the Step panel shows.
func step_from_editor() -> Dictionary:
	var kind: int = kind_picker.get_selected_id()
	var step := {"kind": kind}
	if thing_picker.visible and thing_picker.selected >= 0:
		step["thing"] = thing_picker.get_item_text(thing_picker.selected)
	if amount_box.visible:
		step["amount"] = amount_box.value
	if text_edit.visible:
		step["text"] = text_edit.text.strip_edges()
	return step


func _on_add_pressed() -> void:
	var step := step_from_editor()
	if not step_is_complete(step):
		return
	var index := selected_step()
	var at := index + 1 if index >= 0 else steps.size()
	steps.insert(at, step)
	refresh(at)


func _on_change_pressed() -> void:
	var index := selected_step()
	if index < 0:
		set_status("Pick a step in the list to change.", true)
		return
	var step := step_from_editor()
	if step_is_complete(step):
		steps[index] = step
		refresh(index)


# False, with a warning, if a message or line step has no text.
func step_is_complete(step: Dictionary) -> bool:
	if step["kind"] in [Kind.SAY, Kind.LINE] and str(step.get("text", "")) == "":
		set_status("Type the %s first." % ("message" if step["kind"] == Kind.SAY else "line"), true)
		return false
	return true


func _on_move_pressed(by: int) -> void:
	var index := selected_step()
	var to := index + by
	if index < 0 or to < 0 or to >= steps.size():
		return
	var step: Dictionary = steps[index]
	steps.remove_at(index)
	steps.insert(to, step)
	refresh(to)


func _on_copy_pressed() -> void:
	var index := selected_step()
	if index >= 0:
		steps.insert(index + 1, steps[index].duplicate())
		refresh(index + 1)


func _on_delete_pressed() -> void:
	var index := selected_step()
	if index >= 0:
		steps.remove_at(index)
		refresh(mini(index, steps.size() - 1))


# Shows the picked step in the Step panel.
func _on_step_selected(index: int) -> void:
	var step: Dictionary = steps[index]
	show_kind(step["kind"], false)
	if step.has("thing"):
		for i in thing_picker.item_count:
			if thing_picker.get_item_text(i) == step["thing"]:
				thing_picker.select(i)
				break
		if step["kind"] == Kind.SLIDER:
			set_slider_range(step["thing"], false)
	if step.has("amount"):
		amount_box.value = step["amount"]
	if step.has("text"):
		text_edit.text = step["text"]


func selected_step() -> int:
	var picked := step_list.get_selected_items()
	return picked[0] if not picked.is_empty() else -1


# Rebuilds the Steps list (selecting step `select`) and the preview, and
# marks the story changed.
func refresh(select := -1) -> void:
	step_list.clear()
	for i in steps.size():
		step_list.add_item("%d.  %s" % [i + 1, describe(steps[i])])
	if select >= 0 and select < steps.size():
		step_list.select(select)
		step_list.ensure_current_is_visible()
	refresh_preview()


# Rewrites the file preview, keeping its scroll, and marks the story changed.
func refresh_preview() -> void:
	var scroll := preview.scroll_vertical
	preview.text = story_text()
	preview.scroll_vertical = scroll
	changed = true


# =============================================================================
# THE STEP PANEL
# =============================================================================

# Shows the Step panel fields `kind` uses. `fresh` also fills in starting
# values (false when showing an existing step).
func show_kind(kind: int, fresh: bool) -> void:
	kind_picker.select(kind_picker.get_item_index(kind))
	var uses_thing := kind in [Kind.ON, Kind.OFF, Kind.ON_FOR, Kind.OFF_FOR, Kind.SLIDER, Kind.RANK_UP]
	var uses_amount := kind in [Kind.WAIT, Kind.ON_FOR, Kind.OFF_FOR, Kind.SLIDER]
	var uses_text := kind in [Kind.SAY, Kind.LINE]
	thing_label.visible = uses_thing
	thing_picker.visible = uses_thing
	amount_label.visible = uses_amount
	amount_box.visible = uses_amount
	text_label.visible = uses_text
	text_edit.visible = uses_text
	hint.text = KIND_HINTS[kind]
	if uses_thing:
		var sliders := kind == Kind.SLIDER
		var keep := thing_picker.get_item_text(thing_picker.selected) if thing_picker.selected >= 0 else ""
		thing_picker.clear()
		var things: Array = RANK_UP_WHO.keys()
		if kind != Kind.RANK_UP:
			things = StoryScript.SETTINGS.filter(func(setting): return setting.has("slider") == sliders) \
				.map(func(setting): return setting["names"][0])
		for thing: String in things:
			thing_picker.add_item(thing)
			if thing == keep:
				thing_picker.select(thing_picker.item_count - 1)
		thing_label.text = "Who" if kind == Kind.RANK_UP else ("Slider" if sliders else "What")
	if kind == Kind.SLIDER:
		set_slider_range(thing_picker.get_item_text(thing_picker.selected), fresh)
	elif uses_amount:
		amount_label.text = "Seconds" if kind == Kind.WAIT else "For how many seconds"
		amount_box.min_value = 0.5
		amount_box.max_value = MAX_SECONDS
		amount_box.step = 0.5
		if fresh:
			amount_box.value = DEFAULT_WAIT if kind == Kind.WAIT else DEFAULT_WHILE
	text_label.text = "Message" if kind == Kind.SAY else "Line (as it goes in the file)"
	if fresh:
		text_edit.text = ""


# Fits the number box to the slider's range in story.gd's SETTINGS.
func set_slider_range(slider_name: String, fresh: bool) -> void:
	for setting: Dictionary in StoryScript.SETTINGS:
		if setting["names"][0] == slider_name and setting.has("slider"):
			var low: float = setting["slider"][0]
			var high: float = setting["slider"][1]
			amount_box.step = SLIDER_STEPS.get(slider_name, 1.0)
			amount_box.min_value = low
			amount_box.max_value = high
			amount_label.text = "Value (%s to %s%s)" % [number_text(low), number_text(high),
				", 100 is normal" if slider_name == "wind speed" else ""]
			if fresh:
				amount_box.value = SLIDER_DEFAULTS.get(slider_name, low)
			return


func _on_thing_picked(_index: int) -> void:
	if kind_picker.get_selected_id() == Kind.SLIDER:
		set_slider_range(thing_picker.get_item_text(thing_picker.selected), true)


# =============================================================================
# THE OPEN AND SEASCAPE LISTS
# =============================================================================

func refresh_story_picker() -> void:
	story_picker.clear()
	story_picker.add_item("New story")
	for file_name in DirAccess.get_files_at(STORIES_FOLDER):
		if file_name.get_extension() == "txt":
			story_picker.add_item(file_name.get_basename())
	picked_story = 0
	for i in range(1, story_picker.item_count):
		if story_picker.get_item_text(i) == opened_name:
			picked_story = i
	story_picker.select(picked_story)


func _on_story_picked(index: int) -> void:
	var go := func() -> void:
		picked_story = index
		story_picker.select(index)
		if index == 0:
			new_story()
		else:
			open_story(story_picker.get_item_text(index))
	story_picker.select(picked_story)  # until confirmed
	if changed:
		ask("This story has changes that aren't saved. Throw them away?", go)
	else:
		go.call()


func refresh_seascape_picker() -> void:
	seascape_picker.clear()
	seascape_picker.add_item("Any (whatever sea the battle has)")
	for sea in Seascape.seascape_names():
		seascape_picker.add_item(sea)


# The seascape's index in the Seascape list, or -1.
func seascape_index(sea: String) -> int:
	for i in range(1, seascape_picker.item_count):
		if seascape_picker.get_item_text(i) == sea:
			return i
	return -1


# =============================================================================
# SMALL HELPERS
# =============================================================================

func path_of(story_name: String) -> String:
	return STORIES_FOLDER.path_join(story_name + ".txt")


# A safe file name: lower case, spaces as underscores ("Big Storm" -> "big_storm").
func clean_name(text: String) -> String:
	var clean := ""
	for character in text.strip_edges().to_lower().replace(" ", "_"):
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") or character in "_-":
			clean += character
	return clean


# 20.0 -> "20", 2.5 -> "2.5".
func number_text(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 2)


# True if `line` is exactly one of `words`.
func words_match(line: String, words: Array) -> bool:
	return line.strip_edges().to_lower() in words


func set_status(text: String, warning := false) -> void:
	status.text = text
	status.modulate = Color(1, 0.75, 0.4) if warning else Color.WHITE


# Asks `question` with OK and Cancel; OK runs `action`.
func ask(question: String, action: Callable) -> void:
	on_confirm = action
	confirm.dialog_text = question
	confirm.popup_centered()


# For the story-wide fields (name, notes, seascape, repeat), which only
# change the preview.
func mark_changed(_value = null) -> void:
	refresh_preview()


# =============================================================================
# BUILDING THE SCREEN
# =============================================================================

# Three columns: the story and its steps, the step being made, the file.
func build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font_size = 22
	var background := ColorRect.new()
	background.color = Color(0.08, 0.12, 0.18)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	margin.add_child(columns)

	# The story and its steps
	var story_column := column(columns, "Story", 1.2)
	story_picker = labelled(story_column, "Open", OptionButton.new()) as OptionButton
	story_picker.item_selected.connect(_on_story_picked)
	name_edit = labelled(story_column, "Name (the file in stories/)", LineEdit.new()) as LineEdit
	name_edit.placeholder_text = "my_story"
	name_edit.text_changed.connect(mark_changed)
	notes_edit = labelled(story_column, "Notes (written at the top of the file)", TextEdit.new()) as TextEdit
	notes_edit.custom_minimum_size.y = 110
	notes_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notes_edit.placeholder_text = "What happens in this story."
	notes_edit.text_changed.connect(mark_changed)
	seascape_picker = labelled(story_column, "Seascape", OptionButton.new()) as OptionButton
	seascape_picker.item_selected.connect(mark_changed)
	step_list = labelled(story_column, "Steps (played from the top)", ItemList.new()) as ItemList
	step_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	step_list.item_selected.connect(_on_step_selected)
	var step_buttons := HBoxContainer.new()
	story_column.add_child(step_buttons)
	button(step_buttons, "Up", _on_move_pressed.bind(-1))
	button(step_buttons, "Down", _on_move_pressed.bind(1))
	button(step_buttons, "Copy", _on_copy_pressed)
	button(step_buttons, "Delete", _on_delete_pressed)
	repeat_check = CheckBox.new()
	repeat_check.text = "Repeat: start again from the top at the end"
	repeat_check.toggled.connect(mark_changed)
	story_column.add_child(repeat_check)

	# The step being made
	var step_column := column(columns, "Step", 1.0)
	kind_picker = OptionButton.new()
	for kind: int in KIND_NAMES:
		kind_picker.add_item(KIND_NAMES[kind], kind)
	kind_picker.item_selected.connect(func(index: int): show_kind(kind_picker.get_item_id(index), true))
	labelled(step_column, "Kind of step", kind_picker)
	thing_label = Label.new()
	step_column.add_child(thing_label)
	thing_picker = OptionButton.new()
	thing_picker.item_selected.connect(_on_thing_picked)
	step_column.add_child(thing_picker)
	amount_label = Label.new()
	step_column.add_child(amount_label)
	amount_box = SpinBox.new()
	step_column.add_child(amount_box)
	text_label = Label.new()
	step_column.add_child(text_label)
	text_edit = LineEdit.new()
	text_edit.text_submitted.connect(func(_text): _on_add_pressed())
	step_column.add_child(text_edit)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.7)
	step_column.add_child(hint)
	var add_buttons := HBoxContainer.new()
	step_column.add_child(add_buttons)
	button(add_buttons, "Add step", _on_add_pressed)
	button(add_buttons, "Change picked step", _on_change_pressed)
	var how := Label.new()
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.modulate = Color(1, 1, 1, 0.5)
	how.text = "Add puts the step after the one picked in the list (or at the end). Pick a step to see it here and change it."
	step_column.add_child(how)

	# The file
	var file_column := column(columns, "The file", 1.2)
	preview = TextEdit.new()
	preview.editable = false
	preview.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_column.add_child(preview)
	var save_buttons := HBoxContainer.new()
	file_column.add_child(save_buttons)
	button(save_buttons, "Save", save.bind(false))
	button(save_buttons, "Save and play", save.bind(true))
	button(save_buttons, "Back to the game", back_to_game)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 90
	file_column.add_child(status)

	confirm = ConfirmationDialog.new()
	confirm.confirmed.connect(func(): on_confirm.call())
	add_child(confirm)


# A column with a heading, sharing the width by `ratio`.
func column(parent: Control, title: String, ratio: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = ratio
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 32)
	box.add_child(heading)
	return box


# Adds a label and then `control` under it; returns the control.
func labelled(parent: Control, text: String, control: Control) -> Control:
	var label := Label.new()
	label.text = text
	label.modulate = Color(1, 1, 1, 0.8)
	parent.add_child(label)
	parent.add_child(control)
	return control


func button(parent: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.pressed.connect(action)
	parent.add_child(made)
	return made

extends Node
## The game's audio system. Register it as an autoload named "Audio" (steps
## below) and every script can then call it, for example:
##
##     Audio.play_sfx_3d("cannon_fire", ball.global_position)
##     Audio.play_music("pirate_theme")
##
## You never edit this script to add a sound. You drop a file in a folder.
##
## ─── HOW TO ADD OR CHANGE SOUNDS ────────────────────────────────────────────
## Put audio files in these folders (make them in the FileSystem dock):
##
##     res://audio/music/      background music     (e.g. pirate_theme.ogg)
##     res://audio/ambience/   looping background   (e.g. waves.ogg)
##     res://audio/sfx/        one-shot effects     (e.g. cannon_fire.wav)
##
## A sound's NAME is its file name without the extension. Supported: .ogg,
## .mp3, .wav. For music and ambience use .ogg or .mp3: they loop by
## themselves. Use .wav for short effects.
##
## Several versions of one effect: name them cannon_fire.wav, cannon_fire_1.wav,
## cannon_fire_2.wav ... up to _9. Each shot then picks one at random.
##
## A missing file never crashes the game: you only get a yellow warning in the
## Output panel the first time it is asked for. So you can add the calls first
## and the sound files later.
##
## ─── SETUP (once) ───────────────────────────────────────────────────────────
## Project > Project Settings > Globals (Autoload) tab:
##   Path: res://audio_manager.gd    Node Name: Audio    then press Add.
##
## ─── THINGS YOU CAN CHANGE BELOW ────────────────────────────────────────────

## Music that starts when the game launches (a file name in audio/music/).
## Leave "" for none.
const DEFAULT_MUSIC := "pirate_indenture"
## Ambient loops that start when the game launches (file names in audio/ambience/).
## You can have several at once, e.g. ["waves", "gulls"].
const DEFAULT_AMBIENCE := ["waves"]
## Start the music and ambience automatically on launch.
const AUTO_START := true

## Starting volumes from 0.0 (silent) to 1.0 (full).
const START_VOLUMES := {
	"Master": 1.0,
	"Music": 0.6,
	"Ambience": 0.6,
	"SFX": 1.0,
}

## Seconds music and ambience take to fade in, out, or cross-fade.
const FADE_TIME := 1.5
## Most sound effects allowed at once. More than this are skipped.
const MAX_SFX := 24
## How a 3D sound fades with distance from the camera. Bigger = carries
## further. (Cannons on the far side of the sea should be quieter.)
const SFX_3D_UNIT_SIZE := 12.0
## Each effect's pitch is nudged up or down by up to this much, so repeats
## don't sound identical. 0.06 = 6%.
const DEFAULT_PITCH_VARIATION := 0.06

# ─────────────────────────────────────────────────────────────────────────────

const BUS_MASTER := "Master"
const BUS_MUSIC := "Music"
const BUS_AMBIENCE := "Ambience"
const BUS_SFX := "SFX"
const EXTENSIONS := ["ogg", "mp3", "wav"]
const SILENT_DB := -60.0

var current_music := ""
var music_players: Array[AudioStreamPlayer] = []
var active_music := 0  # which of the two music players is the current one
var ambience_players := {}  # name -> AudioStreamPlayer
var fades := {}  # player -> the Tween fading it
var stream_cache := {}  # "folder/name" -> AudioStream (or null if the file is missing)
var variant_cache := {}  # sfx name -> list of streams
var sfx_playing := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep playing if the game is ever paused
	make_buses()
	for bus_name in START_VOLUMES:
		set_volume(bus_name, START_VOLUMES[bus_name])
	for i in 2:  # two music players so one track can fade out while the next fades in
		var player := AudioStreamPlayer.new()
		player.bus = BUS_MUSIC
		add_child(player)
		music_players.append(player)
	if AUTO_START:
		if DEFAULT_MUSIC != "":
			play_music(DEFAULT_MUSIC)
		for ambience_name in DEFAULT_AMBIENCE:
			play_ambience(ambience_name)


# ── Volume ───────────────────────────────────────────────────────────────────

## Sets a channel's volume from 0.0 (silent) to 1.0 (full). `bus_name` is
## "Master", "Music", "Ambience" or "SFX". Handy for a future volume menu.
func set_volume(bus_name: String, amount: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	amount = clampf(amount, 0.0, 1.0)
	AudioServer.set_bus_mute(index, amount <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.0001)))


## The channel's current volume, 0.0 to 1.0.
func get_volume(bus_name: String) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


# ── Music ────────────────────────────────────────────────────────────────────

## Plays a track from audio/music/, cross-fading from whatever is playing.
## Asking for the track that is already playing does nothing.
func play_music(track: String, fade: float = FADE_TIME) -> void:
	var player := music_players[active_music]
	if track == current_music and player.playing:
		return
	var stream := load_stream("music", track)
	if stream == null:
		return  # file missing: keep whatever is playing now
	set_loop(stream, true)
	current_music = track
	fade_to(player, SILENT_DB, fade, true)  # old track out
	active_music = 1 - active_music
	var next := music_players[active_music]
	next.stream = stream
	next.volume_db = SILENT_DB
	next.play()
	fade_to(next, 0.0, fade)  # new track in


## Fades the music out and stops it.
func stop_music(fade: float = FADE_TIME) -> void:
	current_music = ""
	for player in music_players:
		if player.playing:
			fade_to(player, SILENT_DB, fade, true)


# ── Ambience (looping background sounds, any number at once) ─────────────────

## Starts a looping ambient sound from audio/ambience/. `volume_db` is for
## balancing layers against each other: 0 = normal, -10 = quieter.
func play_ambience(ambience_name: String, volume_db: float = 0.0, fade: float = FADE_TIME) -> void:
	if ambience_players.has(ambience_name) and ambience_players[ambience_name].playing \
			and not ambience_players[ambience_name].get_meta("stopping", false):
		return  # already playing (one that is fading out doesn't count)
	var stream := load_stream("ambience", ambience_name)
	if stream == null:
		return
	set_loop(stream, true)
	var player: AudioStreamPlayer = ambience_players.get(ambience_name)
	if player == null:
		player = AudioStreamPlayer.new()
		player.bus = BUS_AMBIENCE
		add_child(player)
		ambience_players[ambience_name] = player
	player.stream = stream
	player.set_meta("stopping", false)
	if not player.playing:
		player.volume_db = SILENT_DB
		player.play()
	fade_to(player, volume_db, fade)


## Fades out one ambient sound, or all of them if no name is given.
func stop_ambience(ambience_name: String = "", fade: float = FADE_TIME) -> void:
	for key in ambience_players:
		if ambience_name == "" or key == ambience_name:
			ambience_players[key].set_meta("stopping", true)
			fade_to(ambience_players[key], SILENT_DB, fade, true)


# ── Sound effects ────────────────────────────────────────────────────────────

## Plays an effect from audio/sfx/ that isn't tied to a place (menu clicks,
## "ship sunk" stingers...).
func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch_variation: float = DEFAULT_PITCH_VARIATION) -> void:
	var stream := pick_sfx(sfx_name)
	if stream == null or sfx_playing >= MAX_SFX:
		return
	var player := AudioStreamPlayer.new()
	player.bus = BUS_SFX
	start_sfx(player, stream, volume_db, pitch_variation)


## Plays an effect from audio/sfx/ at a spot in the world. It gets louder as
## the camera nears and pans left/right with where it is on screen. Use this
## for cannons, hits and splashes.
func play_sfx_3d(sfx_name: String, position: Vector3, volume_db: float = 0.0, pitch_variation: float = DEFAULT_PITCH_VARIATION) -> void:
	var stream := pick_sfx(sfx_name)
	if stream == null or sfx_playing >= MAX_SFX:
		return
	var player := AudioStreamPlayer3D.new()
	player.bus = BUS_SFX
	player.unit_size = SFX_3D_UNIT_SIZE
	add_child(player)
	player.global_position = position
	start_sfx(player, stream, volume_db, pitch_variation)


func start_sfx(player: Node, stream: AudioStream, volume_db: float, pitch_variation: float) -> void:
	if player.get_parent() == null:
		add_child(player)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	sfx_playing += 1
	player.finished.connect(func():
		sfx_playing -= 1
		player.queue_free())
	player.play()


# One of the files for this effect, picked at random: cannon_fire,
# cannon_fire_1 ... cannon_fire_9.
func pick_sfx(sfx_name: String) -> AudioStream:
	if not variant_cache.has(sfx_name):
		var found: Array[AudioStream] = []
		for candidate in [sfx_name] + range(1, 10).map(func(n): return "%s_%d" % [sfx_name, n]):
			var stream := load_stream("sfx", candidate, false)
			if stream:
				found.append(stream)
		if found.is_empty():
			push_warning("Audio: no sound file for '%s' in res://audio/sfx/ (yet)." % sfx_name)
		variant_cache[sfx_name] = found
	var options: Array = variant_cache[sfx_name]
	return null if options.is_empty() else options.pick_random()


# ── Internals ────────────────────────────────────────────────────────────────

# Makes the Music, Ambience and SFX channels (under Master) if they don't exist.
func make_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_AMBIENCE, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, BUS_MASTER)


# Finds audio/<folder>/<name>.ogg, .mp3 or .wav. Returns null if there is none.
func load_stream(folder: String, stream_name: String, warn := true) -> AudioStream:
	var key := folder + "/" + stream_name
	if stream_cache.has(key):
		return stream_cache[key]
	var stream: AudioStream = null
	for ext in EXTENSIONS:
		var path := "res://audio/%s/%s.%s" % [folder, stream_name, ext]
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			break
	if stream == null and warn:
		push_warning("Audio: no file named '%s' in res://audio/%s/ (yet)." % [stream_name, folder])
	stream_cache[key] = stream
	return stream


# Makes a sound loop. (.ogg and .mp3 have a loop switch; for a .wav it loops
# the whole file.)
func set_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = loop
	elif stream is AudioStreamWAV:
		if loop and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			var bytes := 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
			if stream.stereo:
				bytes *= 2
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = stream.data.size() / bytes


# Smoothly changes a player's volume. If `stop_after`, stops it at the end.
func fade_to(player: AudioStreamPlayer, to_db: float, time: float, stop_after := false) -> void:
	if fades.has(player) and fades[player].is_valid():
		fades[player].kill()
	var tween := create_tween()
	fades[player] = tween
	tween.tween_property(player, "volume_db", to_db, maxf(time, 0.01))
	if stop_after:
		tween.tween_callback(player.stop)

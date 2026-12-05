# audio_manager.gd  (autoload name: AudioManager)
# ---------------------------------------------------------------------------
# One place to play sounds, so the game can call sounds by NAME long before
# the real sound files exist:
#
#     AudioManager.play_sfx("seatbelt_ding")    # a one-off sound
#     AudioManager.play_loop("engine_hum")      # keeps repeating...
#     AudioManager.stop_loop("engine_hum")      # ...until stopped
#
# Where sounds come from: assets/audio/sfx/<name>.ogg (or .wav / .mp3).
# If the file isn't there yet, nothing plays and the Output panel prints
# "[sound placeholder] seatbelt_ding", so you can still see the hook firing.
# To add a real sound later: drop a file with that exact name into
# assets/audio/sfx/. No code changes needed.
#
# Sound names used so far (Chapter 0):
#   engine_hum, touchdown, seatbelt_ding, stand_up, bin_open, ui_tap
# ---------------------------------------------------------------------------
extends Node

const SFX_FOLDER := "res://assets/audio/sfx/"
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const PLAYER_COUNT := 6   # how many one-off sounds can overlap

var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _loops := {}   # name -> AudioStreamPlayer that's looping it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # sounds keep going when paused
	for i in PLAYER_COUNT:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


# Play a short sound once.
func play_sfx(sound_name: String) -> void:
	var stream := _find_stream(sound_name)
	if stream == null:
		return
	# Take turns using the players, so overlapping sounds don't cut each other.
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % PLAYER_COUNT
	player.stream = stream
	player.volume_db = _sfx_volume_db()
	player.play()


# Start a sound that repeats until stop_loop() is called.
func play_loop(sound_name: String) -> void:
	if _loops.has(sound_name):
		return   # already playing
	var stream := _find_stream(sound_name)
	if stream == null:
		return
	if "loop" in stream:
		stream.loop = true   # Ogg and MP3 files can be told to repeat
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = _sfx_volume_db()
	add_child(player)
	player.play()
	_loops[sound_name] = player


func stop_loop(sound_name: String) -> void:
	if not _loops.has(sound_name):
		return
	var player: AudioStreamPlayer = _loops[sound_name]
	_loops.erase(sound_name)
	# Fade out gently instead of cutting off.
	var tween := create_tween()
	tween.tween_property(player, "volume_db", -40.0, 0.6)
	tween.tween_callback(player.queue_free)


# Look for assets/audio/sfx/<name>.ogg, .wav or .mp3.
func _find_stream(sound_name: String) -> AudioStream:
	for extension in EXTENSIONS:
		var path := "%s%s.%s" % [SFX_FOLDER, sound_name, extension]
		if ResourceLoader.exists(path):
			return load(path)
	print("[sound placeholder] ", sound_name)
	return null


# The player's sound volume setting (0..1) converted to decibels.
func _sfx_volume_db() -> float:
	var volume: float = GameState.data.get("sfx_volume", 0.8)
	return linear_to_db(maxf(volume, 0.001))


extends Node

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
const MAX_SFX_PLAYERS := 8

# Preloaded sound effects - we'll generate them procedurally
var sfx_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Music player
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.volume_db = -10.0
	add_child(music_player)

	# SFX player pool
	for i in range(MAX_SFX_PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		sfx_players.append(player)

	_setup_audio_buses()

func _setup_audio_buses() -> void:
	# Create buses if they don't exist
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
	_apply_volume_settings()

func _apply_volume_settings() -> void:
	var master_vol: float = GameManager.settings.get("master_volume", 0.8)
	var music_vol: float = GameManager.settings.get("music_volume", 0.6)
	var sfx_vol: float = GameManager.settings.get("sfx_volume", 0.8)

	AudioServer.set_bus_volume_db(0, linear_to_db(master_vol))
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(music_vol))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(sfx_vol))

func update_volumes() -> void:
	_apply_volume_settings()

func play_sfx(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _get_or_create_sfx(sound_name)
	if not stream:
		return
	# Find available player
	for player in sfx_players:
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return
	# If all busy, use first one
	sfx_players[0].stream = stream
	sfx_players[0].volume_db = volume_db
	sfx_players[0].pitch_scale = pitch
	sfx_players[0].play()

func play_music(music_name: String) -> void:
	# For now we won't have actual music files, just a placeholder
	pass

func stop_music() -> void:
	music_player.stop()

func _get_or_create_sfx(sound_name: String) -> AudioStream:
	if sfx_cache.has(sound_name):
		return sfx_cache[sound_name]

	# Generate procedural sounds
	var stream: AudioStream = _generate_sound(sound_name)
	if stream:
		sfx_cache[sound_name] = stream
	return stream

func _generate_sound(sound_name: String) -> AudioStream:
	# We create simple procedural audio using AudioStreamWAV
	# These are short synthesized sounds
	match sound_name:
		"jump":
			return _create_tone(440.0, 0.1, 0.3, true)
		"gravity_switch":
			return _create_sweep(200.0, 800.0, 0.2, 0.4)
		"collect_orb":
			return _create_tone(880.0, 0.08, 0.3, true)
		"collect_star":
			return _create_sweep(400.0, 1200.0, 0.3, 0.4)
		"death":
			return _create_sweep(600.0, 100.0, 0.4, 0.5)
		"level_complete":
			return _create_sweep(300.0, 900.0, 0.5, 0.5)
		"button_hover":
			return _create_tone(600.0, 0.05, 0.15)
		"button_click":
			return _create_tone(800.0, 0.08, 0.25)
		"splash":
			return _create_noise(0.15, 0.3)
		"bounce":
			return _create_tone(330.0, 0.06, 0.25, true)
		"golden_ticket":
			return _create_sweep(300.0, 1500.0, 0.8, 0.6)
		"pause":
			return _create_tone(500.0, 0.1, 0.2)
		"countdown":
			return _create_tone(660.0, 0.1, 0.3)
		_:
			return _create_tone(440.0, 0.1, 0.2)

func _create_tone(freq: float, duration: float, volume: float = 0.5, vibrato: bool = false) -> AudioStreamWAV:
	var sample_rate := 22050
	var samples := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(samples * 2)  # 16-bit

	for i in range(samples):
		var t := float(i) / float(sample_rate)
		var envelope := 1.0 - (float(i) / float(samples))
		envelope = envelope * envelope
		var f := freq
		if vibrato:
			f += sin(t * 30.0) * 20.0
		var sample_val := sin(t * f * TAU) * envelope * volume
		var s := int(clamp(sample_val * 32767.0, -32768.0, 32767.0))
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream

func _create_sweep(freq_start: float, freq_end: float, duration: float, volume: float = 0.5) -> AudioStreamWAV:
	var sample_rate := 22050
	var samples := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var t := float(i) / float(sample_rate)
		var progress := float(i) / float(samples)
		var envelope := 1.0 - progress
		var freq := lerp(freq_start, freq_end, progress)
		var sample_val := sin(t * freq * TAU) * envelope * volume
		var s := int(clamp(sample_val * 32767.0, -32768.0, 32767.0))
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream

func _create_noise(duration: float, volume: float = 0.3) -> AudioStreamWAV:
	var sample_rate := 22050
	var samples := int(duration * sample_rate)
	var data := PackedByteArray()
	data.resize(samples * 2)

	for i in range(samples):
		var envelope := 1.0 - (float(i) / float(samples))
		var sample_val := (randf() * 2.0 - 1.0) * envelope * volume
		var s := int(clamp(sample_val * 32767.0, -32768.0, 32767.0))
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream

extends Node
## Toca efeitos e música. Autoload "Audio".

const MASTER_BUS := 0
const VOLUME_STEP := 0.1
const MUSIC_BUS := &"Music"
const SFX_BUS := &"Sfx"
const MUSIC_VOLUME := 0.1
# Quantas cópias do mesmo efeito podem soar juntas (moedas em sequência não se cortam).
const SFX_VOICES := 6

const MUSIC: Dictionary[StringName, AudioStream] = {
	&"flags": preload("res://assets/music/flags.ogg"),
	&"warped": preload("res://assets/music/warped.ogg"),
}
const SFX: Dictionary[StringName, AudioStream] = {
	&"box": preload("res://assets/sounds/box.wav"),
	&"hit": preload("res://assets/sounds/box.wav"),
	&"coin": preload("res://assets/sounds/coin.wav"),
	&"damage": preload("res://assets/sounds/damage.wav"),
	&"jump": preload("res://assets/sounds/jump.wav"),
	&"slash": preload("res://assets/sounds/slash.wav"),
	&"splash": preload("res://assets/sounds/water.wav"),
}
# Volumes lineares do original.
const SFX_VOLUME: Dictionary[StringName, float] = {
	&"box": 0.7,
	&"hit": 0.4,
	&"coin": 1.0,
	&"damage": 1.0,
	&"jump": 1.0,
	&"slash": 0.2,
	&"splash": 0.5,
}

var _music_player: AudioStreamPlayer
var _sfx_players: Dictionary[StringName, AudioStreamPlayer] = {}
var _warned: Dictionary[StringName, bool] = {}


func _ready() -> void:
	_create_buses()
	_music_player = _create_player(MUSIC_BUS, MUSIC_VOLUME)
	for sfx: StringName in SFX:
		var player := _create_player(SFX_BUS, SFX_VOLUME[sfx])
		player.stream = SFX[sfx]
		player.max_polyphony = SFX_VOICES
		_sfx_players[sfx] = player
	# Na web a música é decodificada inteira antes de tocar, o que trava a tela:
	# a da campanha já fica pronta durante o carregamento.
	if OS.has_feature("web"):
		AudioServer.register_stream_as_sample(MUSIC[&"flags"])


# As teclas de volume que o Flixel já traz prontas.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed:
		return
	match key.keycode:
		KEY_0, KEY_KP_0:
			if not key.echo:
				AudioServer.set_bus_mute(MASTER_BUS, not AudioServer.is_bus_mute(MASTER_BUS))
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			_change_volume(VOLUME_STEP)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_change_volume(-VOLUME_STEP)


func play_sfx(sfx: StringName) -> void:
	if not _sfx_players.has(sfx):
		_warn_unknown(sfx)
		return
	_sfx_players[sfx].play()


## Toca a música em loop. Se ela já estiver tocando, segue de onde está.
func play_music(music: StringName) -> void:
	if not MUSIC.has(music):
		_warn_unknown(music)
		return
	if _music_player.playing and _music_player.stream == MUSIC[music]:
		return
	_music_player.stream = MUSIC[music]
	_music_player.play()


func stop_music() -> void:
	_music_player.stop()


func _change_volume(step: float) -> void:
	var volume := AudioServer.get_bus_volume_linear(MASTER_BUS) + step
	AudioServer.set_bus_volume_linear(MASTER_BUS, clampf(volume, 0.0, 1.0))
	AudioServer.set_bus_mute(MASTER_BUS, false)


func _create_buses() -> void:
	for bus: StringName in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus) == -1:
			# Na web, AudioServer.add_bus() em tempo de execução põe o bus na frente do Master.
			AudioServer.bus_count += 1
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)


func _create_player(bus: StringName, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = linear_to_db(volume)
	add_child(player)
	return player


func _warn_unknown(sound: StringName) -> void:
	if not _warned.has(sound):
		_warned[sound] = true
		push_warning("Som desconhecido: %s" % sound)

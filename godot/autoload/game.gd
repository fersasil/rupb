extends Node
## Estado da partida e troca de telas. Autoload "Game".

signal coins_changed(coins: int)
signal health_changed(health: int)
signal sword_changed(has_sword: bool)

const MAIN_MENU := "res://ui/main_menu.tscn"
const INSTRUCTIONS := "res://ui/instructions.tscn"
const CREDITS := "res://ui/credits.tscn"
const LEVELS: Array[String] = [
	"res://levels/tutorial.tscn",
	"res://levels/dungeon.tscn",
]
const MAX_HEALTH := 3

var level_index := 0
var coins := 0:
	set(value):
		coins = value
		coins_changed.emit(coins)
var health := MAX_HEALTH:
	set(value):
		health = clampi(value, 0, MAX_HEALTH)
		health_changed.emit(health)
var has_sword := false:
	set(value):
		has_sword = value
		sword_changed.emit(has_sword)

# Situação do jogador ao entrar na fase, para "PLAY AGAIN" recomeçar do mesmo ponto.
var _coins_at_level_start := 0
var _sword_at_level_start := false


# Como no Flixel, tudo pausa enquanto a janela está sem foco, inclusive o som.
# No navegador só chega o aviso da janela; no celular, o do aplicativo.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT:
			get_tree().paused = true
		NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN:
			get_tree().paused = false


# F11 alterna a tela cheia em qualquer tela.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.keycode != KEY_F11 or not key.pressed or key.echo:
		return
	var window := get_window()
	var is_fullscreen := window.mode == Window.MODE_FULLSCREEN
	window.mode = Window.MODE_WINDOWED if is_fullscreen else Window.MODE_FULLSCREEN


func start_new_game() -> void:
	coins = 0
	has_sword = false
	_enter_level(0)


## Recomeça a fase atual com as moedas e a espada que o jogador tinha ao entrar nela.
func restart_level() -> void:
	coins = _coins_at_level_start
	has_sword = _sword_at_level_start
	health = MAX_HEALTH
	change_screen(get_tree().current_scene.scene_file_path)


func has_next_level() -> bool:
	return level_index + 1 < LEVELS.size()


func next_level() -> void:
	_enter_level(level_index + 1)


func go_to_menu() -> void:
	change_screen(MAIN_MENU)


func change_screen(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)


func _enter_level(index: int) -> void:
	level_index = index
	_coins_at_level_start = coins
	_sword_at_level_start = has_sword
	health = MAX_HEALTH
	change_screen(LEVELS[index])

class_name Level
extends Node2D
## Raiz das fases. As cenas só têm dados (tiles e entidades); o que é comum a todas entra aqui.

const EndPanelScript := preload("res://ui/end_panel.gd")
const HUD_SCENE := preload("res://ui/hud.tscn")
const END_PANEL_SCENE := preload("res://ui/end_panel.tscn")
const TOUCH_CONTROLS_SCENE := preload("res://ui/touch_controls.tscn")

## Tamanho da fase em pixels do mundo. É o limite da câmera.
@export var size := Vector2i(320, 304)
@export var music: StringName = &"flags"
@export var start_with_sword := false

var _player: Player
var _camera: GameCamera
var _end_panel: EndPanelScript
var _finished := false


func _ready() -> void:
	# Rodando a cena direto do editor (F6), o Game ainda não sabe em que fase está.
	var index := Game.LEVELS.find(scene_file_path)
	if index != -1:
		Game.level_index = index
	Game.health = Game.MAX_HEALTH

	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		push_error("Fase sem Player: %s" % scene_file_path)
		return
	_player.died.connect(_on_player_died)
	if start_with_sword:
		_player.give_sword()

	# Nem toda fase tem saída (a caverna não tem).
	var exit := get_tree().get_first_node_in_group(&"exit")
	if exit != null:
		exit.connect(&"reached", _on_exit_reached)

	_camera = GameCamera.new()
	_camera.name = "GameCamera"
	_camera.target = _player
	_camera.level_size = size
	add_child(_camera)
	_player.hurt.connect(_camera.shake)

	add_child(TOUCH_CONTROLS_SCENE.instantiate())
	add_child(HUD_SCENE.instantiate())
	_end_panel = END_PANEL_SCENE.instantiate()
	add_child(_end_panel)

	Audio.play_music(music)


func _unhandled_input(event: InputEvent) -> void:
	if _is_quit_button(event):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


func _is_quit_button(event: InputEvent) -> bool:
	# No controle vale só o Start: o B também é "ui_cancel" e é fácil de apertar sem querer.
	var button := event as InputEventJoypadButton
	if button != null:
		return button.pressed and button.button_index == JOY_BUTTON_START
	return event.is_action_pressed(&"ui_cancel")


func _on_player_died() -> void:
	if _finished:
		return
	_finished = true
	_camera.flash()
	Audio.stop_music()
	_end_panel.show_dead()


func _on_exit_reached() -> void:
	if _finished:
		return
	_finished = true
	_player.disappear()
	Audio.stop_music()
	_end_panel.show_win()

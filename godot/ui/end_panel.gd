extends CanvasLayer
## Painel de fim de fase: "YOU'RE DEAD" ou "YOU WON", com duas opções.

const SELECTED_SCALE := Vector2(1.3, 1.3)

var _play_action: Callable
var _chosen := false

@onready var _title: Label = $Panel/Title
@onready var _coins: Label = $Panel/Coins
@onready var _play_button: Button = $Panel/PlayButton
@onready var _menu_button: Button = $Panel/MenuButton
# Enquanto corre, o painel ignora os controles: o pulo ou o golpe do último
# instante não pode apertar um botão sem querer.
@onready var _input_delay: Timer = $InputDelay


func _ready() -> void:
	_play_button.pressed.connect(func() -> void: _choose(_play_action))
	_menu_button.pressed.connect(func() -> void: _choose(Game.go_to_menu))
	for button: Button in [_play_button, _menu_button]:
		button.focus_entered.connect(button.set_scale.bind(SELECTED_SCALE))
		button.focus_exited.connect(button.set_scale.bind(Vector2.ONE))


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# A repetição de uma tecla segurada desde a fase (correr até a saída, por exemplo)
	# também não conta. O soltar passa: ainda interessa aos controles de toque.
	if event.is_echo() or (event.is_pressed() and not _input_delay.is_stopped()):
		get_viewport().set_input_as_handled()
		return
	# Enter, espaço, mouse e analógico ficam por conta do foco do Godot.
	if event is InputEventJoypadMotion:
		return
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_right"):
		# Com duas opções, dar a volta para qualquer lado é trocar de botão.
		var other := _play_button if _menu_button.has_focus() else _menu_button
		other.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"move_up"):
		# Herança do fliperama: para cima também confirma.
		var selected := _menu_button if _menu_button.has_focus() else _play_button
		selected.pressed.emit()
		get_viewport().set_input_as_handled()


func show_dead() -> void:
	_open("YOU'RE DEAD", "PLAY AGAIN", Game.restart_level, "I GIVE UP!")


func show_win() -> void:
	if Game.has_next_level():
		_open("YOU WON", "NEXT LEVEL", Game.next_level, "MAIN MENU")
	else:
		_open("YOU WON", "PLAY AGAIN", Game.start_new_game, "MAIN MENU")


func _open(title: String, play_text: String, play_action: Callable, menu_text: String) -> void:
	if visible:
		return
	_title.text = title
	_coins.text = "COINS: %d" % Game.coins
	_play_button.text = play_text
	_play_action = play_action
	_menu_button.text = menu_text
	_input_delay.start()
	show()
	_play_button.grab_focus()


## A troca de tela só acontece no fim do quadro; até lá outro botão não vale mais.
func _choose(action: Callable) -> void:
	if _chosen:
		return
	_chosen = true
	action.call()

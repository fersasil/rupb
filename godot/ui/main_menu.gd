extends Control
## Menu principal: a seleção é o foco da interface, mostrada pelo tamanho do botão.

const BUTTON_SIZE := Vector2(100, 24)
const NORMAL_SCALE := 1.5
const SELECTED_SCALE := 1.7

const HERO_IDLE: Array[int] = [0, 1, 2, 3, 4, 5, 6]
const SKELETON_WALK: Array[int] = [0, 1, 2]
const HERO_FPS := 8.0
const SKELETON_FPS := 5.0

var _buttons: Array[Button] = []
var _time := 0.0

@onready var _hero: AtlasTexture = ($Hero as TextureRect).texture
@onready var _skeleton: AtlasTexture = ($Skeleton as TextureRect).texture
@onready var _exit_slot: Control = %ExitSlot


func _ready() -> void:
	Audio.stop_music()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_add_button(%Play as Button, Game.start_new_game)
	_add_button(%Instructions as Button, Game.change_screen.bind(Game.INSTRUCTIONS))
	_add_button(%Credits as Button, Game.change_screen.bind(Game.CREDITS))
	# No navegador e no celular não existe "sair".
	_exit_slot.visible = not (OS.has_feature("web") or OS.has_feature("mobile"))
	if _exit_slot.visible:
		_add_button(%Exit as Button, get_tree().quit)

	# A lista dá a volta: do último para o primeiro e vice-versa.
	_buttons[0].focus_neighbor_top = _buttons[0].get_path_to(_buttons[-1])
	_buttons[-1].focus_neighbor_bottom = _buttons[-1].get_path_to(_buttons[0])
	_buttons[0].grab_focus()


func _process(delta: float) -> void:
	_time += delta
	_show_frame(_hero, HERO_IDLE, HERO_FPS)
	_show_frame(_skeleton, SKELETON_WALK, SKELETON_FPS)


# Setas e controle já navegam pelo foco; W/S entram aqui. Não usa move_up porque o
# botão A do controle pula no jogo e aqui precisa confirmar.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.physical_keycode == KEY_W:
		_move_selection(-1)
	elif key.physical_keycode == KEY_S:
		_move_selection(1)


func _add_button(button: Button, action: Callable) -> void:
	_buttons.append(button)
	_resize(button, NORMAL_SCALE)
	button.pressed.connect(action)
	button.gui_input.connect(_on_button_input.bind(button))
	button.focus_entered.connect(_resize.bind(button, SELECTED_SCALE))
	button.focus_exited.connect(_resize.bind(button, NORMAL_SCALE))


# Só seleciona se o mouse se mexeu: parado sobre "Exit" ao abrir o menu, ele não rouba a seleção.
func _on_button_input(event: InputEvent, button: Button) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.relative != Vector2.ZERO and not button.has_focus():
		button.grab_focus()


func _move_selection(step: int) -> void:
	var current := _buttons.find(get_viewport().gui_get_focus_owner() as Button)
	_buttons[posmod(current + step, _buttons.size())].grab_focus()
	get_viewport().set_input_as_handled()


# Muda o tamanho, e não "scale", para o texto continuar nítido (no original só a moldura crescia).
func _resize(button: Button, factor: float) -> void:
	button.custom_minimum_size = (BUTTON_SIZE * factor).round()


func _show_frame(texture: AtlasTexture, frames: Array[int], fps: float) -> void:
	var frame := frames[int(_time * fps) % frames.size()]
	texture.region.position.x = frame * texture.region.size.x

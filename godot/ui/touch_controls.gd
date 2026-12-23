extends CanvasLayer
## Controles da versão mobile original: arrastar o dedo é um joystick virtual, toque rápido ataca.
## Só aciona ações de input: o jogador não sabe que existe tela de toque.

const DEAD_ZONE := 28.0
const STICK_RADIUS := 56.0
## Distância máxima entre a origem e o dedo; além dela a origem vai junto.
const LEASH := 70.0
## 0,2 s. Contado em ticks para um engasgo de quadro não engolir o ataque.
const TAP_TICKS := 12
## Graus para cada lado da vertical em que o dedo só sobe. No original dava para subir a escada
## reto com o dedo parado; sem esta folga o jogador sempre escaparia dela para um dos lados.
const VERTICAL_SLACK := 15.0
const NO_FINGER := -1

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const ATTACK := &"attack"

const EMULATION_SETTING := "input_devices/pointing/emulate_mouse_from_touch"

## Liga os controles mesmo sem tela de toque (para testes).
@export var force_enabled := false

var _active := false
var _fingers: Dictionary[int, Finger] = {}
var _stick_finger := NO_FINGER
var _attack_tick := 0
# Ações apertadas por este nó: só estas podem ser soltas por ele.
var _held: Dictionary[StringName, bool] = {}

@onready var _base: Sprite2D = $Base
@onready var _knob: Sprite2D = $Knob


func _ready() -> void:
	_base.texture = _make_disc(8, 7.0, Color(1.0, 1.0, 1.0, 0.25))
	_knob.texture = _make_disc(3, 0.0, Color(1.0, 1.0, 1.0, 0.35))
	_update_stick()
	var enabled := force_enabled or DisplayServer.is_touchscreen_available()
	set_physics_process(enabled)
	set_process_input(enabled)
	set_process_unhandled_input(enabled)


func _exit_tree() -> void:
	_set_active(false)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_release_all()
		NOTIFICATION_PAUSED:
			_set_active(false)


# Só o encostar do dedo espera a UI: botões em camadas acima têm prioridade.
func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if _active and touch != null and touch.pressed:
		_fingers[touch.index] = Finger.new(touch.position)


# Depois disso o dedo é nosso até levantar, mesmo passando por cima da UI.
func _input(event: InputEvent) -> void:
	var drag := event as InputEventScreenDrag
	if drag != null and _fingers.has(drag.index):
		_drag_finger(drag.index, drag.position)
	var touch := event as InputEventScreenTouch
	if touch != null and not touch.pressed and _fingers.has(touch.index):
		_lift_finger(touch.index, touch.canceled)


# Roda antes do jogador (process_physics_priority na cena).
func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	_set_active(player != null and player.alive)
	if Engine.get_physics_frames() > _attack_tick:
		_set_action(ATTACK, false)
	_steer()


func _drag_finger(index: int, position: Vector2) -> void:
	var finger := _fingers[index]
	finger.position = position
	if finger.offset().length() > DEAD_ZONE:
		finger.dragged = true
		if _stick_finger == NO_FINGER:
			_stick_finger = index
	if index == _stick_finger:
		finger.origin = position - finger.offset().limit_length(LEASH)
		_update_stick()


func _lift_finger(index: int, canceled: bool) -> void:
	var finger := _fingers[index]
	_fingers.erase(index)
	if index == _stick_finger:
		_stick_finger = NO_FINGER
		_steer()
		_update_stick()
	elif not canceled and not finger.dragged and Engine.get_physics_frames() - finger.tick <= TAP_TICKS:
		_attack()


# O input chega entre ticks: o ataque fica apertado durante o próximo tick inteiro.
func _attack() -> void:
	_set_action(ATTACK, false)
	_set_action(ATTACK, true)
	_attack_tick = Engine.get_physics_frames() + 1


func _steer() -> void:
	var offset := Vector2.ZERO
	if _stick_finger != NO_FINGER:
		offset = _fingers[_stick_finger].offset()
	var steering := offset.length() > DEAD_ZONE
	# Graus acima da horizontal. As faixas se sobrepõem: diagonal é pular andando.
	var angle := rad_to_deg(atan2(-offset.y, offset.x))
	_set_action(MOVE_UP, steering and angle > 20.0 and angle < 150.0)
	_set_action(MOVE_RIGHT, steering and angle > -30.0 and angle < 90.0 - VERTICAL_SLACK)
	_set_action(MOVE_LEFT, steering and (angle > 90.0 + VERTICAL_SLACK or angle < -150.0))


func _set_action(action: StringName, pressed: bool) -> void:
	if not pressed:
		if _held.erase(action):
			Input.action_release(action)
	elif not Input.is_action_pressed(action):
		# Se o teclado já segura a ação, ela não é nossa para soltar depois.
		_held[action] = true
		Input.action_press(action)


func _release_all() -> void:
	_fingers.clear()
	_stick_finger = NO_FINGER
	for action: StringName in _held.keys():
		_set_action(action, false)
	_update_stick()


# O toque emulado como mouse viraria um ataque a cada dedo na tela, mas os botões da UI
# dependem dele: a emulação só fica desligada enquanto há um jogador vivo para controlar.
func _set_active(active: bool) -> void:
	if active == _active:
		return
	# Dedo ainda na tela desde o menu: sem a emulação o clique dele nunca seria solto.
	if active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	_active = active
	Input.emulate_mouse_from_touch = not active and ProjectSettings.get_setting(EMULATION_SETTING)
	if not active:
		_release_all()


func _update_stick() -> void:
	var dragging := _stick_finger != NO_FINGER
	_base.visible = dragging
	_knob.visible = dragging
	if dragging:
		var finger := _fingers[_stick_finger]
		_base.position = finger.origin.round()
		_knob.position = (finger.origin + finger.offset().limit_length(STICK_RADIUS)).round()


# Disco (ou anel) de baixa resolução, ampliado na cena para o tamanho do pixel do jogo.
static func _make_disc(radius: int, hole: float, color: Color) -> ImageTexture:
	var side := radius * 2 + 1
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var distance := Vector2(x - radius, y - radius).length()
			if distance >= hole and distance < radius + 0.5:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


class Finger:
	var origin: Vector2
	var position: Vector2
	var tick := Engine.get_physics_frames()
	var dragged := false

	func _init(at: Vector2) -> void:
		origin = at
		position = at

	func offset() -> Vector2:
		return position - origin

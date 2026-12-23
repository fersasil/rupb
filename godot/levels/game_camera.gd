class_name GameCamera
extends Camera2D
## Câmera da fase: presa ao jogador sem suavização (LOCKON do Flixel) e com zoom ajustável.
## O Level preenche target e level_size antes de colocá-la na árvore.

const DEFAULT_ZOOM := 7.0
const MIN_ZOOM := 2.0
const MAX_ZOOM := 10.0
## Quanto o zoom multiplica por segundo de tecla e por passo da roda do mouse.
const ZOOM_KEY_RATE := 2.0
const ZOOM_WHEEL_STEP := 1.1

## Centro do hitbox de 15x18 do jogador + 1/4 da altura dele, que é onde o LOCKON centraliza.
const TARGET_OFFSET := Vector2(7.5, 9.0 + 4.5)

## Entre o HUD (10) e o painel de fim de fase (20).
const FLASH_LAYER := 15
const FLASH_TIME := 1.0
const SHAKE_TIME := 0.03
## 0.001 da largura e da altura da tela original, em pixels do mundo.
const SHAKE_RANGE := Vector2(1.0, 0.5)

# Estático para o zoom escolhido continuar valendo nas próximas fases e tentativas.
static var _chosen_zoom := DEFAULT_ZOOM

var target: Node2D
var level_size := Vector2i(320, 304)

var _shake_left := 0.0


func _ready() -> void:
	process_callback = CAMERA2D_PROCESS_PHYSICS
	# Depois de todo mundo ter se mexido no tick; senão a câmera anda um quadro atrasada.
	process_physics_priority = 100
	limit_left = 0
	limit_top = 0
	limit_right = level_size.x
	limit_bottom = level_size.y
	get_viewport().size_changed.connect(_apply_zoom)
	_apply_zoom()
	_follow()


func _physics_process(delta: float) -> void:
	var zoom_input := Input.get_axis(&"zoom_out", &"zoom_in")
	if zoom_input != 0.0:
		_multiply_zoom(pow(ZOOM_KEY_RATE, zoom_input * delta))
	_follow()
	_update_shake(delta)


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed:
		return
	# factor vem 0 nas plataformas que não medem a rolagem.
	var steps := wheel.factor if wheel.factor > 0.0 else 1.0
	if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
		_multiply_zoom(pow(ZOOM_WHEEL_STEP, steps))
	elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_multiply_zoom(pow(ZOOM_WHEEL_STEP, -steps))


## Clarão branco na tela inteira que some em 1 s.
func flash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = FLASH_LAYER
	var overlay := ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	add_child(layer)

	var tween := layer.create_tween()
	tween.tween_property(overlay, ^"color:a", 0.0, FLASH_TIME)
	tween.tween_callback(layer.queue_free)


## Tremidinha de quando o jogador leva dano.
func shake() -> void:
	_shake_left = SHAKE_TIME


func _follow() -> void:
	if is_instance_valid(target):
		global_position = target.global_position + TARGET_OFFSET
		force_update_scroll()


func _update_shake(delta: float) -> void:
	if _shake_left > 0.0:
		_shake_left -= delta
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * SHAKE_RANGE
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO


func _multiply_zoom(factor: float) -> void:
	_chosen_zoom = _clamp_zoom(zoom.x * factor)
	_apply_zoom()


func _apply_zoom() -> void:
	zoom = Vector2.ONE * _clamp_zoom(_chosen_zoom)


func _clamp_zoom(value: float) -> float:
	# A área visível não pode passar do tamanho da fase, senão aparece o vazio em volta dela.
	var view := get_viewport_rect().size
	var lowest := maxf(MIN_ZOOM, maxf(view.x / level_size.x, view.y / level_size.y))
	return clampf(value, lowest, maxf(lowest, MAX_ZOOM))

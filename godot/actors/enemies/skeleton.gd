extends Enemy
## Caveira: anda em linha reta, sem gravidade, e vira ao esbarrar em qualquer coisa.
## A forma de colisão termina 0,5 px acima dos pés: rente ao chão, a margem de segurança da física
## às vezes tomava a emenda entre dois tiles por uma parede.

const FLICKER_INTERVAL := 0.04
const FLICKER_TOGGLES := 10

var _flicker: Tween


func _ready() -> void:
	direction = 1.0 if randf() < 0.5 else -1.0


func _physics_process(delta: float) -> void:
	_move(delta)
	if _hit_wall:
		_turn_around()


func _on_hurt() -> void:
	if _flicker:
		_flicker.kill()
	show()
	# Número par de trocas: termina visível.
	_flicker = create_tween().set_loops(FLICKER_TOGGLES)
	_flicker.tween_callback(_toggle_visibility).set_delay(FLICKER_INTERVAL)


func _toggle_visibility() -> void:
	visible = not visible

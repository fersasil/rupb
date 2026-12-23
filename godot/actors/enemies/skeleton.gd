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
	_walk_away_from_player()
	if _flicker:
		_flicker.kill()
	show()
	# Número par de trocas: termina visível.
	_flicker = create_tween().set_loops(FLICKER_TOGGLES)
	_flicker.tween_callback(_toggle_visibility).set_delay(FLICKER_INTERVAL)


# No original a colisão com a espada fazia a caveira dar meia-volta.
func _walk_away_from_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		direction = 1.0 if global_position.x > player.global_position.x else -1.0


func _toggle_visibility() -> void:
	visible = not visible

extends Enemy
## Orc mascarado: pula sem parar e troca de direção de tempos em tempos.

const JUMP_VELOCITY := -200.0
const TICKS_PER_DIRECTION := 125

var _ticks := 0


func _physics_process(delta: float) -> void:
	if _on_floor:
		velocity.y = JUMP_VELOCITY

	_ticks += 1
	if _ticks == TICKS_PER_DIRECTION:
		_ticks = 0
		direction = -direction

	_move(delta)
	if _hit_wall:
		_ticks = 0
		_turn_around()

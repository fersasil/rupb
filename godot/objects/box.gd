extends StaticBody2D
## Caixa de madeira: bloqueia a passagem até levar um golpe de espada.

@onready var _debris: CPUParticles2D = $Debris


func take_hit(_damage: int) -> void:
	if is_queued_for_deletion():
		return
	# Libera o caminho já neste tick, sem esperar o nó ser removido.
	collision_layer = 0
	Audio.play_sfx(&"box")
	_scatter_debris()
	queue_free()


## Os estilhaços passam para o pai da caixa, para sobreviverem a ela, e somem sozinhos.
func _scatter_debris() -> void:
	_debris.reparent(get_parent())
	_debris.finished.connect(_debris.queue_free)
	_debris.emitting = true

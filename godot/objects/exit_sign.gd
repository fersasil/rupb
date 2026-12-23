class_name ExitSign
extends Area2D
## Placa de saída: avisa, uma única vez, que um jogador vivo chegou ao fim da fase.
## O corpo EnemyWall impede que os inimigos passem por ela.

signal reached

var _was_reached := false


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if _was_reached or player == null or not player.alive:
		return
	_was_reached = true
	reached.emit()

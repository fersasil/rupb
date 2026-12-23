extends Area2D
## Trecho de escada, invisível: o desenho fica no tilemap. Só avisa o jogador, que conta os trechos.


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player != null:
		player.enter_ladder(self)


func _on_body_exited(body: Node2D) -> void:
	var player := body as Player
	if player != null:
		player.exit_ladder(self)

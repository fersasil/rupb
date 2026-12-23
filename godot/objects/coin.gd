extends Area2D
## Moeda: vale 1 quando um jogador vivo encosta nela.


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null or not player.alive or is_queued_for_deletion():
		return
	Game.coins += 1
	Audio.play_sfx(&"coin")
	queue_free()

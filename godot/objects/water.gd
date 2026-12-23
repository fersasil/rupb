extends Area2D
## Água: mata na hora o jogador que cair nela.
## A forma é 0,1 px menor de cada lado que o tile: no Flixel encostar na borda não conta como
## contato, mas na física do Godot conta. Os outros gatilhos desta pasta fazem o mesmo.


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null or not player.alive:
		return
	Audio.play_sfx(&"splash")
	player.kill()

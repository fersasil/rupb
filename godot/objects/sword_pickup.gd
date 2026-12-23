extends Area2D
## Espada caída no chão: arma o jogador. Some mesmo que ele já esteja armado, como no original.

const BOB_HEIGHT := 1.0
const BOB_TIME := 0.6

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	var rest_y := _sprite.position.y
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(_sprite, "position:y", rest_y - BOB_HEIGHT, BOB_TIME)
	bob.tween_property(_sprite, "position:y", rest_y, BOB_TIME)


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null or not player.alive or is_queued_for_deletion():
		return
	player.give_sword()
	Audio.play_sfx(&"coin")
	queue_free()

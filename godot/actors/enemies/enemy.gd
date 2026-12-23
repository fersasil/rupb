class_name Enemy
extends CharacterBody2D
## Base dos inimigos: vida, dano, direção e movimento com a mesma integração do Flixel.

## Espaço livre (px) exigido do outro lado para virar; com menos que isso ele só tremeria no lugar.
const MIN_TURN_ROOM := 1.0
## Margem no movimento horizontal, menor que a padrão (0,08) com que o corpo pousa: assim as emendas
## do chão não contam como parede.
const WALL_MARGIN := 0.01

@export var health := 1
@export var speed := 20.0
@export var gravity := 0.0

## 1.0 = direita, -1.0 = esquerda.
var direction := 1.0:
	set(value):
		direction = value
		_sprite.flip_h = direction < 0.0

var _hit_wall := false
var _on_floor := false

@onready var _sprite: AnimatedSprite2D = $Sprite


func take_hit(damage: int) -> void:
	if health <= 0:
		return
	Audio.play_sfx(&"hit")
	health -= damage
	if health <= 0:
		_die()
	else:
		_on_hurt()


## Reação a um golpe que não matou.
func _on_hurt() -> void:
	pass


func _die() -> void:
	# queue_free() só age no fim do quadro; sem as camadas ele já não machuca nem bloqueia ninguém.
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	hide()
	queue_free()


## Move um eixo de cada vez, como o Flixel, usando a média das velocidades antiga e nova.
func _move(delta: float) -> void:
	var old_velocity_y := velocity.y
	velocity.x = direction * speed
	velocity.y = Flx.compute_velocity(velocity.y, gravity, 0.0, 0.0, delta)
	var motion := Vector2(velocity.x, (old_velocity_y + velocity.y) * 0.5) * delta

	_hit_wall = move_and_collide(Vector2(motion.x, 0.0), false, WALL_MARGIN) != null
	if _hit_wall:
		velocity.x = 0.0

	_on_floor = false
	if motion.y != 0.0 and move_and_collide(Vector2(0.0, motion.y)) != null:
		_on_floor = motion.y > 0.0
		velocity.y = 0.0


## Vira para o outro lado, a menos que ele também esteja bloqueado.
func _turn_around() -> void:
	if not test_move(global_transform, Vector2(-direction * MIN_TURN_ROOM, 0.0)):
		direction = -direction

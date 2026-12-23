class_name Player
extends CharacterBody2D
## O cavaleiro. A origem do nó é o canto superior esquerdo do hitbox (15x18), como no Flixel.
## A vida fica em Game.health e a espada em Game.has_sword.

signal hurt
signal died

const SIZE := Vector2(15, 18)
const WALK_SPEED := 90.0
const JUMP_SPEED := 280.0
const CLIMB_SPEED := 120.0
const GRAVITY := 1000.0
const DRAG := 1600.0
const MAX_SPEED := Vector2(120, 200)
## Velocidade com que a escada puxa o jogador para o centro dela.
const LADDER_ALIGN_SPEED := 60.0

const CONTACT_MARGIN := 0.1
const LAYER_ENEMIES := 4
const LAYER_SOLIDS := 8

## Área do golpe, relativa ao jogador.
const SLASH_RIGHT := Rect2(15, 10, 9, 8)
const SLASH_LEFT := Rect2(-5, 10, 5, 8)
const SLASH_DAMAGE := 1

## Tempo sem levar dano depois que o contato com o inimigo termina.
const HURT_COOLDOWN := 0.2
const FLICKER_TIME := 1.0
const FLICKER_INTERVAL := 0.04
const IDLE_DELAY := 0.5

const SHEET_BROKEN_SWORD: Texture2D = preload("res://assets/sprites/hero_broken_sword.png")
const SHEET_FULL_SWORD: Texture2D = preload("res://assets/sprites/hero_full_sword.png")

var alive := true
var facing_right := true

var _on_floor := false
var _on_ceiling := false
var _ladders: Array[Node2D] = []
var _hurt_cooldown := 0.0
var _flicker_left := 0.0
var _time_after_animation := 0.0

@onready var _sprite: AnimatedSprite2D = $Sprite
## Um pouco menor que SIZE (folga no topo): há corredores com exatos 18 px de altura,
## e a margem de segurança da física do Godot não deixaria passar.
@onready var _collision_shape: CollisionShape2D = $CollisionShape


func _ready() -> void:
	Game.sword_changed.connect(_update_look)
	_update_look(Game.has_sword)
	_sprite.play(&"IDLE")


func _physics_process(delta: float) -> void:
	var direction := _read_direction()
	var climbing := not _ladders.is_empty() and Input.is_action_pressed(&"move_up")
	if climbing:
		velocity.y = -CLIMB_SPEED

	_control(direction, climbing)
	if Game.has_sword and Input.is_action_just_pressed(&"attack"):
		_attack()
	_time_after_animation = 0.0 if _sprite.is_playing() else _time_after_animation + delta

	if climbing and _should_align(direction):
		_align_to_ladder(delta)
	_move(delta)
	_check_enemies(delta)
	_update_flicker(delta)


## Morte instantânea (água ou fim da vida).
func kill() -> void:
	if not alive:
		return
	_stop()
	Game.health = 0
	died.emit()


## Chegou na saída: some da tela sem morrer.
func disappear() -> void:
	if alive:
		_stop()


func enter_ladder(ladder: Node2D) -> void:
	if not _ladders.has(ladder):
		_ladders.append(ladder)


func exit_ladder(ladder: Node2D) -> void:
	_ladders.erase(ladder)


func give_sword() -> void:
	Game.has_sword = true


## -1 esquerda, 1 direita, 0 parado. Com os dois apertados a esquerda ganha, como no original.
func _read_direction() -> int:
	if Input.is_action_pressed(&"move_left"):
		return -1
	if Input.is_action_pressed(&"move_right"):
		return 1
	return 0


func _control(direction: int, climbing: bool) -> void:
	if _on_floor and _sprite.animation == &"JUMP":
		_sprite.stop()

	# Basta segurar: o pulo se repete a cada vez que toca o chão.
	if _on_floor and Input.is_action_pressed(&"move_up"):
		velocity.y = -JUMP_SPEED
		_sprite.play(&"JUMP")
		Audio.play_sfx(&"jump")

	if direction != 0:
		velocity.x = direction * WALK_SPEED
		facing_right = direction > 0
		_sprite.flip_h = not facing_right
		if not _sprite.is_playing() or _sprite.animation == &"IDLE":
			_sprite.play(&"WALK")
	elif not Input.is_action_pressed(&"move_up") and not Input.is_action_pressed(&"move_down") \
			and not _sprite.is_playing() and _time_after_animation > IDLE_DELAY:
		_sprite.play(&"IDLE")

	if climbing:
		_sprite.play(&"CLIMB")


func _attack() -> void:
	_sprite.play(&"SLASH")
	Audio.play_sfx(&"slash")
	for body in _bodies_in(SLASH_RIGHT if facing_right else SLASH_LEFT, LAYER_ENEMIES | LAYER_SOLIDS):
		if body.has_method(&"take_hit"):
			body.call(&"take_hit", SLASH_DAMAGE)


## Um eixo de cada vez (X e depois Y), como o Flixel: as emendas entre os tiles não prendem
## o jogador e ele consegue entrar em vãos da altura exata dele.
func _move(delta: float) -> void:
	var target := Vector2(
		Flx.compute_velocity(velocity.x, 0.0, DRAG, MAX_SPEED.x, delta),
		Flx.compute_velocity(velocity.y, GRAVITY, DRAG, MAX_SPEED.y, delta))
	var average := (velocity + target) * 0.5
	if average.x != 0.0 and move_and_collide(Vector2(average.x * delta, 0.0)):
		target.x = 0.0
	velocity = Vector2(0.0, average.y)
	move_and_slide()
	_on_floor = is_on_floor() and average.y > 0.0
	_on_ceiling = is_on_ceiling() and average.y < 0.0
	if _on_floor or _on_ceiling:
		target.y = 0.0
	velocity = target


## Os poços têm 16 px e o jogador 15: sem ajuda seria quase impossível acertar a entrada.
func _should_align(direction: int) -> bool:
	if direction == 0:
		return true
	if not _on_ceiling:
		return false
	# Cabeça presa: só tira o controle do jogador se no centro da escada houver mesmo passagem.
	var centered := global_transform
	centered.origin.x += _ladder_offset()
	return not test_move(centered, Vector2(0.0, -2.0))


func _align_to_ladder(delta: float) -> void:
	velocity.x = 0.0
	var step := LADDER_ALIGN_SPEED * delta
	move_and_collide(Vector2(clampf(_ladder_offset(), -step, step), 0.0))


## Distância horizontal do centro do jogador até o centro da escada (que tem 1 px de largura).
func _ladder_offset() -> float:
	return _ladders[-1].global_position.x + 0.5 - (global_position.x + SIZE.x * 0.5)


func _check_enemies(delta: float) -> void:
	if _bodies_in(Rect2(Vector2.ZERO, SIZE), LAYER_ENEMIES).is_empty():
		_hurt_cooldown = maxf(_hurt_cooldown - delta, 0.0)
		return
	var vulnerable := _hurt_cooldown <= 0.0
	_hurt_cooldown = HURT_COOLDOWN
	if vulnerable:
		_take_damage()


func _take_damage() -> void:
	Audio.play_sfx(&"damage")
	if Game.health <= 1:
		kill()
		return
	Game.health -= 1
	_flicker_left = FLICKER_TIME
	_sprite.play(&"HURT")
	hurt.emit()


func _update_flicker(delta: float) -> void:
	if _flicker_left <= 0.0:
		return
	_flicker_left -= delta
	_sprite.visible = _flicker_left <= 0.0 or int(_flicker_left / FLICKER_INTERVAL) % 2 == 0


## Corpos das camadas pedidas que tocam o retângulo (relativo ao jogador) neste instante.
func _bodies_in(rect: Rect2, layers: int) -> Array[Node]:
	var shape := RectangleShape2D.new()
	# No Godot bordas encostadas contam como contato; no Flixel não. Sem a folga, um golpe dado
	# em cima de uma fileira de caixas quebraria as que estão debaixo dos pés.
	shape.size = rect.size - Vector2.ONE * 2.0 * CONTACT_MARGIN
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, global_position + rect.get_center())
	query.collision_mask = layers
	var bodies: Array[Node] = []
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		bodies.append(hit.collider as Node)
	return bodies


## As duas aparências dividem as mesmas animações: só a imagem por trás dos quadros muda,
## então a animação e o quadro atuais continuam de onde estavam.
func _update_look(has_sword: bool) -> void:
	var sheet := SHEET_FULL_SWORD if has_sword else SHEET_BROKEN_SWORD
	var frames := _sprite.sprite_frames
	for animation in frames.get_animation_names():
		for frame in frames.get_frame_count(animation):
			(frames.get_frame_texture(animation, frame) as AtlasTexture).atlas = sheet
	_sprite.queue_redraw()


func _stop() -> void:
	alive = false
	velocity = Vector2.ZERO
	hide()
	set_physics_process(false)
	# Pode ser chamado de dentro de um sinal da física (água, saída).
	_collision_shape.set_deferred(&"disabled", true)

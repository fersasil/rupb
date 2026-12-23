extends Node
## Robô que joga o jogo do início ao fim usando só as ações de input, como um jogador.
## Uso: godot --headless --fixed-fps 60 --path godot res://tests/playthrough.tscn [-- opções]
##   --level=tutorial|dungeon  joga só uma fase    --seed=N  muda a direção inicial dos inimigos
##   --shots=pasta             salva prints (sem --headless)
## Sai com código 0 se chegar na placa de saída, 1 se morrer ou travar.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"attack"]
const STEP_TIMEOUT := 25.0
## Ticks de luta seguidos antes de desistir do cuidado e seguir em frente por um tempo.
const PATIENCE := 480
const RUSH := 60

var _player: Player
var _level: Level
var _won := false
var _shots_dir := ""
var _failed := false
var _fight_ticks := 0
var _stuck_ticks := 0
var _last_x := 0.0
var _jump_ticks := 0
var _attack_cooldown := 0


func _ready() -> void:
	# Sai de dentro da cena atual para sobreviver às trocas de fase.
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	var options := {"level": "", "seed": "7", "shots": ""}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2 and options.has(parts[0]):
			options[parts[0]] = parts[1]
	var only: String = options["level"]
	_shots_dir = options["shots"]
	seed(int(options["seed"]))
	Game.start_new_game()
	if only != "dungeon":
		await _enter("tutorial")
		await _play_tutorial()
		if _failed:
			return
		print("OK tutorial: moedas=%d vidas=%d" % [Game.coins, Game.health])
		Game.next_level()
	else:
		Game.has_sword = true
		Game.next_level()
	if only != "tutorial":
		await _enter("dungeon")
		await _play_dungeon()
		if _failed:
			return
		print("OK dungeon: moedas=%d vidas=%d" % [Game.coins, Game.health])
	get_tree().quit(0)


func _enter(level_name: String) -> void:
	for i in 120:
		await get_tree().physics_frame
		_level = get_tree().current_scene as Level
		if _level and _level.scene_file_path.contains(level_name):
			break
	if _level == null or not _level.scene_file_path.contains(level_name):
		_fail("fase %s não carregou" % level_name)
		return
	_player = get_tree().get_first_node_in_group("player")
	_won = false
	var exit := get_tree().get_first_node_in_group("exit")
	if exit:
		exit.connect(&"reached", func() -> void: _won = true)
	await _wait(0.3)


# --- Roteiros -----------------------------------------------------------------------------------

func _play_tutorial() -> void:
	await _shot("t1_start")
	await _walk_to(82.0, {})                 # sobe a escadinha de caixas e pega a espada
	_expect(Game.has_sword, "não pegou a espada no tutorial")
	await _shot("t2_sword")
	await _walk_to(152.0, {97.0: true})      # quebra a caixa e pula a água
	await _walk_to(236.0, {150.0: true, 178.0: true})  # pedra, depois a segunda água
	await _shot("t3_ladder")
	await _climb_to(240.5, 206.0)
	await _shot("t4_middle")
	await _walk_to(60.0, {128.0: true})      # caixas, esqueleto e pedra
	await _climb_to(48.5, 126.0)
	await _shot("t5_top")
	await _walk_until_won(1.0)
	await _shot("t6_won")


func _play_dungeon() -> void:
	await _shot("d1_start")
	await _walk_to(300.0)
	# Nos dois poços altos há caixas rentes à cabeça: é preciso subir na fileira de baixo,
	# quebrar a de cima e pular dali.
	await _walk_to(312.0, {}, false)
	await _walk_to(390.0)
	await _walk_to(408.0, {}, false)
	await _walk_to(650.0)
	await _climb_to(656.5, 350.0)
	await _shot("d2_floor2")
	await _walk_to(52.0)
	await _climb_to(32.5, 238.0)
	await _shot("d3_floor3")
	await _walk_to(650.0)
	await _climb_to(656.5, 126.0)
	await _shot("d4_floor4")
	await _walk_until_won(-1.0)
	await _shot("d5_won")


# --- Ações do robô ------------------------------------------------------------------------------

## Anda até x. jumps: posições x onde pular mesmo sem obstáculo. Sem attack, sobe nas caixas.
func _walk_to(x: float, jumps := {}, attack := true) -> void:
	if _failed:
		return
	var direction := signf(x - _player.position.x)
	var time := 0.0
	var pending := jumps.duplicate()
	while (x - _player.position.x) * direction > 0.0:
		await _drive(direction, pending, attack)
		time += get_physics_process_delta_time()
		if not _check_alive() or (time > STEP_TIMEOUT and _fail("travou andando para x=%.0f" % x)):
			return
	_release_all()
	await _wait(0.15)


func _walk_until_won(direction: float) -> void:
	var time := 0.0
	while not _won and not _failed:
		await _drive(direction)
		time += get_physics_process_delta_time()
		if _won:
			break
		if not _check_alive() or (time > STEP_TIMEOUT * 2.0 and _fail("não alcançou a saída")):
			return
	_release_all()
	await _wait(0.5)


## Um tick andando na direção dada: ataca o que quebra, pula o resto, pula água e buracos.
func _drive(direction: float, jumps := {}, attack := true) -> void:
	var enemy := _find_enemy(direction) if attack and Game.has_sword else null
	if enemy != null and _fight_ticks < PATIENCE:
		_fight_ticks += 1
		await _fight(direction, enemy)
		return
	_fight_ticks = 0 if enemy == null or _fight_ticks > PATIENCE + RUSH else _fight_ticks + 1
	_press(&"move_right", direction > 0.0)
	_press(&"move_left", direction < 0.0)
	var ahead := _look_ahead(direction)
	var can_attack: bool = attack and Game.has_sword and ahead.has("target")
	_attack_cooldown -= 1
	_press(&"attack", false)
	if can_attack and _attack_cooldown <= 0:
		_press(&"attack", true)
		_attack_cooldown = 8
	for at: float in jumps.keys():
		if (_player.position.x - at) * direction >= 0.0:
			jumps.erase(at)
			_jump_ticks = 6
	_stuck_ticks = _stuck_ticks + 1 if absf(_player.position.x - _last_x) < 0.2 else 0
	_last_x = _player.position.x
	if ahead.has("water") or ahead.has("gap") or ahead.has("low") or (_stuck_ticks > 6 and not can_attack):
		_jump_ticks = 6
	_press(&"move_up", _jump_ticks > 0 and _player.is_on_floor() or _jump_ticks > 3)
	_jump_ticks -= 1
	await get_tree().physics_frame


## Espera o inimigo chegar ao alcance da espada em vez de correr para cima dele.
func _fight(direction: float, enemy: Node2D) -> void:
	var gap := _gap_to(enemy, direction)
	var reach := 8.0 if direction > 0.0 else 4.0
	var facing := (direction > 0.0) == _player.facing_right
	# O orc pulando passa por cima da espada: guarda distância enquanto ele está no alto e avança
	# quando ele desce. A caveira vem sozinha: basta avançar de toquinho em toquinho.
	var is_jumper := enemy.scene_file_path.contains("orc")
	var is_above := enemy.position.y + 18.0 < _player.position.y + 11.0
	var walk := 0.0
	if is_jumper and is_above and gap < 11.0:
		walk = -direction
	elif not facing or (gap > reach and (is_jumper and not is_above or Engine.get_physics_frames() % 6 == 0)):
		walk = direction
	_press(&"move_right", walk > 0.0)
	_press(&"move_left", walk < 0.0)
	_press(&"move_up", false)
	_attack_cooldown -= 1
	_press(&"attack", false)
	if facing and gap <= reach and _attack_cooldown <= 0:
		_press(&"attack", true)
		_attack_cooldown = 2
	await get_tree().physics_frame


## Inimigo mais próximo à frente (ou pulando logo acima). null se não houver.
func _find_enemy(direction: float) -> Node2D:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(52.0, 47.0)
	var center := _player.position + Vector2(7.5 + direction * 18.0, -6.0)
	var nearest: Node2D = null
	for hit in _query(_player.get_world_2d().direct_space_state, shape, center, 4):
		var enemy := hit.collider as Node2D
		var gap := _gap_to(enemy, direction)
		if gap > -8.0 and gap < _fight_range(enemy) and (nearest == null or gap < _gap_to(nearest, direction)):
			nearest = enemy
	return nearest


## A que distância começar a lutar em vez de andar.
func _fight_range(enemy: Node2D) -> float:
	return 20.0 if enemy.scene_file_path.contains("orc") else 14.0


## Espaço entre a borda do jogador e a do inimigo; negativo se estão sobrepostos na horizontal.
func _gap_to(enemy: Node2D, direction: float) -> float:
	var distance := (enemy.position.x + 6.0 - (_player.position.x + 7.5)) * direction
	return distance - 13.5


func _look_ahead(direction: float) -> Dictionary:
	var result := {}
	var feet := _player.position + Vector2(7.5, 9.0)
	var space := _player.get_world_2d().direct_space_state
	# Alvos ao alcance da espada.
	var front := RectangleShape2D.new()
	front.size = Vector2(7.0, 12.0)
	for hit in _query(space, front, feet + Vector2(direction * 11.5, 1.0), 4 | 8):
		if hit.collider.has_method(&"take_hit"):
			result["target"] = hit.collider
		else:
			result["low"] = hit.collider
	# Água debaixo do centro do corpo: o pulo (~30 px) só cruza o poço se sair bem da beirada.
	var probe := RectangleShape2D.new()
	probe.size = Vector2(3.0, 10.0)
	for hit in _query(space, probe, feet + Vector2(direction * 0.5, 14.5), 16):
		if hit.collider.scene_file_path.contains("water"):
			result["water"] = hit.collider
	# Beirada: sem chão até 24 px abaixo do centro do corpo.
	var down := PhysicsRayQueryParameters2D.create(feet, feet + Vector2(0.0, 33.0), 1 | 8)
	if space.intersect_ray(down).is_empty():
		result["gap"] = true
	return result


func _query(space: PhysicsDirectSpaceState2D, shape: Shape2D, at: Vector2, mask: int) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, at)
	query.collision_mask = mask
	query.collide_with_areas = true
	return space.intersect_shape(query, 8)


## Alinha com a escada em x e sobe até os pés passarem de feet_y.
func _climb_to(x: float, feet_y: float) -> void:
	if _failed:
		return
	var time := 0.0
	while _player.position.y + 18.0 > feet_y:
		var offset := x - _player.position.x
		_press(&"move_right", offset > 4.0)
		_press(&"move_left", offset < -4.0)
		_press(&"move_up", absf(offset) <= 7.0)
		await get_tree().physics_frame
		time += get_physics_process_delta_time()
		if not _check_alive() or (time > STEP_TIMEOUT and _fail("travou subindo a escada em x=%.0f" % x)):
			return
	_release_all()


func _check_alive() -> bool:
	if _won or (is_instance_valid(_player) and _player.alive):
		return true
	_fail("o jogador morreu")
	return false


func _press(action: StringName, pressed: bool) -> void:
	if pressed and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not pressed and Input.is_action_pressed(action):
		Input.action_release(action)


func _release_all() -> void:
	for action in ACTIONS:
		_press(action, false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _shot(shot_name: String) -> void:
	if _shots_dir.is_empty() or DisplayServer.get_name() == "headless" or _failed:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots_dir.path_join(shot_name + ".png"))


func _fail(message: String) -> bool:
	if not _failed:
		_failed = true
		_release_all()
		var where := str(_player.position) if is_instance_valid(_player) else "?"
		printerr("FALHOU: %s (posição %s, moedas %d, vidas %d)" % [message, where, Game.coins, Game.health])
		get_tree().quit(1)
	return true

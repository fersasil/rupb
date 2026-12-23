extends SceneTree
## Converte as fases do Ogmo (formato do jogo original) em cenas nativas do Godot.
##
## Uso: godot --headless -s res://tools/import_ogmo.gd [-- <raiz do repositório original>]
## Sem argumento, a raiz é a pasta que contém o projeto.
## ATENÇÃO: recria levels/tileset.tres e as cenas; o que foi editado nelas se perde.

const TILE := 16
const TILES_TEXTURE := "res://assets/tiles/tiles.png"
const TILESET_PATH := "res://levels/tileset.tres"
const LEVEL_SCRIPT := "res://levels/level.gd"
const PLAYER_HITBOX := Vector2(15, 18)

const LEVELS: Array[Dictionary] = [
	{
		"source": "assets/data/ogmo/tutorial.json",
		"scene": "res://levels/tutorial.tscn",
		"music": &"flags",
		"start_with_sword": false,
	},
	{
		"source": "docs/assets/data/room-002.oel",
		"scene": "res://levels/dungeon.tscn",
		"music": &"warped",
		"start_with_sword": true,
	},
	{
		"source": "assets/data/ogmo/level_1.json",
		"scene": "res://levels/cavern.tscn",
		"music": &"flags",
		"start_with_sword": true,
	},
]

## Camada no Ogmo ("bk" e "walls" são do Ogmo 2) -> nó da cena.
const LAYER_NODES: Dictionary[String, String] = {
	"color": "Color",
	"background": "Background",
	"bk": "Background",
	"collision": "Collision",
	"walls": "Collision",
	"fake_collision": "FakeCollision",
}
const LAYER_ORDER: Array[String] = ["Color", "Background", "Collision", "FakeCollision"]

## Desenhadas na camada de colisão, mas o jogador passa por elas.
const LADDER_TILES: Array[int] = [75, 92, 109]

## Os deslocamentos são os que o PlayState e os construtores do original aplicavam.
const ENTITY_SCENES: Dictionary[String, String] = {
	"player": "res://actors/player/player.tscn",
	"box": "res://objects/box.tscn",
	"coin": "res://objects/coin.tscn",
	"water": "res://objects/water.tscn",
	"skeleton": "res://actors/enemies/skeleton.tscn",
	"orcMasked": "res://actors/enemies/orc_masked.tscn",
	"rock": "res://objects/rock.tscn",
	"sword": "res://objects/sword_pickup.tscn",
	"nextLevel": "res://objects/exit_sign.tscn",
	"stair": "res://objects/ladder.tscn",
}
const ENTITY_OFFSETS: Dictionary[String, Vector2] = {
	"player": Vector2.ZERO,
	"box": Vector2(2, 2),
	"coin": Vector2(3, 3.5),
	"water": Vector2.ZERO,
	"skeleton": Vector2(2, 2),
	"orcMasked": Vector2(0, -3),
	"rock": Vector2(0, 7),
	"sword": Vector2(5, 3),
	"nextLevel": Vector2(0, 4),
	"stair": Vector2(7.5, 0),
}
## Ordem de desenho do original; os monstros dividiam o mesmo grupo.
const DRAW_ORDER: Array[Array] = [
	["player"], ["box"], ["coin"], ["water"], ["skeleton", "orcMasked"],
	["rock"], ["sword"], ["nextLevel"], ["stair"],
]
const UNIQUE_ENTITIES: Array[String] = ["player", "nextLevel"]


class OgmoLevel:
	var columns := 0
	## Nome do nó -> ids dos tiles, linha a linha (-1 = vazio).
	var layers: Dictionary[String, PackedInt32Array] = {}
	## Cada item: [nome, posição no Ogmo].
	var entities: Array[Array] = []

	func add_entity(entity_name: String, position: Vector2) -> void:
		var entity := [entity_name, position]
		# Há entidades empilhadas por engano no mesmo lugar.
		if not entities.has(entity):
			entities.append(entity)

	func cell(index: int) -> Vector2i:
		@warning_ignore("integer_division")
		return Vector2i(index % columns, index / columns)

	func size() -> Vector2i:
		return (cell(layers["Collision"].size() - 1) + Vector2i.ONE) * TILE


func _initialize() -> void:
	quit(_import_all())


func _import_all() -> int:
	var args := OS.get_cmdline_user_args()
	var source_root := args[0] if not args.is_empty() \
			else ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

	var levels: Array[OgmoLevel] = []
	for config in LEVELS:
		var path := source_root.path_join(config["source"])
		var level: OgmoLevel = null
		if FileAccess.file_exists(path):
			level = _read_oel(path) if path.get_extension() == "oel" else _read_json(path)
		if level == null:
			printerr("Não foi possível ler ", path)
			return ERR_FILE_CANT_READ
		_add_missing_ladders(level)
		levels.append(level)

	var tile_set := _build_tile_set(levels)
	var error := ResourceSaver.save(tile_set, TILESET_PATH)
	if error != OK:
		return error
	tile_set.take_over_path(TILESET_PATH)

	for i in LEVELS.size():
		error = _save_scene(LEVELS[i], levels[i], tile_set)
		if error != OK:
			return error
	return OK


#region Leitura

## Ogmo 3.
func _read_json(path: String) -> OgmoLevel:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary:
		return null
	var level := OgmoLevel.new()
	for layer: Dictionary in data["layers"]:
		if layer.has("entities"):
			for entity: Dictionary in layer["entities"]:
				level.add_entity(entity["name"], Vector2(entity["x"], entity["y"]))
		elif LAYER_NODES.has(layer["name"]):
			level.columns = layer["gridCellsX"]
			level.layers[LAYER_NODES[layer["name"]]] = PackedInt32Array(layer["data"])
	return level


## Ogmo 2: a largura declarada (700) não fecha com os tiles, então vale a do CSV.
func _read_oel(path: String) -> OgmoLevel:
	var xml := XMLParser.new()
	if xml.open(path) != OK:
		return null
	var level := OgmoLevel.new()
	var current_tag := ""
	var in_entities := false
	while xml.read() == OK:
		match xml.get_node_type():
			XMLParser.NODE_ELEMENT:
				current_tag = xml.get_node_name()
				if in_entities:
					level.add_entity("stair" if current_tag == "stairs" else current_tag, Vector2(
							xml.get_named_attribute_value("x").to_float(),
							xml.get_named_attribute_value("y").to_float()))
				elif current_tag == "entity":
					in_entities = true
			XMLParser.NODE_ELEMENT_END:
				if xml.get_node_name() == "entity":
					in_entities = false
				current_tag = ""
			XMLParser.NODE_TEXT:
				if LAYER_NODES.has(current_tag):
					var rows := xml.get_node_data().strip_edges().split("\n")
					level.columns = rows[0].split(",").size()
					var tiles := PackedInt32Array()
					for row in rows:
						for id in row.split(","):
							tiles.append(id.to_int())
					level.layers[LAYER_NODES[current_tag]] = tiles
	return level


## Fase que só tem os tiles da escada ganha também as áreas de subir.
func _add_missing_ladders(level: OgmoLevel) -> void:
	if level.entities.any(func(entity: Array) -> bool: return entity[0] == "stair"):
		return
	var tiles := level.layers["Collision"]
	for i in tiles.size():
		if tiles[i] in LADDER_TILES:
			level.add_entity("stair", level.cell(i) * TILE)

#endregion
#region Geração

func _build_tile_set(levels: Array[OgmoLevel]) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1)
	tile_set.set_physics_layer_collision_mask(0, 0)

	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(TILES_TEXTURE)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)
	var grid := atlas.get_atlas_grid_size()
	for y in grid.y:
		for x in grid.x:
			atlas.create_tile(Vector2i(x, y))

	var half := TILE / 2.0
	var square := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
	])
	for level in levels:
		for id in level.layers["Collision"]:
			if not _is_solid(id):
				continue
			var tile := atlas.get_tile_data(_atlas_coords(id, atlas), 0)
			if tile.get_collision_polygons_count(0) == 0:
				tile.add_collision_polygon(0)
				tile.set_collision_polygon_points(0, 0, square)
	return tile_set


func _save_scene(config: Dictionary, level: OgmoLevel, tile_set: TileSet) -> Error:
	var path: String = config["scene"]
	var scene_root := Node2D.new()
	scene_root.name = path.get_file().get_basename().to_pascal_case()
	scene_root.set_script(load(LEVEL_SCRIPT))
	scene_root.set(&"size", level.size())
	scene_root.set(&"music", config["music"])
	scene_root.set(&"start_with_sword", config["start_with_sword"])

	for node_name in LAYER_ORDER:
		if level.layers.has(node_name):
			var layer := _build_layer(level, node_name, tile_set)
			scene_root.add_child(layer)
			layer.owner = scene_root

	var entities := Node2D.new()
	entities.name = "Entities"
	scene_root.add_child(entities)
	entities.owner = scene_root
	for group in DRAW_ORDER:
		var count: Dictionary[String, int] = {}
		for entity in level.entities:
			var type: String = entity[0]
			if type not in group:
				continue
			# GEN_EDIT_STATE_INSTANCE faz a cena guardar só o que difere da original (a posição).
			var scene: PackedScene = load(ENTITY_SCENES[type])
			var node: Node2D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			count[type] = count.get(type, 0) + 1
			if type not in UNIQUE_ENTITIES:
				node.name += str(count[type])
			node.position = entity[1] + ENTITY_OFFSETS[type]
			if type == "player":
				node.position = _lift_from_floor(node.position, level)
			entities.add_child(node)
			node.owner = scene_root

	var packed := PackedScene.new()
	var error := packed.pack(scene_root)
	if error == OK:
		error = ResourceSaver.save(packed, path)
	scene_root.free()
	return error


func _build_layer(level: OgmoLevel, node_name: String, tile_set: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = node_name
	layer.tile_set = tile_set
	layer.collision_enabled = node_name == "Collision"
	var atlas: TileSetAtlasSource = tile_set.get_source(0)
	var tiles := level.layers[node_name]
	for i in tiles.size():
		if tiles[i] >= 0:
			layer.set_cell(level.cell(i), 0, _atlas_coords(tiles[i], atlas))
	return layer


## No Ogmo o jogador tem 16px de altura, mas a hitbox tem 18: ele poderia nascer dentro do chão.
func _lift_from_floor(spawn: Vector2, level: OgmoLevel) -> Vector2:
	var solids: Array[Rect2] = []
	var tiles := level.layers["Collision"]
	for i in tiles.size():
		if _is_solid(tiles[i]):
			solids.append(Rect2(level.cell(i) * TILE, Vector2(TILE, TILE)))
	for entity in level.entities:
		if entity[0] == "box":
			solids.append(Rect2(entity[1] + ENTITY_OFFSETS["box"], Vector2(12, 12)))
	var hitbox := Rect2(spawn, PLAYER_HITBOX)
	for solid in solids:
		if hitbox.intersects(solid):
			spawn.y = minf(spawn.y, solid.position.y - PLAYER_HITBOX.y)
	return spawn


func _is_solid(id: int) -> bool:
	return id >= 0 and id not in LADDER_TILES


func _atlas_coords(id: int, atlas: TileSetAtlasSource) -> Vector2i:
	var columns := atlas.get_atlas_grid_size().x
	@warning_ignore("integer_division")
	return Vector2i(id % columns, id / columns)

#endregion

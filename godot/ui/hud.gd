extends CanvasLayer
## Vida e moedas no canto da tela. Só reage aos sinais do Game.

@onready var _life_bar: Sprite2D = $LifeBar
@onready var _coins: Label = $Coins


func _ready() -> void:
	Game.health_changed.connect(_on_health_changed)
	Game.coins_changed.connect(_on_coins_changed)
	_on_health_changed(Game.health)
	_on_coins_changed(Game.coins)


func _on_health_changed(health: int) -> void:
	# A tira começa com os três corações cheios e vai esvaziando.
	_life_bar.frame = Game.MAX_HEALTH - health


func _on_coins_changed(coins: int) -> void:
	_coins.text = ": %d" % coins

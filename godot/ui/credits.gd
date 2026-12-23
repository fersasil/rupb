extends Control
## Créditos rolando para cima, em laço.

const SCROLL_SPEED := 20.0

var _scroll_y := 0.0

@onready var _text: Label = %Text
@onready var _back: Button = %Back


func _ready() -> void:
	_use_fallback_font()
	_scroll_y = size.y / 2.0
	_place_text()
	_back.pressed.connect(Game.go_to_menu)
	_back.grab_focus()


func _process(delta: float) -> void:
	_scroll_y -= SCROLL_SPEED * delta
	if _scroll_y + _text.size.y < 0.0:
		_scroll_y = size.y
	_place_text()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_up"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


# Posição inteira para a fonte de pixel não tremer.
func _place_text() -> void:
	_text.position = Vector2(size.x / 6.0, _scroll_y).round()


# A fonte de pixel não tem o "ź" de Woźniak; a fonte embutida da engine cobre só essa letra.
func _use_fallback_font() -> void:
	var font := FontVariation.new()
	font.base_font = _text.get_theme_font(&"font")
	font.fallbacks = [ThemeDB.fallback_font]
	_text.add_theme_font_override(&"font", font)

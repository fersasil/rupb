extends Control
## Tela com os controles do jogo.

@onready var _back: Button = %Back


func _ready() -> void:
	_back.pressed.connect(Game.go_to_menu)
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_up"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()

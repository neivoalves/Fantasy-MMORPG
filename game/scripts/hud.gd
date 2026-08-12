class_name CombatHud
extends CanvasLayer

var status_label: Label
var help_label: Label

func _ready() -> void:
	status_label = Label.new()
	status_label.position = Vector2(28, 20)
	status_label.add_theme_font_size_override("font_size", 22)
	add_child(status_label)
	help_label = Label.new()
	help_label.position = Vector2(28, 52)
	help_label.add_theme_font_size_override("font_size", 16)
	help_label.modulate = Color("c7d8ca")
	help_label.text = "Isometric WASD movement  •  Left-click: Basic Attack  •  Hold right-click: selected Active Skill  •  1/2 select  •  Esc cancel"
	add_child(help_label)

func show_status(text: String) -> void:
	status_label.text = text

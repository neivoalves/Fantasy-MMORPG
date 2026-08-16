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
	help_label.text = "Isometric WASD  •  Left-click: Basic Attack  •  F1/F2/F3: Hotspots  •  H: Primary Hub  •  T: Tenebris route  •  G: Cinerath route  •  O then Y: confirm Reset  •  Z/X/C: buy Potions  •  6/7/8: use Potions"
	add_child(help_label)

func show_status(text: String) -> void:
	status_label.text = text

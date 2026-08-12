class_name ArenaEnemy
extends Node2D

signal defeated(enemy)

var maximum_health := 1
var health := 1

func configure(definition: Dictionary) -> void:
	maximum_health = definition.maximum_health
	health = maximum_health

func _ready() -> void:
	queue_redraw()

func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = max(health - amount, 0)
	queue_redraw()
	if health == 0:
		defeated.emit(self)
		queue_free()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 20, Color("8e544b"))
	draw_arc(Vector2.ZERO, 20, 0.0, TAU, 24, Color("e2aa78"), 2.0)
	draw_rect(Rect2(-23, -34, 46, 6), Color("291918"))
	draw_rect(Rect2(-23, -34, 46.0 * health / maximum_health, 6), Color("80c794"))

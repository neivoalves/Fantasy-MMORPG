class_name HomingProjectile
extends Node2D

const SPEED := 620.0
var target: Node2D
var damage := 1

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		queue_free()
		return
	var step := global_position.move_toward(target.global_position, SPEED * delta)
	global_position = step
	if global_position.distance_to(target.global_position) <= 18.0:
		target.take_damage(damage)
		queue_free()
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color("78bee9"))
	draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 18, Color("e7fbff"), 2.0)

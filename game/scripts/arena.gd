class_name CombatArena
extends Node2D

const ARENA_RECT := Rect2(48, 96, 1184, 576)
const GRID_SIZE := 10
const TILE_SIZE := Vector2(112, 56)
const GRID_ORIGIN := Vector2(640, 374)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("0b120f"))
	for row in GRID_SIZE:
		for column in GRID_SIZE:
			var center := GRID_ORIGIN + Vector2(
				(column - row) * TILE_SIZE.x * 0.5,
				(column + row - GRID_SIZE + 1) * TILE_SIZE.y * 0.5
			)
			var diamond := PackedVector2Array([
				center + Vector2(0, -TILE_SIZE.y * 0.5),
				center + Vector2(TILE_SIZE.x * 0.5, 0),
				center + Vector2(0, TILE_SIZE.y * 0.5),
				center + Vector2(-TILE_SIZE.x * 0.5, 0)
			])
			var shade := Color("173321") if (row + column) % 2 == 0 else Color("1c3b27")
			draw_colored_polygon(diamond, shade)
			draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color("55745d"), 1.0)
	var floor_outline := PackedVector2Array([
		GRID_ORIGIN + Vector2(0, -GRID_SIZE * TILE_SIZE.y * 0.5),
		GRID_ORIGIN + Vector2(GRID_SIZE * TILE_SIZE.x * 0.5, 0),
		GRID_ORIGIN + Vector2(0, GRID_SIZE * TILE_SIZE.y * 0.5),
		GRID_ORIGIN + Vector2(-GRID_SIZE * TILE_SIZE.x * 0.5, 0),
		GRID_ORIGIN + Vector2(0, -GRID_SIZE * TILE_SIZE.y * 0.5)
	])
	draw_polyline(floor_outline, Color("9acaa4"), 3.0)

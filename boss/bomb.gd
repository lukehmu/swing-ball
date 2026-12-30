class_name Bomb
extends Node2D
## A bomb in the air above the spot where it will go off.

signal landed(at: Vector2, reach: float)

const TEXTURE := preload("res://assets/bomb.png")
const SIZE := 52.0
const HEIGHT := 190.0

var from := Vector2.ZERO
var delay := 1.2
var reach := 120.0
var _age := 0.0


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age >= delay:
		landed.emit(global_position, reach)
		queue_free()


func _draw() -> void:
	var progress := minf(_age / delay, 1.0)
	draw_circle(Vector2.ZERO, reach, Color(Boss.WARNING, 0.14))
	draw_circle(Vector2.ZERO, reach * progress, Color(Boss.WARNING, 0.22))
	draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(Boss.WARNING, 0.7), 3.0, true)
	var ground := (from - global_position) * (1.0 - progress)
	var lift := sin(progress * PI)
	draw_circle(ground, SIZE * 0.35, Color(0, 0, 0, 0.35))
	Stamp.draw(self, TEXTURE, SIZE * (1.0 + 0.7 * lift), _age * 7.0, Color(1.9, 0.75, 0.7), 0.0, Vector2.ONE, ground + Vector2.UP * HEIGHT * lift)

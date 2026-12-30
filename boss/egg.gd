class_name Egg
extends Node2D
## Flies straight until it hits something, then leaves slippery yolk on the floor.
## The ball swats it out of the air.

signal splatted(at: Vector2)

const TEXTURE := preload("res://assets/egg.png")
const RADIUS := 11.0
const DRAW_SIZE := 34.0
const SPEED := 400.0
const LIFETIME := 2.2

var velocity := Vector2.ZERO
var target: Player
var arena: Arena
var _age := 0.0


func _physics_process(delta: float) -> void:
	_age += delta
	var next := global_position + velocity * delta
	var stopped := arena.clip(global_position, next) != next
	var limit := Arena.SIZE / 2.0 - Vector2.ONE * RADIUS
	if absf(next.x) > limit.x or absf(next.y) > limit.y or _age > LIFETIME:
		stopped = true
	elif next.distance_to(target.ball.global_position) < RADIUS + Ball.RADIUS:
		stopped = true
	elif next.distance_to(target.global_position) < RADIUS + Player.RADIUS - 4.0:
		target.take_hit(global_position)
		stopped = true
	if stopped:
		splatted.emit(global_position)
		queue_free()
		return
	global_position = next
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2(5, 9), RADIUS, Color(0, 0, 0, 0.3))
	Stamp.draw(self, TEXTURE, DRAW_SIZE, _age * 12.0)

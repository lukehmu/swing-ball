class_name AlarmBell
extends StaticBody2D
## The prison alarm on the start screen. Smashing it with the ball starts the game.

signal rung

const TEXTURE := preload("res://assets/alarm_bell.png")
const RADIUS := 58.0

var _rung := false
var _time := 0.0
var _shake := 0.0


func _ready() -> void:
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)


func _process(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta * 1.6, 0.0)
	queue_redraw()


## Strength runs from 0 to 1. A gentle nudge only makes the bell rattle.
func take_hit(strength: float) -> void:
	if _rung:
		return
	_shake = maxf(_shake, 0.3)
	if strength > 0.0:
		_rung = true
		_shake = 1.0
		rung.emit()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	draw_circle(Vector2(8, 11), RADIUS + 2.0, Color(0, 0, 0, 0.3))
	if not _rung:
		draw_arc(Vector2.ZERO, RADIUS + 10.0 + 6.0 * pulse, 0.0, TAU, 48, Color("ff5c5c", 0.5 * (1.0 - pulse)), 4.0, true)
	var jitter := Vector2(sin(_time * 70.0), cos(_time * 83.0)) * 7.0 * _shake
	Stamp.draw(self, TEXTURE, RADIUS * 2.0 / 0.9, 0.0, Color.WHITE, 0.0, Vector2.ONE, jitter)

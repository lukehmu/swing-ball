extends Node2D
## Draws the chain as a simulated rope. Visual only: player.gd limits the ball.

const TEXTURE := preload("res://assets/chain_link.png")
const LINK_SIZE := 23.0

@export var player: Player
@export var ball: Ball
@export var links := 14

var _points: PackedVector2Array
var _previous: PackedVector2Array


func _ready() -> void:
	for i in links + 1:
		_points.append(player.global_position.lerp(ball.global_position, float(i) / links))
	_previous = _points.duplicate()


func _physics_process(_delta: float) -> void:
	for i in range(1, links):
		var current := _points[i]
		_points[i] += (current - _previous[i]) * 0.94
		_previous[i] = current
	var length := player.chain_length / links
	for iteration in 12:
		_points[0] = player.global_position + player.hand
		_points[links] = ball.global_position
		for i in links:
			var offset := _points[i + 1] - _points[i]
			var distance := offset.length()
			if distance > length:
				var correction := offset * (0.5 * (distance - length) / distance)
				_points[i] += correction
				_points[i + 1] -= correction
	_points[0] = player.global_position + player.hand
	_points[links] = ball.global_position
	queue_redraw()


func _draw() -> void:
	# A chain under load glows and draws thin.
	var tint := Color.WHITE.lerp(Color(1.5, 1.15, 0.5), player.tension * 0.8)
	var thin := 1.0 - 0.15 * player.tension
	for i in links:
		var a := _points[i]
		var b := _points[i + 1]
		# Alternate wide and thin links, as if every other one is seen edge-on.
		var width := (1.0 if i % 2 == 0 else 0.5) * thin
		var angle := a.angle_to_point(b)
		Stamp.draw(self, TEXTURE, LINK_SIZE, angle, tint, angle, Vector2(1.0, width), (a + b) / 2.0)

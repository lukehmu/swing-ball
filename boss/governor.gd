class_name Governor
extends Boss
## Keeps his distance. Lobs bombs on to marked spots, fires a blunderbuss, and
## whistles for guards when he has few left.

signal bomb_thrown(from: Vector2, to: Vector2, delay: float)
signal guards_called(count: int)
signal gun_fired(at: Vector2, direction: Vector2)

const NEAR := 280.0
const FAR := 470.0
const GUN_WARNING := 0.85
const GUN_REACH := 430.0
const GUN_ANGLE := 0.32
const BOMB_REACH := 120.0

var _moves: Array[StringName] = []


func _init() -> void:
	super()
	title_key = "BOSS_GOVERNOR"
	texture = preload("res://assets/boss_governor.png")
	speed = 115.0
	health = 900.0
	radius = 44.0
	draw_scale = 3.0
	color = Color("a8324a")


func _act(delta: float) -> void:
	var to_player := target.global_position - global_position
	match _state:
		&"chase":
			_facing = to_player.angle()
			if to_player.length() < NEAR:
				# Back towards the middle if he runs out of room.
				var away := global_position - to_player.normalized() * 200.0
				var limit := Arena.SIZE / 2.0 - Vector2.ONE * 120.0
				if absf(away.x) > limit.x or absf(away.y) > limit.y:
					away = to_player.orthogonal() + global_position * 0.5
				_walk(away, delta, 1.3)
			elif to_player.length() > FAR:
				_walk(target.global_position, delta)
			else:
				_brake(delta)
			if _time > 1.5:
				_choose_move()
		&"bombs":
			_brake(delta)
			if _time >= 0.5:
				_throw_bombs()
				_enter(&"chase")
		&"gun":
			_brake(delta)
			_aim_until(GUN_WARNING)
			if _time >= GUN_WARNING:
				_fire()
				_enter(&"reload")
		&"reload":
			_brake(delta)
			if _time >= 1.4:
				_enter(&"chase")
		&"whistle":
			_brake(delta)
			if _time >= 0.7:
				guards_called.emit(3)
				_enter(&"chase")


## Goes through all three in a random order before repeating any.
func _choose_move() -> void:
	if _moves.is_empty():
		_moves = [&"bombs", &"gun", &"whistle", &"bombs"]
		_moves.shuffle()
	_enter(_moves.pop_back())
	if _state == &"gun":
		called.emit(&"charge", -9.0, 0.8)
	elif _state == &"whistle":
		called.emit(&"alarm", -9.0, 2.2)


func _throw_bombs() -> void:
	called.emit(&"launch", -8.0, 1.3)
	var at := target.global_position
	bomb_thrown.emit(global_position, at, 1.2)
	bomb_thrown.emit(global_position, at + target.velocity * 0.8 + Vector2.from_angle(randf() * TAU) * 130.0, 1.5)
	bomb_thrown.emit(global_position, at + Vector2.from_angle(randf() * TAU) * 220.0, 1.8)


func _fire() -> void:
	var to_player := target.global_position - global_position
	gun_fired.emit(global_position + _direction * (radius + 12.0), _direction)
	shook.emit(0.5)
	linear_velocity = -_direction * 300.0
	var hit := to_player.length() < GUN_REACH and absf(_direction.angle_to(to_player)) < GUN_ANGLE
	# Pillars and the ball both give cover.
	if hit and arena.is_clear(global_position, target.global_position) and not _is_shielded():
		target.take_hit(global_position)
		target.push(_direction * 500.0)


func _is_shielded() -> bool:
	return Geometry2D.segment_intersects_circle(global_position, target.global_position,
		target.ball.global_position, Ball.RADIUS) >= 0.0


func _draw_warning() -> void:
	if _state != &"gun":
		return
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 13:
		points.append(_direction.rotated(lerpf(-GUN_ANGLE, GUN_ANGLE, i / 12.0)) * GUN_REACH)
	draw_colored_polygon(points, Color(WARNING, 0.14 + 0.3 * _time / GUN_WARNING))
	points.append(Vector2.ZERO)
	draw_polyline(points, Color(WARNING, 0.7), 3.0, true)

class_name RiotOfficer
extends Boss
## An elite guard, not a boss. His shield stops anything from the front, but he turns slowly. He charges in a
## straight line, and is stunned with the shield down if he hits something solid.

signal shield_hit(at: Vector2)

const TURN_SPEED := 1.5
## Half the angle covered by the shield.
const SHIELD_ANGLE := 1.15
const CHARGE_WARNING := 0.9
const CHARGE_SPEED := 820.0
const CHARGE_TIME := 1.3
const STUN_TIME := 2.4
const BASH_WARNING := 0.45
const BASH_REACH := 115.0


func _init() -> void:
	super()
	texture = preload("res://assets/boss_riot.png")
	body_tint = Color(1.45, 1.45, 1.45)
	speed = 105.0
	health = 260.0
	radius = 33.0
	mass = 8.0
	score = 5
	color = Color("4f7cc4")


func _act(delta: float) -> void:
	var to_player := target.global_position - global_position
	match _state:
		&"chase":
			_facing = rotate_toward(_facing, to_player.angle(), TURN_SPEED * delta)
			_direction = Vector2.from_angle(_facing)
			_walk(target.global_position, delta)
			var in_front := absf(angle_difference(_facing, to_player.angle())) < 0.5
			if _time > 0.6 and in_front and to_player.length() < BASH_REACH - 10.0:
				_enter(&"bash_warning")
			elif _time > 2.0 and in_front:
				_enter(&"charge_warning")
				called.emit(&"charge", -8.0, 0.6)
		&"bash_warning":
			_brake(delta)
			if _time >= BASH_WARNING:
				if to_player.length() < BASH_REACH and _is_covered(to_player):
					target.take_hit(global_position)
					target.push(_direction * 700.0)
				called.emit(&"thud", -2.0, 0.7)
				shook.emit(0.4)
				linear_velocity = _direction * 260.0
				_enter(&"recover")
		&"charge_warning":
			_brake(delta)
			_aim_until(CHARGE_WARNING)
			if _time >= CHARGE_WARNING:
				linear_velocity = _direction * CHARGE_SPEED
				called.emit(&"launch", -4.0, 0.6)
				_enter(&"charge")
		&"charge":
			# Something solid took the speed off him since the last tick.
			if _time > 0.05 and linear_velocity.dot(_direction) < CHARGE_SPEED * 0.55:
				_crash()
			elif _time >= CHARGE_TIME:
				_enter(&"recover")
			else:
				linear_velocity = _direction * CHARGE_SPEED
				arena.smash_clutter(global_position, radius + 6.0)
		&"recover":
			_brake(delta)
			if _time >= 0.7:
				_enter(&"chase")
		&"stunned":
			_brake(delta)
			if _time >= STUN_TIME:
				_enter(&"chase")


func _crash() -> void:
	arena.damage_near(global_position + _direction * radius, 24.0, 2.0)
	shook.emit(0.9)
	called.emit(&"boom", -7.0, 1.4)
	linear_velocity = -_direction * 180.0
	_enter(&"stunned")


func _is_covered(offset: Vector2) -> bool:
	return absf(angle_difference(_facing, offset.angle())) < SHIELD_ANGLE


func take_hit(damage: float, impact: Vector2) -> void:
	# Where it came from: the ball if it is touching him, or else back along the impact.
	var from := target.ball.global_position - global_position
	if from.length() > radius + Ball.RADIUS + 30.0:
		from = -impact
	if _state != &"stunned" and _is_covered(from):
		if _hit_gap == 0.0:
			_hit_gap = HIT_GAP
			shield_hit.emit(global_position + from.normalized() * radius)
		return
	super(damage * (1.5 if _state == &"stunned" else 1.0), impact)


func _draw_warning() -> void:
	match _state:
		&"charge_warning":
			var end := arena.clip_to_room(global_position, global_position + _direction * CHARGE_SPEED * CHARGE_TIME)
			_draw_lane(end.distance_to(global_position), radius * 2.0, _time / CHARGE_WARNING)
		&"bash_warning":
			var points := PackedVector2Array([Vector2.ZERO])
			for i in 13:
				points.append(Vector2.from_angle(_facing + lerpf(-SHIELD_ANGLE, SHIELD_ANGLE, i / 12.0)) * BASH_REACH)
			draw_colored_polygon(points, Color(WARNING, 0.2 + 0.3 * _time / BASH_WARNING))


func _draw() -> void:
	super()
	if _state == &"stunned":
		_draw_dizzy()
	elif _appear == 0.0:
		# A bright edge along the part that blocks.
		draw_arc(Vector2.ZERO, radius + 14.0, _facing - SHIELD_ANGLE, _facing + SHIELD_ANGLE, 24, Color("1a1a24"), 11.0, true)
		draw_arc(Vector2.ZERO, radius + 14.0, _facing - SHIELD_ANGLE, _facing + SHIELD_ANGLE, 24, Color("9fd3ff"), 6.0, true)

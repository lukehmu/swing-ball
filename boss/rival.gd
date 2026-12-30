class_name Rival
extends Boss
## A rival prisoner with a spiked ball of his own. Far away he hurls it, and is
## open while he drags it back. Up close he whirls it round him.

const BALL := preload("res://assets/rival_ball.png")
const LINK := preload("res://assets/chain_link.png")
const BALL_RADIUS := 27.0
const THROW_WARNING := 1.0
const THROW_REACH := 520.0
const THROW_TIME := 0.32
const STUCK_TIME := 1.5
const REEL_TIME := 0.4
const WHIRL_WARNING := 0.8
const WHIRL_TIME := 2.2
const WHIRL_REACH := 165.0
const WHIRL_SPEED := 8.0

var _ball := Vector2(60, 0)
var _landing := Vector2.ZERO
var _angle := 0.0


func _init() -> void:
	super()
	title_key = "BOSS_RIVAL"
	texture = preload("res://assets/boss_rival.png")
	speed = 125.0
	health = 750.0
	radius = 42.0
	color = Color("5fb85f")


func _act(delta: float) -> void:
	var distance := global_position.distance_to(target.global_position)
	match _state:
		&"chase":
			_facing = global_position.angle_to_point(target.global_position)
			_walk(target.global_position, delta)
			_swing(3.0 * delta, 62.0, delta)
			if _time > 1.4 and distance < 210.0:
				_enter(&"whirl_warning")
				called.emit(&"charge", -9.0, 0.7)
			elif _time > 1.4 and distance < THROW_REACH and arena.is_clear(global_position, target.global_position):
				_enter(&"throw_warning")
				called.emit(&"charge", -9.0, 0.55)
		&"throw_warning":
			_brake(delta)
			_aim_until(THROW_WARNING)
			_swing(lerpf(4.0, 16.0, _time / THROW_WARNING) * delta, 80.0, delta)
			if _time >= THROW_WARNING:
				_landing = _throw_end() - global_position
				_enter(&"throw")
				called.emit(&"launch", -5.0, 0.7)
		&"throw":
			linear_velocity = Vector2.ZERO
			_ball = _landing * minf(_time / THROW_TIME, 1.0)
			_strike()
			if _time >= THROW_TIME:
				arena.damage_near(global_position + _landing, BALL_RADIUS, 1.0)
				shook.emit(0.5)
				called.emit(&"clang", -4.0, 0.6)
				_enter(&"stuck")
		&"stuck":
			_brake(delta)
			_ball = _landing
			if _time >= STUCK_TIME:
				_enter(&"reel")
		&"reel":
			_brake(delta)
			_ball = _landing.lerp(_direction * 62.0, minf(_time / REEL_TIME, 1.0))
			_strike()
			if _time >= REEL_TIME:
				_angle = _direction.angle()
				_enter(&"chase")
		&"whirl_warning":
			_brake(delta)
			_swing(6.0 * delta, 80.0, delta)
			if _time >= WHIRL_WARNING:
				_enter(&"whirl")
		&"whirl":
			_facing = _angle
			_walk(target.global_position, delta, 0.9)
			_swing(WHIRL_SPEED * delta, WHIRL_REACH - BALL_RADIUS, delta)
			_strike()
			if _time >= WHIRL_TIME:
				_enter(&"dizzy")
		&"dizzy":
			_brake(delta)
			_swing(1.0 * delta, 62.0, delta)
			if _time >= 1.3:
				_enter(&"chase")


func _throw_end() -> Vector2:
	var end := arena.clip_to_room(global_position, global_position + _direction * THROW_REACH, BALL_RADIUS)
	return arena.clip(global_position, end)


func _swing(turn: float, reach: float, delta: float) -> void:
	_angle += turn
	_ball = _ball.lerp(Vector2.from_angle(_angle) * reach, 1.0 - exp(-14.0 * delta))


func _strike() -> void:
	var at := global_position + _ball
	arena.smash_clutter(at, BALL_RADIUS)
	if at.distance_to(target.global_position) < BALL_RADIUS + Player.RADIUS:
		target.take_hit(at)


## His guard is down while the ball is out of his hands.
func take_hit(damage: float, impact: Vector2) -> void:
	super(damage * (1.5 if _state in [&"stuck", &"reel", &"dizzy"] else 1.0), impact)


func _draw_warning() -> void:
	match _state:
		&"throw_warning":
			_draw_lane(_throw_end().distance_to(global_position),
				BALL_RADIUS * 2.0, _time / THROW_WARNING)
		&"whirl_warning":
			draw_circle(Vector2.ZERO, WHIRL_REACH, Color(WARNING, 0.16))
			draw_circle(Vector2.ZERO, WHIRL_REACH * _time / WHIRL_WARNING, Color(WARNING, 0.24))
			draw_arc(Vector2.ZERO, WHIRL_REACH, 0.0, TAU, 64, Color(WARNING, 0.7), 3.0, true)


func _draw() -> void:
	super()
	if _appear > 0.0:
		return
	var links := maxi(int(_ball.length() / 16.0), 1)
	for i in links:
		var at := _ball * (i + 0.5) / links
		Stamp.draw(self, LINK, 26.0, _ball.angle(), Color(0.8, 0.7, 0.65), _ball.angle(), Vector2(1.0, 1.0 if i % 2 == 0 else 0.5), at)
	draw_circle(_ball + Vector2(4, 6), BALL_RADIUS, Color(0, 0, 0, 0.3))
	Stamp.draw(self, BALL, BALL_RADIUS * 2.5, _angle, Color.WHITE, 0.0, Vector2.ONE, _ball)
	if _state == &"dizzy" or _state == &"stuck":
		_draw_dizzy()

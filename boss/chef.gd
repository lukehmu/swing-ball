class_name Chef
extends Boss
## The furious prison chef. Throws fans of eggs, loses his temper and pelts every
## direction, and swings a frying pan at anyone too close. Eggs leave slippery yolk.

signal egg_thrown(from: Vector2, direction: Vector2)

const VOLLEY_WARNING := 0.75
const VOLLEYS := 3
const VOLLEY_GAP := 0.32
const VOLLEY_EGGS := 3
const VOLLEY_SPREAD := 0.24
const TANTRUM_WARNING := 1.0
const TANTRUM_RINGS := 3
const TANTRUM_GAP := 0.45
const TANTRUM_EGGS := 11
const PAN_WARNING := 0.65
const PAN_REACH := 150.0
const KEEP_AWAY := 240.0

var _thrown := 0
var _volleys_since_tantrum := 0


func _init() -> void:
	super()
	title_key = "BOSS_CHEF"
	texture = preload("res://assets/boss_chef.png")
	speed = 120.0
	health = 800.0
	radius = 44.0
	draw_scale = 3.4
	color = Color("f2e9dc")


func _act(delta: float) -> void:
	var to_player := target.global_position - global_position
	match _state:
		&"chase":
			_facing = to_player.angle()
			if to_player.length() > KEEP_AWAY:
				_walk(target.global_position, delta)
			else:
				_brake(delta)
			if _time > 0.5 and to_player.length() < PAN_REACH - 15.0:
				_enter(&"pan")
			elif _time > 1.3:
				_choose_throw()
		&"volley_warning":
			_brake(delta)
			_aim_until(VOLLEY_WARNING)
			if _time >= VOLLEY_WARNING:
				_enter(&"volley")
		&"volley":
			_brake(delta)
			if _time >= _thrown * VOLLEY_GAP:
				for i in VOLLEY_EGGS:
					_throw(_direction.rotated((i - (VOLLEY_EGGS - 1) / 2.0) * VOLLEY_SPREAD))
				_thrown += 1
				_direction = to_player.normalized()
				_facing = _direction.angle()
			if _thrown == VOLLEYS:
				_enter(&"rest")
		&"tantrum_warning":
			_brake(delta)
			_facing += 9.0 * delta
			if _time >= TANTRUM_WARNING:
				_enter(&"tantrum")
		&"tantrum":
			_brake(delta)
			_facing += 9.0 * delta
			if _time >= _thrown * TANTRUM_GAP:
				# Each ring goes through the gaps in the last.
				for i in TANTRUM_EGGS:
					_throw(Vector2.from_angle((i + 0.5 * (_thrown % 2)) * TAU / TANTRUM_EGGS))
				_thrown += 1
			if _thrown == TANTRUM_RINGS:
				_enter(&"dizzy")
		&"pan":
			_brake(delta)
			_facing = to_player.angle() - lerpf(0.0, 1.2, _time / PAN_WARNING)
			if _time >= PAN_WARNING:
				_facing = to_player.angle()
				if to_player.length() < PAN_REACH:
					target.take_hit(global_position)
					target.push(to_player.normalized() * 800.0)
				arena.smash_clutter(global_position, PAN_REACH)
				called.emit(&"clang", -2.0, 0.55)
				shook.emit(0.6)
				_enter(&"rest")
		&"rest":
			_brake(delta)
			if _time >= 1.1:
				_enter(&"chase")
		&"dizzy":
			_brake(delta)
			if _time >= 2.0:
				_enter(&"chase")


func _choose_throw() -> void:
	_thrown = 0
	if _volleys_since_tantrum >= 2:
		_volleys_since_tantrum = 0
		_enter(&"tantrum_warning")
		called.emit(&"charge", -8.0, 1.2)
	else:
		_volleys_since_tantrum += 1
		_enter(&"volley_warning")
		called.emit(&"charge", -10.0, 0.9)


func _throw(direction: Vector2) -> void:
	egg_thrown.emit(global_position + direction * (radius + 8.0), direction)
	called.emit(&"tick", -8.0, 0.7)


## Worn out after a tantrum, so hits do more.
func take_hit(damage: float, impact: Vector2) -> void:
	super(damage * (1.5 if _state == &"dizzy" else 1.0), impact)


func _draw_warning() -> void:
	match _state:
		&"volley_warning":
			var progress := _time / VOLLEY_WARNING
			for i in VOLLEY_EGGS:
				var way := _direction.rotated((i - (VOLLEY_EGGS - 1) / 2.0) * VOLLEY_SPREAD)
				draw_line(way * radius, way * 520.0, Color(WARNING, 0.2 + 0.3 * progress), 16.0, true)
		&"tantrum_warning":
			var progress := _time / TANTRUM_WARNING
			for i in TANTRUM_EGGS:
				var way := Vector2.from_angle(i * TAU / TANTRUM_EGGS)
				draw_line(way * radius, way * lerpf(90.0, 260.0, progress), Color(WARNING, 0.2 + 0.3 * progress), 16.0, true)
		&"pan":
			draw_circle(Vector2.ZERO, PAN_REACH, Color(WARNING, 0.16))
			draw_circle(Vector2.ZERO, PAN_REACH * _time / PAN_WARNING, Color(WARNING, 0.24))
			draw_arc(Vector2.ZERO, PAN_REACH, 0.0, TAU, 64, Color(WARNING, 0.7), 3.0, true)


func _draw() -> void:
	super()
	if _state == &"dizzy":
		_draw_dizzy()

class_name Boss
extends Enemy
## Shared by the bosses and the elite riot officer. Each one steps through named states, and warns of every
## attack in red on the floor before it lands.

## Ask the main scene for effects it owns.
signal called(sound: StringName, volume_db: float, pitch: float)
signal shook(amount: float)

const WARNING := Color("ff3b3b")
## Rapid touches from one swing count as a single hit.
const HIT_GAP := 0.3
## The aim stops following the player this long before an attack.
const LOCK_TIME := 0.3

var title_key := ""
var max_health := 1.0
var texture: Texture2D
var draw_scale := 2.6
## Lifts dark art off the dark floor.
var body_tint := Color.WHITE
var _state := &"chase"
## Seconds spent in the current state.
var _time := 0.0
var _hit_gap := 0.0
var _direction := Vector2.RIGHT


func _init() -> void:
	mass = 14.0
	score = 15


## Later rounds of bosses are tougher.
func toughen(round_number: int) -> void:
	health *= 1.0 + 0.4 * round_number


func _ready() -> void:
	super()
	max_health = health


func get_texture() -> Texture2D:
	return texture


func _physics_process(delta: float) -> void:
	# Freed at the end of the frame, so there can be one more tick after dying.
	if health <= 0.0:
		return
	_hit_gap = maxf(_hit_gap - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_appear = maxf(_appear - delta, 0.0)
	_squash = maxf(_squash - delta / SQUASH_TIME, 0.0)
	queue_redraw()
	if _appear > 0.0:
		return
	if target.health <= 0:
		_brake(delta)
		return
	_time += delta
	_act(delta)
	if global_position.distance_to(target.global_position) < radius + Player.RADIUS + 4.0:
		target.take_hit(global_position)


## One tick of the current state. Overridden by each boss.
func _act(_delta: float) -> void:
	pass


func _enter(state: StringName) -> void:
	_state = state
	_time = 0.0


func _walk(goal: Vector2, delta: float, pace := 1.0) -> void:
	var heading := arena.steer(global_position, goal, radius)
	linear_velocity = linear_velocity.move_toward(heading * speed * pace, _grip() * delta)


func _brake(delta: float) -> void:
	linear_velocity = linear_velocity.move_toward(Vector2.ZERO, acceleration * 2.0 * delta)


## Follows the player until just before the end of a warning.
func _aim_until(warning: float) -> void:
	if _time < warning - LOCK_TIME:
		_direction = global_position.direction_to(target.global_position)
	_facing = _direction.angle()


## Unlike guards, a boss is not stunned by a hit.
func take_hit(damage: float, impact: Vector2) -> void:
	if health <= 0.0 or _hit_gap > 0.0 or _appear > 0.0:
		return
	_hit_gap = HIT_GAP
	health -= damage
	last_impact = impact
	_flash = 0.12
	_squash = 0.6
	apply_central_impulse(impact * 0.6)
	if health <= 0.0:
		killed.emit(self)
		queue_free()


func push(impulse: Vector2) -> void:
	linear_velocity += impulse * 0.25


func _draw() -> void:
	_draw_warning()
	var size := radius * (1.0 - _appear / APPEAR_TIME)
	draw_circle(Vector2(7, 10), size * 1.1, Color(0, 0, 0, 0.3))
	var tint := body_tint
	if _flash > 0.0:
		tint = Color(1.5, 1.5, 1.5) if Juice.reduce_flash else Color(3, 3, 3)
	Stamp.draw(self, texture, size * draw_scale, _facing, tint, last_impact.angle(),
		Vector2(1.0 - 0.2 * _squash, 1.0 + 0.15 * _squash))


func _draw_warning() -> void:
	pass


## A lane on the floor that fills up as the attack gets closer.
func _draw_lane(length: float, width: float, progress: float) -> void:
	draw_set_transform(Vector2.ZERO, _direction.angle())
	draw_rect(Rect2(0, -width / 2.0, length, width), Color(WARNING, 0.16))
	draw_rect(Rect2(0, -width / 2.0, length * progress, width), Color(WARNING, 0.24))
	draw_rect(Rect2(0, -width / 2.0, length, width), Color(WARNING, 0.7), false, 3.0)
	draw_set_transform(Vector2.ZERO)


func _draw_dizzy() -> void:
	for i in 4:
		var at := Vector2.from_angle(_time * 5.0 + i * TAU / 4.0) * Vector2(radius * 0.9, radius * 0.6)
		draw_circle(at, 7.0, Color("1a1a24"))
		draw_circle(at, 4.5, Color("ffd166"))

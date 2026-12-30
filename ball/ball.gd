class_name Ball
extends RigidBody2D
## The heavy ball. Hurts enemies according to how fast it was moving on impact.

signal enemy_hit(enemy: Enemy, impact: Vector2)
signal shot_blocked
signal wall_hit(at: Vector2, normal: Vector2, force: float)

const TEXTURE := preload("res://assets/ball.png")
const RADIUS := 34.0
const DRAW_SIZE := RADIUS * 2.0 / 0.87
const TRAIL_SAMPLES := 36
const SQUASH_TIME := 0.14

## Slower contacts than this only shove enemies.
@export var min_damage_speed := 220.0
@export var damage_per_speed := 0.1

## Set by the player each tick, for drawing.
var armed := false
var chain_angle := 0.0

# Velocity before the latest physics step, since a collision changes linear_velocity.
var _impact_velocity := Vector2.ZERO
var _trail: Array[Vector2] = []
var _squash := 0.0
var _squash_angle := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_squash = maxf(_squash - delta / SQUASH_TIME, 0.0)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	_impact_velocity = linear_velocity
	_trail.push_front(global_position)
	if _trail.size() > TRAIL_SAMPLES:
		_trail.pop_back()


func _on_body_entered(body: Node) -> void:
	var enemy := body as Enemy
	if enemy == null:
		_hit_wall(body)
		return
	var speed := _impact_velocity.length()
	if speed < min_damage_speed:
		return
	_start_squash(_impact_velocity.angle())
	enemy_hit.emit(enemy, _impact_velocity)
	enemy.take_hit(speed * damage_per_speed, _impact_velocity)


## For anything solid: an outer wall, an obstacle or the alarm bell.
func _hit_wall(body: Node) -> void:
	var change := linear_velocity - _impact_velocity
	if change.length() < 150.0:
		return
	var normal := change.normalized()
	_start_squash(normal.angle())
	var at := global_position - normal * RADIUS
	wall_hit.emit(at, normal, change.length())
	var strength := Juice.strength(change.length())
	if body is AlarmBell:
		body.take_hit(strength)
	elif body is Obstacle and body.take_hit(at, strength):
		# Smash through instead of bouncing off.
		linear_velocity = _impact_velocity * 0.75


## Shrugs off a taser shot, with a small nudge.
func block_shot(direction: Vector2) -> void:
	_start_squash(direction.angle())
	linear_velocity += direction * 60.0
	shot_blocked.emit()


func _start_squash(angle: float) -> void:
	_squash = 1.0
	_squash_angle = angle


func _draw() -> void:
	var speed := linear_velocity.length()
	var heat := clampf((speed - min_damage_speed) / 600.0, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, -global_rotation)
	_draw_trail(heat)

	# Stretch along the direction of travel, or squash along an impact.
	var fast := clampf(speed / 1000.0, 0.0, 1.0)
	var axis := linear_velocity.angle()
	var stretch := Vector2(1.0 + 0.18 * fast, 1.0 - 0.12 * fast)
	if _squash > 0.0:
		axis = _squash_angle
		stretch = Vector2(1.0 - 0.25 * _squash, 1.0 + 0.15 * _squash)
	# One side always faces the chain, so the ball visibly turns as it swings.
	var tint := Color(1.35, 1.35, 1.35).lerp(Color(1.7, 1.35, 1.05), heat)
	Stamp.draw(self, TEXTURE, DRAW_SIZE, chain_angle - global_rotation, tint, axis - global_rotation, stretch)
	draw_set_transform(Vector2.ZERO, axis - global_rotation, stretch)
	# The eye that the chain hooks on to.
	var eye := Vector2.from_angle(chain_angle - axis) * (RADIUS - 2.0)
	draw_circle(eye, 8.0, Color("1a1a24"))
	draw_circle(eye, 5.0, Color("a9afc0"))
	if heat > 0.0:
		draw_arc(Vector2.ZERO, RADIUS + 1.0, 0.0, TAU, 48, Color(1.0, 0.45, 0.1, heat), 7.0, true)
	if armed:
		draw_arc(Vector2.ZERO, RADIUS + 1.0, 0.0, TAU, 48, Color("ffd166"), 4.0, true)


## A tapering ribbon behind the ball that brightens with speed.
func _draw_trail(heat: float) -> void:
	if heat <= 0.0:
		return
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var colors := PackedColorArray()
	for i in _trail.size() - 1:
		var along := _trail[i] - _trail[i + 1]
		if along.length_squared() < 0.01:
			continue
		var fade := 1.0 - float(i) / _trail.size()
		var side := along.normalized().orthogonal() * RADIUS * 0.9 * fade
		left.append(_trail[i] - global_position + side)
		right.append(_trail[i] - global_position - side)
		colors.append(Color(1.0, 0.5, 0.2, 0.55 * heat * fade))
	for i in left.size() - 1:
		draw_primitive(
			PackedVector2Array([left[i], right[i], right[i + 1], left[i + 1]]),
			PackedColorArray([colors[i], colors[i], colors[i + 1], colors[i + 1]]),
			PackedVector2Array())


## Moves the ball without leaving a trail.
func teleport(at: Vector2) -> void:
	global_position = at
	linear_velocity = Vector2.ZERO
	_impact_velocity = Vector2.ZERO
	_trail.clear()

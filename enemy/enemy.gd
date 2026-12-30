class_name Enemy
extends RigidBody2D
## A guard. Chases the player, and gets knocked about and stunned by the ball.
## Taser guards stop at a distance, take aim and fire instead.

signal killed(enemy: Enemy)
signal taser_aimed
signal taser_fired(from: Vector2, to: Vector2)

enum Kind { GRUNT, BRUTE, TASER }

const TEXTURES: Dictionary[Kind, Texture2D] = {
	Kind.GRUNT: preload("res://assets/guard.png"),
	Kind.BRUTE: preload("res://assets/jailer.png"),
	Kind.TASER: preload("res://assets/guard_taser.png"),
}
## Size of the art compared with the enemy's radius.
const DRAW_SCALE := 3.1
const APPEAR_TIME := 0.4
const SQUASH_TIME := 0.15
const TASER_RANGE := 300.0
const TASER_REACH := 360.0
const TASER_WIDTH := 10.0
const TASER_AIM_TIME := 0.8
## The aim stops following the player this long before firing, so it can be dodged.
const TASER_LOCK_TIME := 0.3
const TASER_COOLDOWN := 2.4
## Damage to an obstacle that blocks the shot. A full swing of the ball does 1.
const TASER_OBSTACLE_DAMAGE := 1.0

@export var speed := 120.0
@export var acceleration := 700.0
@export var health := 45.0
@export var radius := 16.0
@export var color := Color("ef476f")
@export var score := 1
## Speed at which the enemy bounces away after hurting the player.
@export var recoil_speed := 450.0

var target: Player
var arena: Arena
var kind := Kind.GRUNT
var last_impact := Vector2.ZERO
var _stun := APPEAR_TIME
var _appear := APPEAR_TIME
var _flash := 0.0
var _squash := 0.0
var _facing := 0.0
var _aim := 0.0
var _aim_direction := Vector2.RIGHT
var _cooldown := 0.6


func _ready() -> void:
	($Shape.shape as CircleShape2D).radius = radius


## Call before adding to the tree.
func setup(new_kind: Kind) -> void:
	kind = new_kind
	match kind:
		Kind.BRUTE:
			speed = 75.0
			health = 160.0
			radius = 30.0
			mass = 4.0
			color = Color("9b5de5")
			score = 3
		Kind.TASER:
			speed = 105.0
			radius = 17.0
			color = Color("f4a934")
			score = 2


func get_texture() -> Texture2D:
	return TEXTURES[kind]


## Acceleration for the ground underfoot. Wet floors are slippery.
func _grip() -> float:
	return acceleration * (Arena.WET_GRIP if arena.is_wet(global_position) else 1.0)


func _physics_process(delta: float) -> void:
	# Freed at the end of the frame, so there can be one more tick after dying.
	if health <= 0.0:
		return
	_stun = maxf(_stun - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_appear = maxf(_appear - delta, 0.0)
	_squash = maxf(_squash - delta / SQUASH_TIME, 0.0)
	queue_redraw()
	if _stun > 0.0 or target == null or target.health <= 0:
		return
	if kind == Kind.TASER and _use_taser(delta):
		return
	var direction := global_position.direction_to(target.global_position)
	var heading := arena.steer(global_position, target.global_position, radius)
	linear_velocity = linear_velocity.move_toward(heading * speed, _grip() * delta)
	if global_position.distance_to(target.global_position) < radius + Player.RADIUS + 4.0:
		if target.take_hit(global_position):
			linear_velocity = -direction * recoil_speed
			_stun = 0.5


## Returns true while busy aiming, when the guard should stand still.
func _use_taser(delta: float) -> bool:
	_cooldown = maxf(_cooldown - delta, 0.0)
	var to_target := target.global_position - global_position
	if _aim <= 0.0:
		if to_target.length() > TASER_RANGE or not arena.is_clear(global_position, target.global_position):
			return false
		# In range. Hold this distance until the taser has recharged.
		linear_velocity = linear_velocity.move_toward(Vector2.ZERO, acceleration * delta)
		if _cooldown <= 0.0:
			_aim = TASER_AIM_TIME
			_aim_direction = to_target.normalized()
			taser_aimed.emit()
		return true
	linear_velocity = linear_velocity.move_toward(Vector2.ZERO, acceleration * delta)
	_aim -= delta
	if _aim > TASER_LOCK_TIME:
		_aim_direction = to_target.normalized()
	elif _aim <= 0.0:
		_fire_taser()
	return true


## Where a shot would stop: at an obstacle, the player's ball, or full reach.
func _shot_end(from: Vector2) -> Vector2:
	var to := arena.clip(from, from + _aim_direction * TASER_REACH)
	var ball := target.ball.global_position
	if from.distance_to(ball) > Ball.RADIUS:
		var hit := Geometry2D.segment_intersects_circle(from, to, ball, Ball.RADIUS)
		if hit >= 0.0:
			return from.lerp(to, hit)
	return to


func _fire_taser() -> void:
	_cooldown = TASER_COOLDOWN
	var from := global_position + _aim_direction * radius
	var to := _shot_end(from)
	var hit_player := false
	var closest := Geometry2D.get_closest_point_to_segment(target.global_position, from, to)
	if closest.distance_to(target.global_position) < Player.RADIUS + TASER_WIDTH:
		to = target.global_position
		hit_player = true
		target.take_shock()
	taser_fired.emit(from, to)
	if target.ball.global_position.distance_to(to) < Ball.RADIUS + 2.0:
		target.ball.block_shot(_aim_direction)
	elif not hit_player:
		arena.damage_obstacle(to, TASER_OBSTACLE_DAMAGE)


func take_hit(damage: float, impact: Vector2) -> void:
	if health <= 0.0:
		return
	health -= damage
	last_impact = impact
	_stun = 0.5
	_aim = 0.0
	_flash = 0.12
	_squash = 1.0
	apply_central_impulse(impact * 0.4)
	if health <= 0.0:
		killed.emit(self)
		queue_free()


## Knocks the enemy back without hurting it. Heavier ones move less.
func push(impulse: Vector2) -> void:
	if impulse == Vector2.ZERO:
		return
	linear_velocity += impulse / sqrt(mass)
	_stun = maxf(_stun, 0.5)
	_aim = 0.0


func _draw() -> void:
	var size := radius * (1.0 - _appear / APPEAR_TIME)
	if target and _stun <= 0.0:
		_facing = global_position.angle_to_point(target.global_position)
	if _aim > 0.0:
		_facing = _aim_direction.angle()
		_draw_aim()
	var tint := Color.WHITE
	if _flash > 0.0:
		tint = Color(1.5, 1.5, 1.5) if Juice.reduce_flash else Color(4, 4, 4)
	draw_circle(Vector2(4, 6), size * 1.15, Color(0, 0, 0, 0.3))
	Stamp.draw(self, get_texture(), size * DRAW_SCALE, _facing, tint, last_impact.angle(),
		Vector2(1.0 - 0.3 * _squash, 1.0 + 0.2 * _squash))
	if kind == Kind.TASER and _appear <= 0.0:
		_draw_spark()


## A live taser, so that these guards stand out by shape and not only by colour.
func _draw_spark() -> void:
	var tip := Vector2.from_angle(_facing) * (radius + 9.0)
	for i in 4:
		var point := Vector2.from_angle(_facing + PI / 4.0 + i * PI / 2.0) * 11.0
		draw_line(tip - point, tip + point, Color("1a1a24"), 7.0, true)
	for i in 4:
		var point := Vector2.from_angle(_facing + PI / 4.0 + i * PI / 2.0) * 9.5
		draw_line(tip - point, tip + point, Color("7df9ff"), 3.5, true)


## A warning line that thickens and brightens as the taser charges.
func _draw_aim() -> void:
	var tip := _aim_direction * (radius + 9.0)
	var charge := 1.0 - _aim / TASER_AIM_TIME
	var end := _shot_end(global_position + _aim_direction * radius) - global_position
	draw_line(tip, end, Color("7df9ff", 0.45 + 0.45 * charge), 3.0 + 3.0 * charge, true)
	draw_circle(tip, 3.0 + 6.0 * charge, Color("7df9ff", 0.5))

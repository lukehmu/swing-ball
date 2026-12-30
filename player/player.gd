class_name Player
extends CharacterBody2D
## Moves the player, spins the ball and keeps the ball within chain length.

signal hurt
signal shocked
signal died
signal launched(heading: Vector2)
signal launch_armed
signal spin_recovered
signal chain_snapped_taut(jerk: float)

const TEXTURE := preload("res://assets/player.png")
const RADIUS := 18.0
## How far the right stick must be pushed to take hold of the ball.
const AIM_THRESHOLD := 0.5
## Turning the stick faster than this, in radians a second, spins the ball.
const AIM_TURN := 2.5
## How far ahead of the ball the player hauls the chain while spinning, in radians.
const PULL_LEAD := 0.6
## How quickly the player turns round.
const TURN_RATE := 22.0
const DRAW_SIZE := 60.0
const SHAKE_PIXELS := 24.0
const SKID_SPACING := 9.0
const SKID_LIFE := 0.6
const RING_RADIUS := 34.0
const RING_PULSE_TIME := 0.4
const SPIN_RING_RADIUS := 43.0

@export var ball: Ball

@export_group("Movement")
@export var move_speed := 270.0
## How sharply velocity follows input. Lower feels heavier.
@export var grip := 10.0
## Grip while spinning the ball.
@export var spin_grip := 5.0

@export_group("Chain")
@export var chain_length := 170.0
@export var spin_acceleration := 1500.0
@export var max_spin_speed := 1050.0
## Share of the chain's pull felt by the player. 0 is rooted, 1 is weightless.
@export_range(0.0, 1.0) var pull_on_player := 0.3
## How much the ball scrapes along the floor. Less while it is being swung or is flying.
@export var drag_damp := 3.0
@export var swing_damp := 0.8

@export_group("Spin meter")
## Seconds of spinning in a full meter.
@export var spin_drain_time := 2.5
## Seconds to refill an empty meter.
@export var spin_refill_time := 1.8
## After running dry, the meter must refill this far before spinning again.
@export_range(0.0, 1.0) var spin_recovery := 0.35

## The stamina power-up refills the meter this many times faster.
@export var boost_refill := 4.0
@export var boost_time := 6.0

@export_group("Launch")
## Boost to the ball's speed on letting go of spin. The chain then tows the player.
@export_range(0.0, 2.0) var launch_strength := 1.2
## The ball must be moving at least this fast to launch the player.
@export var min_launch_speed := 600.0
## How long the ball tows the player, who cannot be hurt meanwhile.
@export var launch_time := 0.55
@export var launch_grip := 6.0
## Like pull_on_player, but while being towed.
@export_range(0.0, 1.0) var launch_pull := 1.0

@export_group("Health")
@export var max_health := 5
@export var invulnerable_time := 1.0
## How long a taser freezes the player, and how long before another can.
@export var shock_time := 0.7
@export var shock_immunity := 2.5

var health: int
var arena: Arena
## What is left in the spin meter, from 0 to 1.
var spin_energy := 1.0
## How hard the chain is pulling, from 0 to 1. For drawing only.
var tension := 0.0
## Where the player grips the chain, relative to their middle.
var hand := Vector2.ZERO
var _facing := 0.0
var _invulnerable := 0.0
var _launch := 0.0
var _was_spinning := false
var _aiming := false
var _aim_angle := 0.0
var _aim_turn := 0.0
var _spin_exhausted := false
var _boost := 0.0
var _shock := 0.0
var _shock_immunity := 0.0
var _spin_needs_release := false
var _chain_was_slack := true
var _trauma := 0.0
var _kick := Vector2.ZERO
var _shake_time := 0.0
var _noise := FastNoiseLite.new()
var _skids: Array[Dictionary] = []
var _ring_pulse := 0.0

@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	health = max_health
	_noise.frequency = 1.0


func _process(delta: float) -> void:
	_update_camera(Juice.real_delta(delta))
	_update_skids(delta)
	_ring_pulse = maxf(_ring_pulse - delta / RING_PULSE_TIME, 0.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_boost = maxf(_boost - delta, 0.0)
	_shock = maxf(_shock - delta, 0.0)
	_shock_immunity = maxf(_shock_immunity - delta, 0.0)
	var input := Vector2.ZERO
	var spin := 0.0
	var holding := false
	if _shock > 0.0:
		# Losing hold of the ball this way must not count as a launch.
		_was_spinning = false
		_aiming = false
	elif health > 0:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		spin = _limit_spin(_read_spin(delta), delta)
		holding = spin != 0.0 or (_aiming and not _spin_exhausted)
		if _was_spinning and not holding:
			_launch_player()
		_was_spinning = holding
	_launch = maxf(_launch - delta, 0.0)
	var current_grip := grip
	if _launch > 0.0:
		current_grip = launch_grip
	elif spin != 0.0:
		current_grip = spin_grip
	if arena and arena.is_wet(global_position):
		current_grip *= Arena.WET_GRIP
	velocity = velocity.lerp(input * move_speed, 1.0 - exp(-current_grip * delta))
	if spin != 0.0:
		_spin_ball(spin, delta)
	ball.linear_damp = swing_damp if holding or _launch > 0.0 else drag_damp
	_turn(input, spin, holding, delta)
	_apply_chain(delta)
	_update_armed(holding)
	move_and_slide()


## The spin asked for, from -1 to 1. Circling the right stick swings the ball round
## with it. Holding the stick still brings the ball to that side and keeps it there.
func _read_spin(delta: float) -> float:
	var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if aim.length() < AIM_THRESHOLD:
		_aiming = false
		return Input.get_axis("spin_ccw", "spin_cw")
	if not _aiming:
		_aiming = true
		_aim_angle = aim.angle()
		_aim_turn = 0.0
	var turn := angle_difference(_aim_angle, aim.angle()) / delta
	_aim_angle = aim.angle()
	# Sticks report less often than the physics ticks, so smooth it out.
	_aim_turn = lerpf(_aim_turn, turn, 1.0 - exp(-12.0 * delta))
	if absf(_aim_turn) > AIM_TURN:
		return signf(_aim_turn)
	var offset := ball.global_position - global_position
	var swing := offset.cross(ball.linear_velocity - velocity) / maxf(offset.length_squared(), 1.0)
	var push := clampf(angle_difference(offset.angle(), _aim_angle) * 3.0 - swing * 1.1, -1.0, 1.0)
	return push if absf(push) > 0.1 else 0.0


## Drains or refills the meter. Returns the spin allowed, which is 0 once it runs dry.
func _limit_spin(wanted: float, delta: float) -> float:
	if wanted == 0.0:
		_spin_needs_release = false
	if wanted != 0.0 and not _spin_exhausted and not _spin_needs_release:
		spin_energy = maxf(spin_energy - absf(wanted) * delta / spin_drain_time, 0.0)
		if spin_energy > 0.0:
			return wanted
		_spin_exhausted = true
		_spin_needs_release = true
		return 0.0
	var refill := boost_refill if _boost > 0.0 else 1.0
	spin_energy = minf(spin_energy + refill * delta / spin_refill_time, 1.0)
	if _spin_exhausted and spin_energy >= spin_recovery:
		_spin_exhausted = false
		spin_recovered.emit()
	return 0.0


func _spin_ball(direction: float, delta: float) -> void:
	var offset := ball.global_position - global_position
	var outward := offset.normalized()
	# With +y pointing down, orthogonal() is anticlockwise on screen.
	var tangent := -outward.orthogonal() * signf(direction)
	var speed := (ball.linear_velocity - velocity).dot(tangent)
	if speed >= max_spin_speed:
		return
	# Haul it towards a point ahead of it at the chain's full reach. A slack chain
	# is drawn tight first, and the ball always trails behind the pull.
	var lead := outward.rotated(PULL_LEAD * signf(direction)) * chain_length
	var pull := (lead - offset).normalized() * absf(direction)
	ball.linear_velocity += pull * minf(spin_acceleration * delta, max_spin_speed - speed)


## Swinging, the player leans ahead of the ball with both hands on the chain.
## Walking, they face the way they are going and haul it along behind them.
func _turn(input: Vector2, spin: float, holding: bool, delta: float) -> void:
	var goal := _facing
	var grip_at := Vector2.ZERO
	if holding:
		goal = global_position.angle_to_point(ball.global_position) + PULL_LEAD * spin
		grip_at = Vector2.from_angle(_facing) * RADIUS
	elif _launch > 0.0:
		goal = global_position.angle_to_point(ball.global_position)
		grip_at = Vector2.from_angle(_facing) * RADIUS
	elif input != Vector2.ZERO:
		goal = input.angle()
	var ease_in := 1.0 - exp(-TURN_RATE * delta)
	_facing = lerp_angle(_facing, goal, ease_in)
	hand = hand.lerp(grip_at, ease_in)


## Lets the ball fly. The player only moves once the chain drags them along.
func _launch_player() -> void:
	if ball.linear_velocity.length() < min_launch_speed:
		return
	ball.linear_velocity *= launch_strength
	_launch = launch_time
	launched.emit(ball.linear_velocity.normalized())


## Lights the ball's rim while letting go of spin would launch the player.
func _update_armed(spinning: bool) -> void:
	var armed := spinning and ball.linear_velocity.length() >= min_launch_speed
	if armed and not ball.armed:
		launch_armed.emit()
	ball.armed = armed


## Limits how fast the ball may move outward so that it stops at the chain's end.
func _apply_chain(delta: float) -> void:
	tension = lerpf(tension, 0.0, 1.0 - exp(-12.0 * delta))
	var offset := ball.global_position - global_position
	var distance := offset.length()
	if distance < 0.001:
		return
	var outward := offset / distance
	ball.chain_angle = (-outward).angle()
	var slack := chain_length - distance
	if slack > 15.0:
		_chain_was_slack = true
	var allowed := slack / delta if slack > 0.0 else slack * 12.0
	var excess := (ball.linear_velocity - velocity).dot(outward) - allowed
	if excess <= 0.0:
		return
	if _chain_was_slack and slack <= 15.0:
		_chain_was_slack = false
		if excess > 150.0:
			chain_snapped_taut.emit(excess)
	# Pull as an acceleration, so that it does not depend on the tick rate.
	tension = maxf(tension, clampf(excess / delta / 5000.0, 0.0, 1.0))
	# If the ball is snagged and the chain stretches, the player takes the strain.
	var pull := lerpf(pull_on_player, launch_pull, minf(_launch / 0.15, 1.0))
	var share := lerpf(pull, 1.0, clampf(-slack / 40.0, 0.0, 1.0))
	ball.linear_velocity -= outward * excess * (1.0 - share)
	velocity += outward * excess * share
	if _launch > 0.0:
		# Being towed, the player must never outrun the ball.
		velocity = velocity.limit_length(ball.linear_velocity.length())


## Returns whether the hit landed.
func take_hit(from: Vector2) -> bool:
	if _invulnerable > 0.0 or _launch > 0.0 or health <= 0:
		return false
	health -= 1
	_ring_pulse = 1.0
	_invulnerable = invulnerable_time
	var away := from.direction_to(global_position)
	velocity += away * 500.0
	shake(0.7)
	kick(away * 10.0)
	hurt.emit()
	if health <= 0:
		died.emit()
	return true


## False if the power-up would be wasted, so that it stays on the floor.
func can_use(kind: Pickup.Kind) -> bool:
	if health <= 0:
		return false
	return kind != Pickup.Kind.HEALTH or health < max_health


func use_pickup(kind: Pickup.Kind) -> void:
	match kind:
		Pickup.Kind.HEALTH:
			health = mini(health + 1, max_health)
			_ring_pulse = 1.0
		Pickup.Kind.STAMINA:
			_boost = boost_time


## Freezes the player without hurting them.
func take_shock() -> void:
	if _shock_immunity > 0.0 or _launch > 0.0 or health <= 0:
		return
	_shock = shock_time
	_shock_immunity = shock_time + shock_immunity
	shake(0.6)
	shocked.emit()


## Knocks the player about without hurting them.
func push(impulse: Vector2) -> void:
	velocity += impulse


## Adds camera shake from 0 to 1. Several small hits cannot pile up to the maximum.
func shake(amount: float) -> void:
	_trauma = minf(maxf(_trauma, amount) + 0.05, 1.0)


## Moves the player and the camera at once, as on entering a new room.
func teleport(at: Vector2) -> void:
	global_position = at
	velocity = Vector2.ZERO
	_launch = 0.0
	_skids.clear()
	_camera.reset_smoothing()


func zoom_camera(amount: float) -> void:
	create_tween().tween_property(_camera, "zoom", Vector2.ONE * amount, 0.4).set_trans(Tween.TRANS_SINE)


## Shoves the camera, which then springs back.
func kick(offset: Vector2) -> void:
	_kick = (_kick + offset).limit_length(18.0)


func _update_camera(real_delta: float) -> void:
	_shake_time += real_delta
	_trauma = maxf(_trauma - 1.6 * real_delta, 0.0)
	_kick *= exp(-18.0 * real_delta)
	var wobble := Vector2(
		_noise.get_noise_2d(0.0, _shake_time * 14.0),
		_noise.get_noise_2d(100.0, _shake_time * 14.0))
	_camera.offset = (wobble * _trauma * _trauma * SHAKE_PIXELS + _kick) * Juice.shake_scale


## Two scuff lines on the floor from the player's heels as the ball drags them.
func _update_skids(delta: float) -> void:
	for skid in _skids:
		skid.age += delta
	_skids = _skids.filter(func(skid: Dictionary) -> bool: return skid.age < SKID_LIFE)
	if _launch <= 0.0 or velocity.length() < 150.0:
		return
	var heel := velocity.normalized().orthogonal() * 9.0
	if _skids.is_empty() or (_skids[-1].at as Vector2).distance_to(global_position - heel) > SKID_SPACING:
		_skids.append({at = global_position + heel, age = 0.0})
		_skids.append({at = global_position - heel, age = 0.0})


func _draw() -> void:
	for skid in _skids:
		var left: float = 1.0 - skid.age / SKID_LIFE
		draw_circle(skid.at - global_position, 5.0 * left, Color(0.55, 0.58, 0.7, 0.5 * left))
	draw_circle(Vector2(4, 6), RADIUS + 4.0, Color(0, 0, 0, 0.3))
	var color := Color.WHITE
	if health <= 0:
		color = Color(0.45, 0.45, 0.5)
	elif _launch > 0.0:
		color = Color(1.4, 1.3, 0.9)
	elif _invulnerable > 0.0:
		if Juice.reduce_flash:
			color.a = 0.5
		elif fmod(_invulnerable, 0.2) > 0.1:
			color = Color(3, 3, 3)
	var axis := velocity.angle()
	var stretch := Vector2.ONE
	if _launch > 0.0:
		var amount := _launch / launch_time
		stretch = Vector2(1.0 + 0.3 * amount, 1.0 - 0.2 * amount)
	Stamp.draw(self, TEXTURE, DRAW_SIZE, _facing, color, axis, stretch)
	_draw_health_ring()
	_draw_spin_ring()
	if _shock > 0.0:
		_draw_sparks()


## One segment per point of health, emptying clockwise from the top.
func _draw_health_ring() -> void:
	var ratio := float(health - 1) / maxf(max_health - 1, 1)
	var full := Color("ffd166").lerp(Color("06d6a0"), ratio * 2.0 - 1.0)
	if ratio < 0.5:
		full = Color("ef476f").lerp(Color("ffd166"), ratio * 2.0)
	var radius := RING_RADIUS + 8.0 * _ring_pulse
	var step := TAU / max_health
	var gap := 0.14
	for i in max_health:
		var start := -PI / 2.0 + i * step + gap / 2.0
		var end := start + step - gap
		draw_arc(Vector2.ZERO, radius, start, end, 12, Color("12131a"), 7.0, true)
		if i >= max_health - health:
			draw_arc(Vector2.ZERO, radius, start, end, 12, full, 4.0, true)
		else:
			draw_arc(Vector2.ZERO, radius, start, end, 12, Color("3a3d4a"), 4.0, true)


## Shrinks as the spin meter drains. Hidden when full, red until it can be used again.
func _draw_spin_ring() -> void:
	if health <= 0:
		return
	if _boost > 0.0:
		# A thin outer line counts down the stamina power-up.
		draw_arc(Vector2.ZERO, SPIN_RING_RADIUS + 7.0, -PI / 2.0, -PI / 2.0 + TAU * _boost / boost_time, 48, Color("3a86ff"), 2.5, true)
	elif spin_energy >= 1.0:
		return
	var color := Color("e8f7ff")
	if _spin_exhausted:
		color = Color("ef476f")
	elif _boost > 0.0:
		color = Color("8ecbff")
	draw_arc(Vector2.ZERO, SPIN_RING_RADIUS, 0.0, TAU, 48, Color(0.07, 0.07, 0.1, 0.6), 6.0, true)
	if spin_energy > 0.0:
		draw_arc(Vector2.ZERO, SPIN_RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * spin_energy, 48, color, 4.0, true)


## Jagged arcs crawling over a shocked player.
func _draw_sparks() -> void:
	for i in 5:
		var points := PackedVector2Array()
		var angle := randf() * TAU
		for step in 4:
			points.append(Vector2.from_angle(angle + step * 0.35) * randf_range(RADIUS * 0.7, RADIUS * 1.9))
		draw_polyline(points, Color("7df9ff"), 2.5, true)

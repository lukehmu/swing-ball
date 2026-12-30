class_name Clutter
extends RigidBody2D
## Loose junk to knock about. The ball and the guards plough straight through it.
## Flung hard into a guard, it hurts.

signal broke(clutter: Clutter)

enum Kind { POT, STOOL, BUCKET }

const TEXTURES: Dictionary[Kind, Texture2D] = {
	Kind.POT: preload("res://assets/pot.png"),
	Kind.STOOL: preload("res://assets/stool.png"),
	Kind.BUCKET: preload("res://assets/bucket.png"),
}
const COLORS: Dictionary[Kind, Color] = {
	Kind.POT: Color("c8683c"),
	Kind.STOOL: Color("b07a45"),
	Kind.BUCKET: Color("a9afc0"),
}
## Hard knocks each one survives.
const LIVES: Dictionary[Kind, int] = { Kind.POT: 0, Kind.STOOL: 1, Kind.BUCKET: 2 }
const LAYER := 16
## Walls, the ball, guards and other clutter.
const MASK := 1 | 4 | 8 | LAYER
## A change of speed smaller than this does no harm.
const KNOCK_SPEED := 280.0
## Moving at least this fast, it hurts a guard.
const HARM_SPEED := 330.0
const DAMAGE_PER_SPEED := 0.03
const MAX_SPEED := 1300.0
## Gap between knocks, so that one collision only counts once.
const KNOCK_GAP := 0.1

var kind := Kind.POT
var radius := 16.0
var player: Player
var _lives := 0
var _previous := Vector2.ZERO
var _gap := 0.0


func _init(new_kind := Kind.POT) -> void:
	kind = new_kind
	radius = 18.0 if kind == Kind.STOOL else 16.0
	_lives = LIVES[kind]
	mass = 0.4
	linear_damp = 1.8
	angular_damp = 1.5
	collision_layer = LAYER
	collision_mask = MASK
	contact_monitor = true
	max_contacts_reported = 4
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.6
	physics_material_override.friction = 0.4


func _ready() -> void:
	var circle := CircleShape2D.new()
	circle.radius = radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	rotation = randf() * TAU
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_gap = maxf(_gap - delta, 0.0)
	linear_velocity = linear_velocity.limit_length(MAX_SPEED)
	# The player shoves it aside on foot, instead of being blocked by it.
	if player:
		var offset := global_position - player.global_position
		var overlap := radius + Player.RADIUS - offset.length()
		if overlap > 0.0:
			linear_velocity = linear_velocity.lerp(offset.normalized() * maxf(player.velocity.length(), 120.0), 0.5)
	_previous = linear_velocity


## Sends it flying, as from a shock wave.
func push(impulse: Vector2) -> void:
	if impulse == Vector2.ZERO:
		return
	linear_velocity += impulse
	angular_velocity = randf_range(-12.0, 12.0)


func smash() -> void:
	if is_queued_for_deletion():
		return
	broke.emit(self)
	queue_free()


func _on_body_entered(body: Node) -> void:
	var enemy := body as Enemy
	if enemy and _previous.length() > HARM_SPEED:
		enemy.take_hit(_previous.length() * DAMAGE_PER_SPEED, _previous * 0.5)
		smash()
		return
	if _gap > 0.0 or (linear_velocity - _previous).length() < KNOCK_SPEED:
		return
	_gap = KNOCK_GAP
	_lives -= 1
	angular_velocity = randf_range(-20.0, 20.0)
	if _lives < 0:
		smash()


func _draw() -> void:
	draw_circle(Vector2(3, 5).rotated(-rotation), radius + 1.0, Color(0, 0, 0, 0.3))
	Stamp.draw(self, TEXTURES[kind], radius * 2.0 / 0.9, 0.0)

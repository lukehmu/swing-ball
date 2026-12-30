class_name Pickup
extends Node2D
## A power-up dropped by an enemy. Drifts to a nearby player and expires if left.

signal collected(pickup: Pickup)

enum Kind { HEALTH, STAMINA }

const COLORS: Dictionary[Kind, Color] = {
	Kind.HEALTH: Color("06d6a0"),
	Kind.STAMINA: Color("3a86ff"),
}
const TEXTURES: Dictionary[Kind, Texture2D] = {
	Kind.HEALTH: preload("res://assets/pickup_health.png"),
	Kind.STAMINA: preload("res://assets/pickup_stamina.png"),
}
const RADIUS := 15.0
const DRAW_SIZE := 56.0
const FADE_TIME := 2.0

@export var lifetime := 9.0
@export var magnet_range := 110.0
@export var magnet_speed := 260.0

var kind := Kind.HEALTH
var target: Player
var _age := 0.0


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age >= lifetime:
		queue_free()
		return
	if not target.can_use(kind):
		return
	var distance := global_position.distance_to(target.global_position)
	if distance < RADIUS + Player.RADIUS + 6.0:
		collect()
	elif distance < magnet_range:
		global_position = global_position.move_toward(target.global_position, magnet_speed * delta)


## Gives the player its effect, if it would do any good.
func collect() -> void:
	if not target.can_use(kind):
		return
	target.use_pickup(kind)
	collected.emit(self)
	queue_free()


func _draw() -> void:
	var color := COLORS[kind]
	# Pop in, bob gently, then shrink away as time runs out.
	var size := minf(_age / 0.15, 1.0) * clampf((lifetime - _age) / FADE_TIME, 0.0, 1.0)
	size *= 1.0 + 0.08 * sin(_age * 6.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * maxf(size, 0.01))
	draw_circle(Vector2.ZERO, RADIUS + 18.0, Color(color, 0.2))
	draw_circle(Vector2.ZERO, RADIUS + 12.0, Color(color, 0.45))
	draw_arc(Vector2.ZERO, RADIUS + 12.0, 0.0, TAU, 40, Color.WHITE, 3.0, true)
	Stamp.draw(self, TEXTURES[kind], DRAW_SIZE * maxf(size, 0.01), 0.0)

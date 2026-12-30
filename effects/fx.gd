class_name Fx
extends Node2D
## Short-lived rings, taser bolts, flung corpses and particles, drawn beneath the actors.

var _rings: Array[Dictionary] = []
var _corpses: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []


func _process(delta: float) -> void:
	if _rings.is_empty() and _corpses.is_empty() and _bolts.is_empty():
		return
	for item: Dictionary in _rings + _corpses + _bolts:
		item.age += delta
	for corpse in _corpses:
		corpse.at += corpse.velocity * delta
		corpse.velocity *= exp(-4.0 * delta)
	_rings = _rings.filter(_is_alive)
	_corpses = _corpses.filter(_is_alive)
	_bolts = _bolts.filter(_is_alive)
	queue_redraw()


func _is_alive(item: Dictionary) -> bool:
	return item.age < item.life


func ring(at: Vector2, color: Color, from: float, to: float, life: float) -> void:
	_rings.append({at = at, color = color, from = from, to = to, life = life, age = 0.0})


## A jagged electric line that fades out.
func bolt(from: Vector2, to: Vector2) -> void:
	var points := PackedVector2Array([from])
	var side := from.direction_to(to).orthogonal()
	var steps := maxi(int(from.distance_to(to) / 22.0), 2)
	for i in range(1, steps):
		points.append(from.lerp(to, float(i) / steps) + side * randf_range(-11.0, 11.0))
	points.append(to)
	_bolts.append({points = points, life = 0.28, age = 0.0})


func corpse(at: Vector2, velocity: Vector2, texture: Texture2D, size: float) -> void:
	_corpses.append({at = at, velocity = velocity, texture = texture, size = size, turn = randf() * TAU, life = 0.45, age = 0.0})


## Sprays particles around a direction. Speed sets how far they fly.
func burst(at: Vector2, direction: Vector2, speed: float, color: Color, amount: int, spread := 35.0) -> void:
	var particles := CPUParticles2D.new()
	particles.position = at
	particles.amount = amount
	particles.color = color
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = 0.5
	particles.direction = direction
	particles.spread = spread
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = speed * 0.3
	particles.initial_velocity_max = speed * 0.9
	particles.damping_min = 300.0
	particles.damping_max = 300.0
	particles.scale_amount_min = 4.0
	particles.scale_amount_max = 9.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	particles.scale_amount_curve = shrink
	particles.finished.connect(particles.queue_free)
	add_child(particles)
	particles.emitting = true


func _draw() -> void:
	for item in _bolts:
		var left: float = 1.0 - item.age / item.life
		draw_polyline(item.points, Color("7df9ff", 0.35 * left), 12.0, true)
		draw_polyline(item.points, Color(1, 1, 1, left), 3.5, true)
	for item in _corpses:
		var left: float = 1.0 - item.age / item.life
		Stamp.draw(self, item.texture, item.size * sqrt(left), item.turn + 9.0 * item.age, Color.WHITE, 0.0, Vector2.ONE, item.at)
	for item in _rings:
		var progress: float = item.age / item.life
		var radius := lerpf(item.from, item.to, ease(progress, 0.4))
		draw_arc(item.at, radius, 0.0, TAU, 40, Color(item.color, 0.7 * (1.0 - progress)), 4.0, true)

class_name Obstacle
extends StaticBody2D
## Something solid on the arena floor that the ball can smash. Pillars crack and
## glow first. Crates and powder barrels go in one hit.

signal broke(obstacle: Obstacle)

enum Kind { PILLAR, CRATE, BARREL }

const TEXTURES: Dictionary[Kind, Texture2D] = {
	Kind.PILLAR: preload("res://assets/pillar.png"),
	Kind.CRATE: preload("res://assets/crate.png"),
	Kind.BARREL: preload("res://assets/barrel.png"),
}
const TEXTURE_CRACKED := preload("res://assets/pillar_cracked.png")
## How much of its image each object fills.
const FILL: Dictionary[Kind, float] = { Kind.PILLAR: 0.88, Kind.CRATE: 0.85, Kind.BARREL: 0.9 }
const MAX_CRACKS := 12
const GLOW_TIME := 0.5
## How many full-strength hits a pillar of LARGE_RADIUS takes. Smaller ones take fewer.
const PILLAR_TOUGHNESS := 3.0
const LARGE_RADIUS := 45.0

var kind := Kind.PILLAR
var radius := LARGE_RADIUS
var toughness := PILLAR_TOUGHNESS
var _cracks: Array[PackedVector2Array] = []
var _glow := 0.0
var _damage := 0.0


func _init(new_kind := Kind.PILLAR, new_radius := LARGE_RADIUS) -> void:
	kind = new_kind
	radius = new_radius
	toughness = PILLAR_TOUGHNESS * radius / LARGE_RADIUS if kind == Kind.PILLAR else 0.05


func _ready() -> void:
	var circle := CircleShape2D.new()
	circle.radius = radius
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	set_process(false)


func _process(delta: float) -> void:
	_glow = maxf(_glow - delta / GLOW_TIME, 0.0)
	queue_redraw()
	if _glow == 0.0:
		set_process(false)


## Strength runs from 0 to 1. Returns whether this hit broke it.
func take_hit(at: Vector2, strength: float) -> bool:
	if _damage >= toughness:
		return false
	_damage += strength
	if _damage >= toughness:
		broke.emit(self)
		queue_free()
		return true
	if kind == Kind.PILLAR:
		_glow = maxf(_glow, 0.4 + 0.6 * strength)
		if _cracks.size() < MAX_CRACKS:
			_add_crack((at - global_position).angle(), lerpf(0.3, 0.65, strength))
		set_process(true)
	return false


## A jagged line running inwards from the edge.
func _add_crack(angle: float, depth: float) -> void:
	var points := PackedVector2Array()
	for i in 5:
		var along := i / 4.0
		var wobble := 0.0 if i == 0 else randf_range(-0.16, 0.16)
		points.append(Vector2.from_angle(angle + wobble) * radius * (1.0 - along * depth))
	_cracks.append(points)


func _draw() -> void:
	draw_circle(Vector2(0.2, 0.27) * radius, radius * 1.07, Color(0, 0, 0, 0.3))
	var texture := TEXTURES[kind]
	# One more good hit will bring a pillar down once it looks like this.
	if kind == Kind.PILLAR and _damage >= toughness * 0.6:
		texture = TEXTURE_CRACKED
	var tint := Color.WHITE.lerp(Color(1.7, 1.45, 1.0), _glow)
	Stamp.draw(self, texture, radius * 2.0 / FILL[kind], 0.0, tint)
	for crack in _cracks:
		draw_polyline(crack, Color("1a1a24"), 2.0 + 2.0 * _damage / toughness, true)
	if _glow > 0.0:
		draw_arc(Vector2.ZERO, radius + 2.0, 0.0, TAU, 48, Color("ffd166", 0.7 * _glow), 4.0, true)

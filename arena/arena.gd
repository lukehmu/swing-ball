class_name Arena
extends Node2D
## Builds the walls and obstacles, and keeps the marks left on the floor.

signal obstacle_broke(obstacle: Obstacle)
signal clutter_broke(clutter: Clutter)

const FLOOR := preload("res://assets/floor.png")
const WALL_STONE := preload("res://assets/wall.png")
const RUBBLE := preload("res://assets/rubble.png")
const PLANKS := preload("res://assets/planks.png")
const SHARDS := preload("res://assets/shards.png")
const FLOOR_SCALE := 0.4
const WALL_SCALE := 0.3
const SIZE := Vector2(2000, 1400)
const WALL := 60.0
const SMALL_PILLAR := 31.0
const CRATE_RADIUS := 27.0
const BARREL_RADIUS := 25.0
## Space left between obstacles, so that nobody gets stuck and the ball can swing.
const GAP := 115.0
## Kept clear in the middle of the room, where the player arrives.
const CLEARING := 230.0
const ROOM_OBSTACLES := 12
## Loose junk per room, left in small heaps.
const CLUTTER_HEAPS := 10
const HEAP_SIZE := 4
const MAX_RUBBLE := 80
## Share of normal grip left when standing in a puddle.
const WET_GRIP := 0.15
const WATER_RADIUS := 78.0
const YOLK_RADIUS := 34.0
const EGG_SPLAT := preload("res://assets/egg_splat.png")
const MAX_PUDDLES := 60
const PUDDLE_TIME := 14.0
## Puddles spread out at first and dry up at the end.
const PUDDLE_SPREAD := 0.35
const PUDDLE_DRY := 3.0
const MAX_SPLATS := 150
## Each room is lit a little differently.
const ROOM_TINTS: Array[Color] = [
	Color.WHITE, Color(0.9, 1.3, 1.1), Color(1.45, 1.1, 0.95), Color(1.2, 1.0, 1.5),
]
const FIRST_ROOM: Array[Vector2] = [
	Vector2(-520, -330), Vector2(520, -330), Vector2(-520, 330), Vector2(520, 330),
]

## Set by the main scene, so that clutter can be shoved aside.
var player: Player
var _walls: Array[Rect2] = []
var _splats: Array[Dictionary] = []
var _obstacles: Array[Obstacle] = []
var _rubble: Array[Dictionary] = []
var _clutter: Array[Clutter] = []
var _puddles: Array[Dictionary] = []
var _water := Node2D.new()
var _tint := Color.WHITE


func _ready() -> void:
	var half := SIZE / 2.0
	_walls = [
		Rect2(-half.x - WALL, -half.y - WALL, SIZE.x + WALL * 2.0, WALL),
		Rect2(-half.x - WALL, half.y, SIZE.x + WALL * 2.0, WALL),
		Rect2(-half.x - WALL, -half.y, WALL, SIZE.y),
		Rect2(half.x, -half.y, WALL, SIZE.y),
	]
	var body := StaticBody2D.new()
	add_child(body)
	for rect in _walls:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		_add_shape(body, shape, rect.get_center())
	# Its own layer, so that drying water does not redraw the whole floor.
	_water.draw.connect(_draw_water)
	add_child(_water)
	for at in FIRST_ROOM:
		_add_obstacle(at, Obstacle.Kind.PILLAR, Obstacle.LARGE_RADIUS)


func _physics_process(delta: float) -> void:
	if _puddles.is_empty():
		return
	for puddle in _puddles:
		puddle.age += delta
	_puddles = _puddles.filter(func(p: Dictionary) -> bool: return p.age < PUDDLE_TIME)
	_water.queue_redraw()


func spill(at: Vector2, direction: Vector2) -> void:
	var blobs: Array[Vector3] = [Vector3(0, 0, 0.78)]
	for i in 6:
		var offset := Vector2.from_angle(i * TAU / 6.0 + randf_range(-0.3, 0.3)) * randf_range(0.35, 0.6)
		blobs.append(Vector3(offset.x, offset.y, randf_range(0.36, 0.44)))
	_add_puddle({at = _inside(at + direction * 25.0, WATER_RADIUS), blobs = blobs, radius = WATER_RADIUS, age = 0.0})


## The nearest point that keeps something this wide off the walls.
func _inside(at: Vector2, margin: float) -> Vector2:
	var limit := SIZE / 2.0 - Vector2.ONE * margin
	return at.clamp(-limit, limit)


func splat_egg(at: Vector2) -> void:
	_add_puddle({at = _inside(at, YOLK_RADIUS), blobs = [], radius = YOLK_RADIUS, turn = randf() * TAU, age = 0.0})


func _add_puddle(puddle: Dictionary) -> void:
	_puddles.append(puddle)
	if _puddles.size() > MAX_PUDDLES:
		_puddles.pop_front()


func is_wet(at: Vector2) -> bool:
	return _puddles.any(func(p: Dictionary) -> bool:
		return at.distance_to(p.at) < _puddle_size(p) * 0.9)


func _puddle_size(puddle: Dictionary) -> float:
	return puddle.radius * ease(minf(puddle.age / PUDDLE_SPREAD, 1.0), 0.3) \
		* clampf((PUDDLE_TIME - puddle.age) / PUDDLE_DRY, 0.0, 1.0)


func _draw_water() -> void:
	# All the edges first, then the water, so that neighbouring puddles run together.
	for layer: Array in [[3.0, Color("26384f")], [0.0, Color("2b4a6b")]]:
		for puddle in _puddles:
			var size := _puddle_size(puddle)
			for blob: Vector3 in puddle.blobs:
				_water.draw_circle(puddle.at + Vector2(blob.x, blob.y) * size, blob.z * size + layer[0], layer[1])
	for puddle in _puddles:
		var size := _puddle_size(puddle)
		if puddle.blobs.is_empty():
			Stamp.draw(_water, EGG_SPLAT, size * 2.2, puddle.turn, Color.WHITE, 0.0, Vector2.ONE, puddle.at)
			continue
		var glint: Vector2 = puddle.at + Vector2(-0.1, -0.15) * size
		_water.draw_arc(glint, size * 0.42, PI * 1.1, PI * 1.45, 12, Color(0.8, 0.92, 1.0, 0.45), 3.0, true)
		_water.draw_circle(puddle.at + Vector2(0.3, 0.2) * size, size * 0.05, Color(0.8, 0.92, 1.0, 0.4))


## Clears the floor and lays out a new random room. Obstacles come in mirrored
## sets of two or four, so that a room looks planned.
func build_room(number: int) -> void:
	for obstacle in _obstacles:
		obstacle.queue_free()
	for clutter in _clutter:
		clutter.queue_free()
	_obstacles.clear()
	_clutter.clear()
	_puddles.clear()
	_splats.clear()
	_rubble.clear()
	_tint = ROOM_TINTS[(number - 1) % ROOM_TINTS.size()]
	var mirrors: Array[Vector2] = [Vector2(1, 1), Vector2(-1, -1)]
	if randf() < 0.5:
		mirrors.append_array([Vector2(1, -1), Vector2(-1, 1)])
	# One set of each to begin with, so that every room has some of everything.
	var sets: Array[Obstacle.Kind] = [Obstacle.Kind.PILLAR, Obstacle.Kind.CRATE, Obstacle.Kind.BARREL]
	for attempt in 200:
		if _obstacles.size() >= ROOM_OBSTACLES:
			break
		var kind: Obstacle.Kind = Obstacle.Kind.PILLAR
		if not sets.is_empty():
			kind = sets[0]
		elif randf() < 0.35:
			kind = Obstacle.Kind.CRATE
		var radius := _random_radius(kind)
		var limit := SIZE / 2.0 - Vector2.ONE * (radius + GAP)
		var at := Vector2(randf_range(-limit.x, limit.x), randf_range(-limit.y, limit.y))
		if _add_set(at, mirrors, kind, radius):
			sets.pop_front()
	scatter_clutter(CLEARING)
	queue_redraw()


## Leaves heaps of junk about, at least the given distance from the middle.
func scatter_clutter(clearing: float) -> void:
	for heap in CLUTTER_HEAPS:
		var middle := random_spawn(Vector2.ZERO, clearing + 60.0)
		for i in randi_range(2, HEAP_SIZE):
			var at := middle + Vector2.from_angle(i * TAU / HEAP_SIZE + randf_range(-0.3, 0.3)) * 30.0
			var clutter := Clutter.new(randi() % Clutter.Kind.size() as Clutter.Kind)
			clutter.position = at
			clutter.player = player
			clutter.broke.connect(_on_clutter_broke)
			add_child(clutter)
			_clutter.append(clutter)


func push_clutter(shock: Callable) -> void:
	for clutter in _clutter:
		clutter.push(shock.call(clutter.global_position))


func _random_radius(kind: Obstacle.Kind) -> float:
	match kind:
		Obstacle.Kind.CRATE:
			return CRATE_RADIUS
		Obstacle.Kind.BARREL:
			return BARREL_RADIUS
	return Obstacle.LARGE_RADIUS if randf() < 0.5 else SMALL_PILLAR


## Adds one obstacle per mirror image, or none at all if any would not fit.
func _add_set(at: Vector2, mirrors: Array[Vector2], kind: Obstacle.Kind, radius: float) -> bool:
	if at.length() < CLEARING + radius:
		return false
	for i in mirrors.size():
		var spot := at * mirrors[i]
		for j in i:
			if spot.distance_to(at * mirrors[j]) < radius * 2.0 + GAP:
				return false
		for other in _obstacles:
			if spot.distance_to(other.position) < radius + other.radius + GAP:
				return false
	for mirror in mirrors:
		_add_obstacle(at * mirror, kind, radius)
	return true


func _add_obstacle(at: Vector2, kind: Obstacle.Kind, radius: float) -> void:
	var obstacle := Obstacle.new(kind, radius)
	obstacle.position = at
	obstacle.broke.connect(_on_obstacle_broke)
	add_child(obstacle)
	_obstacles.append(obstacle)


func _add_shape(body: StaticBody2D, shape: Shape2D, at: Vector2) -> void:
	var node := CollisionShape2D.new()
	node.shape = shape
	node.position = at
	body.add_child(node)


## A random open spot at least min_distance from the given point.
func random_spawn(away_from: Vector2, min_distance: float) -> Vector2:
	var limit := SIZE / 2.0 - Vector2(50, 50)
	var spot := Vector2.ZERO
	for attempt in 50:
		spot = Vector2(randf_range(-limit.x, limit.x), randf_range(-limit.y, limit.y))
		var blocked := _obstacles.any(func(o: Obstacle) -> bool:
			return o.position.distance_to(spot) < o.radius + 40.0)
		if not blocked and spot.distance_to(away_from) >= min_distance:
			break
	return spot


## Bends a heading around the nearest obstacle in the way, for something of the
## given radius. Obstacles beyond the goal are ignored.
func steer(from: Vector2, goal: Vector2, radius: float) -> Vector2:
	var heading := from.direction_to(goal)
	var result := heading
	var nearest := from.distance_to(goal)
	for obstacle in _obstacles:
		var offset := obstacle.position - from
		var distance := offset.length()
		var clearance := obstacle.radius + radius + 6.0
		var ahead := offset.dot(heading)
		if ahead <= 0.0 or ahead > nearest or distance > clearance + 160.0:
			continue
		var miss := offset.cross(heading)
		if absf(miss) >= clearance:
			continue
		# Aim along its edge, on whichever side is already nearer.
		var side := 1.0 if miss >= 0.0 else -1.0
		result = (offset / distance).rotated(side * asin(minf(clearance / distance, 1.0)))
		nearest = ahead
	return result


## Whether nothing solid stands between two points.
func is_clear(from: Vector2, to: Vector2) -> bool:
	return clip(from, to) == to


## Shortens a line to where it first meets an obstacle.
func clip(from: Vector2, to: Vector2) -> Vector2:
	var nearest := 1.0
	for obstacle in _obstacles:
		var hit := Geometry2D.segment_intersects_circle(from, to, obstacle.position, obstacle.radius)
		if hit >= 0.0:
			nearest = minf(nearest, hit)
	return to if nearest == 1.0 else from.lerp(to, nearest)


## Shortens a line that starts inside the room to where it meets an outer wall.
func clip_to_room(from: Vector2, to: Vector2, margin := 0.0) -> Vector2:
	var limit := SIZE / 2.0 - Vector2.ONE * margin
	var along := 1.0
	for axis in 2:
		if absf(to[axis]) > limit[axis]:
			along = minf(along, (signf(to[axis]) * limit[axis] - from[axis]) / (to[axis] - from[axis]))
	return from.lerp(to, clampf(along, 0.0, 1.0))


## Damages the obstacle whose edge is at this point, if there is one.
func damage_obstacle(at: Vector2, amount: float) -> void:
	for obstacle in _obstacles:
		if obstacle.position.distance_to(at) < obstacle.radius + 2.0:
			obstacle.take_hit(at, amount)
			return


## Damages every obstacle that an explosion reaches.
func damage_near(at: Vector2, reach: float, amount: float) -> void:
	for obstacle: Obstacle in _obstacles.duplicate():
		if obstacle.position.distance_to(at) < reach + obstacle.radius:
			obstacle.take_hit(obstacle.position + obstacle.position.direction_to(at) * obstacle.radius, amount)
	smash_clutter(at, reach * 0.6)


func smash_clutter(at: Vector2, reach: float) -> void:
	for clutter: Clutter in _clutter.duplicate():
		if clutter.global_position.distance_to(at) < reach + clutter.radius:
			clutter.smash()


func _on_obstacle_broke(obstacle: Obstacle) -> void:
	_obstacles.erase(obstacle)
	# What is left on the floor does not block anything.
	if obstacle.kind == Obstacle.Kind.BARREL:
		var blobs: Array[Vector3] = []
		for i in 11:
			var spot := obstacle.position + Vector2.from_angle(i * TAU / 11.0) * randf_range(15.0, 58.0)
			blobs.append(Vector3(spot.x, spot.y, randf_range(18.0, 40.0)))
		_splats.append({blobs = blobs, color = Color(0.02, 0.02, 0.04, 0.16)})
	else:
		var texture := RUBBLE if obstacle.kind == Obstacle.Kind.PILLAR else PLANKS
		_rubble.append({at = obstacle.position, turn = randf() * TAU, texture = texture, size = obstacle.radius * 3.0})
	queue_redraw()
	obstacle_broke.emit(obstacle)


func _on_clutter_broke(clutter: Clutter) -> void:
	_clutter.erase(clutter)
	if clutter.kind == Clutter.Kind.BUCKET:
		spill(clutter.global_position, clutter.linear_velocity.normalized())
	else:
		var texture := SHARDS if clutter.kind == Clutter.Kind.POT else PLANKS
		_rubble.append({at = clutter.global_position, turn = randf() * TAU, texture = texture, size = clutter.radius * 2.6})
		if _rubble.size() > MAX_RUBBLE:
			_rubble.pop_front()
		queue_redraw()
	clutter_broke.emit(clutter)


## Leaves a permanent mark on the floor, smeared along the impact.
func add_splat(at: Vector2, direction: Vector2, color: Color, radius: float) -> void:
	var blobs: Array[Vector3] = []
	for i in 6:
		var spot := at + direction * i * radius * randf_range(0.4, 0.8)
		spot += direction.orthogonal() * randf_range(-0.5, 0.5) * radius
		blobs.append(Vector3(spot.x, spot.y, radius * randf_range(0.6, 0.9) * (1.0 - i * 0.13)))
	_splats.append({blobs = blobs, color = Color(color, 0.17)})
	if _splats.size() > MAX_SPLATS:
		_splats.pop_front()
	queue_redraw()


func _draw() -> void:
	_draw_tiled(FLOOR, Rect2(-SIZE / 2.0, SIZE), FLOOR_SCALE)
	for splat in _splats:
		for blob: Vector3 in splat.blobs:
			draw_circle(Vector2(blob.x, blob.y), blob.z, splat.color)
	for heap in _rubble:
		# Darkened, so it reads as lying flat and not as something to dodge.
		Stamp.draw(self, heap.texture, heap.size, heap.turn, Color(0.6, 0.6, 0.66), 0.0, Vector2.ONE, heap.at)
	for rect in _walls:
		_draw_tiled(WALL_STONE, rect, WALL_SCALE)
	draw_rect(Rect2(-SIZE / 2.0, SIZE), Color("1a1a24"), false, 8.0)


func _draw_tiled(texture: Texture2D, rect: Rect2, tile_scale: float) -> void:
	draw_set_transform(rect.position, 0.0, Vector2.ONE * tile_scale)
	draw_texture_rect(texture, Rect2(Vector2.ZERO, rect.size / tile_scale), true, _tint)
	draw_set_transform(Vector2.ZERO)

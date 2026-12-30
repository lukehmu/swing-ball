extends "res://tests/game_test.gd"
## Random layouts, and whether guards of every width can get across them.


func _run() -> void:
	await clear_first_wave()
	var tightest := INF
	var crowded := 0
	var incomplete := 0
	for number in 200:
		arena.build_room(number + 1)
		var kinds := {}
		for i in arena._obstacles.size():
			var obstacle := arena._obstacles[i]
			kinds[obstacle.kind] = true
			if obstacle.position.length() < Arena.CLEARING:
				crowded += 1
			for j in i:
				var other := arena._obstacles[j]
				tightest = minf(tightest, obstacle.position.distance_to(other.position) - obstacle.radius - other.radius)
		if kinds.size() < Obstacle.Kind.size():
			incomplete += 1
	check("gaps are never too tight", tightest >= Arena.GAP, int(tightest))
	check("the middle is clear", crowded == 0, crowded)
	check("every room has some of each obstacle", incomplete == 0, incomplete)
	for number in 3:
		await _cross(number + 1)


func _cross(number: int) -> void:
	arena.build_room(number)
	place(Vector2(150, -80), Vector2(210, -80))
	player.max_health = 1000
	player.health = 1000
	var guards: Array[Enemy] = []
	for i in 14:
		guards.append(add_enemy(Enemy.Kind.BRUTE if i < 5 else Enemy.Kind.GRUNT, arena.random_spawn(player.position, 550.0)))
	var total := guards.size()
	var arrived := func() -> bool:
		player.velocity = Vector2.ZERO
		for guard: Enemy in guards.duplicate():
			if guard.position.distance_to(player.position) < guard.radius + 60.0:
				guards.erase(guard)
				guard.queue_free()
		return guards.is_empty()
	await wait_until(arrived, 22.0)
	check("room %d: every guard reaches the player" % number, guards.is_empty(), "%d of %d" % [total - guards.size(), total])
	for guard in guards:
		guard.queue_free()

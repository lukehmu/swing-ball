extends "res://tests/game_test.gd"
## Pots, stools, buckets and wet floors.


func _run() -> void:
	await clear_first_wave()
	arena.build_room(1)
	for obstacle in arena._obstacles:
		obstacle.queue_free()
	arena._obstacles.clear()
	for clutter in arena._clutter:
		clutter.queue_free()
	arena._clutter.clear()

	var pot := await _knock(Clutter.Kind.POT)
	check("a pot shatters at once", pot == null)
	check("the ball ploughs on", ball.linear_velocity.length() > 500.0, int(ball.linear_velocity.length()))
	var stool := await _knock(Clutter.Kind.STOOL)
	check("a stool goes flying first", stool != null and stool.position.x > 200.0)

	var guard := add_enemy(Enemy.Kind.GRUNT, Vector2(300, -300), 0.0)
	await wait(0.5)
	var thrown := _add(Clutter.Kind.STOOL, Vector2(150, -300))
	await wait(0.05)
	thrown.linear_velocity = Vector2(900, 0)
	await wait(0.5)
	check("flung into a guard, it hurts", guard.health < 45.0, int(guard.health))

	var dry := await _slide()
	var bucket := _add(Clutter.Kind.BUCKET, Vector2(-270, 0))
	bucket.smash()
	await wait(0.5)
	check("a smashed bucket leaves a puddle", arena.is_wet(Vector2(-270, 0)))
	var wet := await _slide()
	check("wet floors are slippery", wet > dry * 2.0, "%d dry, %d wet" % [dry, wet])


func _add(kind: Clutter.Kind, at: Vector2) -> Clutter:
	var clutter := Clutter.new(kind)
	clutter.position = at
	clutter.player = player
	clutter.broke.connect(arena._on_clutter_broke)
	arena.add_child(clutter)
	arena._clutter.append(clutter)
	return clutter


func _knock(kind: Clutter.Kind) -> Clutter:
	place(Vector2.ZERO, Vector2(30, 0))
	var clutter := _add(kind, Vector2(110, 0))
	await wait(0.05)
	ball.linear_velocity = Vector2(900, 0)
	await wait(0.12)
	var speed := ball.linear_velocity
	await wait(0.3)
	ball.linear_velocity = speed
	return clutter if is_instance_valid(clutter) else null


func _slide() -> float:
	place(Vector2(-310, 0), Vector2(-350, 30))
	await wait(0.05)
	player.velocity = Vector2(270, 0)
	await wait(0.6)
	return player.position.x + 310.0

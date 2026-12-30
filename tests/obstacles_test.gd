extends "res://tests/game_test.gd"
## Breaking pillars, crates and powder barrels.

const PILLAR := Vector2(520, -330)


func _run() -> void:
	await clear_first_wave()
	place(PILLAR + Vector2(-150, 0), PILLAR + Vector2(-150, 120))
	var near := add_enemy(Enemy.Kind.GRUNT, PILLAR + Vector2(90, 0), 0.0)
	var far := add_enemy(Enemy.Kind.GRUNT, PILLAR + Vector2(0, 400), 0.0)
	await wait(0.6)
	var starts := [near.position, far.position, player.position]
	var pillar := arena._obstacles[1]
	var hits := 0
	while is_instance_valid(pillar) and not pillar.is_queued_for_deletion() and hits < 9:
		hits += 1
		pillar.take_hit(PILLAR + Vector2(-45, 0), 1.0)
	check("a large pillar takes three full hits", hits == 3, hits)
	await wait(0.7)
	check("its shock wave throws a nearby guard", near.position.distance_to(starts[0]) > 60.0, int(near.position.distance_to(starts[0])))
	check("and the player", player.position.distance_to(starts[2]) > 20.0, int(player.position.distance_to(starts[2])))
	check("but not one out of range", far.position.distance_to(starts[1]) < 5.0)
	check("without hurting anyone", near.health == 45.0 and player.health == player.max_health)
	near.queue_free()
	far.queue_free()

	arena._add_obstacle(Vector2(0, -300), Obstacle.Kind.BARREL, Arena.BARREL_RADIUS)
	var barrel: Obstacle = arena._obstacles.back()
	arena._add_obstacle(Vector2(160, -300), Obstacle.Kind.BARREL, Arena.BARREL_RADIUS)
	var before := arena._obstacles.size()
	place(Vector2(0, -160), Vector2(-60, -120))
	player._invulnerable = 0.0
	var victim := add_enemy(Enemy.Kind.GRUNT, Vector2(60, -360), 0.0)
	await wait(0.5)
	barrel.take_hit(barrel.position, 1.0)
	await wait(0.6)
	check("a barrel kills a guard beside it", not is_instance_valid(victim))
	check("hurts the player", player.health == player.max_health - 1, player.health)
	check("and sets off the next barrel", arena._obstacles.size() == before - 2)

	arena._add_obstacle(Vector2(300, 100), Obstacle.Kind.CRATE, Arena.CRATE_RADIUS)
	var crate: Obstacle = arena._obstacles.back()
	place(Vector2(170, 100), Vector2(205, 100))
	ball.linear_velocity = Vector2(750, 0)
	await wait(0.4)
	check("the ball smashes a crate", not is_instance_valid(crate))
	check("and carries on through", ball.position.x > 300.0, int(ball.position.x))

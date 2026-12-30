extends "res://tests/game_test.gd"
## What stops a taser shot, and what it does.

var _shocks := 0
var _blocks := 0


func _run() -> void:
	await clear_first_wave()
	player.shocked.connect(func() -> void: _shocks += 1)
	ball.shot_blocked.connect(func() -> void: _blocks += 1)

	place(Vector2.ZERO, Vector2(0, -100))
	await _shoot(Vector2(250, 0))
	check("it freezes a player standing still", _shocks == 1)
	check("without hurting them", player.health == player.max_health)

	place(Vector2.ZERO, Vector2(110, 0))
	await _shoot(Vector2(280, 0))
	check("the ball blocks it", _shocks == 0 and _blocks == 1)

	var pillar := arena._obstacles[3]
	place(pillar.position + Vector2(110, 150), pillar.position + Vector2(110, 250))
	await _shoot(pillar.position + Vector2(110, 0), pillar.position + Vector2(-90, 0))
	check("a pillar blocks it", _shocks == 0)
	check("and takes the damage", pillar._damage == Enemy.TASER_OBSTACLE_DAMAGE, pillar._damage)

	place(Vector2.ZERO, Vector2(0, -100))
	var guard := add_enemy(Enemy.Kind.TASER, Vector2(250, 0))
	await wait_until(func() -> bool: return guard._aim > 0.0, 4.0)
	guard.take_hit(10.0, Vector2(300, 0))
	check("hitting the guard spoils the aim", guard._aim == 0.0)


## Fires one shot. The player can move to cover once the guard starts to aim.
func _shoot(from: Vector2, cover := Vector2.INF) -> void:
	_shocks = 0
	_blocks = 0
	player._shock_immunity = 0.0
	var fired := [false]
	var guard := add_enemy(Enemy.Kind.TASER, from)
	guard.taser_fired.connect(func(_from: Vector2, _to: Vector2) -> void: fired[0] = true)
	await wait_until(func() -> bool: return guard._aim > 0.0, 4.0)
	if cover != Vector2.INF:
		player.position = cover
		ball.teleport(cover + Vector2(-100, 0))
	await wait_until(func() -> bool: return fired[0], 2.0)
	check("the guard fires", fired[0])
	guard.queue_free()
	await wait(0.8)

extends "res://tests/game_test.gd"
## Each boss arrives, attacks, dies and opens the next room. Also the riot officer.

const ATTACKS: Array[Array] = [
	[&"throw_warning", &"whirl_warning"], [&"volley_warning", &"tantrum_warning", &"pan"], [&"bombs", &"gun", &"whistle"],
]


func _setup(script: GDScript) -> void:
	script.skip_title = true
	script.fixed_room = false


func _run() -> void:
	for i in main.BOSSES.size():
		await _fight(i)
	await wait_until(func() -> bool: return main._enemies.get_child_count() > 0)
	for enemy: Enemy in main._enemies.get_children():
		enemy.queue_free()
	await _check_shield()


func _fight(i: int) -> void:
	await wait_until(func() -> bool: return main._enemies.get_child_count() > 0)
	# Jump to the last wave of this boss's room.
	main.wave = (i + 1) * main.WAVES_PER_ROOM
	main.room = i + 1
	beat_wave()
	var arrived := await wait_until(func() -> bool: return is_instance_valid(main._boss) and main._boss.is_inside_tree(), 5.0)
	check("boss %d arrives after its room's last wave" % (i + 1), arrived)
	if not arrived:
		return
	var boss: Boss = main._boss
	check("with a health bar", main._boss_bar.visible)
	var attacked := await wait_until(func() -> bool:
		player.health = player.max_health
		return boss._state in ATTACKS[i], 9.0)
	check("and attacks", attacked, boss._state)
	await wait(0.4)
	player.health = player.max_health
	var room: int = main.room
	main._throw_bomb(Vector2(400, 0), Vector2.ZERO, 3.0)
	if boss is Governor:
		# About to call guards, which he must not do once beaten.
		boss._enter(&"whistle")
		boss._time = 99.0
	await physics_frame
	boss._hit_gap = 0.0
	boss.take_hit(9999.0, Vector2(300, 0))
	await wait(0.1)
	check("its bombs and eggs go with it", main._projectiles.get_child_count() == 0)
	var moved := await wait_until(func() -> bool:
		player.health = player.max_health
		return main.room == room + 1, 5.0)
	check("beating it opens a new room", moved)
	check("and the next wave", main.wave == (i + 1) * main.WAVES_PER_ROOM + 1, main.wave)
	await wait_until(func() -> bool: return main._enemies.get_child_count() > 0)
	check("every guard is counted", main._alive == main._enemies.get_child_count(), main._alive)


func _check_shield() -> void:
	for obstacle in arena._obstacles:
		obstacle.queue_free()
	arena._obstacles.clear()
	arena._puddles.clear()
	place(Vector2(600, 0), Vector2(600, 100))
	var officer := add_heavy("res://boss/riot_officer.tscn", Vector2.ZERO) as RiotOfficer
	officer._facing = 0.0
	await wait(0.5)
	var full := officer.health
	officer.take_hit(50.0, Vector2(-500, 0))
	check("the shield blocks a hit from the front", officer.health == full)
	await wait(0.5)
	officer.take_hit(50.0, Vector2(500, 0))
	check("but not from behind", officer.health == full - 50.0)
	# Send him into the wall just beyond the player.
	officer.position = Vector2(700, 300)
	officer._direction = Vector2.RIGHT
	officer._facing = 0.0
	officer.linear_velocity = Vector2.RIGHT * RiotOfficer.CHARGE_SPEED
	officer._enter(&"charge")
	var stunned := await wait_until(func() -> bool: return officer._state == &"stunned", 2.0)
	check("charging into a wall stuns him", stunned, officer._state)
	officer._hit_gap = 0.0
	officer.take_hit(50.0, Vector2(-500, 0))
	check("and then the front is open", officer.health < full - 50.0)

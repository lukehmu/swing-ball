extends "res://tests/game_test.gd"
## Dragging, swinging and being towed by the ball.


func _run() -> void:
	await clear_first_wave()
	place(Vector2(-300, 0), Vector2(-180, 0))
	Input.action_press("move_right")
	await wait(1.5)
	check("the ball trails behind when walking", player.position.x - ball.position.x > 140.0, int(player.position.x - ball.position.x))
	check("the player faces the way they walk", absf(player._facing) < 0.2)
	Input.action_release("move_right")

	place(Vector2.ZERO, Vector2(50, 0))
	Input.action_press("spin_cw")
	var tight := await wait_until(func() -> bool: return ball.position.distance_to(player.position) > 155.0, 1.0)
	check("a slack chain tightens when swung", tight)
	await wait(0.9)
	check("the swing gets fast enough to launch", ball.linear_velocity.length() > player.min_launch_speed, int(ball.linear_velocity.length()))
	var from := player.position
	Input.action_release("spin_cw")
	await wait(0.1)
	check("letting go launches", player._launch > 0.0)
	check("nothing hurts during a launch", not player.take_hit(player.position + Vector2(9, 0)))
	var longest := 0.0
	for i in 100:
		await physics_frame
		longest = maxf(longest, player.position.distance_to(ball.position))
	check("the ball tows the player", player.position.distance_to(from) > 150.0, int(player.position.distance_to(from)))
	check("the chain does not stretch", longest < player.chain_length + 15.0, int(longest))

	await wait(1.0)
	Input.action_press("spin_cw")
	await wait(3.2)
	check("the spin meter runs out", not player._was_spinning)
	Input.action_release("spin_cw")
	await wait(2.2)
	check("the spin meter refills", player.spin_energy >= 1.0)

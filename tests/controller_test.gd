extends "res://tests/game_test.gd"
## Sticks, triggers and menu buttons.

var _launches := 0


func _run() -> void:
	await clear_first_wave()
	player.launched.connect(func(_heading: Vector2) -> void: _launches += 1)
	for turns: float in [1.0, 2.5, -1.5]:
		await _circle(turns)
	for degrees: float in [90.0, -90.0]:
		place(Vector2.ZERO, Vector2(120, 0))
		_launches = 0
		_aim(Vector2.from_angle(deg_to_rad(degrees)))
		await wait(1.6)
		var angle := rad_to_deg((ball.position - player.position).angle())
		check("holding the stick at %d parks the ball there" % degrees, absf(angle - degrees) < 8.0, int(angle))
		_aim(Vector2.ZERO)
		await wait(0.2)
		check("letting go of a parked ball does not launch", _launches == 0)

	move_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.3)
	check("the right trigger spins", player._was_spinning)
	move_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.2)

	var menu: GameMenu = main._menu
	await press_button(JOY_BUTTON_START)
	check("Start pauses", menu.visible and paused)
	await press_button(JOY_BUTTON_DPAD_DOWN)
	await press_button(JOY_BUTTON_DPAD_DOWN)
	var was_soft := Juice.reduce_flash
	await press_button(JOY_BUTTON_A)
	check("A presses the chosen button", Juice.reduce_flash != was_soft)
	await press_button(JOY_BUTTON_B)
	check("B closes the menu", not menu.visible and not paused)


func _aim(stick: Vector2) -> void:
	move_axis(JOY_AXIS_RIGHT_X, stick.x)
	move_axis(JOY_AXIS_RIGHT_Y, stick.y)


func _circle(turns: float) -> void:
	place(Vector2.ZERO, Vector2(120, 0))
	player.spin_energy = 1.0
	_launches = 0
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 1300:
		_aim(Vector2.from_angle((Time.get_ticks_msec() - began) / 1000.0 * TAU * turns))
		await process_frame
	var way := (ball.position - player.position).cross(ball.linear_velocity - player.velocity)
	check("circling at %.1f turns a second swings that way" % turns, signf(way) == signf(turns))
	check("no launch while circling", _launches == 0)
	_aim(Vector2.ZERO)
	await wait(0.1)
	check("letting go launches", _launches == 1)
	await wait(0.8)

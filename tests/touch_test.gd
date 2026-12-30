extends "res://tests/game_test.gd"
## Both thumbs at once on a touchscreen.


func _run() -> void:
	await clear_first_wave()
	var corner: Vector2 = main._touch.size
	_touch(0, Vector2(200, 500), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(285, 500)
	root.push_input(drag, true)
	await wait(0.1)
	check("the left thumb moves", Input.get_vector("move_left", "move_right", "move_up", "move_down").x > 0.9)
	_touch(1, corner - Vector2(150, 140), true)
	await wait(1.2)
	check("the right thumb spins at the same time", Input.is_action_pressed("spin_cw") and Input.is_action_pressed("move_right"))
	_touch(1, Vector2.ZERO, false)
	await wait(0.05)
	check("lifting it launches", player._launch > 0.0)
	_touch(0, Vector2.ZERO, false)
	await wait(0.05)
	check("lifting both stops everything", not Input.is_action_pressed("move_right"))
	_touch(2, corner - Vector2(310, 95), true)
	await wait(0.05)
	check("the small button spins the other way", Input.is_action_pressed("spin_ccw"))
	_touch(2, Vector2.ZERO, false)
	_touch(3, main._touch._menu_center(), true)
	_touch(3, Vector2.ZERO, false)
	await wait(0.1)
	check("the pause button opens the menu", main._menu.visible)
	main._menu.close()

	_touch(0, Vector2(200, 500), true)
	_touch(1, corner - Vector2(150, 140), true)
	await wait(0.05)
	main._pause()
	await wait(0.05)
	_touch(0, Vector2.ZERO, false)
	_touch(1, Vector2.ZERO, false)
	main._menu.close()
	await wait(0.1)
	check("lifting a thumb while paused is noticed", not Input.is_action_pressed("spin_cw") and main._touch._stick == Vector2.ZERO)


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = down
	root.push_input(event, true)

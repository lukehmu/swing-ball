extends "res://tests/game_test.gd"
## Pausing, and the game over menu.


func _run() -> void:
	var menu: GameMenu = main._menu
	await press_key(KEY_ESCAPE)
	check("Esc pauses", menu.visible and paused)
	await press_key(KEY_ESCAPE)
	check("Esc again resumes", not menu.visible and not paused)
	main.score = 23
	player.health = 1
	player._invulnerable = 0.0
	player.take_hit(player.position + Vector2(9, 0))
	await wait(0.3)
	check("the menu waits a moment after death", not menu.visible)
	await wait(1.0)
	check("then shows the score", menu.visible and "23" in menu._result.text, menu._result.text)
	await press_key(KEY_ESCAPE)
	check("Esc cannot dismiss it", menu.visible)
	await press_key(KEY_R)
	await wait(0.5)
	find_nodes()
	check("R starts afresh", player.health == player.max_health and main.score == 0 and not paused)
	main.score = 5
	await press_key(KEY_ESCAPE)
	main._menu._restart.pressed.emit()
	await wait(0.5)
	find_nodes()
	check("so does the restart button", main.score == 0 and not paused)

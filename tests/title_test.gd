extends "res://tests/game_test.gd"
## The start screen, and restarting straight into play.


func _setup(script: GDScript) -> void:
	script.skip_title = false
	script.fixed_room = true


func _run() -> void:
	await wait(1.8)
	check("nothing starts by itself", main.wave == 0 and main._enemies.get_child_count() == 0)
	check("keys shown, score hidden", main._help.visible and not main._stats.visible)
	main._start._bell.take_hit(0.0)
	await wait(0.2)
	check("a nudge does not ring the bell", main.wave == 0)
	place(StartScreen.BELL_POSITION + Vector2(-260, 0), StartScreen.BELL_POSITION + Vector2(-130, 0))
	ball.linear_velocity = Vector2(900, 0)
	var began := await wait_until(func() -> bool: return main.wave == 1, 2.0)
	check("smashing the bell starts wave 1", began)
	await wait_until(func() -> bool: return main._enemies.get_child_count() > 0, 3.0)
	check("every guard is counted", main._enemies.get_child_count() == main._alive, main._alive)
	main._restart()
	await wait(0.5)
	find_nodes()
	check("restarting skips the start screen", main.wave == 1 and not main.has_node("Start"))

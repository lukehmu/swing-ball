extends SceneTree
## Base for tests that play the real game. Runs in real time, because hit stop
## uses the clock. Override _run(), and _setup() to change how the game starts.

const TIME_LIMIT := 80.0

var main: Node2D
var player: Player
var ball: Ball
var arena: Arena
var _failures := 0


func _initialize() -> void:
	_play()


func _play() -> void:
	create_timer(TIME_LIMIT, true, false, true).timeout.connect(func() -> void:
		print("FAIL  ran out of time, probably after a script error")
		quit(1))
	seed(1)
	_setup(load("res://main/main.gd"))
	change_scene_to_file("res://main/main.tscn")
	await wait(0.4)
	find_nodes()
	await _run()
	quit(1 if _failures > 0 else 0)


## Straight to wave 1 in the plain four-pillar room.
func _setup(script: GDScript) -> void:
	script.skip_title = true
	script.fixed_room = true


func _run() -> void:
	pass


## Call again after anything that reloads the scene.
func find_nodes() -> void:
	main = current_scene
	player = main._player
	ball = main._ball
	arena = main._arena


func check(what: String, passed: bool, detail: Variant = "") -> void:
	print("%s  %s  %s" % ["ok  " if passed else "FAIL", what, detail])
	if not passed:
		_failures += 1


## Real seconds, whatever hit stop or the pause menu are doing.
func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func wait_until(condition: Callable, limit := 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await physics_frame
	return false


## Waits for wave 1 to appear and removes it. The wave then never ends.
func clear_first_wave() -> void:
	await wait_until(func() -> bool: return main._enemies.get_child_count() > 0)
	for enemy: Enemy in main._enemies.get_children():
		enemy.queue_free()
	await wait(0.05)


## Ends the current wave the way the game would see it.
func beat_wave() -> void:
	for enemy: Enemy in main._enemies.get_children():
		enemy.killed.emit(enemy)
		enemy.queue_free()


func add_enemy(kind: Enemy.Kind, at: Vector2, speed := -1.0) -> Enemy:
	main._spawn(kind)
	return _placed(at, speed)


func add_heavy(scene: String, at: Vector2) -> Boss:
	main._place_heavy(load(scene).instantiate())
	return _placed(at, -1.0) as Boss


func _placed(at: Vector2, speed: float) -> Enemy:
	var enemy: Enemy = main._enemies.get_child(-1)
	enemy.position = at
	if speed >= 0.0:
		enemy.speed = speed
	return enemy


func place(player_at: Vector2, ball_at: Vector2) -> void:
	player.teleport(player_at)
	ball.teleport(ball_at)


func press_button(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await wait(0.1)


func press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await wait(0.1)


func move_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)

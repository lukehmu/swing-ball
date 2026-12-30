class_name GameMenu
extends CanvasLayer
## The pause menu, which doubles as the game over screen.

signal restart_pressed

var _can_resume := false

@onready var _title: Label = $Center/Panel/Rows/Title
@onready var _result: Label = $Center/Panel/Rows/Result
@onready var _resume: Button = $Center/Panel/Rows/Resume
@onready var _restart: Button = $Center/Panel/Rows/Restart
@onready var _effects: Button = $Center/Panel/Rows/Effects
@onready var _sound: Button = $Center/Panel/Rows/Sound
@onready var _screen: Button = $Center/Panel/Rows/Screen
@onready var _quit: Button = $Center/Panel/Rows/Quit
@onready var _panel: Control = $Center/Panel


func _ready() -> void:
	_bind_button(&"ui_accept", JOY_BUTTON_A)
	_bind_button(&"ui_cancel", JOY_BUTTON_B)
	_resume.pressed.connect(close)
	_restart.pressed.connect(_on_restart)
	_effects.pressed.connect(func() -> void:
		Juice.toggle_soft_effects()
		_refresh())
	_sound.pressed.connect(func() -> void:
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		_refresh())
	_screen.pressed.connect(toggle_fullscreen)
	_quit.pressed.connect(func() -> void: get_tree().quit())


func _on_restart() -> void:
	close()
	restart_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		_on_restart()
	elif visible and _can_resume and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()


func open_pause() -> void:
	_can_resume = true
	_title.text = tr("MENU_PAUSED")
	_restart.text = tr("MENU_RESTART")
	_open()


func open_game_over(wave: int, score: int) -> void:
	_can_resume = false
	_title.text = tr("GAME_OVER")
	_result.text = tr("GAME_OVER_RESULT").format({wave = wave, score = score})
	_restart.text = tr("MENU_RETRY")
	_open()


## For thumbs.
func use_large_buttons() -> void:
	for button: Button in [_resume, _restart, _effects, _sound, _screen, _quit]:
		button.custom_minimum_size.y = 76.0


func close() -> void:
	hide()
	get_tree().paused = false
	# Wait until the tap that closed the menu is over, or it would count as a click.
	Input.set_deferred("emulate_mouse_from_touch", false)


func toggle_fullscreen() -> void:
	var window := get_window()
	var is_fullscreen := window.mode == Window.MODE_FULLSCREEN
	window.mode = Window.MODE_WINDOWED if is_fullscreen else Window.MODE_FULLSCREEN
	_refresh()


func _open() -> void:
	# Buttons only understand the mouse, so let touches act as one while the menu is up.
	Input.emulate_mouse_from_touch = true
	get_tree().paused = true
	_resume.visible = _can_resume
	_result.visible = not _can_resume
	# Keep the game over screen short. The settings are in the pause menu.
	_effects.visible = _can_resume
	_sound.visible = _can_resume
	_screen.visible = _can_resume and not TouchControls.is_phone()
	# A web page cannot close itself.
	_quit.visible = not OS.has_feature("web")
	_refresh()
	show()
	(_resume if _can_resume else _restart).grab_focus()
	_panel.reset_size()
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2.ONE * 0.8
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Godot leaves these controller buttons unbound.
func _bind_button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.device = -1
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _refresh() -> void:
	var is_fullscreen := get_window().mode == Window.MODE_FULLSCREEN
	_resume.text = tr("MENU_RESUME")
	_effects.text = tr("MENU_EFFECTS_SOFT" if Juice.reduce_flash else "MENU_EFFECTS_FULL")
	_sound.text = tr("MENU_SOUND_OFF" if AudioServer.is_bus_mute(0) else "MENU_SOUND_ON")
	_screen.text = tr("MENU_SCREEN_FULL" if is_fullscreen else "MENU_SCREEN_WINDOW")
	_quit.text = tr("MENU_QUIT")

class_name TouchControls
extends Control
## On-screen controls. Stays hidden until the first touch, except on phones.
## The left half is a stick that appears under the thumb. The right half spins.

signal activated
signal menu_pressed

const STICK_RADIUS := 85.0
const SPIN_RADIUS := 75.0
const REVERSE_RADIUS := 48.0
const MENU_RADIUS := 34.0
const NO_FINGER := -1
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var active := false
var _stick_finger := NO_FINGER
var _stick_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _spin_finger := NO_FINGER
var _spin_action := &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_phone():
		_activate.call_deferred()


## True in a phone's browser as well as in the app.
static func is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _exit_tree() -> void:
	_release_stick()
	_release_spin()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch:
		_activate()
		if touch.pressed and not touch.canceled:
			_press(touch.index, touch.position)
		else:
			_release(touch.index)
	var drag := event as InputEventScreenDrag
	if drag and drag.index == _stick_finger:
		_move_stick(drag.position)
	queue_redraw()


func _notification(what: int) -> void:
	# Losing focus or pausing can swallow the release, which would leave the ball spinning.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_release_stick()
		_release_spin()


func _activate() -> void:
	if not active:
		active = true
		activated.emit()
		queue_redraw()


func _press(finger: int, at: Vector2) -> void:
	if at.distance_to(_menu_center()) < MENU_RADIUS * 1.5:
		menu_pressed.emit()
	elif at.x < size.x / 2.0:
		if _stick_finger == NO_FINGER:
			_stick_finger = finger
			_stick_origin = at
			_move_stick(at)
	elif _spin_finger == NO_FINGER:
		_spin_finger = finger
		var reverse := at.distance_to(_reverse_center()) < REVERSE_RADIUS * 1.3
		_spin_action = &"spin_ccw" if reverse else &"spin_cw"
		Input.action_press(_spin_action)


func _release(finger: int) -> void:
	if finger == _stick_finger:
		_release_stick()
	elif finger == _spin_finger:
		_release_spin()


func _move_stick(at: Vector2) -> void:
	_stick = ((at - _stick_origin) / STICK_RADIUS).limit_length(1.0)
	_set_strength(&"move_left", -_stick.x)
	_set_strength(&"move_right", _stick.x)
	_set_strength(&"move_up", -_stick.y)
	_set_strength(&"move_down", _stick.y)


func _set_strength(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_stick() -> void:
	if _stick_finger == NO_FINGER:
		return
	_stick_finger = NO_FINGER
	_stick = Vector2.ZERO
	for action in MOVES:
		Input.action_release(action)


func _release_spin() -> void:
	if _spin_finger == NO_FINGER:
		return
	_spin_finger = NO_FINGER
	Input.action_release(_spin_action)
	_spin_action = &""


func _spin_center() -> Vector2:
	return size - Vector2(150, 140)


func _reverse_center() -> Vector2:
	return size - Vector2(310, 95)


func _menu_center() -> Vector2:
	return Vector2(size.x - 70, 62)


func _draw() -> void:
	if not active:
		return
	draw_circle(_menu_center(), MENU_RADIUS, Color(1, 1, 1, 0.12))
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(_menu_center() + Vector2(side * 9.0 - 4.0, -13.0), Vector2(8, 26)), Color(1, 1, 1, 0.7))
	var origin := _stick_origin if _stick_finger != NO_FINGER else Vector2(170, size.y - 150)
	draw_circle(origin, STICK_RADIUS, Color(1, 1, 1, 0.06))
	draw_arc(origin, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.25), 3.0, true)
	draw_circle(origin + _stick * STICK_RADIUS, 34.0, Color(1, 1, 1, 0.3))
	_draw_spin_button(_spin_center(), SPIN_RADIUS, 1.0, _spin_action == &"spin_cw")
	_draw_spin_button(_reverse_center(), REVERSE_RADIUS, -1.0, _spin_action == &"spin_ccw")


## A circle with a curved arrow showing which way the ball will go.
func _draw_spin_button(center: Vector2, radius: float, direction: float, pressed: bool) -> void:
	var color := Color("ffd166", 0.9 if pressed else 0.45)
	draw_circle(center, radius, Color(color, 0.25 if pressed else 0.08))
	draw_arc(center, radius, 0.0, TAU, 48, Color(color, color.a * 0.6), 3.0, true)
	var end := -PI / 2.0 + direction * 2.2
	draw_arc(center, radius * 0.5, -PI / 2.0 - direction * 2.2, end, 32, color, radius * 0.09, true)
	var tip := center + Vector2.from_angle(end) * radius * 0.5
	var along := Vector2.from_angle(end + direction * PI / 2.0) * radius * 0.28
	var side := along.orthogonal() * 0.75
	draw_colored_polygon(PackedVector2Array([tip + along, tip + side, tip - side]), color)

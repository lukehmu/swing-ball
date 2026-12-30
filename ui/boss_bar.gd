class_name BossBar
extends Control
## The boss's name and health, across the top of the screen.

const BAR := Vector2(460, 20)

var boss: Boss
## Drops slowly behind the real health, to show how much a hit took.
var _shown := 1.0

@onready var _name: Label = $Name


func track(new_boss: Boss) -> void:
	boss = new_boss
	_shown = 1.0
	_name.text = tr(boss.title_key)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(boss):
		hide()
		return
	_shown = move_toward(_shown, _ratio(), delta * 0.5)
	queue_redraw()


func _ratio() -> float:
	return clampf(boss.health / boss.max_health, 0.0, 1.0)


func _draw() -> void:
	if not is_instance_valid(boss):
		return
	var at := Vector2((size.x - BAR.x) / 2.0, 58.0)
	draw_rect(Rect2(at, BAR).grow(5.0), Color("1a1a24"))
	draw_rect(Rect2(at, BAR), Color("3a3d4a"))
	draw_rect(Rect2(at, BAR * Vector2(maxf(_shown, _ratio()), 1.0)), Color("fff3b0"))
	draw_rect(Rect2(at, BAR * Vector2(_ratio(), 1.0)), Color("ef476f"))
	draw_rect(Rect2(at, BAR * Vector2(_ratio(), 0.35)), Color(1, 1, 1, 0.18))

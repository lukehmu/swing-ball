class_name StartScreen
extends Node2D
## A playable title: chalk instructions on the dungeon floor and a bell to smash.

signal started

const CHALK_FONT := preload("res://ui/fonts/cabin_sketch_bold.ttf")
const CHALK := Color(0.85, 0.87, 0.93, 0.62)
const LOOP_RADIUS := 222.0
const FADE_TIME := 0.6
const BELL_POSITION := Vector2(440, 0)

## Key of the line saying how to spin, which depends on what is being played with.
var spin_hint := "START_SPIN":
	set(value):
		spin_hint = value
		queue_redraw()
var _bell := AlarmBell.new()
var _arcs: Array[PackedVector2Array] = []


func _ready() -> void:
	_bell.position = BELL_POSITION
	_bell.rung.connect(_on_bell_rung)
	add_child(_bell)
	# Two arrows sweeping clockwise, just outside the reach of the ball.
	_arcs = [_wobbly_arc(-1.0, 0.85), _wobbly_arc(PI - 1.0, PI + 0.85)]


func _on_bell_rung() -> void:
	started.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(queue_free)


func _wobbly_arc(from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 25:
		var angle := lerpf(from, to, i / 24.0)
		points.append(Vector2.from_angle(angle) * (LOOP_RADIUS + randf_range(-2.0, 2.0)))
	return points


func _draw() -> void:
	for arc in _arcs:
		draw_polyline(arc, CHALK, 9.0, true)
		var tip := arc[-1]
		var heading := (arc[-1] - arc[-4]).normalized()
		for side: float in [-1.0, 1.0]:
			draw_line(tip + heading * 6.0, tip - heading.rotated(side * 0.7) * 42.0, CHALK, 9.0, true)
	_write(tr("TITLE"), Vector2(0, -236), 74, -0.015)
	_write(tr(spin_hint), Vector2(-440, -50), 34, -0.05)
	_write(tr("START_LAUNCH"), Vector2(-440, 66), 34, 0.03)
	_write(tr("START_ALARM"), BELL_POSITION + Vector2(0, 114), 36, -0.03)


## Centred chalk lettering, drawn twice slightly apart for a rough edge.
func _write(text: String, at: Vector2, font_size: int, tilt: float) -> void:
	var font := CHALK_FONT
	draw_set_transform(at, tilt)
	var y := 0.0
	for line in text.split("\n"):
		var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		for nudge: Vector2 in [Vector2.ZERO, Vector2(1.5, 1.0)]:
			draw_string(font, Vector2(-width / 2.0, y) + nudge, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, CHALK)
		y += font_size * 1.25
	draw_set_transform(Vector2.ZERO)

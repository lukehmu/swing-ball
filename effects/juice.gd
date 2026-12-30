class_name Juice
## Comfort settings and shared effect helpers. Settings survive a restart.

static var shake_scale := 1.0
static var reduce_flash := false


static func toggle_soft_effects() -> void:
	reduce_flash = not reduce_flash
	shake_scale = 0.25 if reduce_flash else 1.0


## Impact strength from 0 (just enough to hurt) to 1 (full swing).
static func strength(speed: float) -> float:
	return clampf(inverse_lerp(220.0, 900.0, speed), 0.0, 1.0)


## Undoes Engine.time_scale, for effects that must keep moving in a hit stop.
static func real_delta(delta: float) -> float:
	return minf(delta / Engine.time_scale, 0.1)

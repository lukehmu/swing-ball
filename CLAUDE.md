# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Swing Ball is a top-down arena game in Godot 4.8 (typed GDScript). README.md covers controls and rules.

## Commands

On Windows use `godot_console`, which prints to the terminal (`godot` does not).

```
godot --path .                                   # play
godot_console --headless --path . --import       # after adding assets or a new class_name
godot_console --headless --path . --quit-after 60    # quick check for script errors
godot_console --headless --path . --export-release "Windows" build/swing_ball.exe
godot_console --headless --path . --export-release "Android" build/swing_ball.apk
```

- Run `--import` before anything else in a fresh clone. Skipping it after adding a `class_name` gives "identifier not found" errors.
- Exports need the 4.8 export templates. The Android one also needs an Android SDK and Java 17, plus the signing key passed in `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`. Raise `version/code` and `version/name` in `export_presets.cfg` for each release.
- There is no linter or test suite in the repo.

### Checking behaviour with a script

Run a throwaway `SceneTree` script against the real game:

```
godot_console --headless --fixed-fps 120 --path . --script path/to/check.gd -- args
```

```gdscript
extends SceneTree

func _initialize() -> void:
	var main := load("res://main/main.gd")
	main.skip_title = true  # start at wave 1, not the start screen
	main.fixed_room = true  # the plain four-pillar room, no random layouts
	change_scene_to_file("res://main/main.tscn")
	physics_frame.connect(_step)  # current_scene is null for the first few frames
```

- Headless runs go faster than real time, but hit stop (`_freeze`) and anything else using `Time.get_ticks_msec()` does not. For anything after a hit, explosion or broken pillar, use `--windowed --audio-driver Dummy` instead, or timings and distances come out wrong.
- Drawing bugs do not show up in state checks. Save `root.get_texture().get_image()` from a windowed run and look at it.

## Architecture

**`main/main.gd` runs the game.** It owns waves, rooms, bosses, score, the HUD, and almost all sound, particles, hit stop and shock waves. Other nodes emit signals and `main` turns them into effects, so add feedback for a new event there. It is the only place that sets `Engine.time_scale` during play; use `_freeze()`. Restarting reloads the scene, so only static vars survive it (`skip_title`, `Juice` settings).

Flow: start screen, three waves, boss, then `_change_room()` builds a new random room. `_alive` must equal the number of living enemies or a wave never ends, so anything that spawns one must raise it. `_on_enemy_killed` lowers it.

**The chain is not a physics joint.** `Player._apply_chain()` limits the ball's outward speed each tick and shares the pull between ball and player. Letting go of spin at speed starts a launch, when the ball tows the player, who cannot be hurt. `ball/chain.gd` is a separate rope simulation for drawing only.

Dragging is deliberate: `_spin_ball()` pulls towards a point ahead of the ball at the chain's full reach, instead of pushing it sideways, and the player faces away from the ball when walking.

**Damage comes from speed.** `Ball` compares its velocity from before the physics step with the result, because a collision has already changed `linear_velocity` by the time `body_entered` fires. `Clutter` does the same.

**`Arena` answers questions about space.** Obstacles are all circles, so `steer()` (enemies going round things), `clip()` and `is_clear()` (line of sight and shots) and `is_wet()` are plain geometry over its lists, not physics queries. Any new solid must be in `_obstacles` or enemies will walk into it. `GAP` between obstacles is what keeps wide enemies from getting stuck.

**Enemies:** `Enemy` covers grunts, brutes and taser guards through `Kind`. `Boss` extends it with named states: `_act()` runs the current one and `_enter()` changes it. Every boss attack must show a red warning on the floor first (`_draw_warning()`), and its aim locks `LOCK_TIME` before landing. `RiotOfficer` extends `Boss` but is an elite in ordinary waves, so check `enemy == _boss`, not `enemy is Boss`, to tell whether the real boss died. `BOSSES` in `main.gd` sets their order.

**Collision layers** (unnamed in the project): 1 walls and obstacles, 2 player, 4 ball, 8 enemies, 16 clutter. Masks are one-sided on purpose: clutter collides with the ball and enemies, but they do not mask it, so they plough through without slowing.

**Drawing** is all in `_draw()`, with no sprite nodes. Use `Stamp.draw()` for textures; it handles facing plus squash along another axis. Art faces right, is lit from the top left, and has transparent padding that each class corrects for with its own draw size.

**Sound** is synthesised in `effects/sfx.gd` when the game starts. There are no audio files.

## Conventions

- All player-facing text goes through `tr()`, with keys in both `locale/en.po` and `locale/messages.pot`. Each key has a `#.` note for translators.
- New images need `mipmaps/generate=true` in their `.import` file, because they are drawn far below full size.
- Respect `Juice.reduce_flash` for flashes, and use `Juice.real_delta()` for effects that keep moving during hit stop.
- Touch controls press the same input actions as the keyboard. `emulate_mouse_from_touch` is off in play, since touches would count as clicks, and `GameMenu` turns it on while open.

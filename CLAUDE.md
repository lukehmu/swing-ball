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

- `web/build.sh` builds the web version into `build/web`, and `web/build.sh --publish` replaces the live one on the `gh-pages` branch. It is built without threads, because GitHub Pages cannot send the headers that threads need.
- Run `--import` before anything else in a fresh clone. Skipping it after adding a `class_name` gives "identifier not found" errors.
- Exports need the 4.8 export templates. The Android one also needs an Android SDK and Java 17, plus the signing key passed in `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`. Raise `version/code` and `version/name` in `export_presets.cfg` for each release. Never change the app ID or the signing key: phones would refuse the update or install a second copy.
- There is no linter.

### Tests

```
tests/run.sh                 # all of them at once, in under a minute (use Git Bash on Windows)
tests/run.sh chain bosses    # only tests/chain_test.gd and tests/bosses_test.gd
godot_console --headless --path . --script res://tests/chain_test.gd    # one, with its full output
```

Each test plays the real game. It extends `tests/game_test.gd`, which starts wave 1 in the plain four-pillar room and has helpers such as `check()`, `wait_until()`, `place()` and `add_enemy()`. A new `tests/<name>_test.gd` is picked up by itself. Tests are left out of exported builds.

- Do not speed tests up with `--fixed-fps`. Hit stop (`_freeze`) runs on the clock, so timings and distances after a hit, explosion or broken pillar come out wrong.
- Tests cannot see drawing bugs. For those, run a script without `--headless`, save `root.get_texture().get_image()` and look at it.

## Architecture

**`main/main.gd` runs the game.** It owns waves, rooms, bosses, score, the HUD, and almost all sound, particles, hit stop and shock waves. Other nodes emit signals and `main` turns them into effects, so add feedback for a new event there. It is the only place that sets `Engine.time_scale` during play; use `_freeze()`. Ordinary hits may only freeze once every `HIT_STOP_GAP_MSEC`, or crowds slow to a crawl. Restarting reloads the scene, so only static vars survive it (`skip_title`, `Juice` settings).

Flow: start screen, three waves, boss, then `_change_room()` builds a new random room. `_alive` must equal the number of living enemies or a wave never ends, so anything that spawns one must raise it. `_on_enemy_killed` lowers it. Bombs, eggs and anything else in flight go under `_projectiles`, which is emptied when a boss dies so that nothing follows the player into the next room.

Much of this waits on timers with `await`. The player can die in the meantime, so check `_player.health` after each one.

**The chain is not a physics joint.** `Player._apply_chain()` limits the ball's outward speed each tick and shares the pull between ball and player. Letting go of spin at speed starts a launch, when the ball tows the player, who cannot be hurt. `ball/chain.gd` is a separate rope simulation for drawing only.

Dragging is deliberate: `_spin_ball()` pulls towards a point ahead of the ball at the chain's full reach, instead of pushing it sideways, and the player faces away from the ball when walking.

**Damage comes from speed.** `Ball` compares its velocity from before the physics step with the result, because a collision has already changed `linear_velocity` by the time `body_entered` fires. `Clutter` does the same.

**`Arena` answers questions about space.** Obstacles are all circles, so `steer()` (enemies going round things), `clip()` and `is_clear()` (line of sight and shots) and `is_wet()` are plain geometry over its lists, not physics queries. Any new solid must be in `_obstacles` or enemies will walk into it. `GAP` between obstacles is what keeps wide enemies from getting stuck.

**Enemies:** `Enemy` covers grunts, brutes and taser guards through `Kind`. `Boss` extends it with named states: `_act()` runs the current one and `_enter()` changes it. Every boss attack must show a red warning on the floor first (`_draw_warning()`), and its aim locks `LOCK_TIME` before landing. `RiotOfficer` extends `Boss` but is an elite in ordinary waves, so check `enemy == _boss`, not `enemy is Boss`, to tell whether the real boss died. `queue_free()` leaves a dead enemy one more physics tick, so `_physics_process()` must return early at zero health. `BOSSES` in `main.gd` sets their order.

**Collision layers** (as mask values): 1 walls and obstacles, 2 player, 4 ball, 8 enemies, 16 clutter. Masks are one-sided on purpose: clutter collides with the ball and enemies, but they do not mask it, so they plough through without slowing.

**Drawing** is all in `_draw()`, with no sprite nodes. Use `Stamp.draw()` for textures; it handles facing plus squash along another axis. Art faces right, is lit from the top left, and has transparent padding that each class corrects for with its own draw size.

**Sound** is synthesised in `effects/sfx.gd` when the game starts. There are no audio files.

**The web version** runs inside `web/shell.html`, Godot's default page plus three things: it lets go of held keys when the page loses focus (Godot misses the release and the player keeps walking), leaves browser shortcuts such as Ctrl+R alone, and shows the full screen and install buttons. `WebPage` calls it from the game.

## Conventions

- All player-facing text goes through `tr()`, with keys in both `locale/en.po` and `locale/messages.pot`. Each key has a `#.` note for translators.
- New images need `mipmaps/generate=true` in their `.import` file, because they are drawn far below full size.
- Respect `Juice.reduce_flash` for flashes, and use `Juice.real_delta()` for effects that keep moving during hit stop. It jumps ahead on the frame a freeze begins, so very short effects time themselves by the clock instead, as `Fx` does.
- Touch controls press the same input actions as the keyboard. `emulate_mouse_from_touch` is off in play, since touches would count as clicks, and `GameMenu` turns it on while open.

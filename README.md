# Swing Ball

A top-down dungeon jailbreak. You are chained to a heavy iron ball, so swing it at the guards.

**[Play it in your browser](https://lukehmu.github.io/swing-ball/)**, or [download it for Windows or Android](https://github.com/lukehmu/swing-ball/releases).

![Swinging the ball while the angry chef pelts eggs in every direction](docs/screenshot.png)

Made with [Godot](https://godotengine.org) 4.8.

## Run it

Open the folder in Godot 4.8 and press F5, or:

```
godot --path .
```

## Controls

| | Keyboard and mouse | Controller |
|---|---|---|
| Move | WASD or arrows | Left stick or D-pad |
| Swing the ball | Hold left mouse or Space | Circle the right stick, or RT |
| Swing the other way | Hold right mouse | Circle the other way, or LT |
| Launch | Let go at speed | Let go at speed |
| Menu | Esc | Start |

Also R to restart, F for softer effects, M to mute and F11 for fullscreen. On a touchscreen, the left thumb moves and the right thumb swings.

## How it plays

- The faster the ball, the harder it hits. Let go at speed and it drags you along, unharmed.
- The ball blocks taser shots, eggs and the blunderbuss.
- Pillars, crates, barrels, pots, stools and buckets all break. Red barrels explode, and spilt water is slippery.
- A boss arrives after every third wave. Beat it to reach a new room.

The bosses take turns, and come back tougher:

1. **Rival prisoner:** hurls and whirls a spiked ball. Hit him while he drags it back.
2. **Angry chef:** throws eggs, which leave slippery yolk, and swings a frying pan.
3. **The governor:** lobs bombs, fires a blunderbuss and whistles for guards.

Red on the floor shows where an attack is about to land.

## Build it

Install the Godot 4.8 export templates (Editor > Manage Export Templates), then:

```
mkdir build
godot --headless --path . --export-release "Windows" build/swing_ball.exe
```

There is an "Android" preset too. It needs an Android SDK, Java 17 and a signing key.

For the web version, run `web/build.sh`, which writes to `build/web`. `web/build.sh --publish` also puts it on GitHub Pages.

## Test it

`tests/run.sh` plays through the main parts of the game in under a minute. On Windows, run it in Git Bash.

## Translating

All text is in `locale`. Copy `messages.pot` to a new `.po` file, translate it, and add it under Project Settings > Localization.

## Licence

[MIT](LICENSE), except for the fonts. Lilita One and Cabin Sketch are under the SIL Open Font License, included in `ui/fonts`.

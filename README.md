# Reincarnated

Two ways to play, chosen under Options, Play: the storyline (intro and the town hall wake-up scene), or walking around the whole island with no story. Open `index.html` in a browser; there is nothing to install.
Add `#hall` to the address to skip straight to the town hall.

- `story.js`: the script, choices, morality values and the names shown on the text box
- `game.js`: words, choices, text box and pacing
- `hall.js`: camera moves and sunrise light in the town hall
- `steps.js`: every character's footsteps; `footsteps.html` plays them side by side
- `menu.js`: the Options menu, top right; its Skip to page takes scene names from the `chapter` values in `story.js`
- `settings.js`: remembers what the player set in Options
- `walk.js`, `walk.html`, `world/`: walking around the whole map with no story; `world/` is copied unchanged from the environment design
- `voices.js`: the pixelated speaking voices: pitch, speed and tone for each character
- `render.js`, `data/`: the 3D town hall and island, copied unchanged from the environment design

Click, Space or Enter continues. Arrow keys and Enter (or a click) pick a choice.

## Godot version (current)

`godot-game/` is where the game is being made now: third person, with the whole island, the characters, sitting, swimming and the Options menu. Open `godot-game/project.godot` in Godot 4.8; the first opening takes a few minutes while it imports the files. What the environment design changed is in `godot-game/ENVIRONMENT_CHANGES.md`.

The files above are the older web version. `_config.yml` keeps the Godot files off the web page.

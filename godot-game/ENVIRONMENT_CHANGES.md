# Environment changes, 27 to 28 December 2026

Everything the Environment session built since the lighting merge on 27 December, now merged into the game. The numbers are pictures in the Environment session's `lighting/visual-tests` folder.

## What changed

**Light**
- Window light now tints what it falls on (stone, floors, people) instead of just brightening it. (39, 40)
- Town hall beams are slightly longer, with more bloom. (43)
- Dust specks drift in every interior. (40)

**Stained glass**
- All windows redrawn: one flat colour per piece, dark outlines, irises, lavender and suns. Slightly see-through, slightly reflective. (35, 37, 38)

**Rooms**
- Beds rebuilt, with bedding in the colour of each bedroom's stained glass door. (41)
- Town hall stone floor redrawn, with thin blackish outlines. (44)
- Draped linen on tables, smooth seats. (37, 38, 39)

**Plants**
- Trees: park trees everywhere, weeping trees only in the garden and park, none in front of stained glass. (31, 32)
- Hanging ivy that grows out of the walls. (42, 46)
- Hedges rebuilt with real depth: stems, earth and separate sprays of leaves. (50, 51, 52)
- Ferns, grass and lawn. (48, 49)
- Nine flowers regrown: lavender, iris, rose, wisteria, foxglove, delphinium, poppy, daisy, hydrangea. (53 to 57)
- Plants move in the wind. Flowers and grass lean away from anyone walking through. (33)

**Water**
- Moving water in the fountain, pool, pond, stairs and sea. Its sound grows as you get closer. (34)

**Far away and surfaces**
- A painted city on the horizon (since replaced, see below), and new wall, stone and wood surfaces. (22 to 25, 30)

## Added later on 28 December (merged that evening)

- Stained glass is no longer stretched: every window, dome, fan and tower pane has a picture drawn for its own shape. (58)
- Glass is slightly see-through: sky, cloud and trees show softly behind it. It throws more light into the rooms. (58, 59)
- Less dust in the air, about a quarter to a third less. (59)
- The sea is new: real wind waves, clear shallows, foam along the rocks, sparks of sun and moon, gold threads and a pearl film. (60, 61)
- The castles are gone. The far shore is now the afterlife: the same grand ivory buildings over and over, on level cloud, with eleven identical gates, District 0 to District 10. District 0 is due north, the rest follow round to the right. (62)
- The loose curtain beside each bed is gone. (63)
- The theatre is darker around the one place its light lands, and the beam is stronger. (64)
- The gate lettering is faded and drawn as an old book serif in small visible squares. (65)
- Anyone standing or swimming in the pool no longer has a bright gap at the waterline. (66)
- The pool now moves with whoever wades in it: waves ahead, a wake behind, echoes off the walls, small splashes where hands touch the water. (67) New file `ripples.gd`; small hooks in `water.gd`, `world.gd` and `shaders/water.gdshader`.
- The district lettering is made of bigger squares, still serif. (68)

For whoever edits the code:

- Theatre light: `"focus"` in the looks at the top of `world.gd` (0 is off, only the theatre has it), used by `stained()` in `window.gdshaderinc`. It is a new shared shader value in `project.godot`.
- Sea: `shaders/sea.gdshader`, `world/paint/sea_waves.res` (made by `tools/sea_waves.py`, then `tools/sea_waves.gd`), `world/paint/shore.res`. Put in place in `water.gd`.
- Far shore: `tools/heaven.gd` (needs a window) writes `heaven.res`, `heaven_air.res`, `heaven_text.res` and `shore.res`. Shaders `heaven.gdshader`, `heaven_air.gdshader`, `heaven.gdshaderinc`. Put in place in `paint.gd`.
- The far shore moves four fifths of the way with the player, so it hardly shifts as they walk. That is what makes it look so far away.
- Glass: `tools/glass_fit.gd` measures the windows, `tools/glass_art.py` draws them, `tools/glass_build.gd` packs them. If a window changes shape, run all three.
- The curtain is cut in `paint.gd`, where part is "bed". `bed.scn` itself is untouched.

## For whoever edits the code next

- New scripts: `paint.gd` (plants, tables, beds, surfaces), `water.gd`, `walkers.gd`, `glass.gd`. New data: `world/paint/`, `sound/water.bin`, `sound/water.json`.
- Edited: `world.gd`, `rays.gd`, one line in `main.gd` (bloom), three shared shader values in `project.godot` (`walk_t`, `walk_n`, `walk_in`), 10 shaders.
- Left as Game Design had them: `player.gd`, `person.gd`, `ground.gd`, `story.gd`, `aside.gd`, everything in `people/`, and the dripping water in `world.gd`.
- In `paint.gd`, `_hedges` must run after `_ivy`, `_trees` and `_drifts`, because those know plants by number.
- `tools/flower_build.gd` must run after `tools/paint_build.gd -- plants`. `paint_src/` holds the pictures the tools read; the game itself does not need it.
- To see an older version, add one of these after `--`: `old-flowers`, `old-hedge`, `old-ivy`, `old-bed`, `old-floor`, `old-cloth`, `old-seats`, `plain-look`.
- New tests: `waters`, `hark`, `seaside`, `beds`.

## Known leftovers

- The statue's robe is still a little patchy.
- A thin white strip shows where some floors meet walls.

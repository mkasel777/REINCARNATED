# Walkable map plan

Status: real environment built in `game/` (2026-12-25), see section 13. Plain-block version stays in `greybox/`. Nothing on GitHub. Looks are locked to the 15 images in `env/renders_hd` (fingerprints in `env/LOCKED_LOOKS.txt`).
Drawing: `plan/map_plan.svg`. One map unit = 1 metre. Times assume a 4 m/s jog, along paths.

## 1. How the island works

- **Town hall in the middle.** Trials and meetings. The nearest areas are 14 to 16 seconds away; the farthest, the theatre, is 37.
- **West is home:** dorms, pool, theatre. **East is wild:** garden, shack, park, maze. **South is public:** food court, pier. **North:** fountain court.
- All existing buildings stay where they are on the approved map.

## 2. Problem found: only one way to go anywhere

On the current map every trip between areas runs back along the same few paths, mostly past the town hall. Nobody could slip away, and alibis would be trivial. Adding a loop fixes this:

| New path | Before | After |
|---|---|---|
| Pool to theatre | 221 m, 55 s | 104 m, 26 s |
| Maze to park | 212 m, 53 s | 119 m, 30 s |
| Shack to food court | 160 m, 40 s | 115 m, 29 s |
| Dorms to food court, by the south shore | through the town hall only | second route, similar length |

The longest trip left is pool to park, 58 seconds.

**Two secret tunnels** (found later in the story, not marked in game):
- **A: shack floor hatch to the food court cellar.** About as long as the path above it. Its value is that nobody sees you.
- **B: behind the waterfall to the town hall gallery.** Lets someone overhear a meeting.

## 3. Areas

| Area | Ways in | Hiding spots | Weapons or clues it suits |
|---|---|---|---|
| Town hall | 4 doors, tunnel B | Behind the statue, upper gallery | Evidence display, trial podiums |
| Dorms | East and west doors | Potted trees by the doors, behind the lounge chairs; each bedroom adds its curtain | Personal belongings, locked doors |
| Pool | East gate, north gate | Three curtained cabins | Drowning, wet footprints |
| Theatre | Front doors, stage door | Two balcony boxes, behind the stage curtain | Memory reels, projection booth |
| Fountain court | South, east, west | Behind the waterfall, flower beds | Tunnel B, dropped items in the basin |
| Hedge maze | Southwest gate, east gap | Three dead ends | Ambush, lost objects |
| Garden | West and east gates | Willow curtain, behind the temple | Poison plants, night knife scene |
| Shack | Door, tunnel A | Tall cupboard, floor hatch | Hammer, hatchet, sickle, poison, missing tool |
| Park | West, north, south | Under the bridge, two hedges | Track times as alibis |
| Food court | North, south, tunnel A | Kitchen, under a long tablecloth | Kitchen knives, poisoned food |
| Pier | Food court end | None, on purpose | Arrival scene, open sight lines |

24 marked hiding spots, 2 or 3 per area. Each should have a way to be noticed: a moving curtain, visible shoes, a sound.

## 4. Building the space without changing the looks

- **Outdoors is one continuous space.** Pool, garden, park, fountain and maze need no loading.
- **Town hall, dorms, bedrooms, theatre, shack and food court load through their doors** with a short fade. This matters because several approved interiors do not fit inside their map buildings. The food court interior is 50 m long and its building is 36 m. A bedroom is 10 m wide and the dorm doors are 6.2 m apart. Loading through doors keeps every locked look exactly as it is.
- **The distant Greek towers** appear behind the garden, park, pool and food court but are not on the island. Make them one unreachable temple city on the horizon: God's home, always watching.
- **Fewer plants than the images.** The park image uses 25,000. The game keeps full plants near the player and swaps in simple ones farther away, so it will look slightly plainer than the images.

## 5. Still to be designed

1. Night version of the outdoor areas (needed for the garden knife scene)
2. Nine more bedrooms, one per contestant; only one is designed
3. Kitchen, cellar, projection booth, backstage and both tunnels
4. Nine more memory reels for the theatre; only Iris has one

## 6. Build order, once approved

1. **Grey-box:** plain blocks at true size, one walking character. Test distances, loops and hiding spots.
2. **One finished slice:** garden and shack, to prove the look and the speed hold up.
3. **Core loop:** town hall, dorms, food court.
4. **Everything else:** fountain, pool, theatre, park, maze, then tunnels.

Do not start step 2 until the grey-box feels right; moving a plain block is cheap, moving a finished building is not.

## 7. Decided

- **Camera: first person** (2026-12-25).
- **Platform: web browser.** The repo `mkasel777/REINCARNATED` is a plain JavaScript page, with GitHub Pages turned on. The 3D part should use three.js, a JavaScript 3D library, stored in the repo so there is still nothing to install.

## 8. What first person changes

- **Eye height 1.6 m, view about 70 degrees wide.** The approved images were framed as pictures, often wider or higher, so rooms will feel closer. The grey-box checks this first.
- **Close-up detail matters more.** Players will put their face against doors, tools and bottles. Spend detail on things they can inspect, less on roofs and tower tops.
- **Hiding is seen from inside.** Each spot needs its own peek view: through cabin curtains, cupboard slats, under a tablecloth.
- **Being followed is mostly heard.** Footsteps need different sounds on marble, grass, wood and gravel.
- **Finding your way.** No map on screen by default. The town hall dome, the theatre roof and the pier act as landmarks.
- **Light leaks** become a soft layer over the screen that grows when looking toward the sun, as in the images.
- **Comfort.** Head bob and light flashes can be turned off. The intro already respects the reduced-motion setting; the 3D part should too.
- **Controls.** Mouse to look, WASD to move, Shift to run, C to crouch and move quietly, E to inspect. Dialogue keeps the intro's Click, Space and Enter. Phones would need separate touch controls; not planned for the demo.

## 9. Joining the existing intro

- The intro ends on the REINCARNATED title, then restarts. Instead, the title should fade into the player opening their eyes on the pier.
- Keep `story.js` as the script file. Keep `GAME.state` and `GAME.morality`, so the "regrets" answer can matter later.
- Use the intro's look for dialogue: floating pixel serif words, cream and gold.

## 10. Limits of a browser game

- **Lighting is baked** into the surfaces ahead of time. The images took minutes each to render; a browser has a fraction of a second. It will look close, not identical.
- **Proposed budget:** first load under 30 MB, each interior under 15 MB, loaded at its door.
- **Opening `index.html` by double-clicking will stop working** once 3D models are added, because browsers block a page from loading model files that way. Play through the GitHub Pages address, or a small local server while testing.
- **The repo is public,** so anyone can download whatever goes into it. Check the licences of Iris's model parts before adding her. The grey-box uses plain blocks, so it is not affected.

## 11. Still to decide (none of these block the grey-box)

1. Who the player is: one of the ten contestants, or an eleventh person
2. Keep both secret tunnels?
3. Which areas are closed at the start and when each opens

## 12. Grey-box results (measured by walking the built map)

Run `node greybox/test.js` to repeat. All doors and all 24 hiding spots (plus one per bedroom) can be reached, and there is nowhere to get stuck. Open lawns allow shortcuts, so trips are shorter than the path estimates above.

| Trip | Path estimate | Walked |
|---|---|---|
| Pool to theatre | 26 s | 20 s |
| Maze to park | 30 s | 19 s |
| Shack to food court | 29 s | 24 s |
| Longest: theatre to park | 57 s | 55 s |

What building it showed:

1. **Fountain court:** the side paths on the old map ran into the approved glass arches. They now go around the outside, with a narrow gap beside the waterfall as a shortcut.
2. **Town hall gallery:** the corner columns fill the full width, so you can only walk one wall of it. Tunnel B comes out behind a banner on the northeast wall.
3. **Far temples:** the approved views show them north, east and south, so one city in one place cannot match them all. The grey-box has three groups.
4. **Tunnel A is slower than walking above ground** (114 m to the kitchen). Its only value is not being seen.
5. **Pool:** built at the size in the image, which is smaller than its plot on the map. The rest is open terrace.
6. **Not designed yet, so rough:** kitchen, cellar and both tunnels. The projection booth is not built.

## 13. Real environment (`game/`)

The approved pictures' own 3D scenes, moved into the walkable map with their light baked in. The locked files are read, never changed.

| Piece | Where |
|---|---|
| Open the game | `game/index.html` (double-click, no server) |
| What is solid, doors, hiding places | `game/map.js` |
| Drawing | `game/render.js` |
| Walking, doors, mood of each place | `game/engine.js` (`LOOKS`) |
| Finished rooms and island parts | `game/data/` |
| Rebuild one room | `Blender -b --factory-startup -P env/bake.py -- dorm:2048` |
| Rebuild island parts | `Blender -b --factory-startup -P env/island.py -- garden park` |
| Walk test | `node game/test.js` |

Added because no approved picture shows them: walls behind each picture's camera, kitchen, cellar, both tunnels, and the outside of the dorms, theatre, food court and shack. They use the approved materials.


## Places to sit, stand and lie (E to use, E or a movement key to get up)
| Where | Spots |
|---|---|
| Town hall | 10 debate stands, numbered |
| Theatre | 126 seats |
| Dining room | 38 chairs, 12 places on the side sofas |
| Food court | 32 chairs |
| Kitchen | 4 stools at the island |
| Bedrooms | 2 sides of each bed, 1 desk chair, in all 10 |
| Dorm hall | 8 armchairs |

All are listed in `MAP.seats` (`game/map.js`).

## Echo in each place (`game/sound.js`)
| Place | Echo |
|---|---|
| Town hall | High, rings about 3 s |
| Restaurant (food court, dining room, kitchen, cellar), theatre | Medium, about 1.3 s |
| Everywhere outside, dorm hall, bedrooms | Small, about 0.5 s |
| Garden shack | None |
| Secret tunnels | Medium (not decided yet) |

Change a place in `PLACES`, or what a level means in `LEVELS`. Any new sound must be connected to `SOUND.out`, or it will have no echo.
Footsteps are the Writing session's `steps.js`, copied unchanged; the player uses Iris's. `SOUND.other("AERO", ...)` plays another contestant's step at a spot.
What the ground does to a step is in `GROUND` in `game/sound.js`: grass is muffled with a swish, stone, indoors and out, is a dry click with grit and little boom.

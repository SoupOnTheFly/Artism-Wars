# Art slots

The game draws every unit, painting, worker and structure as a 2D billboard
sprite in the 2.5D view. Anything without a file here gets a generated
placeholder, so art can be added one piece at a time.

## Adding a sprite

1. Save a PNG with a transparent background. The creature should **face
   right** and **stand on the bottom edge** of the image (the bottom center
   is placed on the ground). Square images around 256 x 256 work well;
   paintings and the Masterpiece can be taller than they are wide.
2. Put it in the matching folder, for example `art/units/scout.png`.
3. Add one line to `data/presentation/default.json`:

| What | Where in default.json | Example |
|---|---|---|
| Troop | `units.<id>.sprite` | `"scout": { "name": "Cadet", "role": "front", "sprite": "res://art/units/scout.png" }` |
| Painting | `buildings.<id>.sprite` | `"army_tent": { "name": "Starport Painting", "sprite": "res://art/paintings/army_tent.png" }` |
| Artist | `lead_builder.sprite` | `"lead_builder": { "name": "Artist", "sprite": "res://art/workers/artist.png" }` |
| Neutral monster | `monsters.<id>.sprite`, 256 x 256, feet on the bottom edge | `"golem": { "name": "Gilded Golem", "sprite": "res://art/monsters/golem.png" }` |
| A family's tower | `sprites` under `tower` in the family's file, three pictures for tiers 2-4, 5-7 and 8-10, all equally tall, the early ones with an empty top | placeholders by `tools/tower_art.py` |
| Fixed towers, Lookout | `structures.<outer, inner, guard, lookout>.sprite`; `"tall": 60` draws one at 60 percent of the usual height | `"sprite": "res://art/structures/outer.png"` |
| Masterpiece | `structures.stronghold.sprite`, a bare canvas in its frame, and `paint`, the swirl alone in white, same size; the game colors the paint for the team (or dark once it has fallen) | `"paint": "res://art/structures/masterpiece_paint.png"` |

Unlockable families (Soup, Dogs, ...) keep the same entries in their own
file, `data/presentation/families/<family>.json`: `units` and `buildings`.
Units are named `<family>_<role>_<1|2|3|prime>` (tank, support, dps, siege),
and `<family>_hero_<melee|ranged>`. Their pictures are SVG placeholders drawn by
`tools/placeholder_art.py`, `placeholder_art_more.py` and `placeholder_art_third.py`; to replace one, save the real PNG beside it and
change the path (add `"sheet"` for a sprite sheet).

The title screen and menus use `menu_art` in `default.json`:
`title_background`, `logo` (empty: the game writes its name on
`logo_stroke`) and `paint`, the currency icon. Prompts for all of these are
in `art/prompts/` (see below).

## Achievements, mastery and frames

Drop a picture into `art/trophies/` under the right name (`.png`, `.webp` or
`.svg`) and the game uses it; nothing else to change. Until then the menus
draw a plain medal, and matches show no frames.

- `<achievement id>.png` (ids in `data/rules/achievements.json`): the medal,
  square, 256 x 256. The game darkens it until it is earned.
- `mastery_1.png` to `mastery_5.png`: badge of a mastery level, square.
- `frame_bronze.png`, `frame_silver.png`, `frame_gold.png`: a picture frame
  seen from the front, about 4:3, transparent in the middle and outside. It
  hangs on every painting of a family at mastery 3, 4 and 5, for everyone in
  the match. Keep the bars thin (a tenth of the width) and nothing past the
  edge. Where a painting's canvas is stands in `frame_area`
  (`data/presentation/trophies.json`, or in the painting's own entry).

## Map skins

A skin is `data/presentation/skins/<id>.json` (name, blurb, colors, light and
how often each prop appears), an entry in `skins.map` of
`data/rules/progression.json` (for sale or free) and pictures in
`art/skins/<id>/`, found by name (`.png` first, then `.webp`, then `.svg`):

- `grass`, `road`, `court`, `yard`, `ridge`, `cliff`: seamless square tiles, 8
  map tiles wide in the game. `cliff` is seen from the side. Keep contrast low
  so troops stand out. Make a ready picture seamless with
  `python3 tools/skin_art.py --tile IN.png art/skins/<id>/grass.webp`.
- `tree_a`, `tree_b`, `rock`, `small_a`, `small_b`, `small_c`: props with a
  transparent background, standing on the bottom edge. Trim empty space.
- `preview`: 640 x 360, for the shop and the lobby. Take it with
  `-- --offline --skin=<id> --no-hud --camera=tower:outer --zoom=2
  --screenshot-at=2 --screenshot=PATH`.

Delete the placeholder (`.webp`, `.svg`) when you add a real picture, and set
the matching `ground` color in the JSON: the minimap uses it. The placeholders
are drawn by `tools/skin_art.py`. The halfway line, ramps, pads and wall tops
are painted by the game in colors, the same lines in every skin.

## Animated troops (sprite sheets)

A troop or hero can be a sheet instead of a single picture: 3 columns and
2 rows of equal cells, top row walking (step, feet together, step), bottom
row attacking (getting ready to strike, hit, follow-through). Add `"sheet": [3, 2]` next to
its `sprite`:

```json
"scout": { "name": "Cadet", "role": "front", "sprite": "res://art/units/scout.png", "sheet": [3, 2] }
```

The game walks with frames 1, 2, 3, 2 while the troop moves, shows frame 2
standing still, and plays the bottom row once each time it hits, shoots or
casts. Portraits and buttons use the first frame.

Every frame shares one cell as tall as the tallest pose, so a creature that
swings a boulder over its head walks around small. Add `"scale": 1.3` to its
entry to draw the whole sheet that much bigger.

`art/units/alternates/` holds second versions of a few sheets (red Hover
Buggy, Sky Crawler and Demolition Mech) that are not wired up. To use one,
copy it over the unit's file in `art/units/` with the same name.

Creatures that no longer have a place in a family (the Wizard, the Dragon
and the Archers' crossbows) keep their pictures here; their rules wait in
`data/retired/creatures.json`.

ChatGPT prompts for everything, one message per set, are built from
`art/prompts/` by `python3 tools/art_prompts.py OUT_DIR` (a page with Copy
buttons and one text file); [PROMPTS_NEW_LOOKS.md](PROMPTS_NEW_LOOKS.md) lists
which picture code belongs to which file. A new family needs a block in
`art/prompts/families_3.txt`. Sheets carry a small code (FAN01) in
the top left corner, which the slicer removes. ChatGPT's
pictures are never an exact grid, so clean them first:

```sh
godot --headless --path . -s tools/slice_sheet.gd -- scout_from_chatgpt.png art/units/scout.png
```

The slicer removes a flat or checkerboard background (or keeps real
transparency), splits the drawings at the empty bands between them, drops
small specks, lines every frame up on its feet at the bottom center, and
scales the cells to 256 pixels tall. Options: `--cols=3 --rows=2`,
`--height=256`, `--flip` for drawings that face left, `--fly` for
creatures that hover and `--body` for animals that lunge on four legs. Those
two line the frames up on the body, so a stinger or a paw reaching out
doesn't make the whole creature jump.

The three stages of a family's tower come on one sheet. This cuts it into
`tower_bees_1.png` to `tower_bees_3.png`, and makes a first stage lower than
60 percent of the last that tall:

```sh
godot --headless --path . -s tools/slice_sheet.gd -- BLD8.png art/structures/tower_bees.png --cols=3 --rows=1 --height=384 --split --least=60
```

## Drawings from the art studio

Players can also draw creatures in the game (title screen, **Art studio**).
Those are saved on the player's computer in `user://drawings`, never in this
folder. They only ever appear as the creatures of that player's own family
(`custom`), whose unit entries therefore have no `sprite` here.

## Building a painting

While a painting is made, the game shows the easel from
`"construction": { "sprite": "res://art/paintings/easel.png", "sheet": [4, 1] }`
and steps through its frames (blank canvas first) as the work progresses.
When it is done the building's own sprite (the finished, framed painting)
pops on.

The Artist can be a sheet too, with 3 rows: walking,
painting (looped while they work on a painting or a tower, facing it) and
the flourish and bow, played once when a painting is finished. Add
`"sheet": [3, 3]` next to `lead_builder.sprite`. Prompts for all of these
are at the end of [PROMPTS.md](PROMPTS.md).

Artist skins are more sheets like that one, `art/workers/<id>.png`. Clean one
with `tools/slice_sheet.gd` and `--cols=3 --rows=3`, add the id to
`skins.artist.for_sale` in `data/rules/progression.json`, and its name, blurb,
`sprite` and `"sheet": [3, 3]` to `artist_skins` in
`data/presentation/default.json`. A family's own skin needs no list: its id is
the family's, and its look is `artist` in `data/presentation/families/<id>.json`
(placeholders: `tools/artist_skin_art.py` and `artist_skin_art_third.py`, prompts:
`art/prompts/other.json`). Players can also paint their own Artist in
the art studio; that one is saved with their drawings.

Sizes on screen come from `sprite_height_tiles` in the same file (one tile
is one unit of the battlefield grid; a troop is about 1.6 tiles tall).

Team color is shown by the ring painted on the ground under each sprite, so
one image serves both teams. The rule ids (`scout`, `army_tent`, ...) are
the GDD names; the display names next to them are the Artism Wars theme.

## Sounds

Attack sounds are placeholders synthesized when the match starts from the
recipes under `sounds` in `data/presentation/default.json`: one per attack
type (`slashing`, `piercing`, `blunt`, `siege`) for troops, and `towers`
for tower arrows and stones. To use a real sound, put a short `.wav` or
`.ogg` in `audio/` and add `"file": "res://audio/slash.wav"` to that
recipe; the rest of the recipe (`gain_db`, `gap_ms`, `voices`) still sets
its loudness and how often it may repeat. Press **M** in a match to mute.

The original ChatGPT pictures can sit in `art_sources/` at the project
root: Godot skips that folder (`.gdignore`) and git ignores it, so only
the cleaned sheets in `art/` ship with the game.

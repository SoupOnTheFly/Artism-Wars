# ChatGPT prompts for unit sprite sheets

One image per unit. Each image is a **sheet of 6 drawings: 3 columns and 2
rows**. The top row is the walk cycle and the bottom row is the attack. The
game cleans the sheet up (background, spacing, size) with
`tools/slice_sheet.gd`, so the drawings only need to be roughly in a grid.

| Row | Frame 1 | Frame 2 | Frame 3 |
|---|---|---|---|
| Top: walk | left foot forward | feet together (also used when standing) | right foot forward |
| Bottom: attack | wind-up | the hit or shot | follow-through |

The game plays the walk row as 1, 2, 3, 2 and the attack row once per hit.

The title screen, the menus and the ten unlockable families have their own
prompts in [PROMPTS_FAMILIES.md](PROMPTS_FAMILIES.md).

## How to use this

1. Start a new ChatGPT chat for each dimension (Sci-fi, Fantasy, Cartoon,
   then the heroes). Long chats drift in style.
2. Paste the **style block** below as the first message of the chat.
3. Then paste one unit prompt at a time. Do the tier 1 unit of a line first;
   the tier 2 and 3 prompts say "upgraded version of the previous", which
   works best in the same chat.
4. Download each PNG and name it after the rule id in the list (for example
   `scout.png`). Upload them to the project and Claude slices them in, or
   run the slicer yourself (see `art/README.md`).

If ChatGPT puts the drawings in a single row of 6, or adds text, ask it to
"redo it as 3 columns and 2 rows, no text". If it draws a gray-and-white
checkerboard instead of a background color, that is fine too, but metal
that is close to that gray may get eaten, so ask for the magenta again.

## Style block (paste once per chat)

```
I'm making 2D sprite sheets for a real-time strategy game seen from a
tilted top-down camera, like a classic 2000s hand-painted fantasy RTS.
Every image I ask for from now on follows these rules:

- One character only, drawn 6 times in a grid of 3 columns and 2 rows,
  evenly spaced with clear empty space between the drawings.
- Top row: a 3-frame walk cycle (left foot forward, feet together, right
  foot forward). Bottom row: a 3-frame attack (wind-up, hit, follow-through).
- Same character, same size, same colors and same camera in all 6 frames.
  The character faces RIGHT, seen from the side and slightly above (3/4 view).
- Full body in every frame, nothing cut off, feet on the same baseline in
  each row.
- Style: chunky, bold, readable silhouette with slightly oversized hands,
  weapons and heads; bright saturated colors; thick dark outline; simple
  cel shading. It should read clearly when shown only 60 pixels tall.
- Background: one flat solid magenta color (#FF00FF) everywhere. No
  shadows on the ground, no scenery, no frames, no grid lines, no text,
  no labels, no numbers.
- Don't make the whole character red or blue (team color is shown on the
  ground under it). Original designs only, not existing characters.
- Square image.
```

If a unit is mostly pink or purple, add "use a flat bright green (#00FF00)
background instead" to its prompt. The slicer reads any flat color.

## Sci-fi dimension

### Starport Painting (tank)

- **scout.png** - Cadet (tier 1, sword). `Sheet for the Cadet: a young space cadet in a cyan-and-white jumpsuit with a small helmet and a short glowing energy blade. Attack: a quick forward slash.`
- **guard.png** - Shield Trooper (tier 2, heavy armor). `Sheet for the Shield Trooper, an upgraded version of the Cadet: bulky cyan-and-white armor, a big glowing energy riot shield and an energy blade. Attack: shield forward, then a slash past it.`
- **captain.png** - Star Commander (tier 3, heavy armor). `Sheet for the Star Commander, the upgraded version of the Shield Trooper: tall ornate power armor with shoulder pads and a short cape, a large two-handed glowing energy sword. Attack: an overhead cleave.`

### Med Bay Painting (support)

- **army_support_1.png** - Patch Drone (tier 1). `Sheet for the Patch Drone: a small white hovering drone with two rotors, a dark visor with green eyes and a red cross. It flies: the top row is a hover bob. Bottom row: it shoots a green spark.`
- **army_support_2.png** - Repair Drone (tier 2). `Sheet for the Repair Drone: an upgraded version of the Patch Drone: a bigger drone with a welding arm. It flies: the top row is a hover bob. Bottom row: the arm fires a welding spark.`
- **army_support_3.png** - Shield Drone (tier 3). `Sheet for the Shield Drone: an upgraded version of the Repair Drone: a blue drone inside a faint light-blue shield bubble. It flies: the top row is a hover bob. Bottom row: a blue energy shot.`

### Plasma Range Painting (DPS)

- **trainee.png** - Plasma Trainee (tier 1). `Sheet for the Plasma Trainee: a young recruit in a teal jumpsuit and closed helmet with a small magenta plasma hammer. Attack: a hammer swing.`
- **breacher.png** - Plasma Breacher (tier 2, blunt). `Sheet for the Plasma Breacher, an upgraded version of the Plasma Trainee: a stocky trooper in thick cyan armor with a heavy plasma hammer that glows at the head. Attack: a big downward hammer smash with a plasma spark.`
- **demolisher.png** - Demolition Mech (tier 3, blunt). `Sheet for the Demolition Mech, the upgraded version of the Plasma Breacher: a small two-legged walking mech with a cockpit and two huge piston fists. Walk: stomping steps. Attack: one fist pumps back and punches forward.`

### Hangar Mural (flying siege)

These fly. The walk row is a hover bob, and nothing touches the ground.

- **jeep.png** - Hover Buggy (tier 1). `Sheet for the Hover Buggy: a small flying hover buggy with glowing cyan thrusters underneath and a mini cannon on top. Top row: hovering, bobbing slightly up and down with flickering thrusters. Bottom row: the cannon recoils and fires a plasma shell with a muzzle flash.`
- **half_track.png** - Sky Crawler (tier 2). `Sheet for the Sky Crawler, an upgraded version of the Hover Buggy: a larger armored hover gunship with four thrusters and twin cannons. Top row: hovering bob. Bottom row: both cannons fire one after another.`
- **heavy_tank.png** - Sky Fortress (tier 3). `Sheet for the Sky Fortress, the upgraded version of the Sky Crawler: a heavy flying armored fortress with a big artillery turret and glowing engines. Top row: slow heavy hovering bob. Bottom row: the turret recoils and fires a huge plasma shell.`

### Paid reinforcement

- **mortar_wagon.png** - Plasma Mortar. `Sheet for the Plasma Mortar: a sturdy wheeled cart carrying a fat plasma mortar tube, cyan-and-white plating. Top row: rolling forward (wheels turning). Bottom row: the mortar tilts up, fires a glowing shell high into the air, and recoils.`

## Fantasy dimension

### Starlight Shrine (tank)

- **beacon.png** - Laser Paladin (tier 1). `Sheet for the Laser Paladin: a knight in white-and-gold armor holding a lance that glows like a laser. Attack: point the lance and fire a bright laser beam.`
- **prism.png** - Prism Knight (tier 2). `Sheet for the Prism Knight, an upgraded version of the Laser Paladin: crystal armor and a prism shield that splits light. Attack: raise the shield and fire a rainbow beam from it.`
- **sunburst.png** - Sunburst Seraph (tier 3). `Sheet for the Sunburst Seraph, the upgraded version of the Prism Knight: a winged angelic warrior in gold with a sun halo, feet on the ground. Attack: spread wings and blast a burst of sunlight forward.`

### Storybook Painting (support)

- **flicker.png** - Pixie (tier 1). `Sheet for the Pixie: a tiny fairy with leaf clothes, glowing wings and a thorn dagger, flying just above the ground. Use a flat bright green background. Attack: a darting stab.`
- **echo.png** - Shadow Pixie (tier 2). `Sheet for the Shadow Pixie, an upgraded version of the Pixie: a dark smoky fairy with ragged wings and two shadow daggers. Use a flat bright green background. Attack: a double slash.`
- **mirage.png** - Mirage Fox (tier 3). `Sheet for the Mirage Fox, the upgraded version of the Shadow Pixie: a magical fox with three shimmering ghostly tails. Attack: a pounce with claws, leaving a ghostly afterimage.`

### Enchanted Forest Painting (DPS)

- **spark.png** - Elf Archer (tier 1, arrows). `Sheet for the Elf Archer: a slender elf in a purple-and-green hooded cloak with a wooden longbow. Attack: draw the bow, aim, release the arrow.`
- **flurry.png** - Volley Ranger (tier 2, arrows). `Sheet for the Volley Ranger, an upgraded version of the Elf Archer: leather armor, an overflowing quiver and a recurve bow. Attack: draw, then fire two arrows at once.`
- **starstorm.png** - Starfall Ranger (tier 3, arrows). `Sheet for the Starfall Ranger, the upgraded version of the Volley Ranger: a silver-and-purple elite ranger with a glowing starlight bow. Attack: draw, then loose a shining star-shaped arrow.`

### Castle Siege Fresco (siege)

- **page_rider.png** - Catapult (tier 1). `Sheet for the Catapult: a small wooden wheeled catapult pushed by a stout bearded gnome. Top row: rolling forward. Bottom row: the arm swings up and throws a rock.`
- **reel_runner.png** - Trebuchet (tier 2). `Sheet for the Trebuchet, an upgraded version of the Catapult: a tall wheeled wooden trebuchet with iron fittings and a counterweight, crewed by a gnome. Top row: rolling forward. Bottom row: counterweight drops, the sling whips over and hurls a boulder.`
- **frame_breaker.png** - Siege Giant (tier 3). `Sheet for the Siege Giant, the upgraded version of the Trebuchet: a huge mossy stone-skinned giant in rough leather, carrying a boulder. Attack: lift the boulder overhead and hurl it forward.`

### Paid reinforcement

- **kite_battery.png** - Kite Battery. `Sheet for the Kite Battery: a small wooden wagon with a rack of enchanted glowing war kites, pulled along by a sprite. Top row: rolling forward, kites fluttering. Bottom row: a kite launches upward trailing sparks.`

## Cartoon dimension

### Bug Garden Painting (tank)

- **ladybug.png** - Ladybug (tier 1). `Sheet for the Ladybug: a round red cartoon ladybug with black spots, big eyes and orange shoes. Walk: a quick scuttle. Attack: a headbutt.`
- **beetle.png** - Bouncy Beetle (tier 2, blunt). `Sheet for the Bouncy Beetle, an upgraded version of the Ladybug: a round, shiny orange cartoon beetle on springy legs. Walk: bouncing along. Attack: crouch, spring up, slam down.`
- **iron_beetle.png** - Anvil Beetle (tier 3, heavy armor). `Sheet for the Anvil Beetle, the upgraded version of the Bouncy Beetle: a heavy beetle whose shell is a black iron anvil, with a determined face. Attack: rears up and slams the anvil shell down.`

### Robot Workshop (support)

- **rivet.png** - Tin Bot (tier 1). `Sheet for the Tin Bot: a little tin wind-up robot with a key in its back and rivet details. Walk: stiff toy steps. Attack: a wind-up punch.`
- **bolter.png** - Bolt Bot (tier 2). `Sheet for the Bolt Bot, an upgraded version of the Tin Bot: taller, with lightning-bolt antennas and electric fists. Attack: a crackling punch.`
- **anvil.png** - Mega Bot (tier 3). `Sheet for the Mega Bot, the upgraded version of the Bolt Bot: a huge chunky robot with massive arms and a tiny head. Attack: a two-handed overhead smash.`

### Toon Town Painting (DPS)

- **mouse.png** - Toon Mouse (tier 1, sword). `Sheet for the Toon Mouse: an original scrappy gray cartoon mouse with a red bandana and a sewing-needle sword, 1930s rubber-hose cartoon style but in our colors. Attack: a quick needle jab.`
- **spinner.png** - Tornado Pup (tier 2, sword). `Sheet for the Tornado Pup, an upgraded version of the Toon Mouse: an excited cartoon puppy with a scarf. Walk: trotting. Attack: spins into a small whirling tornado with its claws out.`
- **whirlwind.png** - Whirlwind Wolf (tier 3, sword). `Sheet for the Whirlwind Wolf, the upgraded version of the Tornado Pup: a lanky cartoon wolf with wind swirling around its paws. Attack: spins into a big slashing whirlwind.`

### Junkyard Doodle (siege)

- **ram.png** - Battering Rhino (tier 1). `Sheet for the Battering Rhino: a cartoon rhino wearing a dented metal helmet with a battering-ram horn. Walk: plodding. Attack: lowers its head and charges a short headbutt.`
- **piston.png** - Piston Rhino (tier 2). `Sheet for the Piston Rhino, an upgraded version of the Battering Rhino: junk-metal armor patched with bolts and a piston-powered horn. Attack: the piston shoots the horn forward with a puff of steam.`
- **steam_roller.png** - Steamroller (tier 3). `Sheet for the Steamroller, the upgraded version of the Piston Rhino: a chunky cartoon steamroller with angry eyes on the front and a smoking chimney. Top row: rolling forward. Bottom row: it rears up and slams the roller down with a puff of smoke.`

### Paid reinforcement

- **gate_crasher.png** - Gate Crasher. `Sheet for the Gate Crasher: a big wind-up toy truck with a giant key on its back and a battering ram on the front. Top row: rolling forward, key turning. Bottom row: pulls back, then rams forward with a BONK impact star (no text).`

## Tier 6 milestone creatures

Tiers 4 and 5 are rank-ups of the tier 3 unit and tiers 7 to 10 are
rank-ups of the tier 6 creature, so they reuse the same art: the game draws
them a little bigger with a gold pip over the head per rank. Only tier 6
needs new art: a new, grander creature at the end of each line. Do these
in the same chat as their line so they look like the next step up.

- **captain_prime.png** - Star Admiral (Sci-fi melee). `Sheet for the Star Admiral, the ultimate form of the Star Commander: a towering fleet admiral in gleaming white-and-cyan power armor with a glowing crest, a long flowing cape and a huge plasma greatsword. Attack: a wide sweeping cleave leaving a trail of light.`
- **demolisher_prime.png** - Titan Mech (Sci-fi melee). `Sheet for the Titan Mech, the ultimate form of the Demolition Mech: a huge armored battle mech with glowing cyan vents and two enormous hydraulic fists. Walk: heavy stomps. Attack: a ground-shaking double-fist slam.`
- **heavy_tank_prime.png** - Star Dreadnought (Sci-fi flying siege). `Sheet for the Star Dreadnought, the ultimate form of the Sky Fortress: a massive flying battleship with layered armor, many glowing engines and a giant main cannon. Top row: slow heavy hovering bob. Bottom row: the main cannon charges and fires a huge plasma blast.`
- **starstorm_prime.png** - Comet Warden (Fantasy ranged). `Sheet for the Comet Warden, the ultimate form of the Starfall Ranger: a radiant elven warden in silver and violet with a crescent-moon bow and a cloak full of stars. Attack: draw and loose a blazing comet arrow.`
- **army_support_prime.png** - Guardian Drone (Sci-fi support). `Sheet for the Guardian Drone, the ultimate form of the Shield Drone: a large white and gold drone with a small crown and a golden shield bubble. It flies: the top row is a hover bob. Bottom row: a golden energy blast.`
- **frame_breaker_prime.png** - Mountain Titan (Fantasy siege). `Sheet for the Mountain Titan, the ultimate form of the Siege Giant: a colossal giant made of mossy rock with crystals growing from its shoulders. Attack: tear up a huge boulder and hurl it forward.`
- **iron_beetle_prime.png** - Juggernaut Beetle (Cartoon melee). `Sheet for the Juggernaut Beetle, the ultimate form of the Anvil Beetle: an enormous cartoon beetle armored like a tank with riveted iron plates and a determined scowl. Attack: rears up and body-slams the ground with a cartoon shockwave.`
- **whirlwind_prime.png** - Hurricane Wolf (Cartoon melee). `Sheet for the Hurricane Wolf, the ultimate form of the Whirlwind Wolf: a big wild cartoon wolf with a storm cloud mane and lightning in its fur. Attack: spins into a huge storm-cloud tornado with claws flashing.`
- **steam_roller_prime.png** - Road Wrecker (Cartoon siege). `Sheet for the Road Wrecker, the ultimate form of the Steamroller: a monstrous cartoon steamroller with two spiked rollers, angry eyes, three smokestacks and a grinning grille. Top row: rolling forward. Bottom row: rears up and slams down with a burst of smoke.`
- **sunburst_prime.png** - Solar Archangel (Fantasy melee). `Sheet for the Solar Archangel, the ultimate form of the Sunburst Seraph: a tall winged warrior of light in gold armor with four wings and a blazing sun halo, feet on the ground. Attack: raise both hands and fire a beam of pure sunlight.`
- **anvil_prime.png** - Giga Bot (Cartoon melee). `Sheet for the Giga Bot, the ultimate form of the Mega Bot: a gigantic toy robot with a wind-up key the size of a door, glowing eyes and fists like wrecking balls. Attack: a two-handed overhead smash with sparks.`
- **mirage_prime.png** - Dream Fox (Fantasy ranged). `Sheet for the Dream Fox, the ultimate form of the Mirage Fox: a large magical fox with nine shimmering ghostly tails and a starry coat. Use a flat bright green background. Attack: a pounce that splits into ghostly afterimages.`

## Heroes

Heroes are drawn a bit larger in the game. Their attack row is also used
when they cast their ability. Heroes keep one sheet through all 10 levels.

- **elder_dragon.png** - Elder Dragon (melee, Tail Slam). Uses the finished `ink_dragon_prime.png`: no new picture needed.
- **chalk_witch.png** - Chalk Witch (ranged, Chalk Burst). `Sheet for the hero Chalk Witch: a witch in white robes dusted with chalk, holding a giant stick of chalk like a wand. Attack: swing the chalk and blast a cloud of white chalk dust forward.`
- **hall_monitor.png** - Hall Monitor (melee, Time Out). `Sheet for the hero Hall Monitor: a stern armored warden with a golden-yellow sash, a whistle, a big stop-sign shield and a ruler-shaped sword. Attack: blow the whistle and swing the ruler.`
- **static_kid.png** - Static Kid (ranged, Short Circuit). `Sheet for the hero Static Kid: a kid with wild crackling light-blue static hair and electric gloves. Attack: rub the gloves, then shoot a bolt of electricity.`
- **parade_marshal.png** - Parade Marshal (melee, Drum Roll). `Sheet for the hero Parade Marshal: a grand drum major in a red-and-gold uniform with a tall plumed hat, a marching drum and a heavy baton. Walk: marching. Attack: a mighty baton strike.`
- **gear_queen.png** - Gear Queen (ranged, Blade Storm). `Sheet for the hero Gear Queen: a regal clockwork queen in lavender and brass with a gear crown, surrounded by small spinning gear blades. Use a flat bright green background. Attack: throws a storm of spinning gear blades.`

## Painting a portal: easel, builders and finished paintings

A new painting goes up in three steps in the game: a blank canvas on an
easel appears, the builder stands beside it slashing flashy brush strokes
while the canvas fills in stage by stage, then the builder finishes with a
flourish and a bow and the finished painting pops on in its frame.

Do these in one ChatGPT chat (style block first) so the easel and the
paintings match.

### The easel (one sheet for every painting)

- **easel.png** (4 columns, 1 row). `Sheet for the construction easel: the same wooden artist's easel with a large canvas, drawn 4 times in one row of 4 columns (instead of 3 x 2), seen from the front and slightly above. Frame 1: a blank white canvas. Frame 2: a few bold sketch lines and first splashes of paint. Frame 3: half painted, swirling bright colors like a magic portal opening. Frame 4: almost finished, glowing swirl of color, no frame yet. Same easel, same size, same position in every frame.`

Slice it with `--cols=4 --rows=1`.

### Builders (3 columns, 3 rows)

Builders have three rows: walk, paint, and the flourish and bow.

```
Builder sheets are 3 columns and 3 rows instead of 3 x 2.
Top row: 3-frame walk cycle facing right.
Middle row: 3 frames of aggressively flashy brush strokes facing right,
at an easel just off the right edge (don't draw the easel): a big
sweeping stroke, a wild flick with paint splattering through the air,
a dramatic jab.
Bottom row: the finish: frame 1 a showy flourish with the brush raised
high trailing a ribbon of paint, frame 2 a deep theatrical bow, frame 3
standing up proud with the brush held high.
```

- **artist.png** - Artist. `Builder sheet for the Artist, the hero painter: a confident artist in a white smock with paint stains, a red beret, a big paint palette in one hand and a long brush in the other.`
- **futurist.png** - Futurist (Sci-fi). `Builder sheet for the Futurist: a sleek sci-fi painter in a cyan-and-white jumpsuit with a visor, painting with a glowing light-brush and a holographic palette.`
- **illuminator.png** - Illuminator (Fantasy). `Builder sheet for the Illuminator: a robed fantasy painter-mage in purple with a quill-brush that trails sparkling magic ink and a floating spellbook palette. Use a flat bright green background.`
- **cartoonist.png** - Cartoonist (Cartoon). `Builder sheet for the Cartoonist: a lanky, rubbery cartoon painter in orange overalls with a giant oversized brush and a paint bucket, very bouncy poses.`
- **art_dealer.png** - Art Dealer (Trade). `Builder sheet for the Art Dealer: a dapper art dealer in a gold waistcoat and top hat with a monocle, painting with a fancy gilded brush.`

### Finished paintings (one picture each)

These are single pictures, not sheets: the finished painting on the same
easel as above, now in a frame. Prompt: `Not a sheet this time: one
single picture of the easel from before holding a finished, framed
painting.` and then:

- **army_tent.png** - Starport Painting (Sci-fi). `The painting shows a glowing sci-fi starport with rockets lifting off, in a sleek chrome frame with cyan lights.`
- **motor_pool.png** - Hangar Mural (Sci-fi). `The painting shows a sci-fi hangar full of hover vehicles, in a heavy riveted metal frame with cyan lights.`
- **sketch_studio.png** - Enchanted Forest Painting (Fantasy). `The painting shows a glowing enchanted forest with an elven archway, in a carved gold frame wrapped in vines.`
- **effects_stage.png** - Castle Siege Fresco (Fantasy). `The painting shows a fantasy castle under siege with catapults, in a heavy carved stone-and-gold frame.`
- **spring_bench.png** - Toon Town Painting (Cartoon). `The painting shows a bouncy cartoon town with crooked houses, in a chunky wobbly orange cartoon frame.`
- **gear_foundry.png** - Junkyard Doodle (Cartoon). `The painting shows a cartoon junkyard full of springs and scrap, in a frame made of bent pipes and bolts.`
- **signal_booth.png** - Starlight Shrine (Fantasy). `The painting shows a shrine of starlight and crystal beams, in a white-gold frame with both runes and circuit lines.`
- **repair_shed.png** - Robot Workshop (Cartoon). `The painting shows a toy-robot workshop with gears and wind-up keys, in a chrome frame with cartoon rivets.`
- **flipbook_press.png** - Storybook Painting (Fantasy). `The painting shows an open storybook with fairy-tale creatures leaping out, in a carved wood frame with cartoon sparkles.`
- **army_support.png** - Med Bay Painting (Sci-fi). `The painting shows a bright space-station med bay with hovering drones, in a clean white metal frame with green lights.`
- **army_dps.png** - Plasma Range Painting (Sci-fi). `The painting shows a training range with glowing magenta plasma targets, in a teal metal frame.`
- **windup_tank.png** - Bug Garden Painting (Cartoon). `The painting shows a garden of giant cartoon flowers full of beetles and ladybugs, in a frame of twisted leaves.`
- **hero_painting.png** - Hero Painting (every player). `The painting shows a red shield in front of two crossed swords under a golden crown, in a splendid gold frame with a purple banner.`
- **gallery.png** - Art Gallery (economy). `Not a painting: a small classical art gallery pavilion with columns, a gold sign with no text, and framed pictures in the windows.`

Slice them with `--cols=1 --rows=1` to clear the background.

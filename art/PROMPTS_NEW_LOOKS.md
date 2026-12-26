# ChatGPT art prompts

21 jobs, 324 images. Each block below is one message for one ChatGPT chat and makes a whole family or art set. Mike runs them all and drops the pictures in one folder; then they get cut and wired in.

The looks were settled with Mike on December 23, 2026. These replace the unit, painting, title and menu prompts in [PROMPTS.md](PROMPTS.md) and [PROMPTS_FAMILIES.md](PROMPTS_FAMILIES.md); only the builder sheets are still there.

**Telling pictures apart:** sheets carry their code (FAN01) in the top left corner, which `tools/slice_sheet.gd` removes. Pictures without one (ground textures, wide menu pictures) go by the look and by the time in the file name, which follows the list order. The rule ids or slots of every code are in the tables. Map sets fill the slots of `art/skins/<skin>/`. Artist skins go to `art/workers/<id>.png`; `classic` replaces `artist.png`.

**Cutting:** creatures are 3 x 2, the four paintings of a family 2 x 2, Artist skins 3 x 3, everything else as the entry says (`--cols`, `--rows`). Ground textures are never perfectly seamless: offset and blend the edges.

## Fantasy

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as FAN01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
Old sword-and-sorcery paperback cover, painted in oils with a big bristle brush. Thick, fast, visible strokes. Big masses of near-black umber shadow swallow half the body, and one warm, low light picks out the face, the shoulder and the weapon. Earth colors only: umber, ochre, bone, rust, dull olive, with one small muted accent. Bodies are heavy and muscular, twisted mid-motion, weight thrown onto one leg, necks thick, faces grim. Sharp paint on the face and hands, rough unfinished strokes everywhere else. No outlines, but keep the outer edge of the figure crisp. Savage and physical, never pretty or polished.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
FAN01 - Paladin: A scarred veteran knight, broad as a door, in dented bone-colored plate over chainmail, bareheaded with cropped gray hair, a heavy longsword in both hands. Attack: a brutal downward cut with the whole body behind it. [walk]
FAN02 - Elf Archer: A lean, wiry, weathered elf hunter with long ears and a hard face, in a ragged olive hood and leathers, with a rough longbow as tall as he is. Attack: a deep full draw with the back muscles straining, then the release. [walk]
FAN03 - Pixie: A small wild forest sprite, more insect than doll: wiry, moss-stained, fierce eyes, clothed in bark and dead leaves, with ragged moth wings in ochre and brown. Attack: flings a fistful of pale dust forward, whole body whipping round. [fly]
FAN04 - Catapult: A crude small catapult of rough timber, rope and iron on two wheels, shoved along by one thickset, bearded, sweating gnome in a rust-red cap. Attack: the gnome hauls the lever and the throwing arm snaps up. [roll]
FAN05 - Elder Dragon: An ancient, heavy, crocodile-like dragon on four thick legs, scarred hide in dark umber and dull olive, bone-yellow horns and belly, torn wings folded back. Low, coiled and huge. Attack: twists its whole body and swings its massive tail forward like a club. [walk]
FAN06 - Chalk Witch: A gaunt, powerful old sorceress in layered bone-white rags dusted with chalk, a wide crooked hat and wild iron-gray hair, gripping a staff-sized stick of raw white chalk. Attack: plants her feet and slams the chalk forward with both arms. [walk]
FAN07 - Prism Knight: The Paladin, now grimmer and bulkier: a closed iron helm, black-iron plate with rough slabs of raw quartz bolted on the shoulders, a big jagged slab of dull crystal as a shield and a short heavy blade. Attack: drives forward shield first, then chops. [walk]
FAN08 - Volley Ranger: The Elf Archer, now a battle-hardened ranger: long tangled blond hair, a wolf pelt over the shoulders, a bristling quiver and a thick recurve bow of horn. Attack: draws with two arrows on the string, leaning back hard, then releases. [walk]
FAN09 - Shadow Pixie: The Pixie gone dark: a lean, bat-winged sprite wrapped in tattered charcoal cloth, long clawed fingers, pale eyes in a face lost in shadow. Attack: lunges and flings a handful of black dust. [fly]
FAN10 - Trebuchet: A tall, creaking trebuchet of black timber and rusty iron on heavy wheels, with a great stone block as counterweight and one burly gnome hanging from the rope. Attack: the counterweight drops and the long arm whips over. [roll]
FAN11 - Sunburst Seraph: A massive winged warrior, feet planted on the ground: heavy eagle wings in ochre and brown, a battered bronze breastplate, a plain bronze sun disc behind the head and a broad two-handed sword. Attack: wings thrown wide, a huge sideways cut. [walk]
FAN12 - Starfall Ranger: An elite elf hunter, tall and silver-haired, in a long dark cloak lined with gray fur, face half in shadow, with a huge pale bow of carved bone. Attack: drops into a deep lunge at full draw, then releases. [walk]
FAN13 - Mirage Fox: A big, lean, wolfish fox with a scarred muzzle, rust and charcoal fur and three long smoke-dark tails lashing like whips. Attack: rears back and snaps forward with all three tails thrown over its back. [walk]
FAN14 - Siege Giant: A colossal hunched giant with tiny eyes and an enormous back and forearms, hide like mossy stone, wearing a scrap of leather, dragging a boulder. Attack: heaves the boulder overhead, spine arched, and hurls it. [walk]
FAN15 - Solar Archangel: The towering final form of the Sunburst Seraph: four ragged, vulture-like wings, dented dark-gold armor, a face lost in black shadow under a crown of rough bronze sun rays, and an immense slab of a sword. Attack: brings the sword down from above with all four wings raised. [walk]
FAN16 - Comet Warden: The final form of the Starfall Ranger: an ancient elven warlord with a long white mane, a heavy cloak of black bearskin and a monstrous crescent-shaped war bow. Attack: draws the bow with the whole body bent like a spring, then releases. [walk]
FAN17 - Dream Fox: The final form of the Mirage Fox: a horse-sized beast fox with a pale bone-colored face, a black mane and nine long tails fanned out like dark flames. Attack: crouches, then bursts forward with jaws open and the tails flaring. [walk]
FAN18 - Mountain Titan: The final form of the Siege Giant: a walking mountain with a tiny brutal head sunk between shoulders of cracked rock, dead trees and slabs of raw crystal on its back, fists like boulders. Attack: rips up a boulder and hurls it in a full-body throw. [walk]
FAN19 - Kite Battery: A rough wooden war wagon with a rack of ragged, dagger-shaped war kites of stretched hide in rust and bone, pulled by one straining, muscular goblin. Attack: the goblin yanks the rope and the rack tilts up. [roll]
FAN20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a shrine of starlight and crystal beams. Top right: an open storybook with fairy-tale creatures leaping out. Bottom left: an enchanted forest with an elven archway. Bottom right: a fantasy castle under siege with catapults.

Start now with FAN01.
```

| Code | File |
|---|---|
| FAN01 | beacon |
| FAN02 | spark |
| FAN03 | flicker |
| FAN04 | page_rider |
| FAN05 | elder_dragon |
| FAN06 | chalk_witch |
| FAN07 | prism |
| FAN08 | flurry |
| FAN09 | echo |
| FAN10 | reel_runner |
| FAN11 | sunburst |
| FAN12 | starstorm |
| FAN13 | mirage |
| FAN14 | frame_breaker |
| FAN15 | sunburst_prime |
| FAN16 | starstorm_prime |
| FAN17 | mirage_prime |
| FAN18 | frame_breaker_prime |
| FAN19 | kite_battery |
| FAN20 | signal_booth, flipbook_press, sketch_studio, effects_stage |

## Cartoon

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as CAR01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A 1990s Saturday-morning TV cartoon, drawn by hand on animation cels. Thick black outlines of uneven width that wobble a little and don't always close. Completely flat colors, at most one hard-edged shadow shape, no other shading. Bodies built from simple shapes such as a bean, a brick or a pear, with wonky proportions: huge head, tiny legs, noodle arms. Big mismatched white eyes with small black pupils, an oversized mouth and one stupid, very clear expression. Off-kilter colors like mustard, teal, brick red and sickly green. Wildly exaggerated poses with squash and stretch, different in every frame.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
CAR01 - Ladybug: A ladybug shaped like half a melon, brick red with three lopsided black spots, tiny orange sneakers and a furious unibrow. Walk: a frantic scuttle. Attack: a flying headbutt, body squashed flat on the hit. [walk]
CAR02 - Toon Mouse: A scrawny gray mouse with one ear bigger than the other, buck teeth, a red bandana and a sewing needle held like a sword. Attack: winds up far too much, then a stretched-out jab. [walk]
CAR03 - Tin Bot: A dented tin-can robot with a wind-up key in its back, one big eye and one small eye, an underbite and hose arms with mittens. Walk: a stiff waddle. Attack: one arm stretches out in a long punch. [walk]
CAR04 - Battering Rhino: A pear-shaped, dim-witted rhino in a dented bucket helmet, with tiny legs and a horn like a battering ram. Attack: paws the ground, then charges with its body stretched long. [walk]
CAR05 - Parade Marshal: A puffed-up drum major: a gigantic chest, matchstick legs, a mustache wider than his face, a ridiculously tall plumed hat, a mustard-and-red uniform and a heavy baton. Walk: extreme high-stepping march. Attack: a mighty swing that nearly spins him around. [walk]
CAR06 - Gear Queen: A haughty wind-up queen shaped like a bell, with half-closed eyes, a huge beehive of hair, a crooked gear for a crown and saw-toothed gears balanced on her fingers. Teal and brass colors. Attack: flicks a gear from behind her back like a frisbee. [walk]
CAR07 - Bouncy Beetle: The Ladybug, upgraded: a round orange beetle with coil-spring legs and a crazed, delighted grin. Walk: boinging along. Attack: squashes down like a pancake, shoots up tall, then belly-flops. [walk]
CAR08 - Tornado Pup: A hyperactive brown puppy with a giant head, tongue flapping, pupils pointing in different directions and a teal scarf. Attack: twists itself up like a corkscrew, then unwinds with its claws out. [walk]
CAR09 - Bolt Bot: The Tin Bot, upgraded: a tall, skinny robot shaped like a battery, with zigzag antennas, spinning-top eyes and big rubber gloves. Attack: shakes all over, then a jolting two-finger zap pose. [walk]
CAR10 - Piston Rhino: The Battering Rhino, upgraded: the same dim rhino wrapped in junkyard scrap, a boiler strapped on its back and a plunger-like piston horn. Attack: the horn pulls all the way in, then shoots out. [walk]
CAR11 - Anvil Beetle: The Bouncy Beetle, upgraded: a wide, grumpy beetle whose whole shell is a black iron anvil, its legs bowed under the weight, sweating and proud of it. Attack: rears up and drops flat like a stone. [walk]
CAR12 - Whirlwind Wolf: The Tornado Pup, all grown up: a lanky wolf with a barrel chest, tiny waist, noodle legs, a jaw full of crooked teeth and a sly look. Attack: winds up like a rubber band, then a stretched, spinning claw swipe. [walk]
CAR13 - Mega Bot: The Bolt Bot, upgraded: a robot built like a refrigerator with a tiny head, one light bulb on top and arms so big that the knuckles drag. Attack: raises both fists and slams them down, whole body squashing. [walk]
CAR14 - Steamroller: A living steamroller with a bad temper: angry eyes for headlights, a big-chinned mouth above the roller, a crooked chimney. Mustard and brick red. Attack: rears up on its back wheels and slams down. [roll]
CAR15 - Juggernaut Beetle: The final form of the Anvil Beetle: a beetle as big as a tank, plated in badly riveted scrap iron, tiny furious eyes, a jaw like a drawer. Attack: rears up impossibly tall, then a full belly slam. [walk]
CAR16 - Hurricane Wolf: The final form of the Whirlwind Wolf: a huge wild wolf whose mane is a lumpy gray storm cloud with one zigzag of mustard lightning, pinwheel eyes and a mad grin. Attack: twists into a spiral and lashes out with giant paws. [walk]
CAR17 - Giga Bot: The final form of the Mega Bot: a gigantic toy robot, a wind-up key as big as a door, a TV-set head with a crooked smile and wrecking-ball fists. Attack: a two-fisted overhead smash that squashes its own legs. [walk]
CAR18 - Road Wrecker: The final form of the Steamroller: a monster machine with two spiked rollers, three bent chimneys and a grille full of mismatched teeth. Attack: rears up roaring, then slams down. [roll]
CAR19 - Gate Crasher: A fat wind-up toy truck with a giant key on its back, a battering ram for a nose and the crossed eyes of someone about to do something dumb. Attack: pulls back like a slingshot, then rams forward stretched long. [roll]
CAR20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a garden of giant cartoon flowers full of beetles and ladybugs. Top right: a toy-robot workshop with gears and wind-up keys. Bottom left: a bouncy cartoon town with crooked houses. Bottom right: a cartoon junkyard full of springs and scrap.

Start now with CAR01.
```

| Code | File |
|---|---|
| CAR01 | ladybug |
| CAR02 | mouse |
| CAR03 | rivet |
| CAR04 | ram |
| CAR05 | parade_marshal |
| CAR06 | gear_queen |
| CAR07 | beetle |
| CAR08 | spinner |
| CAR09 | bolter |
| CAR10 | piston |
| CAR11 | iron_beetle |
| CAR12 | whirlwind |
| CAR13 | anvil |
| CAR14 | steam_roller |
| CAR15 | iron_beetle_prime |
| CAR16 | whirlwind_prime |
| CAR17 | anvil_prime |
| CAR18 | steam_roller_prime |
| CAR19 | gate_crasher |
| CAR20 | windup_tank, repair_shed, spring_bench, gear_foundry |

## Bees

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as BEE01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A page from a super cute picture book for small children, drawn with wax crayon and flat poster paint. Very round, chubby shapes: the head is half of the body, with tiny stubby limbs and wings that look too small to work. Two plain black dot eyes set far apart, a tiny mouth, round peach cheeks. Soft, waxy, dark brown outline with visible crayon grain. Flat butter yellow, honey orange, warm brown and cream. Even the scary ones are adorable and trying very hard to look tough.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
BEE01 - Honey Badger: A stocky, grumpy honey badger on four legs, black fur with a white back and long claws. Walk: a stubborn trot. Attack: a claw swipe. [walk]
BEE02 - Worker Bee: A small round yellow-and-black bee with a tiny stinger spear. Attack: a quick jab with the stinger. [fly]
BEE03 - Nectar Bee: A small pale-yellow bee carrying a pink flower full of nectar. Attack: it flings sticky nectar. [fly] Background: bright green (#00FF00).
BEE04 - Bumble Bomber: A fat fuzzy bumblebee carrying a seed bomb in its legs. Attack: drops and throws the seed bomb forward. [fly]
BEE05 - Bee-owulf: A mighty warrior bee with a horned viking helmet and a battle axe. Attack: a huge axe chop. Bigger and bolder than the other creatures, with one unmistakable feature. [fly]
BEE06 - The Beekeeper: A calm human beekeeper in a white suit and veil with a smoker can. Attack: puffs a cloud of smoke forward. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
BEE07 - Bramble Badger: An upgraded version of the Honey Badger: the same badger, bigger, with a thorny bramble vine wrapped over its back as armor. Walk: a stubborn trot. Attack: a double claw swipe. [walk]
BEE08 - Soldier Bee: An upgraded version of the Worker Bee: a bee with a little steel helmet and a lance. Attack: a fast lance thrust. [fly]
BEE09 - Honey Bee: An upgraded version of the Nectar Bee: a chubby bee dripping with golden honey, carrying a honey dipper as a club. Attack: a sticky smack with the dipper, honey splashing. [fly]
BEE10 - Pollen Bomber: An upgraded version of the Bumble Bomber: a bigger bumblebee with pilot goggles and two sacks of bright yellow pollen. Attack: hurls a pollen sack that puffs. [fly]
BEE11 - Honeycomb Knight: The upgraded version of the Bramble Badger: a big badger in golden honeycomb plate armor and a matching helmet. Walk: a heavy trot. Attack: rears up and slashes with both claws. [walk]
BEE12 - Hornet: The upgraded version of the Soldier Bee: a sharp orange-and-black hornet with angry eyes and a long barbed stinger. Attack: a double stab. [fly]
BEE13 - Queen's Guard: The upgraded version of the Honey Bee: a big royal guard bee in gold armor with a honeycomb shield and a heavy honey mace. Attack: a mace swing, honey splashing. [fly]
BEE14 - Hive Carrier: The upgraded version of the Pollen Bomber: a flying beehive carried by four bees on ropes. Attack: the hive tips and shoots a glob of honey forward. [fly]
BEE15 - Badger King: The ultimate form of the Honeycomb Knight: a huge badger in gleaming gold honeycomb armor with a crown and scars. Walk: a slow, proud march. Attack: a giant claw slash. [walk]
BEE16 - Murder Hornet: The ultimate form of the Hornet: a huge dark orange hornet with armor plates, glowing eyes and a stinger like a sword. Attack: a vicious triple stab. [fly]
BEE17 - Queen Bee: The ultimate form of the Queen's Guard: a majestic queen bee with a crown, a fur collar and a long golden scepter. Attack: a scepter strike with a burst of honey. [fly]
BEE18 - Flying Fortress Hive: The ultimate form of the Hive Carrier: an enormous flying fortress made of honeycomb with wings and little towers. Attack: its front opens and fires a giant honey blast. [fly]
BEE19 - Honey Bear: A big brown bear with a honey pot stuck on one paw and bees buzzing around it, walking on the ground. Attack: a heavy swing with the honey pot. [walk]
BEE20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a grassy hill with a dark badger burrow and honey dripping by the entrance. Top right: a golden mosaic of honeycomb with dripping honey. Bottom left: a golden beehive with honeycomb inside. Bottom right: a field of giant flowers in full bloom.

Start now with BEE01.
```

| Code | File |
|---|---|
| BEE01 | bees_tank_1 |
| BEE02 | bees_dps_1 |
| BEE03 | bees_support_1 |
| BEE04 | bees_siege_1 |
| BEE05 | bees_hero_melee |
| BEE06 | bees_hero_ranged |
| BEE07 | bees_tank_2 |
| BEE08 | bees_dps_2 |
| BEE09 | bees_support_2 |
| BEE10 | bees_siege_2 |
| BEE11 | bees_tank_3 |
| BEE12 | bees_dps_3 |
| BEE13 | bees_support_3 |
| BEE14 | bees_siege_3 |
| BEE15 | bees_tank_prime |
| BEE16 | bees_dps_prime |
| BEE17 | bees_support_prime |
| BEE18 | bees_siege_prime |
| BEE19 | bees_paid |
| BEE20 | bees_tank, bees_support, bees_dps, bees_siege |

## Soup

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as SOUP01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A spot illustration from a 1950s American diner menu or food advert. Loose, lively brush-and-ink lines with flat colors printed slightly out of register, and coarse printed dots for the one shadow tone. Simple, cheerful faces with pie-cut eyes and eager grins, and jaunty poses as if selling something. Only tomato red, mustard yellow, mint green, cream and black ink, on cheap matte paper.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
SOUP01 - Dumpling: A plump white steamed dumpling with a face, tiny legs and tiny arms. Attack: a belly bump. [walk]
SOUP02 - Soup on the Fly: A blue bowl of orange soup with a smiling face and two white feathered wings flapping on its sides, steam rising. Attack: it tilts forward and splashes hot soup down and to the right. [fly]
SOUP03 - Kitchen Hand: A kitchen boy in an apron carrying a small steaming bowl. Attack: flicks hot broth with a spoon. [walk]
SOUP04 - Ladle Lobber: A small wooden cart with a giant ladle used as a catapult arm. Attack: the ladle whips over and throws a meatball. [roll]
SOUP05 - The Big Dipper: A knight in pot-and-pan armor with a wok for a helmet and a giant ladle as a hammer. Attack: a crushing ladle swing. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
SOUP06 - Chef Simmer: A proud chef with a curled mustache and a purple pot that never stops boiling. Attack: hurls a boiling splash that bursts. Bigger and bolder than the other creatures, with one unmistakable feature. [walk] Background: bright green (#00FF00).
SOUP07 - Noodle Knight: An upgraded version of the Dumpling: a knight whose body is a red noodle cup, with noodle hair and a big spoon as a sword. Attack: a spoon slash. [walk]
SOUP08 - Chowder Chopper: An upgraded version of the Soup on the Fly: a bigger blue soup bowl with feathered wings, a sail of toast and a carrot propeller. Attack: it leans over and pours boiling chowder down and to the right. [fly]
SOUP09 - Broth Nurse: An upgraded version of the Kitchen Hand: a nurse-cook with a red headband and a blue bowl marked with a heart. Attack: throws a ladle of broth. [walk]
SOUP10 - Kettle Cannon: An upgraded version of the Ladle Lobber: a wheeled iron kettle whose spout is a cannon. Attack: it whistles steam and shoots a boiling blob from the spout. [roll]
SOUP11 - Ramen Samurai: The upgraded version of the Noodle Knight: a samurai whose helmet is a ramen bowl with egg and seaweed, in red armor, with chopsticks as twin swords. Attack: a double chopstick slash. [walk]
SOUP12 - Bisque Bomber: The upgraded version of the Chowder Chopper: a bigger purple tureen with a lid, four wings, aviator goggles and creamy orange bisque inside. Attack: the lid pops and a big blob of bisque drops down and to the right. [fly] Background: bright green (#00FF00).
SOUP13 - Sous Chef: An upgraded version of the Broth Nurse: a sous chef in a tall hat with a purple pot. Attack: throws a splash of soup. [walk] Background: bright green (#00FF00).
SOUP14 - Stockpot Mortar: The upgraded version of the Kettle Cannon: a huge steel stockpot on wheels tilted like a mortar. Attack: it fires a big vegetable with a burst of steam. [roll]
SOUP15 - Pho Shogun: The ultimate form of the Ramen Samurai: a grand shogun in gold-and-red armor with a huge steaming pho bowl helmet and a giant cleaver on a pole. Attack: a wide cleaver sweep trailing steam. [walk]
SOUP16 - Soupernova: The ultimate form of the Bisque Bomber: a golden winged cauldron with soup glowing like a tiny exploding star, sparks and noodles orbiting it. Attack: it erupts with a blazing wave of soup. [fly]
SOUP17 - Grand Chef: The ultimate form of the Sous Chef: a grand chef in white and gold with a crown on a tall hat and a golden cauldron. Attack: a sweeping wave of golden broth. [walk]
SOUP18 - Cauldron Colossus: The ultimate form of the Stockpot Mortar: a colossal black cauldron walking on four iron claw legs with a fiery grin. Attack: it rears back and vomits a giant blob of boiling stew forward. [walk]
SOUP19 - Gravy Train: A little steam train whose tank is a gravy boat, dripping brown gravy. Attack: it shoots a stream of gravy forward. [roll]
SOUP20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a street noodle bar at night with red lanterns. Top right: a cozy kitchen with a giant steaming pot. Bottom left: bowls of soup with wings flying over a kitchen. Bottom right: a still life of a boiling cauldron with vegetables.

Start now with SOUP01.
```

| Code | File |
|---|---|
| SOUP01 | soup_tank_1 |
| SOUP02 | soup_dps_1 |
| SOUP03 | soup_support_1 |
| SOUP04 | soup_siege_1 |
| SOUP05 | soup_hero_melee |
| SOUP06 | soup_hero_ranged |
| SOUP07 | soup_tank_2 |
| SOUP08 | soup_dps_2 |
| SOUP09 | soup_support_2 |
| SOUP10 | soup_siege_2 |
| SOUP11 | soup_tank_3 |
| SOUP12 | soup_dps_3 |
| SOUP13 | soup_support_3 |
| SOUP14 | soup_siege_3 |
| SOUP15 | soup_tank_prime |
| SOUP16 | soup_dps_prime |
| SOUP17 | soup_support_prime |
| SOUP18 | soup_siege_prime |
| SOUP19 | soup_paid |
| SOUP20 | soup_tank, soup_support, soup_dps, soup_siege |

## Dogs

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as DOG01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A quick ink-and-watercolor drawing by a newspaper cartoonist who loves dogs. Scratchy dip-pen lines of changing width that overshoot at the corners, with one or two loose washes of paint that don't stay inside the lines. Lots of plain warm-white paper color left inside the dog. Tan, gray, brown and black, plus one bright collar color. The breed and the mood are instantly clear from the pose. Big noses, expressive eyebrows, floppy ears.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
DOG01 - Bulldog Pup: A tiny bulldog puppy with a big underbite and an oversized collar. Attack: a headbutt. [walk]
DOG02 - Puppy: A small tan puppy with a red collar and big paws. Walk: a bouncy trot. Attack: a hop and a bite. [walk]
DOG03 - Little Howler: A small tan dog with floppy ears, head raised. Attack: a sharp little howl with sound rings. [walk]
DOG04 - Digger Dachshund: A long dachshund with a yellow hard hat, standing in front of a pile of dirt it digs. Walk: short quick steps. Attack: spins its paws and flings a ball of dirt forward. [walk]
DOG05 - Sir Barks-a-Lot: A noble white dog in full knight armor with a red plume. Attack: a charging armored tackle. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
DOG06 - Tennis Ace: A golden retriever in a tennis headband juggling tennis balls. Attack: tosses a ball up and smashes it forward with a paw. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
DOG07 - Bulldog: An upgraded version of the Bulldog Pup: a wide white-and-brown bulldog with an underbite and a studded collar. Walk: a stomping waddle. Attack: a headbutt. [walk]
DOG08 - Greyhound: An upgraded version of the Puppy: a slim gray greyhound with a racing scarf. Walk: a full sprint. Attack: a lunging bite. [walk]
DOG09 - Beagle Howler: An upgraded version of the Little Howler: a brown and white beagle in a red scarf, head thrown back. Attack: a long howl with sound rings. [walk]
DOG10 - Hole Hound: An upgraded version of the Digger Dachshund: a sturdy hound with goggles and a shovel strapped to its back. Attack: flings a big boulder of dirt forward. [walk]
DOG11 - Mastiff: The upgraded version of the Bulldog: a giant brown mastiff in steel plate dog armor. Walk: heavy steps. Attack: a crushing body slam. [walk]
DOG12 - Wolfhound: The upgraded version of the Greyhound: a tall shaggy gray wolfhound with a spiked collar. Walk: a long lope. Attack: a leaping bite. [walk]
DOG13 - Husky Howler: An upgraded version of the Beagle Howler: a gray husky with a violet scarf under a small glowing moon. Attack: a howl with strong sound rings. [walk] Background: bright green (#00FF00).
DOG14 - Backhoe Boxer: The upgraded version of the Hole Hound: a muscular boxer dog wearing a small mechanical backhoe arm on its back. Attack: the arm scoops and throws a rock forward. [walk]
DOG15 - Royal Mastiff: The ultimate form of the Mastiff: a giant mastiff in golden royal armor with a small crown. Walk: heavy proud steps. Attack: rears up and slams down. [walk]
DOG16 - Alpha Wolfhound: The ultimate form of the Wolfhound: a huge silver wolfhound with a battle scar, a gold spiked collar and a flowing mane. Walk: a long lope. Attack: a massive leaping bite. [walk]
DOG17 - Moon Howler: The ultimate form of the Husky Howler: a silver-white wolf-like dog with a gold crown and moonlit fur. Attack: a howl that sends out a crescent of moonlight. [walk]
DOG18 - Excavator Dane: The ultimate form of the Backhoe Boxer: a giant Great Dane wearing a full yellow excavator rig with a big bucket arm. Attack: the bucket swings over and hurls a huge boulder. [walk]
DOG19 - Sled Team: A wooden sled loaded with supplies pulled by three huskies. Walk: running. Attack: the huskies charge and the sled rams forward. [walk]
DOG20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a proud bulldog in front of its dog house. Top right: dogs howling on a hill under a full moon. Bottom left: dogs chasing balls in a sunny park. Bottom right: a backyard full of holes and flying dirt.

Start now with DOG01.
```

| Code | File |
|---|---|
| DOG01 | dogs_tank_1 |
| DOG02 | dogs_dps_1 |
| DOG03 | dogs_support_1 |
| DOG04 | dogs_siege_1 |
| DOG05 | dogs_hero_melee |
| DOG06 | dogs_hero_ranged |
| DOG07 | dogs_tank_2 |
| DOG08 | dogs_dps_2 |
| DOG09 | dogs_support_2 |
| DOG10 | dogs_siege_2 |
| DOG11 | dogs_tank_3 |
| DOG12 | dogs_dps_3 |
| DOG13 | dogs_support_3 |
| DOG14 | dogs_siege_3 |
| DOG15 | dogs_tank_prime |
| DOG16 | dogs_dps_prime |
| DOG17 | dogs_support_prime |
| DOG18 | dogs_siege_prime |
| DOG19 | dogs_paid |
| DOG20 | dogs_tank, dogs_support, dogs_dps, dogs_siege |

## Pirates

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as PIR01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
An ink illustration from a worn old adventure storybook. Scratchy dip-pen lines of uneven width, rough cross-hatching in the shadows, a few ink blots, and flat, faded watercolor tints that miss the lines a little. Lopsided faces, big noses, crooked teeth, huge hats and boots, skinny knees. Sepia-black ink with only three tints: faded red, sea green and parchment yellow. A strong, thicker ink line runs around the outside of the figure.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
PIR01 - Deckhand: A sailor in a red-and-white striped shirt and bandana with a short cutlass. Attack: a cutlass chop. [walk]
PIR02 - Slingshot Mate: A young sailor with a green bandana and a slingshot. Attack: shoots a small iron ball. [walk]
PIR03 - Shanty Singer: A cheerful sailor with an orange bandana and an accordion. Attack: a loud chord with sound waves. [walk]
PIR04 - Rowboat Rammer: A wooden rowboat on small cart wheels, rowed by two pirates, with a ram on the front. Attack: the crew throws a cannonball forward. [roll]
PIR05 - Peg Leg Meg: A fierce pirate captain with a wooden leg, red coat, long orange braid and a huge cutlass. Attack: a spinning cutlass slash. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
PIR06 - Long Shot Silver: An old gray-bearded gunner in a violet coat with a very long gun. Attack: one booming shot. Bigger and bolder than the other creatures, with one unmistakable feature. [walk] Background: bright green (#00FF00).
PIR07 - Swashbuckler: An upgraded version of the Deckhand: a dashing fighter with an open vest, sash and a long curved sabre. Attack: a flashy spinning slash. [walk]
PIR08 - Powder Monkey: An upgraded version of the Slingshot Mate: a small sooty kid with goggles and a belt of round bombs. Attack: lights and throws a bomb. [walk]
PIR09 - Shanty Fiddler: An upgraded version of the Shanty Singer: a sailor in a black bandana with a fiddle. Attack: a fast bow stroke with sound waves. [walk]
PIR10 - Sloop on Wheels: An upgraded version of the Rowboat Rammer: a small one-mast sailing ship on wheels. Attack: its front cannon fires. [roll]
PIR11 - Pirate Captain: The upgraded version of the Swashbuckler: a captain with a big black hat, blue coat, hook hand and sabre. Attack: a sabre slash followed by the hook. [walk]
PIR12 - Cannoneer: The upgraded version of the Powder Monkey: a burly pirate carrying a small ship cannon under one arm. Attack: fires the cannon, big smoke and recoil. [walk]
PIR13 - Shanty Drummer: An upgraded version of the Shanty Fiddler: a broad sailor with a big war drum. Attack: a drum hit with sound waves. [walk]
PIR14 - Galleon on Wheels: The upgraded version of the Sloop on Wheels: a big galleon on wheels with full sails and a skull flag. Attack: a broadside of cannons fires forward. [roll]
PIR15 - Dread Captain: The ultimate form of the Pirate Captain: a cursed captain in a black-and-gold coat with a glowing green beard and two sabres. Attack: a crossing double slash with green fire. [walk]
PIR16 - Broadside Gunner: The ultimate form of the Cannoneer: a giant pirate with a rack of three cannons on the shoulders. Attack: all three cannons fire at once. [walk]
PIR17 - Siren: The ultimate form of the Shanty Drummer: a red-haired siren with a teal fish tail, gliding on a small wave. Attack: sings a ribbon of glowing notes. [walk]
PIR18 - Ghostly Man-o'-War: The ultimate form of the Galleon on Wheels: a huge ghostly warship with torn glowing-green sails and barnacles, on spiked wheels. Attack: a row of cannons fires green fire. [roll]
PIR19 - Kraken in a Barrel: A big wooden barrel on wheels full of water with a purple kraken inside, tentacles hanging out. Attack: a tentacle slams down in front. [roll] Background: bright green (#00FF00).
PIR20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a hidden cove with a pirate ship at sunset. Top right: a rowdy tavern full of singing pirates. Bottom left: a ship gun deck with rows of cannons. Bottom right: three panels of a ship in a wild storm.

Start now with PIR01.
```

| Code | File |
|---|---|
| PIR01 | pirates_tank_1 |
| PIR02 | pirates_dps_1 |
| PIR03 | pirates_support_1 |
| PIR04 | pirates_siege_1 |
| PIR05 | pirates_hero_melee |
| PIR06 | pirates_hero_ranged |
| PIR07 | pirates_tank_2 |
| PIR08 | pirates_dps_2 |
| PIR09 | pirates_support_2 |
| PIR10 | pirates_siege_2 |
| PIR11 | pirates_tank_3 |
| PIR12 | pirates_dps_3 |
| PIR13 | pirates_support_3 |
| PIR14 | pirates_siege_3 |
| PIR15 | pirates_tank_prime |
| PIR16 | pirates_dps_prime |
| PIR17 | pirates_support_prime |
| PIR18 | pirates_siege_prime |
| PIR19 | pirates_paid |
| PIR20 | pirates_tank, pirates_support, pirates_dps, pirates_siege |

## Ghosts

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as GHO01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A spooky-cute shadow puppet cut from thick matte paper with scissors. Each part is one flat piece with slightly crooked cut edges, joined with little visible brass pins at the shoulders and hips. Big empty cut-out eyes and long, wonky, tapering shapes. Charcoal black, bone white and dusty gray, plus one flat accent, either sickly green or dull violet. Pale figures get a thick black paper edge so that they stand out. Everything is solid, never see-through. More charming than scary.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
GHO01 - Rusty Armor: An empty suit of rusty brown armor walking by itself, green eyes glowing in the helmet. Attack: a slow sword chop. [walk]
GHO02 - Sheet Ghost: A classic ghost under a white bedsheet with two eye holes. Walk: floating just above the ground. Attack: lunges with the sheet arms up. [fly]
GHO03 - Wisp: A small pale-blue spirit flame with sad eyes. It floats. Attack: reaches out and drains a wisp of light. [fly]
GHO04 - Haunted Pumpkin: A big carved pumpkin with a glowing face rolling on vine legs. Attack: opens its mouth and spits a fireball. [walk]
GHO05 - The Bone King: A skeleton king in a purple cape and golden crown with a glowing violet sword. Attack: a heavy sword cut. Bigger and bolder than the other creatures, with one unmistakable feature. [walk] Background: bright green (#00FF00).
GHO06 - Madame Seance: A fortune teller in a dark hood with a glowing crystal ball. Attack: the ball shoots pale lightning. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
GHO07 - Haunted Armor: An upgraded version of the Rusty Armor: an empty suit of steel armor with a pale green glow inside. Attack: a heavy sword chop. [walk]
GHO08 - Poltergeist: An upgraded version of the Sheet Ghost: a mischievous pale-green ghost with a wide grin juggling a broken plate and a candlestick. Attack: claws forward. [walk]
GHO09 - Banshee: An upgraded version of the Wisp: a ghostly woman with long floating white hair and a wide open mouth. Attack: screams a visible round sound wave forward. [walk]
GHO10 - Haunted Carriage: An upgraded version of the Haunted Pumpkin: a black horseless carriage with lanterns and a ghostly driver. Attack: a skull flies out of its door in green fire. [roll]
GHO11 - Headless Knight: An upgraded version of the Haunted Armor: a dark armored knight with violet fire where the head should be, carrying the helmet under one arm. Attack: a wide sword slash. [walk] Background: bright green (#00FF00).
GHO12 - Phantom: The upgraded version of the Poltergeist: a dark blue phantom with a torn cape, half mask and long claws. Attack: a fast double claw slash. [walk]
GHO13 - Reaper: The upgraded version of the Banshee: a skeletal reaper in a black hooded robe with a scythe and glowing violet eyes. Attack: a wide scythe swing. [walk] Background: bright green (#00FF00).
GHO14 - Haunted House: The upgraded version of the Haunted Carriage: a crooked haunted house walking on wooden legs, windows as eyes and the door as a mouth. Attack: the door slams open and throws out furniture. [walk]
GHO15 - Headless King: The ultimate form of the Headless Knight: a giant black-armored king with crimson fire above the collar, a torn cape and a crowned helmet under one arm. Attack: a burning sword sweep. [walk]
GHO16 - Nightmare: The ultimate form of the Phantom: a tall nightmare spirit of black smoke with many white eyes and long scythe-like claws. Attack: a sweeping claw storm. [walk]
GHO17 - Grim Reaper: The ultimate form of the Reaper: a giant reaper with a crown of bones, a tattered cape of souls and a glowing scythe. Attack: a huge glowing scythe arc. [walk]
GHO18 - Haunted Castle: The ultimate form of the Haunted House: a walking haunted castle with towers, bats and glowing windows. Attack: the gate opens and blasts a stream of green ghost fire. [walk]
GHO19 - Ghost Train: A ghostly pale-green steam locomotive with a skull on the front and chains. Attack: charges forward with a burst of ghost steam. [roll]
GHO20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a dark hall lined with empty suits of armor. Top right: a midnight seance around a table. Bottom left: an old portrait whose eyes follow you. Bottom right: a moonlit graveyard with crooked stones.

Start now with GHO01.
```

| Code | File |
|---|---|
| GHO01 | ghosts_tank_1 |
| GHO02 | ghosts_dps_1 |
| GHO03 | ghosts_support_1 |
| GHO04 | ghosts_siege_1 |
| GHO05 | ghosts_hero_melee |
| GHO06 | ghosts_hero_ranged |
| GHO07 | ghosts_tank_2 |
| GHO08 | ghosts_dps_2 |
| GHO09 | ghosts_support_2 |
| GHO10 | ghosts_siege_2 |
| GHO11 | ghosts_tank_3 |
| GHO12 | ghosts_dps_3 |
| GHO13 | ghosts_support_3 |
| GHO14 | ghosts_siege_3 |
| GHO15 | ghosts_tank_prime |
| GHO16 | ghosts_dps_prime |
| GHO17 | ghosts_support_prime |
| GHO18 | ghosts_siege_prime |
| GHO19 | ghosts_paid |
| GHO20 | ghosts_tank, ghosts_support, ghosts_dps, ghosts_siege |

## Dinosaurs

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as DINO01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A serious mural from an old natural history museum, painted in dusty oils by a scientist. Heavy, believable animals with thick wrinkled hide, sagging skin and real weight on the feet, painted with complete seriousness even when the idea is ridiculous. Matte, slightly faded paint with broad visible strokes, daylight from above, simple dark undersides. Mossy green, mud brown, clay and dull ochre, plus one bold natural marking such as stripes or a colored crest.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
DINO01 - Protoceratops: A small green protoceratops with a little frill and beak. Attack: a headbutt. [walk]
DINO02 - Raptor: A small green raptor with orange stripes. Walk: a quick two-legged run. Attack: a leap with claws out. [walk]
DINO03 - Little Honker: A small light-green dinosaur with a stubby red crest. Attack: a honk with sound rings. [walk]
DINO04 - Baby Bronto: A cute young long-necked blue-gray dinosaur with a small saddle. Attack: picks up a rock with its mouth and flings it forward. [walk]
DINO05 - Grog the Caveman: A burly caveman with wild hair, a spotted orange fur and a stone-studded club. Attack: an overhead club smash. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
DINO06 - Professor Fossil: An excited professor in a safari hat and round glasses juggling big bones. Attack: throws a spinning bone. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
DINO07 - Triceratops: A stout green triceratops with a big frill and three horns. Walk: heavy steps. Attack: a horn charge. [walk]
DINO08 - Allosaurus: An upgraded version of the Raptor: a red-brown allosaurus with a big jaw. Walk: two-legged stalking. Attack: a wide bite. [walk]
DINO09 - Parasaur: An upgraded version of the Little Honker: an orange parasaur with a long curved crest. Attack: a deep honk with sound rings. [walk]
DINO10 - Brontosaurus: An upgraded version of the Baby Bronto: a big long-necked brontosaurus with a wooden platform on its back. Attack: whips its neck and flings a boulder. [walk]
DINO11 - Ankylosaurus: The upgraded partner of the Triceratops: a wide brown ankylosaurus with a spiked shell and a club tail. Attack: turns and swings the club tail forward. [walk]
DINO12 - T. Rex: The upgraded version of the Allosaurus: a huge brown tyrannosaurus with tiny arms and a massive head. Attack: a roar and a huge bite. [walk]
DINO13 - Herd Caller: An upgraded version of the Parasaur: a teal parasaur with back plates and a tall golden crest. Attack: a rallying call with strong sound rings. [walk]
DINO14 - Brachiosaurus: The upgraded version of the Brontosaurus: a towering brachiosaurus with a crewed catapult on its back. Attack: the catapult fires. [walk]
DINO15 - Armored Ankylosaur: The ultimate form of the Ankylosaurus: a giant ankylosaur in riveted iron plates with a spiked steel tail ball. Attack: a crushing tail swing. [walk]
DINO16 - Tyrant King: The ultimate form of the T. Rex: a scarred black-and-red tyrant with a bone crown and glowing eyes. Attack: a bite that shakes the ground. [walk]
DINO17 - Elder Crest: The ultimate form of the Herd Caller: a violet elder dinosaur with a huge golden crest and tribal paint. Attack: a thundering call. [walk] Background: bright green (#00FF00).
DINO18 - Titanosaur: The ultimate form of the Brachiosaurus: a mountain-sized titanosaur with a stone fortress on its back. Attack: it rears up and hurls a giant boulder. [walk]
DINO19 - Pterodactyl Bomber: A purple-gray pterodactyl with wide wings carrying a big egg in its claws. Attack: it swoops and throws the egg forward. [fly] Background: bright green (#00FF00).
DINO20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: horned dinosaurs around a bubbling tar pit. Top right: a green fern valley with crested dinosaurs calling. Bottom left: a steamy jungle with a volcano behind it. Bottom right: a bubbling tar pit with huge bones.

Start now with DINO01.
```

| Code | File |
|---|---|
| DINO01 | dinos_tank_1 |
| DINO02 | dinos_dps_1 |
| DINO03 | dinos_support_1 |
| DINO04 | dinos_siege_1 |
| DINO05 | dinos_hero_melee |
| DINO06 | dinos_hero_ranged |
| DINO07 | dinos_tank_2 |
| DINO08 | dinos_dps_2 |
| DINO09 | dinos_support_2 |
| DINO10 | dinos_siege_2 |
| DINO11 | dinos_tank_3 |
| DINO12 | dinos_dps_3 |
| DINO13 | dinos_support_3 |
| DINO14 | dinos_siege_3 |
| DINO15 | dinos_tank_prime |
| DINO16 | dinos_dps_prime |
| DINO17 | dinos_support_prime |
| DINO18 | dinos_siege_prime |
| DINO19 | dinos_paid |
| DINO20 | dinos_tank, dinos_support, dinos_dps, dinos_siege |

## Snowfolk

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as SNO01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A photo of a small handmade puppet of felt and wool from an old stop-motion holiday film. Needle-felted wool with visible fuzz, thick blanket stitches along the seams, bead or button eyes, bits of twig and cardboard for props. Slightly lumpy and lopsided. Dull, even daylight with no shine. Cream white, pale ice blue, slate gray and one warm color such as brick orange. Pale figures have dark navy stitching around their edges so that they stand out. Keep the outer edge neat, with no loose hairs.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
SNO01 - Penguin Guard: A round penguin with an ice-blue helmet and a small ice shield. Walk: a waddle. Attack: a belly bump with the shield. [walk]
SNO02 - Snowball Kid: A kid in a red hat, blue coat and mittens. Attack: winds up and throws a snowball. [walk]
SNO03 - Snow Sprite: A tiny fairy of white snow with small wings. Attack: blows a puff of snowflakes. [walk]
SNO04 - Snow Roller: Two kids pushing a giant snowball bigger than themselves. Attack: they shove it and a chunk of snow flies forward. [roll]
SNO05 - Jack Frostbite: A wild prince of winter with icicle hair, a white cape and a sword of ice. Attack: a sweeping ice slash. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
SNO06 - The Snow Queen: A tall queen in blue robes with long white hair, an ice crown and a snowflake staff. Attack: the staff bursts with frost. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
SNO07 - Snowman: An upgraded version of the Penguin Guard: a three-ball snowman with a carrot nose, scarf and stick arms. Walk: hopping and sliding. Attack: a swinging stick punch. [walk]
SNO08 - Ice Slinger: An upgraded version of the Snowball Kid: a hooded hunter in ice-blue furs with a sling. Attack: whirls the sling and throws a sharp icicle. [walk]
SNO09 - Frost Fairy: An upgraded version of the Snow Sprite: a fairy in an ice-blue dress with frosted wings and a snowflake wand. Attack: waves the wand and shoots an icicle. [walk]
SNO10 - Snow Plow: An upgraded version of the Snow Roller: an orange snow plow truck with a wide blade and warning lights. Attack: the blade flips up and throws a heap of snow. [roll]
SNO11 - Yeti: The upgraded version of the Snowman: a big white shaggy yeti with a blue face and short horns. Walk: heavy knuckle steps. Attack: a two-fist smash. [walk]
SNO12 - Blizzard Mage: The upgraded version of the Ice Slinger: a mage in long white-and-blue robes with a snowflake staff. Attack: sweeps the staff and blasts a cloud of snow forward. [walk]
SNO13 - Blizzard Fairy: An upgraded version of the Frost Fairy: a taller fairy with large crystal wings in a swirl of snow. Attack: a freezing gust. [walk]
SNO14 - Ice Breaker: The upgraded version of the Snow Plow: a ship-shaped ice breaker on tracks with a sharp steel bow. Attack: it rears up and slams down, throwing ice blocks. [roll]
SNO15 - Abominable Yeti: The ultimate form of the Yeti: a gigantic yeti with ice crystals growing from its back and long blue horns. Attack: a ground smash that sends up ice spikes. [walk]
SNO16 - Avalanche Mage: The ultimate form of the Blizzard Mage: an ancient mage with a beard of icicles, a crown of ice and a storm swirling around. Attack: raises the staff and hurls a rolling avalanche. [walk]
SNO17 - Aurora Queen: The ultimate form of the Blizzard Fairy: a queenly fairy with wings like northern lights in green and violet, and an ice crown. Attack: a ribbon of aurora light. [walk] Background: pure blue (#0000FF).
SNO18 - Glacier Crusher: The ultimate form of the Ice Breaker: a moving glacier with a cannon of blue ice and glowing cracks, on huge tracks. Attack: it fires a massive ice boulder. [roll]
SNO19 - Zamboni: A chunky ice-resurfacing machine with a small driver in a scarf. Attack: it sprays a jet of freezing water forward. [roll]
SNO20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a snowy village with ice skaters and a snowman. Top right: northern lights over snowy hills. Bottom left: kids in a big snowball fight. Bottom right: a frozen harbor with ships stuck in ice.

Start now with SNO01.
```

| Code | File |
|---|---|
| SNO01 | snow_tank_1 |
| SNO02 | snow_dps_1 |
| SNO03 | snow_support_1 |
| SNO04 | snow_siege_1 |
| SNO05 | snow_hero_melee |
| SNO06 | snow_hero_ranged |
| SNO07 | snow_tank_2 |
| SNO08 | snow_dps_2 |
| SNO09 | snow_support_2 |
| SNO10 | snow_siege_2 |
| SNO11 | snow_tank_3 |
| SNO12 | snow_dps_3 |
| SNO13 | snow_support_3 |
| SNO14 | snow_siege_3 |
| SNO15 | snow_tank_prime |
| SNO16 | snow_dps_prime |
| SNO17 | snow_support_prime |
| SNO18 | snow_siege_prime |
| SNO19 | snow_paid |
| SNO20 | snow_tank, snow_support, snow_dps, snow_siege |

## Archers

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as ARC01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A doodle in the margin of a medieval manuscript, drawn by a bored monk. Thin, wobbly brown ink lines, flat patches of mineral paint and no shading. Everything is a little wrong: long blank faces, tiny feet, stiff bent arms, hands too big, everyone completely calm while fighting. Moss green, brick red, ochre, dull blue and parchment cream. A thicker dark brown line runs around the outside of the figure.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
ARC01 - Pavise Page: A boy in an oversized helmet hiding behind a wooden shield as tall as he is. Attack: peeks out and jabs with a short sword. [walk]
ARC02 - Squire Bowman: A young archer in a simple green hood with a small shortbow. Attack: draw, aim, release the arrow. [walk]
ARC03 - Novice Friar: A young friar in a plain brown robe holding a little red healing book. Attack: throws a spark of green light. [walk]
ARC04 - Fire Archer Cart: A small two-wheeled wooden cart carrying a brazier and a rack of burning arrows. Attack: the rack tilts up and shoots a volley of fire arrows. [roll]
ARC05 - Big John: A huge bearded woodsman in green with a wooden quarterstaff. Attack: a wide staff swing that knocks people over. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
ARC06 - Robin Hoodie: A legendary archer in a deep green hood and cape with a golden longbow. Attack: looses a glowing arrow. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
ARC07 - Shieldbearer: An upgraded version of the Pavise Page: a soldier in mail with a green kite shield. Attack: a shield bash. [walk]
ARC08 - Longbowman: An upgraded version of the Squire Bowman: a green hood with a red feather, leather bracers and a longbow taller than the archer. Attack: a long draw, then the arrow leaves. [walk]
ARC09 - Friar: An upgraded version of the Novice Friar: a round friar in a brown robe with a wooden staff topped by a green star. Attack: points the staff and shoots a leaf of light. [walk]
ARC10 - Ballista: An upgraded version of the Fire Archer Cart: a wheeled wooden ballista with rope springs. Attack: the arms snap forward and a big bolt flies. [roll]
ARC11 - Tower Guard: An upgraded version of the Shieldbearer: a knight in steel plate with a tower shield and a short spear. Attack: plants the shield and thrusts. [walk]
ARC12 - Master Longbow: The upgraded version of the Longbowman: a dark green cape, silver shoulder guards and an ornate silver-tipped longbow. Attack: a full draw, then a fast bright arrow. [walk]
ARC13 - High Friar: An upgraded version of the Friar: an older friar in a robe with gold trim and a glowing staff. Attack: the staff flares. [walk]
ARC14 - Great Ballista: The upgraded version of the Ballista: a larger ballista with iron arms, a shield plate and four wheels. Attack: the arms snap forward and a huge iron bolt flies. [roll]
ARC15 - Living Rampart: The ultimate form of the Tower Guard: a giant knight whose golden shield looks like a castle wall with battlements. Attack: slams the wall-shield forward. [walk]
ARC16 - Windpiercer: The ultimate form of the Master Longbow: a legendary archer in emerald and silver with a glowing pale-blue wind bow and a cape blown back by the wind. Attack: looses an arrow wrapped in a spiral of wind. [walk]
ARC17 - Forest Abbot: The ultimate form of the High Friar: a mighty abbot in forest green and gold with antlers of living wood and a radiant staff. Attack: a burst of green light. [walk]
ARC18 - Dragonbolt Ballista: The ultimate form of the Great Ballista: a giant ballista carved like a dragon with a dragon head at the front. Attack: it fires a flaming bolt out of the dragon mouth. [roll]
ARC19 - Volley Wagon: A covered wagon with rows of arrows sticking out of tubes on its roof. Attack: the whole roof fires a cloud of arrows upward. [roll]
ARC20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a castle gate with rows of shields on the wall. Top right: a small chapel in a sunlit wood. Bottom left: a sunny archery range with straw targets and flags. Bottom right: a workshop yard full of half-built ballistas.

Start now with ARC01.
```

| Code | File |
|---|---|
| ARC01 | archers_tank_1 |
| ARC02 | archers_dps_1 |
| ARC03 | archers_support_1 |
| ARC04 | archers_siege_1 |
| ARC05 | archers_hero_melee |
| ARC06 | archers_hero_ranged |
| ARC07 | archers_tank_2 |
| ARC08 | archers_dps_2 |
| ARC09 | archers_support_2 |
| ARC10 | archers_siege_2 |
| ARC11 | archers_tank_3 |
| ARC12 | archers_dps_3 |
| ARC13 | archers_support_3 |
| ARC14 | archers_siege_3 |
| ARC15 | archers_tank_prime |
| ARC16 | archers_dps_prime |
| ARC17 | archers_support_prime |
| ARC18 | archers_siege_prime |
| ARC19 | archers_paid |
| ARC20 | archers_tank, archers_support, archers_dps, archers_siege |

## Orchestra

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as ORC01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A 1920s Art Deco concert poster. The body is reduced to a few large geometric shapes, long sweeping curves and sharp angles, with flat color and one hard-edged shadow. Black, cream, brass yellow and one deep wine red. Tiny haughty head, huge chest and shoulders, and a wildly oversized instrument. Faint, uneven poster-ink texture. Elegant and pompous.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
ORC01 - Snare Cadet: A young marching cadet in a blue uniform and tall cap with a snare drum worn as a shield. Attack: hits with both drumsticks. [walk]
ORC02 - Bugler: A boy in a red uniform with a small brass bugle. Attack: blows a sharp sound wave. [walk]
ORC03 - Triangle Kid: A small kid in a bow tie holding a big metal triangle. Attack: strikes the triangle and sends out a ringing sound wave. [walk]
ORC04 - Rolling Timpani: A big copper kettle drum on wheels pushed by a musician. Attack: the drum is struck and launches a ball forward. [roll]
ORC05 - Mosh Pit Maestro: A conductor turned rocker with spiky white hair, ripped tailcoat and an electric guitar held like an axe. Attack: swings the guitar. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
ORC06 - Beethunder: A stormy composer with wild gray hair and a dark blue coat, his baton throwing lightning. Attack: points the baton and a bolt strikes. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
ORC07 - Drummer: An upgraded version of the Snare Cadet: a sturdy marching drummer in a red uniform with a big bass drum on the chest. Attack: a double drumstick strike. [walk]
ORC08 - Trumpeter: An upgraded version of the Bugler: a musician in dark red with a golden trumpet. Attack: blasts a sound wave. [walk]
ORC09 - Violinist: An upgraded version of the Triangle Kid: a sharp violinist in a black coat. Attack: a bow stroke that sends a cutting sound wave forward. [walk]
ORC10 - Cannon Overture: An upgraded version of the Rolling Timpani: an ornate golden cannon shaped like a trumpet on wheels. Attack: it fires with a flash. [roll]
ORC11 - Tuba Titan: The upgraded version of the Drummer: a huge musician wrapped in a giant golden tuba like armor. Attack: a stomp and a blast from the tuba. [walk]
ORC12 - Trombone Ace: An upgraded version of the Trumpeter: a musician in a violet uniform with a long trombone. Attack: the slide shoots out with a sound wave. [walk] Background: bright green (#00FF00).
ORC13 - Conductor: The upgraded version of the Violinist: a dramatic conductor in tails with a baton. Attack: a sharp downbeat that sends a golden wave forward. [walk]
ORC14 - Grand Piano Drop: The upgraded version of the Cannon Overture: a wheeled wooden crane carrying a black grand piano. Attack: the crane swings and hurls the piano forward. [roll]
ORC15 - Brass Colossus: The ultimate form of the Tuba Titan: a colossus built entirely of brass instruments with trombone arms. Attack: a two-arm brass smash. [walk]
ORC16 - Fanfare Virtuoso: The ultimate form of the Trombone Ace: a star performer in black and gold playing three trumpets at once. Attack: a huge fanfare blast. [walk]
ORC17 - Maestro: The ultimate form of the Conductor: a legendary maestro with flowing white hair, a red-lined cape and a glowing baton. Attack: a grand gesture releasing a storm of golden waves. [walk]
ORC18 - Pipe Organ Titan: The ultimate form of the Grand Piano Drop: a gigantic walking pipe organ with golden pipes and a face of keys. Attack: all pipes blast fire and sound forward. [walk]
ORC19 - One-Man Band: A cheerful performer with a drum on the back, cymbals on the knees, a harmonica and an accordion. Attack: plays everything at once in a chaotic burst. [walk]
ORC20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a marching band on parade. Top right: a concert hall with red curtains. Bottom left: a brass section shining under spotlights. Bottom right: a storm of brass instruments and cannon fire.

Start now with ORC01.
```

| Code | File |
|---|---|
| ORC01 | orchestra_tank_1 |
| ORC02 | orchestra_dps_1 |
| ORC03 | orchestra_support_1 |
| ORC04 | orchestra_siege_1 |
| ORC05 | orchestra_hero_melee |
| ORC06 | orchestra_hero_ranged |
| ORC07 | orchestra_tank_2 |
| ORC08 | orchestra_dps_2 |
| ORC09 | orchestra_support_2 |
| ORC10 | orchestra_siege_2 |
| ORC11 | orchestra_tank_3 |
| ORC12 | orchestra_dps_3 |
| ORC13 | orchestra_support_3 |
| ORC14 | orchestra_siege_3 |
| ORC15 | orchestra_tank_prime |
| ORC16 | orchestra_dps_prime |
| ORC17 | orchestra_support_prime |
| ORC18 | orchestra_siege_prime |
| ORC19 | orchestra_paid |
| ORC20 | orchestra_tank, orchestra_support, orchestra_dps, orchestra_siege |

## Balloons

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as BAL01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
A figure twisted together from real party balloons by a cheap birthday entertainer: fat sausage segments, pinched twists, stray knots and faces drawn on with a black marker. Every balloon is one flat, bold color with exactly one small hard-edged white highlight and one darker flat patch on the underside. That single highlight is the only shine allowed. Tomato red, sunny yellow, turquoise and orange, slightly mismatched. A bit squashed and lopsided, some balloons half deflated. People and props look like they are made of balloons and party supplies too.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
BAL01 - Water Balloon: A wobbly blue water balloon with a face and tiny feet. Walk: jiggling hops. Attack: a squishy body bump with water drops. [walk]
BAL02 - Sparkler: A walking red sparkler stick with a face and a fizzing burning tip. Attack: leans forward and sprays sparks. [walk] Background: bright green (#00FF00).
BAL03 - Party Clown: A clown with orange hair and one pink balloon. Attack: squeaks the balloon at the enemy. [walk] Background: bright green (#00FF00).
BAL04 - Hot Air Balloon: A small striped hot air balloon with a basket and one crew member. Attack: the crew throws a sandbag forward. [fly]
BAL05 - Strongman Pop: A bald circus strongman with a curly mustache and a big carnival hammer. Attack: a hammer slam. Bigger and bolder than the other creatures, with one unmistakable feature. [walk]
BAL06 - Madame Confetti: A glamorous performer with pink hair, a violet dress and a golden confetti cannon. Attack: fires a burst of confetti. Bigger and bolder than the other creatures, with one unmistakable feature. [walk] Background: bright green (#00FF00).
BAL07 - Balloon Dog: A pink dog twisted out of long balloons. Walk: squeaky trot. Attack: a headbutt. [walk] Background: bright green (#00FF00).
BAL08 - Party Popper: A walking purple party popper tube with a face and a pull string. Attack: pulls its own string and blasts confetti forward. [walk] Background: bright green (#00FF00).
BAL09 - Balloon Artist: An upgraded version of the Party Clown: an artist with a bunch of balloons who twists them into shapes. Attack: throws a balloon star. [walk]
BAL10 - Bomber Balloon: An upgraded version of the Hot Air Balloon: a darker patched balloon with an armored basket and a rack of round bombs. Attack: a bomb is thrown forward. [fly]
BAL11 - Balloon Giraffe: The upgraded version of the Balloon Dog: a tall yellow giraffe twisted out of long balloons. Walk: tall swaying steps. Attack: swings its long neck like a whip. [walk]
BAL12 - Firework: The upgraded version of the Party Popper: a red firework rocket with a face, fuse and little legs. Attack: fires a burst of sparks that explodes forward. [walk]
BAL13 - Ringmaster: An upgraded version of the Balloon Artist: a ringmaster in a red coat and top hat with three balloons. Attack: cracks a whip of streamers. [walk]
BAL14 - Blimp: The upgraded version of the Bomber Balloon: a silver blimp with fins, a gondola and a small cannon. Attack: the cannon fires. [fly]
BAL15 - Parade Balloon: The ultimate form of the Balloon Giraffe: a huge parade balloon shaped like a cheerful dragon, held by loose ropes, feet touching the ground. Attack: a giant bouncing body slam. [walk]
BAL16 - Grand Finale: The ultimate form of the Firework: a walking bundle of giant rockets with a golden top hat. Attack: launches a huge colorful firework burst forward. [walk]
BAL17 - Grand Ringmaster: The ultimate form of the Ringmaster: a grand ringmaster in purple and gold with a giant top hat and a cloud of balloons. Attack: a blast of streamers and stars. [walk] Background: bright green (#00FF00).
BAL18 - Zeppelin: The ultimate form of the Blimp: a massive golden-trimmed zeppelin with several gondolas and a big front cannon. Attack: the main cannon fires with a smoke cloud. [fly]
BAL19 - Pinata Truck: A colorful truck carrying a giant donkey-shaped pinata on its bed. Attack: the pinata bursts and shoots candy forward. [roll]
BAL20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a birthday party with cake, streamers and balloons. Top right: a striped circus tent with balloons. Bottom left: fireworks over a city at night. Bottom right: a sky full of hot air balloons at sunrise.

Start now with BAL01.
```

| Code | File |
|---|---|
| BAL01 | balloons_tank_1 |
| BAL02 | balloons_dps_1 |
| BAL03 | balloons_support_1 |
| BAL04 | balloons_siege_1 |
| BAL05 | balloons_hero_melee |
| BAL06 | balloons_hero_ranged |
| BAL07 | balloons_tank_2 |
| BAL08 | balloons_dps_2 |
| BAL09 | balloons_support_2 |
| BAL10 | balloons_siege_2 |
| BAL11 | balloons_tank_3 |
| BAL12 | balloons_dps_3 |
| BAL13 | balloons_support_3 |
| BAL14 | balloons_siege_3 |
| BAL15 | balloons_tank_prime |
| BAL16 | balloons_dps_prime |
| BAL17 | balloons_support_prime |
| BAL18 | balloons_siege_prime |
| BAL19 | balloons_paid |
| BAL20 | balloons_tank, balloons_support, balloons_dps, balloons_siege |

## Sci-fi

```text
Please make 20 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 20 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.
- Top row, 3 frames of moving. [walk]: left foot forward, feet together, right foot forward. [fly]: hovering, bobbing slightly up and down, nothing touches the ground. [roll]: rolling or trundling forward, wheels or legs turned a little each time.
- Bottom row, 3 frames of attacking: wind-up, hit, follow-through.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF), unless the entry names another color. Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as SCI01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each creature is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Detail only in the face and the weapon. Don't make a whole character red or blue.
- "Upgraded version" and "ultimate form" mean: clearly the same character or idea as the earlier entry, but bigger and grander.

THE LOOK
The cover of a battered 1970s science fiction paperback, painted in gouache. Chunky, rusty, hard-working machines and suits with fat rounded parts, dents, chipped paint and grease. Matte, chalky paint in broad flat patches with a few dry brush marks, and hard-edged shadows on one side. Mustard, burnt orange, dirty cream, faded teal and rust brown, like an old print left in the sun. No neon, no holograms, no thin glowing strips, no sleek panels.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
SCI01 - Cadet: A young space cadet in a cream-and-teal jumpsuit with a small helmet and a short energy blade like a hot orange branding iron. Attack: a quick forward slash. [walk]
SCI02 - Plasma Trainee: A young recruit in a teal jumpsuit and closed helmet with a small orange plasma hammer. Attack: a hammer swing. [walk]
SCI03 - Patch Drone: A small white hovering drone with two rotors, a dark visor with green eyes and an orange heart painted on it. Attack: it shoots a green spark. [fly]
SCI04 - Hover Buggy: A small flying hover buggy with teal thrusters underneath and a mini cannon on top. Attack: the cannon recoils and fires a plasma shell with a muzzle flash. [fly]
SCI05 - Hall Monitor: A stern armored warden with a golden-yellow sash, a whistle, a big stop-sign shield and a ruler-shaped sword. Attack: blow the whistle and swing the ruler. [walk]
SCI06 - Static Kid: A kid with wild crackling light-blue static hair and electric gloves. Attack: rub the gloves, then shoot a bolt of electricity. [walk]
SCI07 - Shield Trooper: An upgraded version of the Cadet: bulky cream-and-teal armor, a big energy riot shield and an energy blade like a hot orange branding iron. Attack: shield forward, then a slash past it. [walk]
SCI08 - Plasma Breacher: An upgraded version of the Plasma Trainee: a stocky trooper in thick teal armor with a heavy plasma hammer that glows at the head. Attack: a big downward hammer smash. [walk]
SCI09 - Repair Drone: An upgraded version of the Patch Drone: a bigger drone with a welding arm. Attack: the arm fires a welding spark. [fly]
SCI10 - Sky Crawler: An upgraded version of the Hover Buggy: a larger armored hover gunship with four thrusters and twin cannons. Attack: both cannons fire one after another. [fly]
SCI11 - Star Commander: The upgraded version of the Shield Trooper: tall ornate power armor with shoulder pads and a short cape, a large two-handed energy sword. Attack: an overhead cleave. [walk]
SCI12 - Demolition Mech: The upgraded version of the Plasma Breacher: a small two-legged walking mech with a cockpit and two huge piston fists. Walk: stomping steps. Attack: one fist pumps back and punches forward. [walk]
SCI13 - Shield Drone: An upgraded version of the Repair Drone: a blue drone inside a faint light-blue shield bubble. Attack: a blue energy shot. [fly]
SCI14 - Sky Fortress: The upgraded version of the Sky Crawler: a heavy flying armored fortress with a big artillery turret and engines. Attack: the turret recoils and fires a huge plasma shell. [fly]
SCI15 - Star Admiral: The ultimate form of the Star Commander: a towering fleet admiral in cream-and-teal power armor with a crest, a long flowing cape and a huge plasma greatsword. Attack: a wide sweeping cleave. [walk]
SCI16 - Titan Mech: The ultimate form of the Demolition Mech: a huge armored battle mech with teal vents and two enormous hydraulic fists. Walk: heavy stomps. Attack: a ground-shaking double-fist slam. [walk]
SCI17 - Guardian Drone: The ultimate form of the Shield Drone: a large white and gold drone with a small crown and a golden shield bubble. Attack: a golden energy blast. [fly]
SCI18 - Star Dreadnought: The ultimate form of the Sky Fortress: a massive flying battleship with layered armor, many engines and a giant main cannon. Attack: the main cannon charges and fires a huge plasma blast. [fly]
SCI19 - Plasma Mortar: A sturdy wheeled cart carrying a fat plasma mortar tube, cream-and-teal plating. Attack: the mortar tilts up, fires a shell high into the air, and recoils. [roll]
SCI20 - The four paintings: This one is different: 4 finished paintings instead of 6 drawings, in 2 columns and 2 rows with wide gaps. Each is a framed picture standing on a simple wooden easel, seen from the front and slightly above, all four the same size. The easel and frame are plain hand-painted wood; only the picture inside uses THE LOOK. Top left: a sci-fi starport with rockets lifting off. Top right: a bright space-station med bay with hovering drones. Bottom left: a training range with orange plasma targets. Bottom right: a sci-fi hangar full of hover vehicles.

Start now with SCI01.
```

| Code | File |
|---|---|
| SCI01 | scout |
| SCI02 | trainee |
| SCI03 | army_support_1 |
| SCI04 | jeep |
| SCI05 | hall_monitor |
| SCI06 | static_kid |
| SCI07 | guard |
| SCI08 | breacher |
| SCI09 | army_support_2 |
| SCI10 | half_track |
| SCI11 | captain |
| SCI12 | demolisher |
| SCI13 | army_support_3 |
| SCI14 | heavy_tank |
| SCI15 | captain_prime |
| SCI16 | demolisher_prime |
| SCI17 | army_support_prime |
| SCI18 | heavy_tank_prime |
| SCI19 | mortar_wagon |
| SCI20 | army_tent, army_support, army_dps, motor_pool |

## Meadow map

```text
Please make 7 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 7 clearly belong together.

THE RULES
- G entries are ground textures: a square image filled edge to edge with one material, seen from straight above (the cliff is seen straight from the side, top of the cliff at the top). It must tile seamlessly: the left edge continues on the right edge, and the top edge continues on the bottom edge.
- Ground is a quiet background for small troops. Low contrast, even flat light, the same brightness from corner to corner. Broad strokes, no single eye-catching spot, no objects, no shadows, no border, no lines, no text, no perspective, no vignette. One image covers a large patch of field, about five times as wide as a troop is tall.
- The six grounds of a set must be easy to tell apart by color and texture, but all muted.
- The P entry is a sheet of 6 separate things in 3 columns and 2 rows with wide gaps, seen from the front and slightly above, each standing upright on its base. Flat solid bright magenta (#FF00FF) background, crisp edges, no ground, no cast shadow. Put its code small in plain black in the very top left corner of that background, and no other text.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. This set is a summer field painted on a huge canvas.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
MEADOW-G1 - Grass (the open field): Muted sage and olive green meadow in short, broad brush dabs, with a hint of canvas weave.
MEADOW-G2 - Road (the main road the troops walk on): Dry, dusty ochre earth in long, soft strokes, lighter than the field.
MEADOW-G3 - Court (the plaza around the main building): Pale cream paving made of large, uneven, hand-painted flagstones with very soft joints.
MEADOW-G4 - Yard (the ground where players build): A painter's drop cloth: raw beige canvas with a few very faded, pale paint stains.
MEADOW-G5 - Ridge (the top of the high ground): Drier, yellower olive grass than the field, in slightly rougher strokes.
MEADOW-G6 - Cliff (a cliff wall seen from the side): A brown earth and stone cliff in stacked horizontal palette-knife strokes, darker toward the bottom.
MEADOW-P - Props: Top row: a round leafy tree; a tall, narrow poplar; a mossy gray boulder. Bottom row: a clump of simple wildflowers; a tuft of long grass; an old paint jar with brushes in it.

Start now with MEADOW-G1.
```

| Code | File |
|---|---|
| MEADOW-G1 | grass |
| MEADOW-G2 | road |
| MEADOW-G3 | court |
| MEADOW-G4 | yard |
| MEADOW-G5 | ridge |
| MEADOW-G6 | cliff |
| MEADOW-P | tree_a, tree_b, rock, small_a, small_b, small_c |

## Snow Day map

```text
Please make 7 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 7 clearly belong together.

THE RULES
- G entries are ground textures: a square image filled edge to edge with one material, seen from straight above (the cliff is seen straight from the side, top of the cliff at the top). It must tile seamlessly: the left edge continues on the right edge, and the top edge continues on the bottom edge.
- Ground is a quiet background for small troops. Low contrast, even flat light, the same brightness from corner to corner. Broad strokes, no single eye-catching spot, no objects, no shadows, no border, no lines, no text, no perspective, no vignette. One image covers a large patch of field, about five times as wide as a troop is tall.
- The six grounds of a set must be easy to tell apart by color and texture, but all muted.
- The P entry is a sheet of 6 separate things in 3 columns and 2 rows with wide gaps, seen from the front and slightly above, each standing upright on its base. Flat solid bright magenta (#FF00FF) background, crisp edges, no ground, no cast shadow. Put its code small in plain black in the very top left corner of that background, and no other text.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. This set is a winter morning: chalky whites, pale blue-gray and a little warm brown. Keep the snow a light gray-blue, never pure white, so that white creatures still show.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
SNOW-G1 - Grass (the open field): Soft, pale blue-gray snow in wide, flat strokes.
SNOW-G2 - Road (the main road the troops walk on): Trodden snow mixed with brown slush, clearly darker and warmer than the field.
SNOW-G3 - Court (the plaza around the main building): Large slabs of slate-blue frozen paving with frost in the joints.
SNOW-G4 - Yard (the ground where players build): Packed, swept snow over wooden boards, the brown wood just showing through.
SNOW-G5 - Ridge (the top of the high ground): Wind-blown snow with dull straw-colored grass poking through.
SNOW-G6 - Cliff (a cliff wall seen from the side): Gray rock with ledges of snow and a few flat, pale icicle shapes.
SNOW-P - Props: Top row: a snow-covered fir; a bare, crooked tree with snow on its branches; a boulder with a cap of snow. Bottom row: a small snowdrift; a frozen bush with a few dull red berries; a leaning old wooden sled.

Start now with SNOW-G1.
```

| Code | File |
|---|---|
| SNOW-G1 | grass |
| SNOW-G2 | road |
| SNOW-G3 | court |
| SNOW-G4 | yard |
| SNOW-G5 | ridge |
| SNOW-G6 | cliff |
| SNOW-P | tree_a, tree_b, rock, small_a, small_b, small_c |

## Sunbaked Desert map

```text
Please make 7 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 7 clearly belong together.

THE RULES
- G entries are ground textures: a square image filled edge to edge with one material, seen from straight above (the cliff is seen straight from the side, top of the cliff at the top). It must tile seamlessly: the left edge continues on the right edge, and the top edge continues on the bottom edge.
- Ground is a quiet background for small troops. Low contrast, even flat light, the same brightness from corner to corner. Broad strokes, no single eye-catching spot, no objects, no shadows, no border, no lines, no text, no perspective, no vignette. One image covers a large patch of field, about five times as wide as a troop is tall.
- The six grounds of a set must be easy to tell apart by color and texture, but all muted.
- The P entry is a sheet of 6 separate things in 3 columns and 2 rows with wide gaps, seen from the front and slightly above, each standing upright on its base. Flat solid bright magenta (#FF00FF) background, crisp edges, no ground, no cast shadow. Put its code small in plain black in the very top left corner of that background, and no other text.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. This set is a desert at noon: sand, terracotta, faded rust and dusty sage.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
DESERT-G1 - Grass (the open field): Pale, warm sand in long, wavy strokes.
DESERT-G2 - Road (the main road the troops walk on): Hard, cracked clay in terracotta brown, darker than the sand.
DESERT-G3 - Court (the plaza around the main building): Large worn sandstone tiles with a very faint, simple geometric pattern.
DESERT-G4 - Yard (the ground where players build): A faded woven rug color field in dusty rose-brown and sand, very low contrast.
DESERT-G5 - Ridge (the top of the high ground): Coarser orange-brown sand with small pebbles.
DESERT-G6 - Cliff (a cliff wall seen from the side): Layered red and orange sandstone in horizontal bands.
DESERT-P - Props: Top row: a tall cactus with two arms; a scruffy palm tree; a flat-topped red rock. Bottom row: a small round cactus with one flower; a dry thorny bush; a half-buried clay pot.

Start now with DESERT-G1.
```

| Code | File |
|---|---|
| DESERT-G1 | grass |
| DESERT-G2 | road |
| DESERT-G3 | court |
| DESERT-G4 | yard |
| DESERT-G5 | ridge |
| DESERT-G6 | cliff |
| DESERT-P | tree_a, tree_b, rock, small_a, small_b, small_c |

## Sweet Shop map

```text
Please make 7 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 7 clearly belong together.

THE RULES
- G entries are ground textures: a square image filled edge to edge with one material, seen from straight above (the cliff is seen straight from the side, top of the cliff at the top). It must tile seamlessly: the left edge continues on the right edge, and the top edge continues on the bottom edge.
- Ground is a quiet background for small troops. Low contrast, even flat light, the same brightness from corner to corner. Broad strokes, no single eye-catching spot, no objects, no shadows, no border, no lines, no text, no perspective, no vignette. One image covers a large patch of field, about five times as wide as a troop is tall.
- The six grounds of a set must be easy to tell apart by color and texture, but all muted.
- The P entry is a sheet of 6 separate things in 3 columns and 2 rows with wide gaps, seen from the front and slightly above, each standing upright on its base. Flat solid bright magenta (#FF00FF) background, crisp edges, no ground, no cast shadow. Put its code small in plain black in the very top left corner of that background, and no other text.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. This set is a land of sweets: pistachio, vanilla, dusty rose and milk chocolate. Matte like fondant and chalk, never shiny.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
SWEETS-G1 - Grass (the open field): Pistachio-green frosting spread in broad, flat knife strokes.
SWEETS-G2 - Road (the main road the troops walk on): Crumbly biscuit and cocoa, a warm light brown.
SWEETS-G3 - Court (the plaza around the main building): Large vanilla wafer tiles with a very soft waffle pattern.
SWEETS-G4 - Yard (the ground where players build): Rolled-out cream fondant dusted with sugar.
SWEETS-G5 - Ridge (the top of the high ground): Dusty rose frosting with sparse, pale sprinkles.
SWEETS-G6 - Cliff (a cliff wall seen from the side): A cut layer cake seen from the side: bands of sponge, cream and chocolate.
SWEETS-P - Props: Top row: a lollipop tree with a big swirled top; a tree with a fluffy cotton candy crown; a lump of chocolate rock. Bottom row: a gumdrop bush; two crossed candy canes in the ground; a small cupcake.

Start now with SWEETS-G1.
```

| Code | File |
|---|---|
| SWEETS-G1 | grass |
| SWEETS-G2 | road |
| SWEETS-G3 | court |
| SWEETS-G4 | yard |
| SWEETS-G5 | ridge |
| SWEETS-G6 | cliff |
| SWEETS-P | tree_a, tree_b, rock, small_a, small_b, small_c |

## Towers and Masterpiece

```text
Please make 6 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 6 clearly belong together.

THE RULES
- Each entry is a sheet of separate drawings in the stated columns and rows, evenly spaced with wide empty gaps, all at the same scale unless the entry says otherwise.
- Flat solid bright magenta (#FF00FF) background with crisp edges. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as BLD1) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- Buildings are seen from the front and slightly above, standing upright on their base, whole and not cut off. In the game they are 100 to 200 pixels tall: big simple shapes, little detail.
- Every tower has one plain cream-white pennant, which the game colors for each team. Use no red or blue on towers.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
BLD1 - Masterpiece: 2 columns, 1 row. The heart of each base: an enormous, magnificent old painting in a heavy, worn gold frame, propped up on a stone block with thick timber supports. The painting shows one simple, bold swirl of thick paint. Left: a red swirl. Right: exactly the same building with a blue swirl.
BLD2 - Stone towers: 3 columns, 1 row. Three stone watchtowers with canvas awnings and wooden frames for windows. Left, the Outer Tower: medium height and slim. Middle, the Inner Tower: sturdier, with a second level. Right, the Masterpiece Guard: short, thick and the best kept, with a worn gold frame around its door.
BLD3 - Wooden arrow towers: 3 columns, 1 row, growing from left to right. Left, the Lookout: a small platform on easel legs with one bow. Middle, the Twin Bow: taller, with two big crossbows. Right, the Arrow Fan: the tallest, with a fan of five crossbows like spread paintbrushes.
BLD4 - Stone-throwing towers: 2 columns, 1 row, the right one clearly bigger. Left, the Rock Sling: a squat timber and stone tower with a sling arm on top. Right, the Boulder Tower: a massive one with a catapult arm holding a boulder.
BLD5 - Special buildings: 2 columns, 1 row. Left, the Art Gallery: a small, crooked pavilion with columns, framed pictures in the windows and a blank sign. Right, the Hero Painting: a framed painting on a wooden easel showing a red shield, two crossed swords and a crown.
BLD6 - Easel: 4 columns, 1 row: the same wooden easel with a large canvas, same size and position every time. 1: blank canvas. 2: a few bold sketch lines. 3: half painted with swirling color. 4: almost finished, still without a frame.

Start now with BLD1.
```

| Code | File |
|---|---|
| BLD1 | masterpiece_red, masterpiece_blue |
| BLD2 | outer, inner, guard |
| BLD3 | lookout, twin_bow, arrow_fan |
| BLD4 | rock_sling, boulder_tower |
| BLD5 | gallery, hero_painting |
| BLD6 | easel |

## Buttons, panels and icons

```text
Please make 11 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 11 clearly belong together.

THE RULES
- Each entry is a sheet of separate drawings in the stated columns and rows, evenly spaced with wide empty gaps, all at the same scale unless the entry says otherwise.
- Flat solid bright magenta (#FF00FF) background with crisp edges. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as UI01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- Seen perfectly flat from the front, no perspective, straight horizontal and vertical edges.
- Frames and buttons get stretched in the game: decoration only in the corners, the sides must be one plain, even strip, and the middle one flat plain color with nothing in it.
- Icons are all the same size, centered in their place, with no words, letters or digits in them.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. For icons: one bold painted shape each, a thick dark brown outline, 2 or 3 flat colors, readable at 24 pixels.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
UI01 - Panel frames: 2 columns, 1 row, two square frames. Left: a thin, dark walnut frame with a narrow worn gold inner line and a flat, near-black brown middle, for the in-match panels. Right: a wider, slightly battered gold picture frame with a flat dark plum middle, for the menus.
UI02 - Small square buttons: 2 columns, 2 rows, four states of one square button that holds an icon. Top left: normal, thin wood frame, dark flat middle. Top right: pointed at, frame lighter. Bottom left: pressed, darker and slightly sunk. Bottom right: not available, gray and faded.
UI03 - Wide buttons: 2 columns, 3 rows, wide buttons about four times as wide as tall, all empty. Left column: a plain brown wooden plank button. Right column: the big main button, a slab of brick red paint on canvas in a gold frame. Top row: normal. Middle row: pointed at, lighter. Bottom row: pressed, darker.
UI04 - Bars and controls: 2 columns, 3 rows. Row 1: an empty long bar holder in thin wood; a long, plain cream-white paint strip that fills it (the game colors it). Row 2: a slider rail made of a ruler without marks; a round slider knob like a paint blob. Row 3: an empty checkbox; the same checkbox with a brush-stroke check mark.
UI05 - Main icons: 4 columns, 3 rows. Row 1: gold coin; big ham on the bone; open paint tin with pink paint dripping over its rim; hourglass. Row 2: gear; speech bubble; muted speaker; padlock. Row 3: check mark; X; white flag; open door.
UI06 - Order icons: 4 columns, 3 rows. Row 1: thick arrow up; bag of coins with a small arrow out of it; X in a circle; curved arrow back. Row 2: boot; paintbrush; stone tower; crown. Row 3: rally flag on a pole; numbered-list board without numbers, just three strokes; big round shell with a fuse; circle of arrows.
UI07 - Stat icons: 4 columns, 3 rows. Row 1: heart; sword; two crossed swords with speed lines; bow with a long arrow. Row 2: shield; thick quilted pad; winged boot; drop of blue paint (mana). Row 3: leather vest (light armor); chain shirt (medium armor); steel breastplate (heavy armor); golden breastplate with a star (hero armor).
UI08 - Attack and role icons: 4 columns, 2 rows. Row 1: curved blade (slashing); arrowhead (piercing); round hammer (blunt); boulder (siege). Row 2: broad shield (tank); heart held in a hand (support); crossed dagger and arrow (damage); battering ram (siege role).
UI09 - Spell icons: 4 columns, 3 rows. Row 1: bandaged heart; round bubble shield; running legs with speed lines; fanged drop of blood. Row 2: war horn; snowflake; dizzy stars; bursting star. Row 3: lightning bolt jumping between dots; whirling blades; iron plates; empty bottle being drained.
UI10 - Drawing tools: 4 columns, 3 rows. Row 1: pen; ruler with a line; circle, square and triangle; tipping paint bucket. Row 2: eraser; eyedropper; butterfly split by a dotted line (symmetry); two color swatches with swap arrows. Row 3: undo arrow; redo arrow; floppy disk; trash can.
UI11 - Mouse pointers: 2 columns, 2 rows, each pointing to the top left. A paintbrush pointer; the same brush as a sword (attack); the same brush with a green dab (can build here); the same brush with a gray crossed-out dab (cannot build here).

Start now with UI01.
```

| Code | File |
|---|---|
| UI01 | panel_match, panel_menu |
| UI02 | slot_normal, slot_hover, slot_pressed, slot_disabled |
| UI03 | button_normal, button_hover, button_pressed, play_normal, play_hover, play_pressed |
| UI04 | bar_empty, bar_fill, slider_rail, slider_knob, check_off, check_on |
| UI05 | coin, food, paint, time, gear, chat, mute, lock, yes, no, surrender, leave |
| UI06 | upgrade, sell, cancel, back, move, paint_order, tower, heroes, rally, queue, shell, repeat |
| UI07 | health, damage, attack_speed, range, armor, padding, speed, mana, light, medium, heavy, heroic |
| UI08 | slashing, piercing, blunt, siege, role_tank, role_support, role_dps, role_siege |
| UI09 | mending, shield, haste, lifesteal, rally, frost, stun, burst, chain, storm, plating, drain |
| UI10 | pen, line, shape, fill, eraser, picker, symmetry, swap, undo, redo, save, delete |
| UI11 | pointer, pointer_attack, pointer_ok, pointer_no |

## Title screen and menus

```text
Please make 9 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 9 clearly belong together.

THE RULES
- Entries marked [wide] are one single wide 16:9 picture that fills the whole image, for a game menu. Text and buttons go on top, so keep the named areas calm, dark and empty.
- Entries marked [cutout] are one single object, centered on a flat solid bright magenta (#FF00FF) background with crisp edges and no shadow.
- No text, letters, numbers, logos or signatures in any image.

THE LOOK
Everything is built and painted in an old artist's studio. Thick, matte gouache in broad, confident strokes on visible canvas weave, with bits of bare canvas showing through at the edges. Things are made of a painter's materials: wooden stretcher bars, worn picture frames, pegs, rope, paint tins, stained cloth. Warm, slightly dusty colors: raw canvas, walnut, ochre, slate and worn gold. Simple, solid, slightly crooked shapes with a dark brown painted edge. Quiet and calm, so that small, bright creatures in front of it stand out. For these big pictures: the studio itself, in the evening. Dark plum walls, warm lamplight, wooden floor with dried paint, stacked canvases.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
MENU1 - Title screen [wide]: The studio with one huge worn gold picture frame on the wall. Inside it is a painted battlefield at sunset, and two silly little armies burst out of the canvas toward each other, each creature painted as if by a different artist: a grim oil-painted knight, a wobbly flat cartoon beetle and a tiny round crayon bee from the left; a scratchy ink pirate, a museum-style dinosaur and a black paper-cutout ghost from the right. Keep the bottom third (the wooden floor) and the top center empty.
MENU2 - Title stroke [cutout]: One wide, bold brush stroke of matte brick-red paint, about four times as wide as tall, with ragged dry ends, two drips and a few splatters. The game's name goes on top, so the middle stays plain.
MENU3 - Family shop [wide]: A small, crowded paint and art shop at night: shelves of paint tins along the edges, rows of empty frames on a dark wall, a counter at the bottom. Keep the whole middle dark, plain and empty.
MENU4 - Choose your families [wide]: A big wooden work table seen from above, with brushes, rags and tins only around the edges. Keep the whole middle plain, dark wood.
MENU5 - Lobby [wide]: Two easels facing each other across the studio like duelists, one with a red cloth at the far left, one with a blue cloth at the far right. Keep the wide middle dark and empty.
MENU6 - Drawing studio [wide]: A calm, plain studio wall with a cork board and a narrow shelf of pencils at the very top edge. Everything else is quiet, dark, empty wall.
MENU7 - Victory [wide]: The studio in warm golden light, a big finished painting on its easel, brushes thrown in the air and flecks of paint like confetti around the edges. Keep the center calm.
MENU8 - Defeat [wide]: The same studio in cold blue light, a slashed canvas hanging from its broken frame at one side, a tipped-over paint tin, a sad puddle. Funny rather than tragic. Keep the center calm.
MENU9 - New family [cutout]: A worn gold picture frame bursting open, with thick blobs and ribbons of paint in many colors flying out.

Start now with MENU1.
```

| Code | File |
|---|---|
| MENU1 | title |
| MENU2 | logo_stroke |
| MENU3 | shop |
| MENU4 | loadout |
| MENU5 | lobby |
| MENU6 | studio |
| MENU7 | victory |
| MENU8 | defeat |
| MENU9 | unlock |

## Artist skins

```text
Please make 10 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 10 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 9 times, in 3 columns and 3 rows, with wide empty gaps between the drawings.
- Top row, 3 walking poses: left foot forward, feet together, right foot forward.
- Middle row, 3 wild, showy brush strokes at an easel that stands just off to the right (don't draw the easel): a big sweeping stroke, a flick of the wrist high up, a dramatic jab forward.
- Bottom row, the finish: brush raised high in triumph; a deep theatrical bow; standing tall and proud with the brush held high.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size, same clothes and same colors all 9 times. Whole body and whole brush visible, nothing cut off, all drawings in a row standing at the same level.
- The brush, or whatever the character paints with, is oversized and in the right-hand side of the picture, so that the painting pose is clear at a glance. In all 9 drawings the arm and hand with the brush stay clearly apart from the body, never in front of it.
- Draw only the character and its tools. No paint trails, flying splashes, sparks or effects: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF). Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as ART01) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each character is about 60 pixels tall. Use one big, simple silhouette and 3 or 4 main colors. Detail only in the face and the tools. Don't make a whole character red, blue, pink or purple.

THE LOOK
Painted by hand in thick, matte gouache with broad, confident strokes on canvas, a little of the canvas weave showing. A wobbly dark brown painted outline. Flat colors with at most one hard-edged shadow. Funny, theatrical characters with a big head, big hands, a strong nose or snout and huge self-confidence. Every character is a completely different silhouette, but all ten were clearly painted by the same person.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
ART01 - The Artist: The classic: a vain, dramatic painter with a curled mustache and long wavy hair, a floppy red beret, a paint-stained cream smock, a big wooden palette and a long brush.
ART02 - House Painter: A stocky, tired house painter in paint-spattered white overalls and a folded newspaper hat, a paint tin on the belt, painting with a big roller on a pole.
ART03 - Street Artist: A lanky adult street artist in an oversized mustard hoodie, a respirator mask pushed up on the forehead and chunky sneakers, painting with an enormous spray can.
ART04 - Craft Granny: A tiny, fierce grandmother with a huge gray bun, thick round glasses, a flowered teal apron and slippers, wielding a brush as long as she is tall.
ART05 - Cave Painter: A hairy, wide-shouldered caveman in a shaggy brown fur, with ochre handprints on his chest, painting with a burnt stick and holding a flat stone as a palette.
ART06 - Pirate Painter: A swaggering pirate with an eyepatch, a big black hat with a paintbrush for a feather, a long bottle-green coat and a wooden leg, holding the brush like a cutlass.
ART07 - Space Painter: An astronaut in a chunky, dented cream spacesuit with orange patches and a round open helmet, paint tubes on the belt instead of air hoses, painting with a mop-sized brush.
ART08 - Sir Paints-a-Lot: A proud, clumsy knight in dull gray armor splashed with paint, visor up, a wooden palette as his shield and a lance with a brush head.
ART09 - Paint Bot: A rickety robot built from old paint tins and stretcher bars, with one lamp eye, a tiny beret and a brush instead of one hand.
ART10 - Dumpster Raccoon: A chubby raccoon on its hind legs with a striped tail, a crumpled beret and a stolen scarf, using a trash can lid as a palette and a chewed old brush.

Start now with ART01.
```

| Code | File |
|---|---|
| ART01 | classic |
| ART02 | builders |
| ART03 | street |
| ART04 | granny |
| ART05 | dinos |
| ART06 | pirates |
| ART07 | astronaut |
| ART08 | knight |
| ART09 | robot |
| ART10 | raccoons |

ART02, ART05, ART06 and ART10 are the skins of those families. The other families' are in [PROMPTS_ARTIST_SKINS.md](PROMPTS_ARTIST_SKINS.md).

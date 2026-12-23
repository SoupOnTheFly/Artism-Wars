# ChatGPT prompts, new looks

One look per family, as if every painting were by a different artist. These replace the style block and the family notes in [PROMPTS.md](PROMPTS.md) and [PROMPTS_FAMILIES.md](PROMPTS_FAMILIES.md); easel, builders, paintings and menus are still there.

Fantasy, Cartoon and Bees follow what Mike asked for. Mike approved the other looks on December 23, 2026.

To make a prompt, take the template, fill in the four slots and paste it into ChatGPT. Use one chat per family, in the order below: a later tier says "upgraded version of", which needs the earlier picture in the same chat (or attached). Save each picture as `<id>.png` and clean it with `tools/slice_sheet.gd`.

## Template

```
Make one square image: a sprite sheet for a 2D strategy game. It shows the same single character drawn 6 times, in 3 columns and 2 rows, with wide empty gaps between the drawings.

THE CHARACTER: {name}. {desc}

LAYOUT
- Top row: {move}
- Bottom row: 3 attack poses (wind-up, hit, follow-through).
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size and same colors all 6 times. Whole body visible, nothing cut off, all drawings in a row standing at the same level.
- Draw only the character and what it holds or rides. No flying shots, trails, sound waves, sparks, smoke or impact effects, even if the description mentions them: the game adds those.
- Background: one flat solid {bg} everywhere, with a crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines, no text.

LOOK
{look}

IT HAS TO READ SMALL
In the game this is about 60 pixels tall. Use one big, simple silhouette, 3 or 4 main colors, and an oversized head, hands and weapon. Put detail only in the face and the weapon and leave the rest plain.

IT MUST NOT LOOK LIKE AI ART
It should look like one person with strong taste made it by hand. No glossy highlights, no soft airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look. No extra gems, buckles, straps, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Slight wobble and unevenness are good. Original design only, not an existing character, and don't make the whole character red or blue.
```

`{move}` is one of:

- walk: 3 walking poses (left foot forward, feet together, right foot forward).
- fly: 3 hovering poses, bobbing slightly up and down. It floats, so nothing touches the ground.
- roll: 3 poses rolling or trundling forward, with the wheels or legs turned a little each time.

`{bg}` is bright magenta (#FF00FF) unless the line says green, bright green (#00FF00), or blue, pure blue (#0000FF).

## Fantasy: Heavy oil paint, pulp paperback drama

```
Old sword-and-sorcery paperback cover, painted in oils with a big bristle brush. Thick, fast, visible strokes. Big masses of near-black umber shadow swallow half the body, and one warm, low light picks out the face, the shoulder and the weapon. Earth colors only: umber, ochre, bone, rust, dull olive, with one small muted accent. Bodies are heavy and muscular, twisted mid-motion, weight thrown onto one leg, necks thick, faces grim. Sharp paint on the face and hands, rough unfinished strokes everywhere else. No outlines, but keep the outer edge of the figure crisp. Savage and physical, never pretty or polished.
```

- **beacon** - Paladin (Tier 1 tank, walk). A scarred veteran knight, broad as a door, in dented bone-colored plate over chainmail, bareheaded with cropped gray hair, a heavy longsword in both hands. Attack: a brutal downward cut with the whole body behind it.
- **spark** - Elf Archer (Tier 1 DPS, walk). A lean, wiry, weathered elf hunter with long ears and a hard face, in a ragged olive hood and leathers, with a rough longbow as tall as he is. Attack: a deep full draw with the back muscles straining, then the release.
- **flicker** - Pixie (Tier 1 support, fly). A small wild forest sprite, more insect than doll: wiry, moss-stained, fierce eyes, clothed in bark and dead leaves, with ragged moth wings in ochre and brown. Attack: flings a fistful of pale dust forward, whole body whipping round.
- **page_rider** - Catapult (Tier 1 siege, roll). A crude small catapult of rough timber, rope and iron on two wheels, shoved along by one thickset, bearded, sweating gnome in a rust-red cap. Attack: the gnome hauls the lever and the throwing arm snaps up.
- **elder_dragon** - Elder Dragon (Hero melee, walk). An ancient, heavy, crocodile-like dragon on four thick legs, scarred hide in dark umber and dull olive, bone-yellow horns and belly, torn wings folded back. Low, coiled and huge. Attack: twists its whole body and swings its massive tail forward like a club.
- **chalk_witch** - Chalk Witch (Hero ranged, walk). A gaunt, powerful old sorceress in layered bone-white rags dusted with chalk, a wide crooked hat and wild iron-gray hair, gripping a staff-sized stick of raw white chalk. Attack: plants her feet and slams the chalk forward with both arms.
- **prism** - Prism Knight (Tier 2 tank, walk). The Paladin, now grimmer and bulkier: a closed iron helm, black-iron plate with rough slabs of raw quartz bolted on the shoulders, a big jagged slab of dull crystal as a shield and a short heavy blade. Attack: drives forward shield first, then chops.
- **flurry** - Volley Ranger (Tier 2 DPS, walk). The Elf Archer, now a battle-hardened ranger: long tangled blond hair, a wolf pelt over the shoulders, a bristling quiver and a thick recurve bow of horn. Attack: draws with two arrows on the string, leaning back hard, then releases.
- **echo** - Shadow Pixie (Tier 2 support, fly). The Pixie gone dark: a lean, bat-winged sprite wrapped in tattered charcoal cloth, long clawed fingers, pale eyes in a face lost in shadow. Attack: lunges and flings a handful of black dust.
- **reel_runner** - Trebuchet (Tier 2 siege, roll). A tall, creaking trebuchet of black timber and rusty iron on heavy wheels, with a great stone block as counterweight and one burly gnome hanging from the rope. Attack: the counterweight drops and the long arm whips over.
- **sunburst** - Sunburst Seraph (Tier 3 tank, walk). A massive winged warrior, feet planted on the ground: heavy eagle wings in ochre and brown, a battered bronze breastplate, a plain bronze sun disc behind the head and a broad two-handed sword. Attack: wings thrown wide, a huge sideways cut.
- **starstorm** - Starfall Ranger (Tier 3 DPS, walk). An elite elf hunter, tall and silver-haired, in a long dark cloak lined with gray fur, face half in shadow, with a huge pale bow of carved bone. Attack: drops into a deep lunge at full draw, then releases.
- **mirage** - Mirage Fox (Tier 3 support, walk). A big, lean, wolfish fox with a scarred muzzle, rust and charcoal fur and three long smoke-dark tails lashing like whips. Attack: rears back and snaps forward with all three tails thrown over its back.
- **frame_breaker** - Siege Giant (Tier 3 siege, walk). A colossal hunched giant with tiny eyes and an enormous back and forearms, hide like mossy stone, wearing a scrap of leather, dragging a boulder. Attack: heaves the boulder overhead, spine arched, and hurls it.
- **sunburst_prime** - Solar Archangel (Tier 6 tank, walk). The towering final form of the Sunburst Seraph: four ragged, vulture-like wings, dented dark-gold armor, a face lost in black shadow under a crown of rough bronze sun rays, and an immense slab of a sword. Attack: brings the sword down from above with all four wings raised.
- **starstorm_prime** - Comet Warden (Tier 6 DPS, walk). The final form of the Starfall Ranger: an ancient elven warlord with a long white mane, a heavy cloak of black bearskin and a monstrous crescent-shaped war bow. Attack: draws the bow with the whole body bent like a spring, then releases.
- **mirage_prime** - Dream Fox (Tier 6 support, walk). The final form of the Mirage Fox: a horse-sized beast fox with a pale bone-colored face, a black mane and nine long tails fanned out like dark flames. Attack: crouches, then bursts forward with jaws open and the tails flaring.
- **frame_breaker_prime** - Mountain Titan (Tier 6 siege, walk). The final form of the Siege Giant: a walking mountain with a tiny brutal head sunk between shoulders of cracked rock, dead trees and slabs of raw crystal on its back, fists like boulders. Attack: rips up a boulder and hurls it in a full-body throw.
- **kite_battery** - Kite Battery (Paid troop, roll). A rough wooden war wagon with a rack of ragged, dagger-shaped war kites of stretched hide in rust and bone, pulled by one straining, muscular goblin. Attack: the goblin yanks the rope and the rack tilts up.

## Cartoon: 1990s TV cartoon

```
A 1990s Saturday-morning TV cartoon, drawn by hand on animation cels. Thick black outlines of uneven width that wobble a little and don't always close. Completely flat colors, at most one hard-edged shadow shape, no other shading. Bodies built from simple shapes such as a bean, a brick or a pear, with wonky proportions: huge head, tiny legs, noodle arms. Big mismatched white eyes with small black pupils, an oversized mouth and one stupid, very clear expression. Off-kilter colors like mustard, teal, brick red and sickly green. Wildly exaggerated poses with squash and stretch, different in every frame.
```

- **ladybug** - Ladybug (Tier 1 tank, walk). A ladybug shaped like half a melon, brick red with three lopsided black spots, tiny orange sneakers and a furious unibrow. Walk: a frantic scuttle. Attack: a flying headbutt, body squashed flat on the hit.
- **mouse** - Toon Mouse (Tier 1 DPS, walk). A scrawny gray mouse with one ear bigger than the other, buck teeth, a red bandana and a sewing needle held like a sword. Attack: winds up far too much, then a stretched-out jab.
- **rivet** - Tin Bot (Tier 1 support, walk). A dented tin-can robot with a wind-up key in its back, one big eye and one small eye, an underbite and hose arms with mittens. Walk: a stiff waddle. Attack: one arm stretches out in a long punch.
- **ram** - Battering Rhino (Tier 1 siege, walk). A pear-shaped, dim-witted rhino in a dented bucket helmet, with tiny legs and a horn like a battering ram. Attack: paws the ground, then charges with its body stretched long.
- **parade_marshal** - Parade Marshal (Hero melee, walk). A puffed-up drum major: a gigantic chest, matchstick legs, a mustache wider than his face, a ridiculously tall plumed hat, a mustard-and-red uniform and a heavy baton. Walk: extreme high-stepping march. Attack: a mighty swing that nearly spins him around.
- **gear_queen** - Gear Queen (Hero ranged, walk). A haughty wind-up queen shaped like a bell, with half-closed eyes, a huge beehive of hair, a crooked gear for a crown and saw-toothed gears balanced on her fingers. Teal and brass colors. Attack: flicks a gear from behind her back like a frisbee.
- **beetle** - Bouncy Beetle (Tier 2 tank, walk). The Ladybug, upgraded: a round orange beetle with coil-spring legs and a crazed, delighted grin. Walk: boinging along. Attack: squashes down like a pancake, shoots up tall, then belly-flops.
- **spinner** - Tornado Pup (Tier 2 DPS, walk). A hyperactive brown puppy with a giant head, tongue flapping, pupils pointing in different directions and a teal scarf. Attack: twists itself up like a corkscrew, then unwinds with its claws out.
- **bolter** - Bolt Bot (Tier 2 support, walk). The Tin Bot, upgraded: a tall, skinny robot shaped like a battery, with zigzag antennas, spinning-top eyes and big rubber gloves. Attack: shakes all over, then a jolting two-finger zap pose.
- **piston** - Piston Rhino (Tier 2 siege, walk). The Battering Rhino, upgraded: the same dim rhino wrapped in junkyard scrap, a boiler strapped on its back and a plunger-like piston horn. Attack: the horn pulls all the way in, then shoots out.
- **iron_beetle** - Anvil Beetle (Tier 3 tank, walk). The Bouncy Beetle, upgraded: a wide, grumpy beetle whose whole shell is a black iron anvil, its legs bowed under the weight, sweating and proud of it. Attack: rears up and drops flat like a stone.
- **whirlwind** - Whirlwind Wolf (Tier 3 DPS, walk). The Tornado Pup, all grown up: a lanky wolf with a barrel chest, tiny waist, noodle legs, a jaw full of crooked teeth and a sly look. Attack: winds up like a rubber band, then a stretched, spinning claw swipe.
- **anvil** - Mega Bot (Tier 3 support, walk). The Bolt Bot, upgraded: a robot built like a refrigerator with a tiny head, one light bulb on top and arms so big that the knuckles drag. Attack: raises both fists and slams them down, whole body squashing.
- **steam_roller** - Steamroller (Tier 3 siege, roll). A living steamroller with a bad temper: angry eyes for headlights, a big-chinned mouth above the roller, a crooked chimney. Mustard and brick red. Attack: rears up on its back wheels and slams down.
- **iron_beetle_prime** - Juggernaut Beetle (Tier 6 tank, walk). The final form of the Anvil Beetle: a beetle as big as a tank, plated in badly riveted scrap iron, tiny furious eyes, a jaw like a drawer. Attack: rears up impossibly tall, then a full belly slam.
- **whirlwind_prime** - Hurricane Wolf (Tier 6 DPS, walk). The final form of the Whirlwind Wolf: a huge wild wolf whose mane is a lumpy gray storm cloud with one zigzag of mustard lightning, pinwheel eyes and a mad grin. Attack: twists into a spiral and lashes out with giant paws.
- **anvil_prime** - Giga Bot (Tier 6 support, walk). The final form of the Mega Bot: a gigantic toy robot, a wind-up key as big as a door, a TV-set head with a crooked smile and wrecking-ball fists. Attack: a two-fisted overhead smash that squashes its own legs.
- **steam_roller_prime** - Road Wrecker (Tier 6 siege, roll). The final form of the Steamroller: a monster machine with two spiked rollers, three bent chimneys and a grille full of mismatched teeth. Attack: rears up roaring, then slams down.
- **gate_crasher** - Gate Crasher (Paid troop, roll). A fat wind-up toy truck with a giant key on its back, a battering ram for a nose and the crossed eyes of someone about to do something dumb. Attack: pulls back like a slingshot, then rams forward stretched long.

## Bees: Super cute picture book

```
A page from a super cute picture book for small children, drawn with wax crayon and flat poster paint. Very round, chubby shapes: the head is half of the body, with tiny stubby limbs and wings that look too small to work. Two plain black dot eyes set far apart, a tiny mouth, round peach cheeks. Soft, waxy, dark brown outline with visible crayon grain. Flat butter yellow, honey orange, warm brown and cream. Even the scary ones are adorable and trying very hard to look tough.
```

- **bees_tank_1** - Honey Badger (Tier 1 tank, walk). A stocky, grumpy honey badger on four legs, black fur with a white back and long claws. Walk: a stubborn trot. Attack: a claw swipe.
- **bees_dps_1** - Worker Bee (Tier 1 DPS, fly). A small round yellow-and-black bee with a tiny stinger spear. Attack: a quick jab with the stinger.
- **bees_support_1** - Nectar Bee (Tier 1 support, fly, green). A small pale-yellow bee carrying a pink flower full of nectar. Attack: it flings sticky nectar.
- **bees_siege_1** - Bumble Bomber (Tier 1 siege, fly). A fat fuzzy bumblebee carrying a seed bomb in its legs. Attack: drops and throws the seed bomb forward.
- **bees_hero_melee** - Bee-owulf (Hero melee, fly). A mighty warrior bee with a horned viking helmet and a battle axe. Attack: a huge axe chop. Bigger and bolder than the other creatures, with one unmistakable feature.
- **bees_hero_ranged** - The Beekeeper (Hero ranged, walk). A calm human beekeeper in a white suit and veil with a smoker can. Attack: puffs a cloud of smoke forward. Bigger and bolder than the other creatures, with one unmistakable feature.
- **bees_tank_2** - Bramble Badger (Tier 2 tank, walk). An upgraded version of the Honey Badger: the same badger, bigger, with a thorny bramble vine wrapped over its back as armor. Walk: a stubborn trot. Attack: a double claw swipe.
- **bees_dps_2** - Soldier Bee (Tier 2 DPS, fly). An upgraded version of the Worker Bee: a bee with a little steel helmet and a lance. Attack: a fast lance thrust.
- **bees_support_2** - Honey Bee (Tier 2 support, fly). An upgraded version of the Nectar Bee: a chubby bee dripping with golden honey, carrying a honey dipper as a club. Attack: a sticky smack with the dipper, honey splashing.
- **bees_siege_2** - Pollen Bomber (Tier 2 siege, fly). An upgraded version of the Bumble Bomber: a bigger bumblebee with pilot goggles and two sacks of bright yellow pollen. Attack: hurls a pollen sack that puffs.
- **bees_tank_3** - Honeycomb Knight (Tier 3 tank, walk). The upgraded version of the Bramble Badger: a big badger in golden honeycomb plate armor and a matching helmet. Walk: a heavy trot. Attack: rears up and slashes with both claws.
- **bees_dps_3** - Hornet (Tier 3 DPS, fly). The upgraded version of the Soldier Bee: a sharp orange-and-black hornet with angry eyes and a long barbed stinger. Attack: a double stab.
- **bees_support_3** - Queen's Guard (Tier 3 support, fly). The upgraded version of the Honey Bee: a big royal guard bee in gold armor with a honeycomb shield and a heavy honey mace. Attack: a mace swing, honey splashing.
- **bees_siege_3** - Hive Carrier (Tier 3 siege, fly). The upgraded version of the Pollen Bomber: a flying beehive carried by four bees on ropes. Attack: the hive tips and shoots a glob of honey forward.
- **bees_tank_prime** - Badger King (Tier 6 tank, walk). The ultimate form of the Honeycomb Knight: a huge badger in gleaming gold honeycomb armor with a crown and scars. Walk: a slow, proud march. Attack: a giant claw slash.
- **bees_dps_prime** - Murder Hornet (Tier 6 DPS, fly). The ultimate form of the Hornet: a huge dark orange hornet with armor plates, glowing eyes and a stinger like a sword. Attack: a vicious triple stab.
- **bees_support_prime** - Queen Bee (Tier 6 support, fly). The ultimate form of the Queen's Guard: a majestic queen bee with a crown, a fur collar and a long golden scepter. Attack: a scepter strike with a burst of honey.
- **bees_siege_prime** - Flying Fortress Hive (Tier 6 siege, fly). The ultimate form of the Hive Carrier: an enormous flying fortress made of honeycomb with wings and little towers. Attack: its front opens and fires a giant honey blast.
- **bees_paid** - Honey Bear (Paid troop, walk). A big brown bear with a honey pot stuck on one paw and bees buzzing around it, walking on the ground. Attack: a heavy swing with the honey pot.

## Soup: 1950s diner advert

```
A spot illustration from a 1950s American diner menu or food advert. Loose, lively brush-and-ink lines with flat colors printed slightly out of register, and coarse printed dots for the one shadow tone. Simple, cheerful faces with pie-cut eyes and eager grins, and jaunty poses as if selling something. Only tomato red, mustard yellow, mint green, cream and black ink, on cheap matte paper.
```

- **soup_tank_1** - Dumpling (Tier 1 tank, walk). A plump white steamed dumpling with a face, tiny legs and tiny arms. Attack: a belly bump.
- **soup_dps_1** - Soup on the Fly (Tier 1 DPS, fly). A blue bowl of orange soup with a smiling face and two white feathered wings flapping on its sides, steam rising. Attack: it tilts forward and splashes hot soup down and to the right.
- **soup_support_1** - Kitchen Hand (Tier 1 support, walk). A kitchen boy in an apron carrying a small steaming bowl. Attack: flicks hot broth with a spoon.
- **soup_siege_1** - Ladle Lobber (Tier 1 siege, roll). A small wooden cart with a giant ladle used as a catapult arm. Attack: the ladle whips over and throws a meatball.
- **soup_hero_melee** - The Big Dipper (Hero melee, walk). A knight in pot-and-pan armor with a wok for a helmet and a giant ladle as a hammer. Attack: a crushing ladle swing. Bigger and bolder than the other creatures, with one unmistakable feature.
- **soup_hero_ranged** - Chef Simmer (Hero ranged, walk, green). A proud chef with a curled mustache and a purple pot that never stops boiling. Attack: hurls a boiling splash that bursts. Bigger and bolder than the other creatures, with one unmistakable feature.
- **soup_tank_2** - Noodle Knight (Tier 2 tank, walk). An upgraded version of the Dumpling: a knight whose body is a red noodle cup, with noodle hair and a big spoon as a sword. Attack: a spoon slash.
- **soup_dps_2** - Chowder Chopper (Tier 2 DPS, fly). An upgraded version of the Soup on the Fly: a bigger blue soup bowl with feathered wings, a sail of toast and a carrot propeller. Attack: it leans over and pours boiling chowder down and to the right.
- **soup_support_2** - Broth Nurse (Tier 2 support, walk). An upgraded version of the Kitchen Hand: a nurse-cook with a red headband and a blue bowl marked with a heart. Attack: throws a ladle of broth.
- **soup_siege_2** - Kettle Cannon (Tier 2 siege, roll). An upgraded version of the Ladle Lobber: a wheeled iron kettle whose spout is a cannon. Attack: it whistles steam and shoots a boiling blob from the spout.
- **soup_tank_3** - Ramen Samurai (Tier 3 tank, walk). The upgraded version of the Noodle Knight: a samurai whose helmet is a ramen bowl with egg and seaweed, in red armor, with chopsticks as twin swords. Attack: a double chopstick slash.
- **soup_dps_3** - Bisque Bomber (Tier 3 DPS, fly, green). The upgraded version of the Chowder Chopper: a bigger purple tureen with a lid, four wings, aviator goggles and creamy orange bisque inside. Attack: the lid pops and a big blob of bisque drops down and to the right.
- **soup_support_3** - Sous Chef (Tier 3 support, walk, green). An upgraded version of the Broth Nurse: a sous chef in a tall hat with a purple pot. Attack: throws a splash of soup.
- **soup_siege_3** - Stockpot Mortar (Tier 3 siege, roll). The upgraded version of the Kettle Cannon: a huge steel stockpot on wheels tilted like a mortar. Attack: it fires a big vegetable with a burst of steam.
- **soup_tank_prime** - Pho Shogun (Tier 6 tank, walk). The ultimate form of the Ramen Samurai: a grand shogun in gold-and-red armor with a huge steaming pho bowl helmet and a giant cleaver on a pole. Attack: a wide cleaver sweep trailing steam.
- **soup_dps_prime** - Soupernova (Tier 6 DPS, fly). The ultimate form of the Bisque Bomber: a golden winged cauldron with soup glowing like a tiny exploding star, sparks and noodles orbiting it. Attack: it erupts with a blazing wave of soup.
- **soup_support_prime** - Grand Chef (Tier 6 support, walk). The ultimate form of the Sous Chef: a grand chef in white and gold with a crown on a tall hat and a golden cauldron. Attack: a sweeping wave of golden broth.
- **soup_siege_prime** - Cauldron Colossus (Tier 6 siege, walk). The ultimate form of the Stockpot Mortar: a colossal black cauldron walking on four iron claw legs with a fiery grin. Attack: it rears back and vomits a giant blob of boiling stew forward.
- **soup_paid** - Gravy Train (Paid troop, roll). A little steam train whose tank is a gravy boat, dripping brown gravy. Attack: it shoots a stream of gravy forward.

## Dogs: Loose, scruffy watercolor

```
A quick ink-and-watercolor drawing by a newspaper cartoonist who loves dogs. Scratchy dip-pen lines of changing width that overshoot at the corners, with one or two loose washes of paint that don't stay inside the lines. Lots of plain warm-white paper color left inside the dog. Tan, gray, brown and black, plus one bright collar color. The breed and the mood are instantly clear from the pose. Big noses, expressive eyebrows, floppy ears.
```

- **dogs_tank_1** - Bulldog Pup (Tier 1 tank, walk). A tiny bulldog puppy with a big underbite and an oversized collar. Attack: a headbutt.
- **dogs_dps_1** - Puppy (Tier 1 DPS, walk). A small tan puppy with a red collar and big paws. Walk: a bouncy trot. Attack: a hop and a bite.
- **dogs_support_1** - Little Howler (Tier 1 support, walk). A small tan dog with floppy ears, head raised. Attack: a sharp little howl with sound rings.
- **dogs_siege_1** - Digger Dachshund (Tier 1 siege, walk). A long dachshund with a yellow hard hat, standing in front of a pile of dirt it digs. Walk: short quick steps. Attack: spins its paws and flings a ball of dirt forward.
- **dogs_hero_melee** - Sir Barks-a-Lot (Hero melee, walk). A noble white dog in full knight armor with a red plume. Attack: a charging armored tackle. Bigger and bolder than the other creatures, with one unmistakable feature.
- **dogs_hero_ranged** - Tennis Ace (Hero ranged, walk). A golden retriever in a tennis headband juggling tennis balls. Attack: tosses a ball up and smashes it forward with a paw. Bigger and bolder than the other creatures, with one unmistakable feature.
- **dogs_tank_2** - Bulldog (Tier 2 tank, walk). An upgraded version of the Bulldog Pup: a wide white-and-brown bulldog with an underbite and a studded collar. Walk: a stomping waddle. Attack: a headbutt.
- **dogs_dps_2** - Greyhound (Tier 2 DPS, walk). An upgraded version of the Puppy: a slim gray greyhound with a racing scarf. Walk: a full sprint. Attack: a lunging bite.
- **dogs_support_2** - Beagle Howler (Tier 2 support, walk). An upgraded version of the Little Howler: a brown and white beagle in a red scarf, head thrown back. Attack: a long howl with sound rings.
- **dogs_siege_2** - Hole Hound (Tier 2 siege, walk). An upgraded version of the Digger Dachshund: a sturdy hound with goggles and a shovel strapped to its back. Attack: flings a big boulder of dirt forward.
- **dogs_tank_3** - Mastiff (Tier 3 tank, walk). The upgraded version of the Bulldog: a giant brown mastiff in steel plate dog armor. Walk: heavy steps. Attack: a crushing body slam.
- **dogs_dps_3** - Wolfhound (Tier 3 DPS, walk). The upgraded version of the Greyhound: a tall shaggy gray wolfhound with a spiked collar. Walk: a long lope. Attack: a leaping bite.
- **dogs_support_3** - Husky Howler (Tier 3 support, walk, green). An upgraded version of the Beagle Howler: a gray husky with a violet scarf under a small glowing moon. Attack: a howl with strong sound rings.
- **dogs_siege_3** - Backhoe Boxer (Tier 3 siege, walk). The upgraded version of the Hole Hound: a muscular boxer dog wearing a small mechanical backhoe arm on its back. Attack: the arm scoops and throws a rock forward.
- **dogs_tank_prime** - Royal Mastiff (Tier 6 tank, walk). The ultimate form of the Mastiff: a giant mastiff in golden royal armor with a small crown. Walk: heavy proud steps. Attack: rears up and slams down.
- **dogs_dps_prime** - Alpha Wolfhound (Tier 6 DPS, walk). The ultimate form of the Wolfhound: a huge silver wolfhound with a battle scar, a gold spiked collar and a flowing mane. Walk: a long lope. Attack: a massive leaping bite.
- **dogs_support_prime** - Moon Howler (Tier 6 support, walk). The ultimate form of the Husky Howler: a silver-white wolf-like dog with a gold crown and moonlit fur. Attack: a howl that sends out a crescent of moonlight.
- **dogs_siege_prime** - Excavator Dane (Tier 6 siege, walk). The ultimate form of the Backhoe Boxer: a giant Great Dane wearing a full yellow excavator rig with a big bucket arm. Attack: the bucket swings over and hurls a huge boulder.
- **dogs_paid** - Sled Team (Paid troop, walk). A wooden sled loaded with supplies pulled by three huskies. Walk: running. Attack: the huskies charge and the sled rams forward.

## Pirates: Scratchy storybook ink

```
An ink illustration from a worn old adventure storybook. Scratchy dip-pen lines of uneven width, rough cross-hatching in the shadows, a few ink blots, and flat, faded watercolor tints that miss the lines a little. Lopsided faces, big noses, crooked teeth, huge hats and boots, skinny knees. Sepia-black ink with only three tints: faded red, sea green and parchment yellow. A strong, thicker ink line runs around the outside of the figure.
```

- **pirates_tank_1** - Deckhand (Tier 1 tank, walk). A sailor in a red-and-white striped shirt and bandana with a short cutlass. Attack: a cutlass chop.
- **pirates_dps_1** - Slingshot Mate (Tier 1 DPS, walk). A young sailor with a green bandana and a slingshot. Attack: shoots a small iron ball.
- **pirates_support_1** - Shanty Singer (Tier 1 support, walk). A cheerful sailor with an orange bandana and an accordion. Attack: a loud chord with sound waves.
- **pirates_siege_1** - Rowboat Rammer (Tier 1 siege, roll). A wooden rowboat on small cart wheels, rowed by two pirates, with a ram on the front. Attack: the crew throws a cannonball forward.
- **pirates_hero_melee** - Peg Leg Meg (Hero melee, walk). A fierce pirate captain with a wooden leg, red coat, long orange braid and a huge cutlass. Attack: a spinning cutlass slash. Bigger and bolder than the other creatures, with one unmistakable feature.
- **pirates_hero_ranged** - Long Shot Silver (Hero ranged, walk, green). An old gray-bearded gunner in a violet coat with a very long gun. Attack: one booming shot. Bigger and bolder than the other creatures, with one unmistakable feature.
- **pirates_tank_2** - Swashbuckler (Tier 2 tank, walk). An upgraded version of the Deckhand: a dashing fighter with an open vest, sash and a long curved sabre. Attack: a flashy spinning slash.
- **pirates_dps_2** - Powder Monkey (Tier 2 DPS, walk). An upgraded version of the Slingshot Mate: a small sooty kid with goggles and a belt of round bombs. Attack: lights and throws a bomb.
- **pirates_support_2** - Shanty Fiddler (Tier 2 support, walk). An upgraded version of the Shanty Singer: a sailor in a black bandana with a fiddle. Attack: a fast bow stroke with sound waves.
- **pirates_siege_2** - Sloop on Wheels (Tier 2 siege, roll). An upgraded version of the Rowboat Rammer: a small one-mast sailing ship on wheels. Attack: its front cannon fires.
- **pirates_tank_3** - Pirate Captain (Tier 3 tank, walk). The upgraded version of the Swashbuckler: a captain with a big black hat, blue coat, hook hand and sabre. Attack: a sabre slash followed by the hook.
- **pirates_dps_3** - Cannoneer (Tier 3 DPS, walk). The upgraded version of the Powder Monkey: a burly pirate carrying a small ship cannon under one arm. Attack: fires the cannon, big smoke and recoil.
- **pirates_support_3** - Shanty Drummer (Tier 3 support, walk). An upgraded version of the Shanty Fiddler: a broad sailor with a big war drum. Attack: a drum hit with sound waves.
- **pirates_siege_3** - Galleon on Wheels (Tier 3 siege, roll). The upgraded version of the Sloop on Wheels: a big galleon on wheels with full sails and a skull flag. Attack: a broadside of cannons fires forward.
- **pirates_tank_prime** - Dread Captain (Tier 6 tank, walk). The ultimate form of the Pirate Captain: a cursed captain in a black-and-gold coat with a glowing green beard and two sabres. Attack: a crossing double slash with green fire.
- **pirates_dps_prime** - Broadside Gunner (Tier 6 DPS, walk). The ultimate form of the Cannoneer: a giant pirate with a rack of three cannons on the shoulders. Attack: all three cannons fire at once.
- **pirates_support_prime** - Siren (Tier 6 support, walk). The ultimate form of the Shanty Drummer: a red-haired siren with a teal fish tail, gliding on a small wave. Attack: sings a ribbon of glowing notes.
- **pirates_siege_prime** - Ghostly Man-o'-War (Tier 6 siege, roll). The ultimate form of the Galleon on Wheels: a huge ghostly warship with torn glowing-green sails and barnacles, on spiked wheels. Attack: a row of cannons fires green fire.
- **pirates_paid** - Kraken in a Barrel (Paid troop, roll, green). A big wooden barrel on wheels full of water with a purple kraken inside, tentacles hanging out. Attack: a tentacle slams down in front.

## Ghosts: Spooky-cute paper cutout

```
A spooky-cute shadow puppet cut from thick matte paper with scissors. Each part is one flat piece with slightly crooked cut edges, joined with little visible brass pins at the shoulders and hips. Big empty cut-out eyes and long, wonky, tapering shapes. Charcoal black, bone white and dusty gray, plus one flat accent, either sickly green or dull violet. Pale figures get a thick black paper edge so that they stand out. Everything is solid, never see-through. More charming than scary.
```

- **ghosts_tank_1** - Rusty Armor (Tier 1 tank, walk). An empty suit of rusty brown armor walking by itself, green eyes glowing in the helmet. Attack: a slow sword chop.
- **ghosts_dps_1** - Sheet Ghost (Tier 1 DPS, fly). A classic ghost under a white bedsheet with two eye holes. Walk: floating just above the ground. Attack: lunges with the sheet arms up.
- **ghosts_support_1** - Wisp (Tier 1 support, fly). A small pale-blue spirit flame with sad eyes. It floats. Attack: reaches out and drains a wisp of light.
- **ghosts_siege_1** - Haunted Pumpkin (Tier 1 siege, walk). A big carved pumpkin with a glowing face rolling on vine legs. Attack: opens its mouth and spits a fireball.
- **ghosts_hero_melee** - The Bone King (Hero melee, walk, green). A skeleton king in a purple cape and golden crown with a glowing violet sword. Attack: a heavy sword cut. Bigger and bolder than the other creatures, with one unmistakable feature.
- **ghosts_hero_ranged** - Madame Seance (Hero ranged, walk). A fortune teller in a dark hood with a glowing crystal ball. Attack: the ball shoots pale lightning. Bigger and bolder than the other creatures, with one unmistakable feature.
- **ghosts_tank_2** - Haunted Armor (Tier 2 tank, walk). An upgraded version of the Rusty Armor: an empty suit of steel armor with a pale green glow inside. Attack: a heavy sword chop.
- **ghosts_dps_2** - Poltergeist (Tier 2 DPS, walk). An upgraded version of the Sheet Ghost: a mischievous pale-green ghost with a wide grin juggling a broken plate and a candlestick. Attack: claws forward.
- **ghosts_support_2** - Banshee (Tier 2 support, walk). An upgraded version of the Wisp: a ghostly woman with long floating white hair and a wide open mouth. Attack: screams a visible round sound wave forward.
- **ghosts_siege_2** - Haunted Carriage (Tier 2 siege, roll). An upgraded version of the Haunted Pumpkin: a black horseless carriage with lanterns and a ghostly driver. Attack: a skull flies out of its door in green fire.
- **ghosts_tank_3** - Headless Knight (Tier 3 tank, walk, green). An upgraded version of the Haunted Armor: a dark armored knight with violet fire where the head should be, carrying the helmet under one arm. Attack: a wide sword slash.
- **ghosts_dps_3** - Phantom (Tier 3 DPS, walk). The upgraded version of the Poltergeist: a dark blue phantom with a torn cape, half mask and long claws. Attack: a fast double claw slash.
- **ghosts_support_3** - Reaper (Tier 3 support, walk, green). The upgraded version of the Banshee: a skeletal reaper in a black hooded robe with a scythe and glowing violet eyes. Attack: a wide scythe swing.
- **ghosts_siege_3** - Haunted House (Tier 3 siege, walk). The upgraded version of the Haunted Carriage: a crooked haunted house walking on wooden legs, windows as eyes and the door as a mouth. Attack: the door slams open and throws out furniture.
- **ghosts_tank_prime** - Headless King (Tier 6 tank, walk). The ultimate form of the Headless Knight: a giant black-armored king with crimson fire above the collar, a torn cape and a crowned helmet under one arm. Attack: a burning sword sweep.
- **ghosts_dps_prime** - Nightmare (Tier 6 DPS, walk). The ultimate form of the Phantom: a tall nightmare spirit of black smoke with many white eyes and long scythe-like claws. Attack: a sweeping claw storm.
- **ghosts_support_prime** - Grim Reaper (Tier 6 support, walk). The ultimate form of the Reaper: a giant reaper with a crown of bones, a tattered cape of souls and a glowing scythe. Attack: a huge glowing scythe arc.
- **ghosts_siege_prime** - Haunted Castle (Tier 6 siege, walk). The ultimate form of the Haunted House: a walking haunted castle with towers, bats and glowing windows. Attack: the gate opens and blasts a stream of green ghost fire.
- **ghosts_paid** - Ghost Train (Paid troop, roll). A ghostly pale-green steam locomotive with a skull on the front and chains. Attack: charges forward with a burst of ghost steam.

## Dinosaurs: Old museum painting

```
A serious mural from an old natural history museum, painted in dusty oils by a scientist. Heavy, believable animals with thick wrinkled hide, sagging skin and real weight on the feet, painted with complete seriousness even when the idea is ridiculous. Matte, slightly faded paint with broad visible strokes, daylight from above, simple dark undersides. Mossy green, mud brown, clay and dull ochre, plus one bold natural marking such as stripes or a colored crest.
```

- **dinos_tank_1** - Protoceratops (Tier 1 tank, walk). A small green protoceratops with a little frill and beak. Attack: a headbutt.
- **dinos_dps_1** - Raptor (Tier 1 DPS, walk). A small green raptor with orange stripes. Walk: a quick two-legged run. Attack: a leap with claws out.
- **dinos_support_1** - Little Honker (Tier 1 support, walk). A small light-green dinosaur with a stubby red crest. Attack: a honk with sound rings.
- **dinos_siege_1** - Baby Bronto (Tier 1 siege, walk). A cute young long-necked blue-gray dinosaur with a small saddle. Attack: picks up a rock with its mouth and flings it forward.
- **dinos_hero_melee** - Grog the Caveman (Hero melee, walk). A burly caveman with wild hair, a spotted orange fur and a stone-studded club. Attack: an overhead club smash. Bigger and bolder than the other creatures, with one unmistakable feature.
- **dinos_hero_ranged** - Professor Fossil (Hero ranged, walk). An excited professor in a safari hat and round glasses juggling big bones. Attack: throws a spinning bone. Bigger and bolder than the other creatures, with one unmistakable feature.
- **dinos_tank_2** - Triceratops (Tier 2 tank, walk). A stout green triceratops with a big frill and three horns. Walk: heavy steps. Attack: a horn charge.
- **dinos_dps_2** - Allosaurus (Tier 2 DPS, walk). An upgraded version of the Raptor: a red-brown allosaurus with a big jaw. Walk: two-legged stalking. Attack: a wide bite.
- **dinos_support_2** - Parasaur (Tier 2 support, walk). An upgraded version of the Little Honker: an orange parasaur with a long curved crest. Attack: a deep honk with sound rings.
- **dinos_siege_2** - Brontosaurus (Tier 2 siege, walk). An upgraded version of the Baby Bronto: a big long-necked brontosaurus with a wooden platform on its back. Attack: whips its neck and flings a boulder.
- **dinos_tank_3** - Ankylosaurus (Tier 3 tank, walk). The upgraded partner of the Triceratops: a wide brown ankylosaurus with a spiked shell and a club tail. Attack: turns and swings the club tail forward.
- **dinos_dps_3** - T. Rex (Tier 3 DPS, walk). The upgraded version of the Allosaurus: a huge brown tyrannosaurus with tiny arms and a massive head. Attack: a roar and a huge bite.
- **dinos_support_3** - Herd Caller (Tier 3 support, walk). An upgraded version of the Parasaur: a teal parasaur with back plates and a tall golden crest. Attack: a rallying call with strong sound rings.
- **dinos_siege_3** - Brachiosaurus (Tier 3 siege, walk). The upgraded version of the Brontosaurus: a towering brachiosaurus with a crewed catapult on its back. Attack: the catapult fires.
- **dinos_tank_prime** - Armored Ankylosaur (Tier 6 tank, walk). The ultimate form of the Ankylosaurus: a giant ankylosaur in riveted iron plates with a spiked steel tail ball. Attack: a crushing tail swing.
- **dinos_dps_prime** - Tyrant King (Tier 6 DPS, walk). The ultimate form of the T. Rex: a scarred black-and-red tyrant with a bone crown and glowing eyes. Attack: a bite that shakes the ground.
- **dinos_support_prime** - Elder Crest (Tier 6 support, walk, green). The ultimate form of the Herd Caller: a violet elder dinosaur with a huge golden crest and tribal paint. Attack: a thundering call.
- **dinos_siege_prime** - Titanosaur (Tier 6 siege, walk). The ultimate form of the Brachiosaurus: a mountain-sized titanosaur with a stone fortress on its back. Attack: it rears up and hurls a giant boulder.
- **dinos_paid** - Pterodactyl Bomber (Paid troop, fly, green). A purple-gray pterodactyl with wide wings carrying a big egg in its claws. Attack: it swoops and throws the egg forward.

## Snowfolk: Felt and wool puppet

```
A photo of a small handmade puppet of felt and wool from an old stop-motion holiday film. Needle-felted wool with visible fuzz, thick blanket stitches along the seams, bead or button eyes, bits of twig and cardboard for props. Slightly lumpy and lopsided. Dull, even daylight with no shine. Cream white, pale ice blue, slate gray and one warm color such as brick orange. Pale figures have dark navy stitching around their edges so that they stand out. Keep the outer edge neat, with no loose hairs.
```

- **snow_tank_1** - Penguin Guard (Tier 1 tank, walk). A round penguin with an ice-blue helmet and a small ice shield. Walk: a waddle. Attack: a belly bump with the shield.
- **snow_dps_1** - Snowball Kid (Tier 1 DPS, walk). A kid in a red hat, blue coat and mittens. Attack: winds up and throws a snowball.
- **snow_support_1** - Snow Sprite (Tier 1 support, walk). A tiny fairy of white snow with small wings. Attack: blows a puff of snowflakes.
- **snow_siege_1** - Snow Roller (Tier 1 siege, roll). Two kids pushing a giant snowball bigger than themselves. Attack: they shove it and a chunk of snow flies forward.
- **snow_hero_melee** - Jack Frostbite (Hero melee, walk). A wild prince of winter with icicle hair, a white cape and a sword of ice. Attack: a sweeping ice slash. Bigger and bolder than the other creatures, with one unmistakable feature.
- **snow_hero_ranged** - The Snow Queen (Hero ranged, walk). A tall queen in blue robes with long white hair, an ice crown and a snowflake staff. Attack: the staff bursts with frost. Bigger and bolder than the other creatures, with one unmistakable feature.
- **snow_tank_2** - Snowman (Tier 2 tank, walk). An upgraded version of the Penguin Guard: a three-ball snowman with a carrot nose, scarf and stick arms. Walk: hopping and sliding. Attack: a swinging stick punch.
- **snow_dps_2** - Ice Slinger (Tier 2 DPS, walk). An upgraded version of the Snowball Kid: a hooded hunter in ice-blue furs with a sling. Attack: whirls the sling and throws a sharp icicle.
- **snow_support_2** - Frost Fairy (Tier 2 support, walk). An upgraded version of the Snow Sprite: a fairy in an ice-blue dress with frosted wings and a snowflake wand. Attack: waves the wand and shoots an icicle.
- **snow_siege_2** - Snow Plow (Tier 2 siege, roll). An upgraded version of the Snow Roller: an orange snow plow truck with a wide blade and warning lights. Attack: the blade flips up and throws a heap of snow.
- **snow_tank_3** - Yeti (Tier 3 tank, walk). The upgraded version of the Snowman: a big white shaggy yeti with a blue face and short horns. Walk: heavy knuckle steps. Attack: a two-fist smash.
- **snow_dps_3** - Blizzard Mage (Tier 3 DPS, walk). The upgraded version of the Ice Slinger: a mage in long white-and-blue robes with a snowflake staff. Attack: sweeps the staff and blasts a cloud of snow forward.
- **snow_support_3** - Blizzard Fairy (Tier 3 support, walk). An upgraded version of the Frost Fairy: a taller fairy with large crystal wings in a swirl of snow. Attack: a freezing gust.
- **snow_siege_3** - Ice Breaker (Tier 3 siege, roll). The upgraded version of the Snow Plow: a ship-shaped ice breaker on tracks with a sharp steel bow. Attack: it rears up and slams down, throwing ice blocks.
- **snow_tank_prime** - Abominable Yeti (Tier 6 tank, walk). The ultimate form of the Yeti: a gigantic yeti with ice crystals growing from its back and long blue horns. Attack: a ground smash that sends up ice spikes.
- **snow_dps_prime** - Avalanche Mage (Tier 6 DPS, walk). The ultimate form of the Blizzard Mage: an ancient mage with a beard of icicles, a crown of ice and a storm swirling around. Attack: raises the staff and hurls a rolling avalanche.
- **snow_support_prime** - Aurora Queen (Tier 6 support, walk, blue). The ultimate form of the Blizzard Fairy: a queenly fairy with wings like northern lights in green and violet, and an ice crown. Attack: a ribbon of aurora light.
- **snow_siege_prime** - Glacier Crusher (Tier 6 siege, roll). The ultimate form of the Ice Breaker: a moving glacier with a cannon of blue ice and glowing cracks, on huge tracks. Attack: it fires a massive ice boulder.
- **snow_paid** - Zamboni (Paid troop, roll). A chunky ice-resurfacing machine with a small driver in a scarf. Attack: it sprays a jet of freezing water forward.

## Archers: Medieval manuscript doodle

```
A doodle in the margin of a medieval manuscript, drawn by a bored monk. Thin, wobbly brown ink lines, flat patches of mineral paint and no shading. Everything is a little wrong: long blank faces, tiny feet, stiff bent arms, hands too big, everyone completely calm while fighting. Moss green, brick red, ochre, dull blue and parchment cream. A thicker dark brown line runs around the outside of the figure.
```

- **archers_tank_1** - Pavise Page (Tier 1 tank, walk). A boy in an oversized helmet hiding behind a wooden shield as tall as he is. Attack: peeks out and jabs with a short sword.
- **archers_dps_1** - Squire Bowman (Tier 1 DPS, walk). A young archer in a simple green hood with a small shortbow. Attack: draw, aim, release the arrow.
- **archers_support_1** - Novice Friar (Tier 1 support, walk). A young friar in a plain brown robe holding a little red healing book. Attack: throws a spark of green light.
- **archers_siege_1** - Fire Archer Cart (Tier 1 siege, roll). A small two-wheeled wooden cart carrying a brazier and a rack of burning arrows. Attack: the rack tilts up and shoots a volley of fire arrows.
- **archers_hero_melee** - Big John (Hero melee, walk). A huge bearded woodsman in green with a wooden quarterstaff. Attack: a wide staff swing that knocks people over. Bigger and bolder than the other creatures, with one unmistakable feature.
- **archers_hero_ranged** - Robin Hoodie (Hero ranged, walk). A legendary archer in a deep green hood and cape with a golden longbow. Attack: looses a glowing arrow. Bigger and bolder than the other creatures, with one unmistakable feature.
- **archers_tank_2** - Shieldbearer (Tier 2 tank, walk). An upgraded version of the Pavise Page: a soldier in mail with a green kite shield. Attack: a shield bash.
- **archers_dps_2** - Longbowman (Tier 2 DPS, walk). An upgraded version of the Squire Bowman: a green hood with a red feather, leather bracers and a longbow taller than the archer. Attack: a long draw, then the arrow leaves.
- **archers_support_2** - Friar (Tier 2 support, walk). An upgraded version of the Novice Friar: a round friar in a brown robe with a wooden staff topped by a green star. Attack: points the staff and shoots a leaf of light.
- **archers_siege_2** - Ballista (Tier 2 siege, roll). An upgraded version of the Fire Archer Cart: a wheeled wooden ballista with rope springs. Attack: the arms snap forward and a big bolt flies.
- **archers_tank_3** - Tower Guard (Tier 3 tank, walk). An upgraded version of the Shieldbearer: a knight in steel plate with a tower shield and a short spear. Attack: plants the shield and thrusts.
- **archers_dps_3** - Master Longbow (Tier 3 DPS, walk). The upgraded version of the Longbowman: a dark green cape, silver shoulder guards and an ornate silver-tipped longbow. Attack: a full draw, then a fast bright arrow.
- **archers_support_3** - High Friar (Tier 3 support, walk). An upgraded version of the Friar: an older friar in a robe with gold trim and a glowing staff. Attack: the staff flares.
- **archers_siege_3** - Great Ballista (Tier 3 siege, roll). The upgraded version of the Ballista: a larger ballista with iron arms, a shield plate and four wheels. Attack: the arms snap forward and a huge iron bolt flies.
- **archers_tank_prime** - Living Rampart (Tier 6 tank, walk). The ultimate form of the Tower Guard: a giant knight whose golden shield looks like a castle wall with battlements. Attack: slams the wall-shield forward.
- **archers_dps_prime** - Windpiercer (Tier 6 DPS, walk). The ultimate form of the Master Longbow: a legendary archer in emerald and silver with a glowing pale-blue wind bow and a cape blown back by the wind. Attack: looses an arrow wrapped in a spiral of wind.
- **archers_support_prime** - Forest Abbot (Tier 6 support, walk). The ultimate form of the High Friar: a mighty abbot in forest green and gold with antlers of living wood and a radiant staff. Attack: a burst of green light.
- **archers_siege_prime** - Dragonbolt Ballista (Tier 6 siege, roll). The ultimate form of the Great Ballista: a giant ballista carved like a dragon with a dragon head at the front. Attack: it fires a flaming bolt out of the dragon mouth.
- **archers_paid** - Volley Wagon (Paid troop, roll). A covered wagon with rows of arrows sticking out of tubes on its roof. Attack: the whole roof fires a cloud of arrows upward.

## Orchestra: Elegant vintage poster

```
A 1920s Art Deco concert poster. The body is reduced to a few large geometric shapes, long sweeping curves and sharp angles, with flat color and one hard-edged shadow. Black, cream, brass yellow and one deep wine red. Tiny haughty head, huge chest and shoulders, and a wildly oversized instrument. Faint, uneven poster-ink texture. Elegant and pompous.
```

- **orchestra_tank_1** - Snare Cadet (Tier 1 tank, walk). A young marching cadet in a blue uniform and tall cap with a snare drum worn as a shield. Attack: hits with both drumsticks.
- **orchestra_dps_1** - Bugler (Tier 1 DPS, walk). A boy in a red uniform with a small brass bugle. Attack: blows a sharp sound wave.
- **orchestra_support_1** - Triangle Kid (Tier 1 support, walk). A small kid in a bow tie holding a big metal triangle. Attack: strikes the triangle and sends out a ringing sound wave.
- **orchestra_siege_1** - Rolling Timpani (Tier 1 siege, roll). A big copper kettle drum on wheels pushed by a musician. Attack: the drum is struck and launches a ball forward.
- **orchestra_hero_melee** - Mosh Pit Maestro (Hero melee, walk). A conductor turned rocker with spiky white hair, ripped tailcoat and an electric guitar held like an axe. Attack: swings the guitar. Bigger and bolder than the other creatures, with one unmistakable feature.
- **orchestra_hero_ranged** - Beethunder (Hero ranged, walk). A stormy composer with wild gray hair and a dark blue coat, his baton throwing lightning. Attack: points the baton and a bolt strikes. Bigger and bolder than the other creatures, with one unmistakable feature.
- **orchestra_tank_2** - Drummer (Tier 2 tank, walk). An upgraded version of the Snare Cadet: a sturdy marching drummer in a red uniform with a big bass drum on the chest. Attack: a double drumstick strike.
- **orchestra_dps_2** - Trumpeter (Tier 2 DPS, walk). An upgraded version of the Bugler: a musician in dark red with a golden trumpet. Attack: blasts a sound wave.
- **orchestra_support_2** - Violinist (Tier 2 support, walk). An upgraded version of the Triangle Kid: a sharp violinist in a black coat. Attack: a bow stroke that sends a cutting sound wave forward.
- **orchestra_siege_2** - Cannon Overture (Tier 2 siege, roll). An upgraded version of the Rolling Timpani: an ornate golden cannon shaped like a trumpet on wheels. Attack: it fires with a flash.
- **orchestra_tank_3** - Tuba Titan (Tier 3 tank, walk). The upgraded version of the Drummer: a huge musician wrapped in a giant golden tuba like armor. Attack: a stomp and a blast from the tuba.
- **orchestra_dps_3** - Trombone Ace (Tier 3 DPS, walk, green). An upgraded version of the Trumpeter: a musician in a violet uniform with a long trombone. Attack: the slide shoots out with a sound wave.
- **orchestra_support_3** - Conductor (Tier 3 support, walk). The upgraded version of the Violinist: a dramatic conductor in tails with a baton. Attack: a sharp downbeat that sends a golden wave forward.
- **orchestra_siege_3** - Grand Piano Drop (Tier 3 siege, roll). The upgraded version of the Cannon Overture: a wheeled wooden crane carrying a black grand piano. Attack: the crane swings and hurls the piano forward.
- **orchestra_tank_prime** - Brass Colossus (Tier 6 tank, walk). The ultimate form of the Tuba Titan: a colossus built entirely of brass instruments with trombone arms. Attack: a two-arm brass smash.
- **orchestra_dps_prime** - Fanfare Virtuoso (Tier 6 DPS, walk). The ultimate form of the Trombone Ace: a star performer in black and gold playing three trumpets at once. Attack: a huge fanfare blast.
- **orchestra_support_prime** - Maestro (Tier 6 support, walk). The ultimate form of the Conductor: a legendary maestro with flowing white hair, a red-lined cape and a glowing baton. Attack: a grand gesture releasing a storm of golden waves.
- **orchestra_siege_prime** - Pipe Organ Titan (Tier 6 siege, walk). The ultimate form of the Grand Piano Drop: a gigantic walking pipe organ with golden pipes and a face of keys. Attack: all pipes blast fire and sound forward.
- **orchestra_paid** - One-Man Band (Paid troop, walk). A cheerful performer with a drum on the back, cymbals on the knees, a harmonica and an accordion. Attack: plays everything at once in a chaotic burst.

## Balloons: Shiny party balloons

```
A figure twisted together from real party balloons by a cheap birthday entertainer: fat sausage segments, pinched twists, stray knots and faces drawn on with a black marker. Every balloon is one flat, bold color with exactly one small hard-edged white highlight and one darker flat patch on the underside. That single highlight is the only shine allowed. Tomato red, sunny yellow, turquoise and orange, slightly mismatched. A bit squashed and lopsided, some balloons half deflated. People and props look like they are made of balloons and party supplies too.
```

- **balloons_tank_1** - Water Balloon (Tier 1 tank, walk). A wobbly blue water balloon with a face and tiny feet. Walk: jiggling hops. Attack: a squishy body bump with water drops.
- **balloons_dps_1** - Sparkler (Tier 1 DPS, walk, green). A walking red sparkler stick with a face and a fizzing burning tip. Attack: leans forward and sprays sparks.
- **balloons_support_1** - Party Clown (Tier 1 support, walk, green). A clown with orange hair and one pink balloon. Attack: squeaks the balloon at the enemy.
- **balloons_siege_1** - Hot Air Balloon (Tier 1 siege, fly). A small striped hot air balloon with a basket and one crew member. Attack: the crew throws a sandbag forward.
- **balloons_hero_melee** - Strongman Pop (Hero melee, walk). A bald circus strongman with a curly mustache and a big carnival hammer. Attack: a hammer slam. Bigger and bolder than the other creatures, with one unmistakable feature.
- **balloons_hero_ranged** - Madame Confetti (Hero ranged, walk, green). A glamorous performer with pink hair, a violet dress and a golden confetti cannon. Attack: fires a burst of confetti. Bigger and bolder than the other creatures, with one unmistakable feature.
- **balloons_tank_2** - Balloon Dog (Tier 2 tank, walk, green). A pink dog twisted out of long balloons. Walk: squeaky trot. Attack: a headbutt.
- **balloons_dps_2** - Party Popper (Tier 2 DPS, walk, green). A walking purple party popper tube with a face and a pull string. Attack: pulls its own string and blasts confetti forward.
- **balloons_support_2** - Balloon Artist (Tier 2 support, walk). An upgraded version of the Party Clown: an artist with a bunch of balloons who twists them into shapes. Attack: throws a balloon star.
- **balloons_siege_2** - Bomber Balloon (Tier 2 siege, fly). An upgraded version of the Hot Air Balloon: a darker patched balloon with an armored basket and a rack of round bombs. Attack: a bomb is thrown forward.
- **balloons_tank_3** - Balloon Giraffe (Tier 3 tank, walk). The upgraded version of the Balloon Dog: a tall yellow giraffe twisted out of long balloons. Walk: tall swaying steps. Attack: swings its long neck like a whip.
- **balloons_dps_3** - Firework (Tier 3 DPS, walk). The upgraded version of the Party Popper: a red firework rocket with a face, fuse and little legs. Attack: fires a burst of sparks that explodes forward.
- **balloons_support_3** - Ringmaster (Tier 3 support, walk). An upgraded version of the Balloon Artist: a ringmaster in a red coat and top hat with three balloons. Attack: cracks a whip of streamers.
- **balloons_siege_3** - Blimp (Tier 3 siege, fly). The upgraded version of the Bomber Balloon: a silver blimp with fins, a gondola and a small cannon. Attack: the cannon fires.
- **balloons_tank_prime** - Parade Balloon (Tier 6 tank, walk). The ultimate form of the Balloon Giraffe: a huge parade balloon shaped like a cheerful dragon, held by loose ropes, feet touching the ground. Attack: a giant bouncing body slam.
- **balloons_dps_prime** - Grand Finale (Tier 6 DPS, walk). The ultimate form of the Firework: a walking bundle of giant rockets with a golden top hat. Attack: launches a huge colorful firework burst forward.
- **balloons_support_prime** - Grand Ringmaster (Tier 6 support, walk, green). The ultimate form of the Ringmaster: a grand ringmaster in purple and gold with a giant top hat and a cloud of balloons. Attack: a blast of streamers and stars.
- **balloons_siege_prime** - Zeppelin (Tier 6 siege, fly). The ultimate form of the Blimp: a massive golden-trimmed zeppelin with several gondolas and a big front cannon. Attack: the main cannon fires with a smoke cloud.
- **balloons_paid** - Pinata Truck (Paid troop, roll). A colorful truck carrying a giant donkey-shaped pinata on its bed. Attack: the pinata bursts and shoots candy forward.

## Sci-fi: Worn 1970s paperback

```
The cover of a battered 1970s science fiction paperback, painted in gouache. Chunky, rusty, hard-working machines and suits with fat rounded parts, dents, chipped paint and grease. Matte, chalky paint in broad flat patches with a few dry brush marks, and hard-edged shadows on one side. Mustard, burnt orange, dirty cream, faded teal and rust brown, like an old print left in the sun. No neon, no holograms, no thin glowing strips, no sleek panels.
```

- **scout** - Cadet (Tier 1 tank, walk). A young space cadet in a cream-and-teal jumpsuit with a small helmet and a short energy blade like a hot orange branding iron. Attack: a quick forward slash.
- **trainee** - Plasma Trainee (Tier 1 DPS, walk). A young recruit in a teal jumpsuit and closed helmet with a small orange plasma hammer. Attack: a hammer swing.
- **army_support_1** - Patch Drone (Tier 1 support, fly). A small white hovering drone with two rotors, a dark visor with green eyes and an orange heart painted on it. Attack: it shoots a green spark.
- **jeep** - Hover Buggy (Tier 1 siege, fly). A small flying hover buggy with teal thrusters underneath and a mini cannon on top. Attack: the cannon recoils and fires a plasma shell with a muzzle flash.
- **hall_monitor** - Hall Monitor (Hero melee, walk). A stern armored warden with a golden-yellow sash, a whistle, a big stop-sign shield and a ruler-shaped sword. Attack: blow the whistle and swing the ruler.
- **static_kid** - Static Kid (Hero ranged, walk). A kid with wild crackling light-blue static hair and electric gloves. Attack: rub the gloves, then shoot a bolt of electricity.
- **guard** - Shield Trooper (Tier 2 tank, walk). An upgraded version of the Cadet: bulky cream-and-teal armor, a big energy riot shield and an energy blade like a hot orange branding iron. Attack: shield forward, then a slash past it.
- **breacher** - Plasma Breacher (Tier 2 DPS, walk). An upgraded version of the Plasma Trainee: a stocky trooper in thick teal armor with a heavy plasma hammer that glows at the head. Attack: a big downward hammer smash.
- **army_support_2** - Repair Drone (Tier 2 support, fly). An upgraded version of the Patch Drone: a bigger drone with a welding arm. Attack: the arm fires a welding spark.
- **half_track** - Sky Crawler (Tier 2 siege, fly). An upgraded version of the Hover Buggy: a larger armored hover gunship with four thrusters and twin cannons. Attack: both cannons fire one after another.
- **captain** - Star Commander (Tier 3 tank, walk). The upgraded version of the Shield Trooper: tall ornate power armor with shoulder pads and a short cape, a large two-handed energy sword. Attack: an overhead cleave.
- **demolisher** - Demolition Mech (Tier 3 DPS, walk). The upgraded version of the Plasma Breacher: a small two-legged walking mech with a cockpit and two huge piston fists. Walk: stomping steps. Attack: one fist pumps back and punches forward.
- **army_support_3** - Shield Drone (Tier 3 support, fly). An upgraded version of the Repair Drone: a blue drone inside a faint light-blue shield bubble. Attack: a blue energy shot.
- **heavy_tank** - Sky Fortress (Tier 3 siege, fly). The upgraded version of the Sky Crawler: a heavy flying armored fortress with a big artillery turret and engines. Attack: the turret recoils and fires a huge plasma shell.
- **captain_prime** - Star Admiral (Tier 6 tank, walk). The ultimate form of the Star Commander: a towering fleet admiral in cream-and-teal power armor with a crest, a long flowing cape and a huge plasma greatsword. Attack: a wide sweeping cleave.
- **demolisher_prime** - Titan Mech (Tier 6 DPS, walk). The ultimate form of the Demolition Mech: a huge armored battle mech with teal vents and two enormous hydraulic fists. Walk: heavy stomps. Attack: a ground-shaking double-fist slam.
- **army_support_prime** - Guardian Drone (Tier 6 support, fly). The ultimate form of the Shield Drone: a large white and gold drone with a small crown and a golden shield bubble. Attack: a golden energy blast.
- **heavy_tank_prime** - Star Dreadnought (Tier 6 siege, fly). The ultimate form of the Sky Fortress: a massive flying battleship with layered armor, many engines and a giant main cannon. Attack: the main cannon charges and fires a huge plasma blast.
- **mortar_wagon** - Plasma Mortar (Paid troop, roll). A sturdy wheeled cart carrying a fat plasma mortar tube, cream-and-teal plating. Attack: the mortar tilts up, fires a shell high into the air, and recoils.

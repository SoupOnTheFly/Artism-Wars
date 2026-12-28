# ChatGPT prompts: title screen, menus and the ten unlockable families

> Every family is four paintings (tank, support, DPS and siege), one line of
> four creatures each, plus a paid troop and two heroes.

These replace the placeholder drawings (`tools/placeholder_art.py`). The
sheet layout, the **style block** and the "How to use this" steps are in
[PROMPTS.md](PROMPTS.md): paste that style block first in every unit chat,
and use one chat per family. The rows, the magenta background and the
cleaning with `tools/slice_sheet.gd` are the same.

## Putting a picture in the game

Save the cleaned picture as a PNG next to the placeholder (for example
`art/units/soup_dps_1.png`), then in `data/presentation/families/<family>.json`
change that entry's `"sprite"` from `.svg` to `.png` and, for a unit sheet,
add `"sheet": [3, 2]`. Menu pictures are listed under `menu_art` in
`data/presentation/default.json`. Or upload the PNGs and Claude does it.

## Title screen and menus

Use a separate chat for these and do **not** paste the style block: they
are single pictures, not sheets.

- **art/menu/title.png** - title background (`menu_art.title_background`). Keep the bottom third and the top center calm: the buttons and the logo go there. `Wide 16:9 key art for a strategy game about painters whose paintings come alive, hand-painted cartoon style with bold dark outlines, warm saturated colors and simple cel shading. A cozy art studio at dusk. In the middle hangs one huge ornate gold picture frame, and inside it a battlefield at sunset. Two small armies burst out of the painting from left and right toward each other: on the left a hooded green archer, a white yeti, a tan puppy and a flying bowl of soup with feathered wings; on the right a brown T. Rex, a black-robed reaper with a scythe, a pirate captain and a big bumblebee. Paint splashes in pink, blue and gold on the wooden floor. Leave the lower third of the picture (the wooden floor) mostly empty for menu buttons, and leave clear space at the top center for a logo. No text, no letters, no logo, no borders.`
- **art/menu/logo.png** - logo (`menu_art.logo`, empty now; the game writes the name in plain letters on a brush stroke until this exists). About 1600 x 420, transparent or flat magenta. `A video game logo that reads exactly "Artism Wars", in one line. Chunky hand-painted letters like thick brush strokes with dark outlines, cream-white with a touch of gold, on top of one bold red paint stroke with a few drips and splatters. The letter i is a paintbrush standing upright. Flat solid magenta (#FF00FF) background, nothing else, no extra words.` Check the spelling before saving it.
- **art/menu/paint.png** - the Paint currency (`menu_art.paint`), shown as small as 25 pixels. `One game icon: an open round paint tin full of glossy pink paint, with one thick drip running over the front. Very simple bold shape, thick dark outline, bright highlights, readable at 25 pixels. Flat bright green (#00FF00) background, centered, no text, square image.`
- **art/menu/logo_stroke.png** - only if you skip the logo (`menu_art.logo_stroke`). `One single wide horizontal brush stroke of glossy red paint with a few drips and small splatters, thick dark outline, about four times wider than tall. Flat solid magenta (#FF00FF) background, no text.`

### More menu art worth making later (not in the game yet)

- **Shop backdrop.** `Wide 16:9 picture in the same style: the inside of a small art gallery shop at night, rows of empty gold frames on a dark plum wall, shelves of paint tins, a warm lamp. Dark and calm so that text and cards stay readable on top. No people, no text.`
- **Family unlock.** `Square picture in the same style: a gold picture frame bursting open with a bright swirl of paint in every color, on a flat solid magenta (#FF00FF) background. No text.`
- **Victory and defeat.** `Wide 16:9 picture in the same style: a triumphant painter in a red beret raising a brush in front of a glowing masterpiece, confetti of paint drops.` and `The same painter sitting tired but smiling on a paint tin in front of a slashed canvas, soft blue light.` Both with `Leave the center calm for text. No text.`

## Before each family

After the style block, paste the family's **chat note**, then the units one
at a time in the order below. Names without a "tier" are the paid
reinforcement. Tier 6 is the grand milestone creature; tiers 4, 5 and 7 to
10 reuse the art of the step before them. For the paintings, upload the finished `easel.png` picture and start with
`Not a sheet this time: one single picture of this easel holding a
finished, framed painting.`

## Archers

Chat note: `Green and brown woodland archers, all human.`

### Castle Gate Landscape (tank)

- **archers_tank_1.png** - Pavise Page (tier 1). `Sheet for the Pavise Page: a boy in an oversized helmet hiding behind a wooden shield as tall as he is. Attack: peeks out and jabs with a short sword.`
- **archers_tank_2.png** - Shieldbearer (tier 2). `Sheet for the Shieldbearer: an upgraded version of the Pavise Page: a soldier in mail with a green kite shield. Attack: a shield bash.`
- **archers_tank_3.png** - Tower Guard (tier 3). `Sheet for the Tower Guard: an upgraded version of the Shieldbearer: a knight in steel plate with a tower shield and a short spear. Attack: plants the shield and thrusts.`
- **archers_tank_prime.png** - Living Rampart (tier 6). `Sheet for the Living Rampart: the ultimate form of the Tower Guard: a giant knight whose golden shield looks like a castle wall with battlements. Attack: slams the wall-shield forward.`

### Woodland Chapel Painting (support)

- **archers_support_1.png** - Novice Friar (tier 1). `Sheet for the Novice Friar: a young friar in a plain brown robe holding a little red healing book. Attack: throws a spark of green light.`
- **archers_support_2.png** - Friar (tier 2). `Sheet for the Friar: an upgraded version of the Novice Friar: a round friar in a brown robe with a wooden staff topped by a green star. Attack: points the staff and shoots a leaf of light.`
- **archers_support_3.png** - High Friar (tier 3). `Sheet for the High Friar: an upgraded version of the Friar: an older friar in a robe with gold trim and a glowing staff. Attack: the staff flares.`
- **archers_support_prime.png** - Forest Abbot (tier 6). `Sheet for the Forest Abbot: the ultimate form of the High Friar: a mighty abbot in forest green and gold with antlers of living wood and a radiant staff. Attack: a burst of green light.`

### Archery Range Painting (DPS)

- **archers_dps_1.png** - Squire Bowman (tier 1). `Sheet for the Squire Bowman: a young archer in a simple green hood with a small shortbow. Attack: draw, aim, release the arrow.`
- **archers_dps_2.png** - Longbowman (tier 2). `Sheet for the Longbowman: an upgraded version of the Squire Bowman: a green hood with a red feather, leather bracers and a longbow taller than the archer. Attack: a long draw, then the arrow leaves.`
- **archers_dps_3.png** - Master Longbow (tier 3). `Sheet for the Master Longbow: the upgraded version of the Longbowman: a dark green cape, silver shoulder guards and an ornate silver-tipped longbow. Attack: a full draw, then a fast bright arrow.`
- **archers_dps_prime.png** - Windpiercer (tier 6). `Sheet for the Windpiercer: the ultimate form of the Master Longbow: a legendary archer in emerald and silver with a glowing pale-blue wind bow and a cape blown back by the wind. Attack: looses an arrow wrapped in a spiral of wind.`

### Ballista Workshop Fresco (siege)

- **archers_siege_1.png** - Fire Archer Cart (tier 1). `Sheet for the Fire Archer Cart: a small two-wheeled wooden cart carrying a brazier and a rack of burning arrows. Top row: rolling forward. Bottom row: the rack tilts up and shoots a volley of fire arrows.`
- **archers_siege_2.png** - Ballista (tier 2). `Sheet for the Ballista: an upgraded version of the Fire Archer Cart: a wheeled wooden ballista with rope springs. Top row: rolling forward. Bottom row: the arms snap forward and a big bolt flies.`
- **archers_siege_3.png** - Great Ballista (tier 3). `Sheet for the Great Ballista: the upgraded version of the Ballista: a larger ballista with iron arms, a shield plate and four wheels. Top row: rolling forward. Bottom row: the arms snap forward and a huge iron bolt flies.`
- **archers_siege_prime.png** - Dragonbolt Ballista (tier 6). `Sheet for the Dragonbolt Ballista: the ultimate form of the Great Ballista: a giant ballista carved like a dragon with a dragon head at the front. Top row: rolling forward. Bottom row: it fires a flaming bolt out of the dragon mouth.`

### Paid reinforcement, heroes and paintings

- **archers_paid.png** - Volley Wagon. `Sheet for the Volley Wagon: a covered wagon with rows of arrows sticking out of tubes on its roof. Top row: rolling forward. Bottom row: the whole roof fires a cloud of arrows upward.`
- **archers_hero_melee.png** - Big John (melee hero). `Sheet for the hero Big John: a huge bearded woodsman in green with a wooden quarterstaff. Attack: a wide staff swing that knocks people over. Grander and more detailed than the other creatures.`
- **archers_hero_ranged.png** - Robin Hoodie (ranged hero). `Sheet for the hero Robin Hoodie: a legendary archer in a deep green hood and cape with a golden longbow. Attack: looses a glowing arrow. Grander and more detailed than the other creatures.`
- **art/paintings/archers_tank.png** - Castle Gate Landscape. `The painting shows a castle gate with rows of shields on the wall, in a stone-gray frame.`
- **art/paintings/archers_support.png** - Woodland Chapel Painting. `The painting shows a small chapel in a sunlit wood, in a carved oak frame with leaves.`
- **art/paintings/archers_dps.png** - Archery Range Painting. `The painting shows a sunny archery range with straw targets and flags, in a carved oak frame with arrowheads on the corners.`
- **art/paintings/archers_siege.png** - Ballista Workshop Fresco. `The painting shows a workshop yard full of half-built ballistas, in a frame of crossed bolts and iron brackets.`

## Dogs

Chat note: `Real dog breeds with big expressive faces, all walking on four legs, wearing small bits of gear.`

### Dog House Portrait (tank)

- **dogs_tank_1.png** - Bulldog Pup (tier 1). `Sheet for the Bulldog Pup: a tiny bulldog puppy with a big underbite and an oversized collar. Attack: a headbutt.`
- **dogs_tank_2.png** - Bulldog (tier 2). `Sheet for the Bulldog: an upgraded version of the Bulldog Pup: a wide white-and-brown bulldog with an underbite and a studded collar. Walk: a stomping waddle. Attack: a headbutt.`
- **dogs_tank_3.png** - Mastiff (tier 3). `Sheet for the Mastiff: the upgraded version of the Bulldog: a giant brown mastiff in steel plate dog armor. Walk: heavy steps. Attack: a crushing body slam.`
- **dogs_tank_prime.png** - Royal Mastiff (tier 6). `Sheet for the Royal Mastiff: the ultimate form of the Mastiff: a giant mastiff in golden royal armor with a small crown. Walk: heavy proud steps. Attack: rears up and slams down.`

### Moonlit Hill Nocturne (support)

- **dogs_support_1.png** - Little Howler (tier 1). `Sheet for the Little Howler: a small tan dog with floppy ears, head raised. Attack: a sharp little howl with sound rings.`
- **dogs_support_2.png** - Beagle Howler (tier 2). `Sheet for the Beagle Howler: an upgraded version of the Little Howler: a brown and white beagle in a red scarf, head thrown back. Attack: a long howl with sound rings.`
- **dogs_support_3.png** - Husky Howler (tier 3). `Sheet for the Husky Howler: an upgraded version of the Beagle Howler: a gray husky with a violet scarf under a small glowing moon. Attack: a howl with strong sound rings.`
- **dogs_support_prime.png** - Moon Howler (tier 6). `Sheet for the Moon Howler: the ultimate form of the Husky Howler: a silver-white wolf-like dog with a gold crown and moonlit fur. Attack: a howl that sends out a crescent of moonlight.`

### Dog Park Painting (DPS)

- **dogs_dps_1.png** - Puppy (tier 1). `Sheet for the Puppy: a small tan puppy with a red collar and big paws. Walk: a bouncy trot. Attack: a hop and a bite.`
- **dogs_dps_2.png** - Greyhound (tier 2). `Sheet for the Greyhound: an upgraded version of the Puppy: a slim gray greyhound with a racing scarf. Walk: a full sprint. Attack: a lunging bite.`
- **dogs_dps_3.png** - Wolfhound (tier 3). `Sheet for the Wolfhound: the upgraded version of the Greyhound: a tall shaggy gray wolfhound with a spiked collar. Walk: a long lope. Attack: a leaping bite.`
- **dogs_dps_prime.png** - Alpha Wolfhound (tier 6). `Sheet for the Alpha Wolfhound: the ultimate form of the Wolfhound: a huge silver wolfhound with a battle scar, a gold spiked collar and a flowing mane. Walk: a long lope. Attack: a massive leaping bite.`

### Backyard Dig Doodle (siege)

- **dogs_siege_1.png** - Digger Dachshund (tier 1). `Sheet for the Digger Dachshund: a long dachshund with a yellow hard hat, standing in front of a pile of dirt it digs. Walk: short quick steps. Bottom row: spins its paws and flings a ball of dirt forward.`
- **dogs_siege_2.png** - Hole Hound (tier 2). `Sheet for the Hole Hound: an upgraded version of the Digger Dachshund: a sturdy hound with goggles and a shovel strapped to its back. Bottom row: flings a big boulder of dirt forward.`
- **dogs_siege_3.png** - Backhoe Boxer (tier 3). `Sheet for the Backhoe Boxer: the upgraded version of the Hole Hound: a muscular boxer dog wearing a small mechanical backhoe arm on its back. Bottom row: the arm scoops and throws a rock forward.`
- **dogs_siege_prime.png** - Excavator Dane (tier 6). `Sheet for the Excavator Dane: the ultimate form of the Backhoe Boxer: a giant Great Dane wearing a full yellow excavator rig with a big bucket arm. Bottom row: the bucket swings over and hurls a huge boulder.`

### Paid reinforcement, heroes and paintings

- **dogs_paid.png** - Sled Team. `Sheet for the Sled Team: a wooden sled loaded with supplies pulled by three huskies. Top row: running. Bottom row: the huskies charge and the sled rams forward.`
- **dogs_hero_melee.png** - Sir Barks-a-Lot (melee hero). `Sheet for the hero Sir Barks-a-Lot: a noble white dog in full knight armor with a red plume. Attack: a charging armored tackle. Grander and more detailed than the other creatures.`
- **dogs_hero_ranged.png** - Tennis Ace (ranged hero). `Sheet for the hero Tennis Ace: a golden retriever in a tennis headband juggling tennis balls. Attack: tosses a ball up and smashes it forward with a paw. Grander and more detailed than the other creatures.`
- **art/paintings/dogs_tank.png** - Dog House Portrait. `The painting shows a proud bulldog in front of its dog house, in a frame like a dog house roof.`
- **art/paintings/dogs_support.png** - Moonlit Hill Nocturne. `The painting shows dogs howling on a hill under a full moon, in a dark blue frame with silver stars.`
- **art/paintings/dogs_dps.png** - Dog Park Painting. `The painting shows dogs chasing balls in a sunny park, in a wooden frame shaped like a dog house with bone corners.`
- **art/paintings/dogs_siege.png** - Backyard Dig Doodle. `The painting shows a backyard full of holes and flying dirt, in a frame of crossed shovels and bones.`

## Soup

Chat note: `Food creatures and kitchen gear with friendly faces. Lots of steam.`

### Noodle Bar Painting (tank)

- **soup_tank_1.png** - Dumpling (tier 1). `Sheet for the Dumpling: a plump white steamed dumpling with a face, tiny legs and tiny arms. Attack: a belly bump.`
- **soup_tank_2.png** - Noodle Knight (tier 2). `Sheet for the Noodle Knight: an upgraded version of the Dumpling: a knight whose body is a red noodle cup, with noodle hair and a big spoon as a sword. Attack: a spoon slash.`
- **soup_tank_3.png** - Ramen Samurai (tier 3). `Sheet for the Ramen Samurai: the upgraded version of the Noodle Knight: a samurai whose helmet is a ramen bowl with egg and seaweed, in red armor, with chopsticks as twin swords. Attack: a double chopstick slash.`
- **soup_tank_prime.png** - Pho Shogun (tier 6). `Sheet for the Pho Shogun: the ultimate form of the Ramen Samurai: a grand shogun in gold-and-red armor with a huge steaming pho bowl helmet and a giant cleaver on a pole. Attack: a wide cleaver sweep trailing steam.`

### Soup Kitchen Painting (support)

- **soup_support_1.png** - Kitchen Hand (tier 1). `Sheet for the Kitchen Hand: a kitchen boy in an apron carrying a small steaming bowl. Attack: flicks hot broth with a spoon.`
- **soup_support_2.png** - Broth Nurse (tier 2). `Sheet for the Broth Nurse: an upgraded version of the Kitchen Hand: a nurse-cook with a red headband and a blue bowl marked with a heart. Attack: throws a ladle of broth.`
- **soup_support_3.png** - Sous Chef (tier 3). `Sheet for the Sous Chef: an upgraded version of the Broth Nurse: a sous chef in a tall hat with a purple pot. Attack: throws a splash of soup.`
- **soup_support_prime.png** - Grand Chef (tier 6). `Sheet for the Grand Chef: the ultimate form of the Sous Chef: a grand chef in white and gold with a crown on a tall hat and a golden cauldron. Attack: a sweeping wave of golden broth.`

### Flying Kitchen Fresco (DPS)

- **soup_dps_1.png** - Soup on the Fly (tier 1). `Sheet for Soup on the Fly: a blue bowl of orange soup with a smiling face and two white feathered wings flapping on its sides, steam rising. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: it tilts forward and splashes hot soup down and to the right.`
- **soup_dps_2.png** - Chowder Chopper (tier 2). `Sheet for the Chowder Chopper: an upgraded version of the Soup on the Fly: a bigger blue soup bowl with feathered wings, a sail of toast and a carrot propeller. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: it leans over and pours boiling chowder down and to the right.`
- **soup_dps_3.png** - Bisque Bomber (tier 3). `Sheet for the Bisque Bomber: the upgraded version of the Chowder Chopper: a bigger purple tureen with a lid, four wings, aviator goggles and creamy orange bisque inside. Use a flat bright green background. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: the lid pops and a big blob of bisque drops down and to the right.`
- **soup_dps_prime.png** - Soupernova (tier 6). `Sheet for Soupernova: the ultimate form of the Bisque Bomber: a golden winged cauldron with soup glowing like a tiny exploding star, sparks and noodles orbiting it. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: it erupts with a blazing wave of soup.`

### Boiling Pot Still Life (siege)

- **soup_siege_1.png** - Ladle Lobber (tier 1). `Sheet for the Ladle Lobber: a small wooden cart with a giant ladle used as a catapult arm. Top row: rolling forward. Bottom row: the ladle whips over and throws a meatball.`
- **soup_siege_2.png** - Kettle Cannon (tier 2). `Sheet for the Kettle Cannon: an upgraded version of the Ladle Lobber: a wheeled iron kettle whose spout is a cannon. Top row: rolling forward. Bottom row: it whistles steam and shoots a boiling blob from the spout.`
- **soup_siege_3.png** - Stockpot Mortar (tier 3). `Sheet for the Stockpot Mortar: the upgraded version of the Kettle Cannon: a huge steel stockpot on wheels tilted like a mortar. Top row: rolling forward. Bottom row: it fires a big vegetable with a burst of steam.`
- **soup_siege_prime.png** - Cauldron Colossus (tier 6). `Sheet for the Cauldron Colossus: the ultimate form of the Stockpot Mortar: a colossal black cauldron walking on four iron claw legs with a fiery grin. Bottom row: it rears back and vomits a giant blob of boiling stew forward.`

### Paid reinforcement, heroes and paintings

- **soup_paid.png** - Gravy Train. `Sheet for the Gravy Train: a little steam train whose tank is a gravy boat, dripping brown gravy. Top row: rolling forward. Bottom row: it shoots a stream of gravy forward.`
- **soup_hero_melee.png** - The Big Dipper (melee hero). `Sheet for the hero The Big Dipper: a knight in pot-and-pan armor with a wok for a helmet and a giant ladle as a hammer. Attack: a crushing ladle swing. Grander and more detailed than the other creatures.`
- **soup_hero_ranged.png** - Chef Simmer (ranged hero). `Sheet for the hero Chef Simmer: a proud chef with a curled mustache and a purple pot that never stops boiling. Attack: hurls a boiling splash that bursts. Grander and more detailed than the other creatures.`
- **art/paintings/soup_tank.png** - Noodle Bar Painting. `The painting shows a street noodle bar at night with red lanterns, in a red lacquer frame.`
- **art/paintings/soup_support.png** - Soup Kitchen Painting. `The painting shows a cozy kitchen with a giant steaming pot, in a warm wooden frame decorated with spoons.`
- **art/paintings/soup_dps.png** - Flying Kitchen Fresco. `The painting shows bowls of soup with wings flying over a kitchen, in a frame of white feathers.`
- **art/paintings/soup_siege.png** - Boiling Pot Still Life. `The painting shows a still life of a boiling cauldron with vegetables, in a copper frame with rivets and curling steam.`

## Bees

Chat note: `Round fuzzy bees and their hive. The bees fly: their top row is always a hover bob with buzzing wings, nothing touches the ground. Only the honey badgers and the Honey Bear walk.`

### Badger Burrow Landscape (tank)

- **bees_tank_1.png** - Honey Badger (tier 1). `Sheet for the Honey Badger: a stocky, grumpy honey badger on four legs, black fur with a white back and long claws. Top row: a stubborn trot. Bottom row: a claw swipe.`
- **bees_tank_2.png** - Bramble Badger (tier 2). `Sheet for the Bramble Badger: an upgraded version of the Honey Badger: the same badger, bigger, with a thorny bramble vine wrapped over its back as armor. Top row: a stubborn trot. Bottom row: a double claw swipe.`
- **bees_tank_3.png** - Honeycomb Knight (tier 3). `Sheet for the Honeycomb Knight: the upgraded version of the Bramble Badger: a big badger in golden honeycomb plate armor and a matching helmet. Top row: a heavy trot. Bottom row: rears up and slashes with both claws.`
- **bees_tank_prime.png** - Badger King (tier 6). `Sheet for the Badger King: the ultimate form of the Honeycomb Knight: a huge badger in gleaming gold honeycomb armor with a crown and scars. Top row: a slow, proud march. Bottom row: a giant claw slash.`

### Honeycomb Mosaic (support)

- **bees_support_1.png** - Nectar Bee (tier 1). `Sheet for the Nectar Bee: a small pale-yellow bee carrying a pink flower full of nectar. This one flies: the top row is a hover bob. Bottom row: it flings sticky nectar.`
- **bees_support_2.png** - Honey Bee (tier 2). `Sheet for the Honey Bee: an upgraded version of the Nectar Bee: a chubby bee dripping with golden honey, carrying a honey dipper as a club. Bottom row: a sticky smack with the dipper, honey splashing.`
- **bees_support_3.png** - Queen's Guard (tier 3). `Sheet for the Queen's Guard: the upgraded version of the Honey Bee: a big royal guard bee in gold armor with a honeycomb shield and a heavy honey mace. Bottom row: a mace swing, honey splashing.`
- **bees_support_prime.png** - Queen Bee (tier 6). `Sheet for the Queen Bee: the ultimate form of the Queen's Guard: a majestic queen bee with a crown, a fur collar and a long golden scepter. Bottom row: a scepter strike with a burst of honey.`

### Beehive Painting (DPS)

- **bees_dps_1.png** - Worker Bee (tier 1). `Sheet for the Worker Bee: a small round yellow-and-black bee with a tiny stinger spear. Bottom row: a quick jab with the stinger.`
- **bees_dps_2.png** - Soldier Bee (tier 2). `Sheet for the Soldier Bee: an upgraded version of the Worker Bee: a bee with a little steel helmet and a lance. Bottom row: a fast lance thrust.`
- **bees_dps_3.png** - Hornet (tier 3). `Sheet for the Hornet: the upgraded version of the Soldier Bee: a sharp orange-and-black hornet with angry eyes and a long barbed stinger. Bottom row: a double stab.`
- **bees_dps_prime.png** - Murder Hornet (tier 6). `Sheet for the Murder Hornet: the ultimate form of the Hornet: a huge dark orange hornet with armor plates, glowing eyes and a stinger like a sword. Bottom row: a vicious triple stab.`

### Flower Field Mural (siege)

- **bees_siege_1.png** - Bumble Bomber (tier 1). `Sheet for the Bumble Bomber: a fat fuzzy bumblebee carrying a seed bomb in its legs. Bottom row: drops and throws the seed bomb forward.`
- **bees_siege_2.png** - Pollen Bomber (tier 2). `Sheet for the Pollen Bomber: an upgraded version of the Bumble Bomber: a bigger bumblebee with pilot goggles and two sacks of bright yellow pollen. Bottom row: hurls a pollen sack that puffs.`
- **bees_siege_3.png** - Hive Carrier (tier 3). `Sheet for the Hive Carrier: the upgraded version of the Pollen Bomber: a flying beehive carried by four bees on ropes. Bottom row: the hive tips and shoots a glob of honey forward.`
- **bees_siege_prime.png** - Flying Fortress Hive (tier 6). `Sheet for the Flying Fortress Hive: the ultimate form of the Hive Carrier: an enormous flying fortress made of honeycomb with wings and little towers. Bottom row: its front opens and fires a giant honey blast.`

### Paid reinforcement, heroes and paintings

- **bees_paid.png** - Honey Bear. `Sheet for the Honey Bear: a big brown bear with a honey pot stuck on one paw and bees buzzing around it, walking on the ground. Attack: a heavy swing with the honey pot.`
- **bees_hero_melee.png** - Bee-owulf (melee hero). `Sheet for the hero Bee-owulf: a mighty warrior bee with a horned viking helmet and a battle axe. This one flies: the top row is a hover bob. Bottom row: a huge axe chop. Grander and more detailed than the other creatures.`
- **bees_hero_ranged.png** - The Beekeeper (ranged hero). `Sheet for the hero The Beekeeper: a calm human beekeeper in a white suit and veil with a smoker can. Attack: puffs a cloud of smoke forward. Grander and more detailed than the other creatures.`
- **art/paintings/bees_tank.png** - Badger Burrow Landscape. `The painting shows a grassy hill with a dark badger burrow and honey dripping by the entrance, in a rough wooden frame with claw marks.`
- **art/paintings/bees_support.png** - Honeycomb Mosaic. `The painting shows a golden mosaic of honeycomb with dripping honey, in a hexagon-tiled frame.`
- **art/paintings/bees_dps.png** - Beehive Painting. `The painting shows a golden beehive with honeycomb glowing inside, in a hexagon-patterned honey-gold frame.`
- **art/paintings/bees_siege.png** - Flower Field Mural. `The painting shows a field of giant flowers in full bloom, in a frame of twisted green stems and petals.`

## Snowfolk

Chat note: `Winter creatures and machines in white, ice blue and a few warm scarf colors. Keep outlines dark so white reads well.`

### Winter Wonderland Painting (tank)

- **snow_tank_1.png** - Penguin Guard (tier 1). `Sheet for the Penguin Guard: a round penguin with an ice-blue helmet and a small ice shield. Walk: a waddle. Attack: a belly bump with the shield.`
- **snow_tank_2.png** - Snowman (tier 2). `Sheet for the Snowman: an upgraded version of the Penguin Guard: a three-ball snowman with a carrot nose, scarf and stick arms. Walk: hopping and sliding. Attack: a swinging stick punch.`
- **snow_tank_3.png** - Yeti (tier 3). `Sheet for the Yeti: the upgraded version of the Snowman: a big white shaggy yeti with a blue face and short horns. Walk: heavy knuckle steps. Attack: a two-fist smash.`
- **snow_tank_prime.png** - Abominable Yeti (tier 6). `Sheet for the Abominable Yeti: the ultimate form of the Yeti: a gigantic yeti with ice crystals growing from its back and long blue horns. Attack: a ground smash that sends up ice spikes.`

### Northern Lights Painting (support)

- **snow_support_1.png** - Snow Sprite (tier 1). `Sheet for the Snow Sprite: a tiny fairy of white snow with small wings. Attack: blows a puff of snowflakes.`
- **snow_support_2.png** - Frost Fairy (tier 2). `Sheet for the Frost Fairy: an upgraded version of the Snow Sprite: a fairy in an ice-blue dress with frosted wings and a snowflake wand. Attack: waves the wand and shoots an icicle.`
- **snow_support_3.png** - Blizzard Fairy (tier 3). `Sheet for the Blizzard Fairy: an upgraded version of the Frost Fairy: a taller fairy with large crystal wings in a swirl of snow. Attack: a freezing gust.`
- **snow_support_prime.png** - Aurora Queen (tier 6). `Sheet for the Aurora Queen: the ultimate form of the Blizzard Fairy: a queenly fairy with wings like northern lights in green and violet, and an ice crown. Attack: a ribbon of aurora light.`

### Snowball Fight Painting (DPS)

- **snow_dps_1.png** - Snowball Kid (tier 1). `Sheet for the Snowball Kid: a kid in a red hat, blue coat and mittens. Attack: pulls one arm far back, then throws a snowball.`
- **snow_dps_2.png** - Ice Slinger (tier 2). `Sheet for the Ice Slinger: an upgraded version of the Snowball Kid: a hooded hunter in ice-blue furs with a sling. Attack: whirls the sling and throws a sharp icicle.`
- **snow_dps_3.png** - Blizzard Mage (tier 3). `Sheet for the Blizzard Mage: the upgraded version of the Ice Slinger: a mage in long white-and-blue robes with a snowflake staff. Attack: sweeps the staff and blasts a cloud of snow forward.`
- **snow_dps_prime.png** - Avalanche Mage (tier 6). `Sheet for the Avalanche Mage: the ultimate form of the Blizzard Mage: an ancient mage with a beard of icicles, a crown of ice and a storm swirling around. Attack: raises the staff and hurls a rolling avalanche.`

### Frozen Harbor Seascape (siege)

- **snow_siege_1.png** - Snow Roller (tier 1). `Sheet for the Snow Roller: two kids pushing a giant snowball bigger than themselves. Top row: rolling forward. Bottom row: they shove it and a chunk of snow flies forward.`
- **snow_siege_2.png** - Snow Plow (tier 2). `Sheet for the Snow Plow: an upgraded version of the Snow Roller: an orange snow plow truck with a wide blade and warning lights. Top row: rolling forward. Bottom row: the blade flips up and throws a heap of snow.`
- **snow_siege_3.png** - Ice Breaker (tier 3). `Sheet for the Ice Breaker: the upgraded version of the Snow Plow: a ship-shaped ice breaker on tracks with a sharp steel bow. Top row: rolling forward. Bottom row: it rears up and slams down, throwing ice blocks.`
- **snow_siege_prime.png** - Glacier Crusher (tier 6). `Sheet for the Glacier Crusher: the ultimate form of the Ice Breaker: a moving glacier with a cannon of blue ice and glowing cracks, on huge tracks. Top row: rolling forward. Bottom row: it fires a massive ice boulder.`

### Paid reinforcement, heroes and paintings

- **snow_paid.png** - Zamboni. `Sheet for the Zamboni: a chunky ice-resurfacing machine with a small driver in a scarf. Top row: rolling forward. Bottom row: it sprays a jet of freezing water forward.`
- **snow_hero_melee.png** - Jack Frostbite (melee hero). `Sheet for the hero Jack Frostbite: a wild prince of winter with icicle hair, a white cape and a sword of ice. Attack: a sweeping ice slash. Grander and more detailed than the other creatures.`
- **snow_hero_ranged.png** - The Snow Queen (ranged hero). `Sheet for the hero The Snow Queen: a tall queen in blue robes with long white hair, an ice crown and a snowflake staff. Attack: the staff bursts with frost. Grander and more detailed than the other creatures.`
- **art/paintings/snow_tank.png** - Winter Wonderland Painting. `The painting shows a snowy village with ice skaters and a snowman, in a white frame hung with icicles.`
- **art/paintings/snow_support.png** - Northern Lights Painting. `The painting shows northern lights over snowy hills, in a frame of clear ice.`
- **art/paintings/snow_dps.png** - Snowball Fight Painting. `The painting shows kids in a big snowball fight, in a white frame with mittens on the corners.`
- **art/paintings/snow_siege.png** - Frozen Harbor Seascape. `The painting shows a frozen harbor with ships stuck in ice, in a frame of cracked blue ice.`

## Balloons

Chat note: `Shiny balloons with highlights and knots, and party things. Playful, squeaky, bright.`

### Birthday Party Painting (tank)

- **balloons_tank_1.png** - Water Balloon (tier 1). `Sheet for the Water Balloon: a wobbly blue water balloon with a face and tiny feet. Walk: jiggling hops. Attack: a squishy body bump with water drops.`
- **balloons_tank_2.png** - Balloon Dog (tier 2). `Sheet for the Balloon Dog: a pink dog twisted out of long balloons. Use a flat bright green background. Walk: squeaky trot. Attack: a headbutt.`
- **balloons_tank_3.png** - Balloon Giraffe (tier 3). `Sheet for the Balloon Giraffe: the upgraded version of the Balloon Dog: a tall yellow giraffe twisted out of long balloons. Walk: tall swaying steps. Attack: swings its long neck like a whip.`
- **balloons_tank_prime.png** - Parade Balloon (tier 6). `Sheet for the Parade Balloon: the ultimate form of the Balloon Giraffe: a huge parade balloon shaped like a cheerful dragon, held by loose ropes, feet touching the ground. Attack: a giant bouncing body slam.`

### Circus Tent Painting (support)

- **balloons_support_1.png** - Party Clown (tier 1). `Sheet for the Party Clown: a clown with orange hair and one pink balloon. Attack: squeaks the balloon at the enemy.`
- **balloons_support_2.png** - Balloon Artist (tier 2). `Sheet for the Balloon Artist: an upgraded version of the Party Clown: an artist with a bunch of balloons who twists them into shapes. Attack: throws a balloon star.`
- **balloons_support_3.png** - Ringmaster (tier 3). `Sheet for the Ringmaster: an upgraded version of the Balloon Artist: a ringmaster in a red coat and top hat with three balloons. Attack: cracks a whip of streamers.`
- **balloons_support_prime.png** - Grand Ringmaster (tier 6). `Sheet for the Grand Ringmaster: the ultimate form of the Ringmaster: a grand ringmaster in purple and gold with a giant top hat and a cloud of balloons. Attack: a blast of streamers and stars.`

### Fireworks Night Painting (DPS)

- **balloons_dps_1.png** - Sparkler (tier 1). `Sheet for the Sparkler: a walking red sparkler stick with a face and a fizzing burning tip. Use a flat bright green background. Attack: leans forward and sprays sparks.`
- **balloons_dps_2.png** - Party Popper (tier 2). `Sheet for the Party Popper: a walking purple party popper tube with a face and a pull string. Use a flat bright green background. Attack: pulls its own string and blasts confetti forward.`
- **balloons_dps_3.png** - Firework (tier 3). `Sheet for the Firework: the upgraded version of the Party Popper: a red firework rocket with a face, fuse and little legs. Attack: fires a burst of sparks that explodes forward.`
- **balloons_dps_prime.png** - Grand Finale (tier 6). `Sheet for the Grand Finale: the ultimate form of the Firework: a walking bundle of giant rockets with a golden top hat. Attack: launches a huge colorful firework burst forward.`

### Balloon Festival Mural (siege)

- **balloons_siege_1.png** - Hot Air Balloon (tier 1). `Sheet for the Hot Air Balloon: a small striped hot air balloon with a basket and one crew member. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: the crew throws a sandbag forward.`
- **balloons_siege_2.png** - Bomber Balloon (tier 2). `Sheet for the Bomber Balloon: an upgraded version of the Hot Air Balloon: a darker patched balloon with an armored basket and a rack of round bombs. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: a bomb is thrown forward.`
- **balloons_siege_3.png** - Blimp (tier 3). `Sheet for the Blimp: the upgraded version of the Bomber Balloon: a silver blimp with fins, a gondola and a small cannon. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: the cannon fires.`
- **balloons_siege_prime.png** - Zeppelin (tier 6). `Sheet for the Zeppelin: the ultimate form of the Blimp: a massive golden-trimmed zeppelin with several gondolas and a big front cannon. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: the main cannon fires with a smoke cloud.`

### Paid reinforcement, heroes and paintings

- **balloons_paid.png** - Pinata Truck. `Sheet for the Pinata Truck: a colorful truck carrying a giant donkey-shaped pinata on its bed. Top row: rolling forward. Bottom row: the pinata bursts and shoots candy forward.`
- **balloons_hero_melee.png** - Strongman Pop (melee hero). `Sheet for the hero Strongman Pop: a bald circus strongman with a curly mustache and a big carnival hammer. Attack: a hammer slam. Grander and more detailed than the other creatures.`
- **balloons_hero_ranged.png** - Madame Confetti (ranged hero). `Sheet for the hero Madame Confetti: a glamorous performer with pink hair, a violet dress and a golden confetti cannon. Attack: fires a burst of confetti. Grander and more detailed than the other creatures.`
- **art/paintings/balloons_tank.png** - Birthday Party Painting. `The painting shows a birthday party with cake, streamers and balloons, in a frame of twisted long balloons.`
- **art/paintings/balloons_support.png** - Circus Tent Painting. `The painting shows a striped circus tent with balloons, in a red and gold frame.`
- **art/paintings/balloons_dps.png** - Fireworks Night Painting. `The painting shows fireworks over a city at night, in a frame of rockets.`
- **art/paintings/balloons_siege.png** - Balloon Festival Mural. `The painting shows a sky full of hot air balloons at sunrise, in a wicker frame with sandbags and ropes.`

## Ghosts

Chat note: `Spooky but cute. Pale, slightly glowing ghosts with solid readable shapes; keep them opaque, not see-through, so the background cleans up well.`

### Haunted Armory Painting (tank)

- **ghosts_tank_1.png** - Rusty Armor (tier 1). `Sheet for the Rusty Armor: an empty suit of rusty brown armor walking by itself, green eyes glowing in the helmet. Attack: a slow sword chop.`
- **ghosts_tank_2.png** - Haunted Armor (tier 2). `Sheet for the Haunted Armor: an upgraded version of the Rusty Armor: an empty suit of steel armor with a pale green glow inside. Attack: a heavy sword chop.`
- **ghosts_tank_3.png** - Headless Knight (tier 3). `Sheet for the Headless Knight: an upgraded version of the Haunted Armor: a dark armored knight with violet fire where the head should be, carrying the helmet under one arm. Attack: a wide sword slash.`
- **ghosts_tank_prime.png** - Headless King (tier 6). `Sheet for the Headless King: the ultimate form of the Headless Knight: a giant black-armored king with crimson fire above the collar, a torn cape and a crowned helmet under one arm. Attack: a burning sword sweep.`

### Midnight Seance Painting (support)

- **ghosts_support_1.png** - Wisp (tier 1). `Sheet for the Wisp: a small pale-blue spirit flame with sad eyes. It floats. Attack: reaches out and drains a wisp of light.`
- **ghosts_support_2.png** - Banshee (tier 2). `Sheet for the Banshee: an upgraded version of the Wisp: a ghostly woman with long floating white hair and a wide open mouth. Attack: screams a visible round sound wave forward.`
- **ghosts_support_3.png** - Reaper (tier 3). `Sheet for the Reaper: the upgraded version of the Banshee: a skeletal reaper in a black hooded robe with a scythe and glowing violet eyes. Use a flat bright green background. Attack: a wide scythe swing.`
- **ghosts_support_prime.png** - Grim Reaper (tier 6). `Sheet for the Grim Reaper: the ultimate form of the Reaper: a giant reaper with a crown of bones, a tattered cape of souls and a glowing scythe. Attack: a huge glowing scythe arc.`

### Haunted Portrait (DPS)

- **ghosts_dps_1.png** - Sheet Ghost (tier 1). `Sheet for the Sheet Ghost: a classic ghost under a white bedsheet with two eye holes. Walk: floating just above the ground. Attack: lunges with the sheet arms up.`
- **ghosts_dps_2.png** - Poltergeist (tier 2). `Sheet for the Poltergeist: an upgraded version of the Sheet Ghost: a mischievous pale-green ghost with a wide grin juggling a broken plate and a candlestick. Attack: claws forward.`
- **ghosts_dps_3.png** - Phantom (tier 3). `Sheet for the Phantom: the upgraded version of the Poltergeist: a dark blue phantom with a torn cape, half mask and long claws. Attack: a fast double claw slash.`
- **ghosts_dps_prime.png** - Nightmare (tier 6). `Sheet for the Nightmare: the ultimate form of the Phantom: a tall nightmare spirit of black smoke with many white eyes and long scythe-like claws. Attack: a sweeping claw storm.`

### Graveyard Nocturne (siege)

- **ghosts_siege_1.png** - Haunted Pumpkin (tier 1). `Sheet for the Haunted Pumpkin: a big carved pumpkin with a glowing face rolling on vine legs. Bottom row: opens its mouth and spits a fireball.`
- **ghosts_siege_2.png** - Haunted Carriage (tier 2). `Sheet for the Haunted Carriage: an upgraded version of the Haunted Pumpkin: a black horseless carriage with lanterns and a ghostly driver. Top row: rolling forward. Bottom row: a skull flies out of its door in green fire.`
- **ghosts_siege_3.png** - Haunted House (tier 3). `Sheet for the Haunted House: the upgraded version of the Haunted Carriage: a crooked haunted house walking on wooden legs, windows as eyes and the door as a mouth. Bottom row: the door slams open and throws out furniture.`
- **ghosts_siege_prime.png** - Haunted Castle (tier 6). `Sheet for the Haunted Castle: the ultimate form of the Haunted House: a walking haunted castle with towers, bats and glowing windows. Bottom row: the gate opens and blasts a stream of green ghost fire.`

### Paid reinforcement, heroes and paintings

- **ghosts_paid.png** - Ghost Train. `Sheet for the Ghost Train: a ghostly pale-green steam locomotive with a skull on the front and chains. Top row: rolling forward. Bottom row: charges forward with a burst of ghost steam.`
- **ghosts_hero_melee.png** - The Bone King (melee hero). `Sheet for the hero The Bone King: a skeleton king in a purple cape and golden crown with a glowing violet sword. Attack: a heavy sword cut. Grander and more detailed than the other creatures.`
- **ghosts_hero_ranged.png** - Madame Seance (ranged hero). `Sheet for the hero Madame Seance: a fortune teller in a dark hood with a glowing crystal ball. Attack: the ball shoots pale lightning. Grander and more detailed than the other creatures.`
- **art/paintings/ghosts_tank.png** - Haunted Armory Painting. `The painting shows a dark hall lined with empty suits of armor, in a rusty iron frame.`
- **art/paintings/ghosts_support.png** - Midnight Seance Painting. `The painting shows a midnight seance around a glowing table, in a violet velvet frame.`
- **art/paintings/ghosts_dps.png** - Haunted Portrait. `The painting shows an old portrait whose eyes follow you, in a cracked black frame with cobwebs.`
- **art/paintings/ghosts_siege.png** - Graveyard Nocturne. `The painting shows a moonlit graveyard with crooked stones, in a wrought-iron frame with bats.`

## Pirates

Chat note: `Classic storybook pirates with sun-faded cloth, gold trim and wood.`

### Pirate Cove Painting (tank)

- **pirates_tank_1.png** - Deckhand (tier 1). `Sheet for the Deckhand: a sailor in a red-and-white striped shirt and bandana with a short cutlass. Attack: a cutlass chop.`
- **pirates_tank_2.png** - Swashbuckler (tier 2). `Sheet for the Swashbuckler: an upgraded version of the Deckhand: a dashing fighter with an open vest, sash and a long curved sabre. Attack: a flashy spinning slash.`
- **pirates_tank_3.png** - Pirate Captain (tier 3). `Sheet for the Pirate Captain: the upgraded version of the Swashbuckler: a captain with a big black hat, blue coat, hook hand and sabre. Attack: a sabre slash followed by the hook.`
- **pirates_tank_prime.png** - Dread Captain (tier 6). `Sheet for the Dread Captain: the ultimate form of the Pirate Captain: a cursed captain in a black-and-gold coat with a glowing green beard and two sabres. Attack: a crossing double slash with green fire.`

### Rowdy Tavern Painting (support)

- **pirates_support_1.png** - Shanty Singer (tier 1). `Sheet for the Shanty Singer: a cheerful sailor with an orange bandana and an accordion. Attack: a loud chord with sound waves.`
- **pirates_support_2.png** - Shanty Fiddler (tier 2). `Sheet for the Shanty Fiddler: an upgraded version of the Shanty Singer: a sailor in a black bandana with a fiddle. Attack: a fast bow stroke with sound waves.`
- **pirates_support_3.png** - Shanty Drummer (tier 3). `Sheet for the Shanty Drummer: an upgraded version of the Shanty Fiddler: a broad sailor with a big war drum. Attack: a drum hit with sound waves.`
- **pirates_support_prime.png** - Siren (tier 6). `Sheet for the Siren: the ultimate form of the Shanty Drummer: a red-haired siren with a teal fish tail, gliding on a small wave. Attack: sings a ribbon of glowing notes.`

### Gun Deck Painting (DPS)

- **pirates_dps_1.png** - Slingshot Mate (tier 1). `Sheet for the Slingshot Mate: a young sailor with a green bandana and a slingshot. Attack: shoots a small iron ball.`
- **pirates_dps_2.png** - Powder Monkey (tier 2). `Sheet for the Powder Monkey: an upgraded version of the Slingshot Mate: a small sooty kid with goggles and a belt of round bombs. Attack: lights and throws a bomb.`
- **pirates_dps_3.png** - Cannoneer (tier 3). `Sheet for the Cannoneer: the upgraded version of the Powder Monkey: a burly pirate carrying a small ship cannon under one arm. Attack: fires the cannon, big smoke and recoil.`
- **pirates_dps_prime.png** - Broadside Gunner (tier 6). `Sheet for the Broadside Gunner: the ultimate form of the Cannoneer: a giant pirate with a rack of three cannons on the shoulders. Attack: all three cannons fire at once.`

### Stormy Sea Triptych (siege)

- **pirates_siege_1.png** - Rowboat Rammer (tier 1). `Sheet for the Rowboat Rammer: a wooden rowboat on small cart wheels, rowed by two pirates, with a ram on the front. Top row: rolling forward. Bottom row: the crew throws a cannonball forward.`
- **pirates_siege_2.png** - Sloop on Wheels (tier 2). `Sheet for the Sloop on Wheels: an upgraded version of the Rowboat Rammer: a small one-mast sailing ship on wheels. Top row: rolling forward. Bottom row: its front cannon fires.`
- **pirates_siege_3.png** - Galleon on Wheels (tier 3). `Sheet for the Galleon on Wheels: the upgraded version of the Sloop on Wheels: a big galleon on wheels with full sails and a skull flag. Top row: rolling forward. Bottom row: a broadside of cannons fires forward.`
- **pirates_siege_prime.png** - Ghostly Man-o'-War (tier 6). `Sheet for the Ghostly Man-o'-War: the ultimate form of the Galleon on Wheels: a huge ghostly warship with torn glowing-green sails and barnacles, on spiked wheels. Top row: rolling forward. Bottom row: a row of cannons fires green fire.`

### Paid reinforcement, heroes and paintings

- **pirates_paid.png** - Kraken in a Barrel. `Sheet for the Kraken in a Barrel: a big wooden barrel on wheels full of water with a purple kraken inside, tentacles hanging out. Use a flat bright green background. Top row: rolling forward. Bottom row: a tentacle slams down in front.`
- **pirates_hero_melee.png** - Peg Leg Meg (melee hero). `Sheet for the hero Peg Leg Meg: a fierce pirate captain with a wooden leg, red coat, long orange braid and a huge cutlass. Attack: a spinning cutlass slash. Grander and more detailed than the other creatures.`
- **pirates_hero_ranged.png** - Long Shot Silver (ranged hero). `Sheet for the hero Long Shot Silver: an old gray-bearded gunner in a violet coat with a very long gun. Attack: one booming shot. Grander and more detailed than the other creatures.`
- **art/paintings/pirates_tank.png** - Pirate Cove Painting. `The painting shows a hidden cove with a pirate ship at sunset, in a frame of rope and driftwood with gold coins.`
- **art/paintings/pirates_support.png** - Rowdy Tavern Painting. `The painting shows a rowdy tavern full of singing pirates, in a frame of barrel wood.`
- **art/paintings/pirates_dps.png** - Gun Deck Painting. `The painting shows a ship gun deck with rows of cannons, in a frame with rope and brass.`
- **art/paintings/pirates_siege.png** - Stormy Sea Triptych. `The painting shows three panels of a ship in a wild storm, in a frame made of ship planks and an anchor.`

## Orchestra

Chat note: `Musicians in black, cream and gold with exaggerated instruments. Show sound as simple glowing curved waves, no written notes or text.`

### Marching Band Painting (tank)

- **orchestra_tank_1.png** - Snare Cadet (tier 1). `Sheet for the Snare Cadet: a young marching cadet in a blue uniform and tall cap with a snare drum worn as a shield. Attack: hits with both drumsticks.`
- **orchestra_tank_2.png** - Drummer (tier 2). `Sheet for the Drummer: an upgraded version of the Snare Cadet: a sturdy marching drummer in a red uniform with a big bass drum on the chest. Attack: a double drumstick strike.`
- **orchestra_tank_3.png** - Tuba Titan (tier 3). `Sheet for the Tuba Titan: the upgraded version of the Drummer: a huge musician wrapped in a giant golden tuba like armor. Attack: a stomp and a blast from the tuba.`
- **orchestra_tank_prime.png** - Brass Colossus (tier 6). `Sheet for the Brass Colossus: the ultimate form of the Tuba Titan: a colossus built entirely of brass instruments with trombone arms. Attack: a two-arm brass smash.`

### Concert Hall Painting (support)

- **orchestra_support_1.png** - Triangle Kid (tier 1). `Sheet for the Triangle Kid: a small kid in a bow tie holding a big metal triangle. Attack: strikes the triangle and sends out a ringing sound wave.`
- **orchestra_support_2.png** - Violinist (tier 2). `Sheet for the Violinist: an upgraded version of the Triangle Kid: a sharp violinist in a black coat. Attack: a bow stroke that sends a cutting sound wave forward.`
- **orchestra_support_3.png** - Conductor (tier 3). `Sheet for the Conductor: the upgraded version of the Violinist: a dramatic conductor in tails with a baton. Attack: a sharp downbeat that sends a golden wave forward.`
- **orchestra_support_prime.png** - Maestro (tier 6). `Sheet for the Maestro: the ultimate form of the Conductor: a legendary maestro with flowing white hair, a red-lined cape and a glowing baton. Attack: a grand gesture releasing a storm of golden waves.`

### Brass Section Painting (DPS)

- **orchestra_dps_1.png** - Bugler (tier 1). `Sheet for the Bugler: a boy in a red uniform with a small brass bugle. Attack: blows a sharp sound wave.`
- **orchestra_dps_2.png** - Trumpeter (tier 2). `Sheet for the Trumpeter: an upgraded version of the Bugler: a musician in dark red with a golden trumpet. Attack: blasts a sound wave.`
- **orchestra_dps_3.png** - Trombone Ace (tier 3). `Sheet for the Trombone Ace: an upgraded version of the Trumpeter: a musician in a violet uniform with a long trombone. Attack: the slide shoots out with a sound wave.`
- **orchestra_dps_prime.png** - Fanfare Virtuoso (tier 6). `Sheet for the Fanfare Virtuoso: the ultimate form of the Trombone Ace: a star performer in black and gold playing three trumpets at once. Attack: a huge fanfare blast.`

### Overture in Brass (siege)

- **orchestra_siege_1.png** - Rolling Timpani (tier 1). `Sheet for the Rolling Timpani: a big copper kettle drum on wheels pushed by a musician. Top row: rolling forward. Bottom row: the drum is struck and launches a ball forward.`
- **orchestra_siege_2.png** - Cannon Overture (tier 2). `Sheet for the Cannon Overture: an upgraded version of the Rolling Timpani: an ornate golden cannon shaped like a trumpet on wheels. Top row: rolling forward. Bottom row: it fires with a flash.`
- **orchestra_siege_3.png** - Grand Piano Drop (tier 3). `Sheet for the Grand Piano Drop: the upgraded version of the Cannon Overture: a wheeled wooden crane carrying a black grand piano. Top row: rolling forward. Bottom row: the crane swings and hurls the piano forward.`
- **orchestra_siege_prime.png** - Pipe Organ Titan (tier 6). `Sheet for the Pipe Organ Titan: the ultimate form of the Grand Piano Drop: a gigantic walking pipe organ with golden pipes and a face of keys. Bottom row: all pipes blast fire and sound forward.`

### Paid reinforcement, heroes and paintings

- **orchestra_paid.png** - One-Man Band. `Sheet for the One-Man Band: a cheerful performer with a drum on the back, cymbals on the knees, a harmonica and an accordion. Attack: plays everything at once in a chaotic burst.`
- **orchestra_hero_melee.png** - Mosh Pit Maestro (melee hero). `Sheet for the hero Mosh Pit Maestro: a conductor turned rocker with spiky white hair, ripped tailcoat and an electric guitar held like an axe. Attack: swings the guitar. Grander and more detailed than the other creatures.`
- **orchestra_hero_ranged.png** - Beethunder (ranged hero). `Sheet for the hero Beethunder: a stormy composer with wild gray hair and a dark blue coat, his baton throwing lightning. Attack: points the baton and a bolt strikes. Grander and more detailed than the other creatures.`
- **art/paintings/orchestra_tank.png** - Marching Band Painting. `The painting shows a marching band on parade, in a frame of drumsticks and snare ropes.`
- **art/paintings/orchestra_support.png** - Concert Hall Painting. `The painting shows a concert hall with red curtains, in an ornate gold frame.`
- **art/paintings/orchestra_dps.png** - Brass Section Painting. `The painting shows a brass section shining under spotlights, in a frame of polished brass pipes.`
- **art/paintings/orchestra_siege.png** - Overture in Brass. `The painting shows a storm of brass instruments and cannon fire, in a frame made of polished trumpets and tubes.`

## Dinosaurs

Chat note: `Chunky, readable dinosaurs with bold patterns. Four-legged or two-legged as in real life.`

### Tar Pit Panorama (tank)

- **dinos_tank_1.png** - Protoceratops (tier 1). `Sheet for the Protoceratops: a small green protoceratops with a little frill and beak. Attack: a headbutt.`
- **dinos_tank_2.png** - Triceratops (tier 2). `Sheet for the Triceratops: a stout green triceratops with a big frill and three horns. Walk: heavy steps. Attack: a horn charge.`
- **dinos_tank_3.png** - Ankylosaurus (tier 3). `Sheet for the Ankylosaurus: the upgraded partner of the Triceratops: a wide brown ankylosaurus with a spiked shell and a club tail. Attack: turns and swings the club tail forward.`
- **dinos_tank_prime.png** - Armored Ankylosaur (tier 6). `Sheet for the Armored Ankylosaur: the ultimate form of the Ankylosaurus: a giant ankylosaur in riveted iron plates with a spiked steel tail ball. Attack: a crushing tail swing.`

### Fern Valley Painting (support)

- **dinos_support_1.png** - Little Honker (tier 1). `Sheet for the Little Honker: a small light-green dinosaur with a stubby red crest. Attack: a honk with sound rings.`
- **dinos_support_2.png** - Parasaur (tier 2). `Sheet for the Parasaur: an upgraded version of the Little Honker: an orange parasaur with a long curved crest. Attack: a deep honk with sound rings.`
- **dinos_support_3.png** - Herd Caller (tier 3). `Sheet for the Herd Caller: an upgraded version of the Parasaur: a teal parasaur with back plates and a tall golden crest. Attack: a rallying call with strong sound rings.`
- **dinos_support_prime.png** - Elder Crest (tier 6). `Sheet for the Elder Crest: the ultimate form of the Herd Caller: a violet elder dinosaur with a huge golden crest and tribal paint. Attack: a thundering call.`

### Jurassic Jungle Painting (DPS)

- **dinos_dps_1.png** - Raptor (tier 1). `Sheet for the Raptor: a small green raptor with orange stripes. Walk: a quick two-legged run. Attack: a leap with claws out.`
- **dinos_dps_2.png** - Allosaurus (tier 2). `Sheet for the Allosaurus: an upgraded version of the Raptor: a red-brown allosaurus with a big jaw. Walk: two-legged stalking. Attack: a wide bite.`
- **dinos_dps_3.png** - T. Rex (tier 3). `Sheet for the T. Rex: the upgraded version of the Allosaurus: a huge brown tyrannosaurus with tiny arms and a massive head. Attack: a roar and a huge bite.`
- **dinos_dps_prime.png** - Tyrant King (tier 6). `Sheet for the Tyrant King: the ultimate form of the T. Rex: a scarred black-and-red tyrant with a bone crown and glowing eyes. Attack: a bite that shakes the ground.`

### Volcano Valley Mural (siege)

- **dinos_siege_1.png** - Baby Bronto (tier 1). `Sheet for the Baby Bronto: a cute young long-necked blue-gray dinosaur with a small saddle. Attack: picks up a rock with its mouth and flings it forward.`
- **dinos_siege_2.png** - Brontosaurus (tier 2). `Sheet for the Brontosaurus: an upgraded version of the Baby Bronto: a big long-necked brontosaurus with a wooden platform on its back. Attack: whips its neck and flings a boulder.`
- **dinos_siege_3.png** - Brachiosaurus (tier 3). `Sheet for the Brachiosaurus: the upgraded version of the Brontosaurus: a towering brachiosaurus with a crewed catapult on its back. Bottom row: the catapult fires.`
- **dinos_siege_prime.png** - Titanosaur (tier 6). `Sheet for the Titanosaur: the ultimate form of the Brachiosaurus: a mountain-sized titanosaur with a stone fortress on its back. Bottom row: it rears up and hurls a giant boulder.`

### Paid reinforcement, heroes and paintings

- **dinos_paid.png** - Pterodactyl Bomber. `Sheet for the Pterodactyl Bomber: a purple-gray pterodactyl with wide wings carrying a big egg in its claws. This one flies: the top row is a hover bob and nothing touches the ground. Bottom row: it swoops and throws the egg forward.`
- **dinos_hero_melee.png** - Grog the Caveman (melee hero). `Sheet for the hero Grog the Caveman: a burly caveman with wild hair, a spotted orange fur and a stone-studded club. Attack: an overhead club smash. Grander and more detailed than the other creatures.`
- **dinos_hero_ranged.png** - Professor Fossil (ranged hero). `Sheet for the hero Professor Fossil: an excited professor in a safari hat and round glasses juggling big bones. Attack: throws a spinning bone. Grander and more detailed than the other creatures.`
- **art/paintings/dinos_tank.png** - Tar Pit Panorama. `The painting shows horned dinosaurs around a bubbling tar pit, in a frame of fossil bones.`
- **art/paintings/dinos_support.png** - Fern Valley Painting. `The painting shows a green fern valley with crested dinosaurs calling, in a frame of giant leaves.`
- **art/paintings/dinos_dps.png** - Jurassic Jungle Painting. `The painting shows a steamy jungle with a volcano behind it, in a frame of giant leaves and fossils.`
- **art/paintings/dinos_siege.png** - Tar Pit Panorama. `The painting shows a bubbling tar pit with huge bones, in a frame of cracked stone with ammonites.`

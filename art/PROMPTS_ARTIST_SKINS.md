# ChatGPT prompts: an Artist skin for every family

Same rules and look as the Artist skins in [PROMPTS_NEW_LOOKS.md](PROMPTS_NEW_LOOKS.md): 2 jobs, 26 images. Each block is one message for one ChatGPT chat. Until these are made, the game shows the placeholders of `tools/artist_skin_art.py`.

Four families are already in that older job: ART02 is Builders, ART05 Dinosaurs, ART06 Pirates and ART10 Raccoons. Fantasy, Sci-fi and Cartoon have theirs (Illuminator, Futurist, Cartoonist).

Cut each sheet with `--cols=3 --rows=3`, save it as `art/workers/<family>.png` and point `sprite` under `artist` in `data/presentation/families/<family>.json` at it.

## Family Artists, part 1

```text
Please make 13 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 13 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 9 times, in 3 columns and 3 rows, with wide empty gaps between the drawings.
- Top row, 3 walking poses: left foot forward, feet together, right foot forward.
- Middle row, 3 wild, showy brush strokes at an easel that stands just off to the right (don't draw the easel): a big sweeping stroke, a flick of the wrist high up, a dramatic jab forward.
- Bottom row, the finish: brush raised high in triumph; a deep theatrical bow; standing tall and proud with the brush held high.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size, same clothes and same colors all 9 times. Whole body and whole brush visible, nothing cut off, all drawings in a row standing at the same level.
- The brush, or whatever the character paints with, is oversized and in the right-hand side of the picture, so that the painting pose is clear at a glance. In all 9 drawings the arm and hand with the brush stay clearly apart from the body, never in front of it.
- Draw only the character and its tools. No paint trails, flying splashes, sparks or effects: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF). Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as ART11) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each character is about 60 pixels tall. Use one big, simple silhouette and 3 or 4 main colors. Detail only in the face and the tools. Don't make a whole character red, blue, pink or purple.

THE LOOK
Painted by hand in thick, matte gouache with broad, confident strokes on canvas, a little of the canvas weave showing. A wobbly dark brown painted outline. Flat colors with at most one hard-edged shadow. Funny, theatrical characters with a big head, big hands, a strong nose or snout and huge self-confidence. Every character is a completely different silhouette, but all 13 were clearly painted by the same person.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
ART11 - Robin Hue: A cheeky outlaw in a pointed moss-green hood with one long red feather and a short ginger beard, a quiver full of brushes on the back, painting with an arrow as long as a person whose tip is a brush.
ART12 - Pawcasso: A proud, scruffy brown dog on its hind legs with long floppy ears, a red beret and a cream smock covered in splashes, wagging its tail, a palette in one paw and a brush in the other.
ART13 - Al Dente: A stout, bald cook with a giant black mustache, a very tall puffy chef's hat, a white jacket and a tomato-red apron, a steaming soup bowl as the palette and a huge ladle dripping orange paint as the brush.
ART14 - The Beekeeper: A calm, round beekeeper in a wide straw hat with a short see-through veil and a cream suit with black stripes, small bee wings strapped on the back, a slab of honeycomb as the palette and an oversized honey dipper as the brush.
ART15 - Vincent Van Snow: A melancholy snowman with a long carrot nose, a blue beret, a white bandage around the head over one ear and a red scarf, thin twig arms with mittens, a palette of pale blue ice and an ordinary brush.
ART16 - The Balloon Artist: A cheerful party entertainer with orange curls, a red nose and a purple coat with big dots, three party balloons as a hat, a pink balloon dog under one arm and a long pink balloon tied to a stick as the brush.
ART17 - The Late Master: A friendly ghost, a pale lilac bedsheet with two big dark eyes, rosy cheeks and a ragged hem floating just above the ground, a purple beret, a dark gray palette and a brush with mint-green paint.
ART18 - The Maestro: A haughty old conductor with a wild mane of white hair and a small white mustache, a black tailcoat with long tails, white gloves and a red bow tie, sheet music in one hand and a baton that ends in a brush in the other.
ART19 - Claw Monet: A dignified, chubby orange tabby cat on its hind legs with a long white beard, a round straw hat and a dusty blue smock, tail curled high, a palette in one paw and a brush with pale blue paint in the other.
ART20 - The Grandmaster: A living ivory chess king with a tall crown topped by a cross, a stern face with a pointed black beard and a long robe with a checkered hem, a small chessboard as the palette and an ivory brush with black paint.
ART21 - The Sunflower: A smiling sunflower with a big brown face, thick yellow petals, a green stem body in blue gardening dungarees and leafy arms, a small watering can in one hand and a green brush with yellow paint in the other.
ART22 - The Fungi: A small, rosy mushroom person with a huge red cap with white spots, a cream face and body, brown leather shorts with braces and a green neckerchief, a pale wooden palette and a brush with red paint.
ART23 - The Prickly Critic: A grumpy, column-shaped cactus with a big black mustache, raised eyebrows, a pink flower on top and a short woven blanket with zigzag stripes over the shoulders, a palette and a brush with pink paint.

Start now with ART11.
```

| Code | Family |
|---|---|
| ART11 | archers |
| ART12 | dogs |
| ART13 | soup |
| ART14 | bees |
| ART15 | snow |
| ART16 | balloons |
| ART17 | ghosts |
| ART18 | orchestra |
| ART19 | cats |
| ART20 | chess |
| ART21 | garden |
| ART22 | mushrooms |
| ART23 | cacti |

## Family Artists, part 2

```text
Please make 13 separate images for my 2D strategy game, from the numbered list at the end.

HOW TO WORK
- One list entry = one image. Never put two entries in one image, and don't skip or change any.
- Go in list order. Make as many images per reply as you can. When you have to stop, just tell me the last code you finished. When I write "next", carry on from there until the list is done.
- Don't ask me questions and don't offer variations. If one fails, make it again before moving on.
- Follow THE RULES and THE LOOK for every image, so that all 13 clearly belong together.

THE RULES
- Each image is one square sprite sheet: the same single character drawn 9 times, in 3 columns and 3 rows, with wide empty gaps between the drawings.
- Top row, 3 walking poses: left foot forward, feet together, right foot forward.
- Middle row, 3 wild, showy brush strokes at an easel that stands just off to the right (don't draw the easel): a big sweeping stroke, a flick of the wrist high up, a dramatic jab forward.
- Bottom row, the finish: brush raised high in triumph; a deep theatrical bow; standing tall and proud with the brush held high.
- Every drawing faces RIGHT, seen from the side and slightly above. Same character, same size, same clothes and same colors all 9 times. Whole body and whole brush visible, nothing cut off, all drawings in a row standing at the same level.
- The brush, or whatever the character paints with, is oversized and in the right-hand side of the picture, so that the painting pose is clear at a glance. In all 9 drawings the arm and hand with the brush stay clearly apart from the body, never in front of it.
- Draw only the character and its tools. No paint trails, flying splashes, sparks or effects: the game adds those.
- The background is one flat solid color, bright magenta (#FF00FF). Crisp edge around the character. No ground, no cast shadow, no scenery, no grid lines.
- Write the entry's code (such as ART24) once, small, in plain black letters in the very top left corner of the background, well away from the drawings. No other text anywhere.
- In the game each character is about 60 pixels tall. Use one big, simple silhouette and 3 or 4 main colors. Detail only in the face and the tools. Don't make a whole character red, blue, pink or purple.

THE LOOK
Painted by hand in thick, matte gouache with broad, confident strokes on canvas, a little of the canvas weave showing. A wobbly dark brown painted outline. Flat colors with at most one hard-edged shadow. Funny, theatrical characters with a big head, big hands, a strong nose or snout and huge self-confidence. Every character is a completely different silhouette, but all 13 were clearly painted by the same person.

It must not look like AI art. It should look like one person with strong taste made it by hand: slight wobble and unevenness are good. No glossy highlights (unless THE LOOK asks for one), no airbrushed gradients, no glow or rim light, no 3D render look, no mobile game look, no extra gems, buckles, filigree or gold trim. If something is described as glowing, paint it in one flat pale color. Original designs only, nothing from existing games, films or shows.

THE LIST
ART24 - The Starving Artist: A skinny, hopeful skeleton with big dark eye sockets, a dark gray beret, a red neckerchief and a patched gray apron over the bare ribs, a palette and a bone with bristles as the brush.
ART25 - The Ink Ninja: A nimble ninja in a dark slate-blue outfit with only the eyes showing, a long red headband trailing behind and a red sash, a second brush on the back like a sword, a black ink pot in one hand and a bamboo brush with black ink in the other.
ART26 - Erik the Rouge: A burly viking with a horned steel helmet, a giant braided orange beard and a blue tunic with a fur collar, a round red and white shield with paint blobs as the palette and an axe with a brush at its tip.
ART27 - The Brainstormer: A lively figure whose head is a fluffy white cloud with a smiling face and one yellow lightning bolt sticking out, in a long bright yellow raincoat and red rubber boots, a small blue umbrella in one hand and a brush with blue paint in the other.
ART28 - The Deep Painter: An old-fashioned deep-sea diver with a big round brass helmet, a friendly face behind the window, a tan canvas suit, lead boots and an air hose, a goldfish bowl in one hand and a brush with sea-green paint in the other.
ART29 - The Gingerbread Artist: A gingerbread person with white icing hair, icing trim and three colored candy buttons, a tiny pink cupcake with a cherry as a hat, a big swirly lollipop as the palette and a candy cane with a pink brush tip.
ART30 - The Closet Monster: A shaggy lavender-gray monster with one huge green eye, two small cream horns, two crooked teeth and a pale belly with paint splashes, big paws, a palette and a brush with lime-green paint.
ART31 - The Mime: A dramatic mime with a white face, black diamonds over the eyes and red lips, a black beret, a black and white striped shirt with red braces, black trousers and white gloves, a white palette and a black brush with red paint.
ART32 - The Hex Painter: A crafty old witch with light green skin, a long nose, orange hair and a tall crooked dark violet hat, a robe with small yellow stars, a little bubbling cauldron as the palette and a broom dipped in green paint as the brush.
ART33 - The Speed Painter: A cocky racing driver in an orange-red overall with a white stripe and a checkered belt, a round helmet with the visor up and black gloves, a small car tire as the palette and a black brush.
ART34 - The Abstract Blob: A happy, wobbly green slime shaped like a tall drop, with big eyes, bubbles and blobs of paint floating inside the body and a pink beret, no legs, only a puddle, a palette and a brush in its stretchy arms.
ART35 - Quick Draw: A squinting cowboy with a wide tan hat, a red neckerchief with dots, a brown vest with a star and a belt with brushes and pencils in the holster, a coiled rope over one hand and a brush with orange paint in the other.
ART36 - The Peacock: A vain peacock standing upright with a deep blue body, a small crest, a red bow tie and a fan of teal tail feathers whose eyes are blobs of paint, a palette under one wing and a brush with teal paint in the other.

Start now with ART24.
```

| Code | Family |
|---|---|
| ART24 | skeletons |
| ART25 | ninjas |
| ART26 | vikings |
| ART27 | weather |
| ART28 | ocean |
| ART29 | candy |
| ART30 | monsters |
| ART31 | circus |
| ART32 | witches |
| ART33 | racers |
| ART34 | slimes |
| ART35 | cowboys |
| ART36 | birds |

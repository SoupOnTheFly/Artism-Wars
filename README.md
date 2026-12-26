# Artism Wars

A multiplayer siege game for Godot 4.8. Players own buildings; each team's
CPU owns the army. Buy a workshop, it launches troops on its own, and your
team's CPU marches them down the lane to break the enemy stronghold.

This is the **Stage 5 review build** from the design document: production, defense, assaults, up to eight seats, smarter bots, rejoin and rematch.
You are the **Artist**. Your workshops are paintings: portals that pull
creatures out of three dimensions (**Sci-fi**, **Fantasy** and **Cartoon**).
Your goal is to break the enemy **Masterpiece**.

The battlefield is drawn in **2.5D** like Warcraft III: tile terrain with
cliffs and ramps, a tilted camera and flat sprites for every creature and
painting. All art is generated placeholders for now; drop PNGs into `art/`
to replace them (see [art/README.md](art/README.md)). Pick one of three
battlefields in the lobby: **Straight**, **H** or **M**.

## Play

1. Install [Godot 4.8-stable](https://godotengine.org/download/archive/4.8-stable/) (standard build, not .NET).
2. Open `project.godot` in Godot and press Play, or run `godot --path .`.
3. Set up the match. Each team has four seats; set each to **Bot** (Easy,
   Moderate, High or Insane), **Open** (for a human) or **Closed**, or pick a
   preset: **Learn** (you vs 1 Easy bot), **Outnumbered** (you vs 4 Moderate
   bots), **Full squads** (you and 3 bots vs 4 bots on M) or **Mixed** (you and
   a friend vs Easy, High and Insane bots on H, 15 minutes). Pick a match
   length from 5 to 30 minutes, your own, or no limit: short matches bring
   more coins and weaker defenses, long ones tougher defenses, and when the
   time is up the healthier Masterpiece wins. Then:
   - **Start singleplayer**: offline, same rules as multiplayer.
   - **Host a match**: shares UDP port 7777 by default. Friends pick **Join this
     address** with your address and port, take an open seat (or **Sit here** to switch) and
     tick **I'm ready**. Press **Start match** when everyone is ready. Changing
     the map, length or seats clears ready. Playing over the internet may need
     UDP port forwarding on the host's router.

With Steam open, your name and picture come from your Steam profile (your
friends see you playing "Spacewar", Valve's test app, until the game has its
own Steam page). Without Steam, type a name in the lobby.

Bots buy like players do, one purchase per review, and never get extra coins.
Easy (every 10 s) spends a third of its coins on a tank, a DPS and a siege
painting of one family. The others pick paintings from their whole loadout that
do well against yours: Moderate (5 s) spends about two thirds and adds a
gallery, a ridge tower and tower repairs when pushed; High (2 s) spends 90% and
adds an early hero and paid troops; Insane (1 s) spends everything, opens with
three Art Galleries behind its towers, brings two early heroes and upgrades to
tier 10. Their starting family changes from match to match.

If a guest's connection drops, their income and paintings keep going and a
Moderate bot takes their seat after 15 seconds. Joining the same host again
from the same computer reclaims the seat. After a match, the host can press
**Rematch** to play again with the same seats (coins, troops and clocks reset).

Every player has their own yard behind the team's Masterpiece and their own
coins. The Masterpiece and its towers get tougher with the size of the larger
team.

### How a match works

- You start with 160 coins and earn 2 per second. Paintings cost money to
  paint and upgrade; the creatures they release are always free.
- **Build anywhere in your yard** (the open area behind your Masterpiece).
  Click a spot, then pick a painting from the list (or press its number).
  The Artist walks there and paints it.
- **Four paintings per family**: a **tank**, a **support**, a **DPS** and a
  **siege** painting, for each of the four families in your loadout. All of
  them can be painted from the start. Click a painting to **upgrade** it with
  gold (up to tier 10; a new creature at tiers 2, 3 and 6), **cancel** an
  upgrade or **sell** it for half its cost. Upgrading never pauses production.
- A family's Support carries its **signature ability**, such as Frost for the
  Snowfolk or Pack Howl for the Dogs, and it grows with every new creature.
- The Artist paints everything, also **Art Galleries**: they make no troops
  but earn more coins (up to three per player, each with
  ten tiers). When the other team has more players you may own more, so that
  both teams can have as many in total: six each in 1 against 2.
- **Defenses** (Stage 3): each side starts with six towers that fire from
  the first second: an outer and an inner tower beside the road and four
  guards around the Masterpiece. Attackers must break them in order (outer,
  then any ridge towers, then inner, then all four guards) before the
  Masterpiece can be hit. The outer tower starts at tier 3, the inner at
  tier 4 and the guards at tier 5; every tower goes up to tier 10, and hits
  at least about twice as hard as a creature of its tier.
- **Ridge towers**: click one of the five pads on your raised ridge and the
  Artist walks up the ramp to build a Lookout (120 coins), which upgrades
  along one branch: Twin Bow then Arrow Fan (more arrows) or Rock Sling then
  Boulder Tower (heavy stones). A team may have one ridge tower
  per player, and any player may build them all and upgrade any tower, so one
  of you can be the team's tower builder. Troops on the road miss one uphill shot in
  three, and melee troops must walk up a ramp to reach a ridge tower.
- **Order list**: an order given to a busy worker waits its turn (up to six).
  It is paid for when it starts, so you can plan further than your coins
  reach. Click an order in the list to take it off.
- **Paid troops** (Stage 4): once a family's siege painting stands, the
  Artist can paint that family's special siege creature for coins, such as
  the Plasma Mortar (Sci-fi, 200), Kite Battery (Fantasy, 160) or Gate
  Crasher (Cartoon, 180). At most two alive per player, and they use a troop
  slot. Once any of your paintings reaches the Sci-fi tank tier, Plasma
  Mortars carry one **special shell** that hits the best enemy painting for
  300 after the enemy inner tower falls. Paintings have HP (500/700/900 by
  tier) and are lost with no refund.
- **Heroes**: paint the **Hero Painting** (free) and it can summon a melee and
  a ranged hero for each family in your loadout (150 each, one at a time, up
  to three in the field, each only once). Heroes earn XP from nearby kills and
  level up to 100: the first ten levels come quickly (+70% HP and +40% damage
  each, stronger abilities at levels 3 and 6), later ones take longer (+20%
  and +10%). They cast their ability with mana. A fallen hero can be summoned
  again at once. The painting upgrades to tier 10: each tier makes new heroes
  arrive at a higher level (1 up to 30) and all your heroes learn faster (up
  to three times).
- Creatures have bodies: they cannot stand on top of each other, so big
  armies spread across the lane instead of stacking.
- **Opening pause**: nothing can be built, hired or bought for the first
  10 seconds (the top bar counts down); workers can already walk.
- **Workers roam freely**: right-click anywhere on the field, ridge
  included. Enemy towers shoot workers that come in range (300 HP, medium
  armor); a fallen worker drops its job (refunded like a cancel) and comes
  back at the Masterpiece 10 seconds later. Its portrait greys out with a
  countdown.
- **Paint anywhere** off the lane: no fixed plots. A painting needs open
  ground beside the (thinner) lane, off the ridge, clear of other paintings
  and towers. Troops hit enemy paintings within reach of the lane, so
  paintings near the road are at risk; the yard behind the Masterpiece is
  the safe spot.

The match HUD copies Warcraft III's bottom console: a **minimap** on the left
(click or drag to move the camera), the **selection** in the middle (portrait,
HP, progress, combat stats and abilities) and a 4x3 **command card** on the
right whose hotkeys follow its layout (**Q E R T / F G H J / Z X C V**), leaving **W A S D** free to pan the camera
(as do the arrow keys and the screen edge).
Portraits of the Artist and your heroes sit down the left edge: click one to select it,
double-click to jump the camera to it. Number keys follow the portraits:
**1** is the Artist (selected when the match starts), **2** to **4** your
heroes; press a number twice to jump there.

- Click the **Artist** (or press **B**): the card shows one **Build** button
  per family of your loadout. Pick its tank, support, DPS or siege, then click
  open ground (green circle, red where it does not fit; **Shift** keeps
  placing).
- **Left-click** selects anything (troops can be inspected, not commanded).
- The Artist's card also orders paid troops, opens the Towers page and
  paints Art Galleries and the Hero Painting (click the painting to summon
  heroes). **Right-click** walks the Artist, **V** cancels the job.
- Click a painting to upgrade or sell it, a ridge pad to build a tower, and
  any troop or hero to read its damage, attack type, armor, range, attack
  speed and abilities (hover the card for details).
- **Esc** backs out, **Tab** also selects the Artist, **Space** centers on the
  selection, **Backspace** your yard, **WASD**, the **arrow keys**, a **middle-button drag** or the screen
  edge pan,
  mouse wheel zooms.

On a client, the top bar shows **Replay check**: the client re-simulates the
host's command log and compares state hashes every second. The result
screen confirms the result and final hash match the host.

**Options** (the gear in a match, **F10**, **Esc** with nothing selected, or
the Options button on the title screen and in the lobby) has three pages:
**Audio**, **Video** and **Keys**. Every key above except Esc and Shift can
be changed there. A singleplayer match pauses while the menu is open.

**Leave match** in the same menu goes back to the lobby. A guest who leaves is
replaced by a bot after 15 seconds and can return with Join; when the host
leaves, the match ends for everyone. In multiplayer, **Surrender** starts a
30-second team vote (from the first minute on): more than half of the team's
connected players must agree, bots don't vote, and a failed vote can be
repeated after a minute.

## Develop

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd   # rule, production and determinism tests
tools/net_smoke.sh                                # host + client over localhost (PRESET=mixed: 2v3, REMATCHES=1)
tools/rejoin_smoke.sh                             # guest drops, bot takes over, guest reclaims the seat
```

Layout:

| Path | What |
|---|---|
| `data/rules/` | Prices, timings, units, damage table, AI policy (JSON) |
| `data/maps/` | Route geometry per battlefield |
| `data/presentation/` | Names, colors, shapes: swap for a new art set |
| `src/sim/` | Deterministic simulation, rule catalog, bots, match host |
| `src/net/` | ENet host/client session, snapshots, replay verification |
| `src/ui/` | Lobby, HUD and the placeholder top-down view |
| `tests/` | Headless test suites |

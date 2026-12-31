# Creature balance report (2026-12-21)

The first half is the v0.5.37 rebalance that followed this report; everything
after "How the tests work" is the original v0.5.35 baseline that led to it.
`lab_results.json` holds the v0.5.37 numbers.

## Galleries without the Art Dealer (Dec 23)

The Artist paints galleries now, so the 120 coins to hire the dealer are
gone: one gallery at tier 3 costs 470 (was 590), three cost 1,410 (was 1,530).
Whole Moderate matches after the four-role rework (v0.5.60), one side painting
a gallery early, four families, both sides:

| Gallery price | Map | Gallery first | Gallery second |
|---|---|---|---|
| 100 | Straight | won 1 of 8 | won 0 of 8 |
| 140 | Straight | won 2 of 8 | won 1 of 8 |
| 140 | U | won 3 of 8 | not run |

An early gallery loses to troops even without the dealer's fee, so the price
stays at 100. The sample is small. Income went up afterwards, see "Art
Galleries that pay off".

## v0.5.37 rebalance (Mike: fix all of it, keep the Art Dealer significant)

| Change | Data |
|---|---|
| Towers now outreach siege | siege `reach_tiles` 12 -> 11 (towers stay 12); catalog check: tower reach > siege reach + tower half size |
| Splash extra targets take half | `damage.json` splash `damage_pct` 50 |
| Galleries capped and slower | `max_per_seat` 3 (refused with "building_limit"), income 8/16/26 -> 6/12/20, upgrades 120/180 -> 150/220 |
| Ink line | Ink Mage hit 22 -> 20, Ink Dragon 36 -> 33, prime 61 -> 56; attack gap 1600 -> 1900 ms |
| Mixed paintings | build 160 -> 120, launch 6 s -> 5 s; Beacon line gap 850 -> 750 ms, Prism hit 20 -> 22, Sunburst 30 -> 34, prime 51 -> 58 |
| Sci-fi melee | Guard hit 15 -> 18, Captain 22 -> 28, prime 37 -> 47; Breacher HP 185 -> 205, hit 22 -> 25; Demolisher 270/34 -> 310/42, prime 540/58 -> 620/70 |
| Cartoon beetles | Mouse hit 7 -> 8; Beetle 185/16 -> 205/21; Iron Beetle 270/24 -> 330/34, prime 540/41 -> 660/58 |
| Fantasy piercing | Spark hit 9 -> 12, Flurry 10 -> 13, Starstorm 15 -> 21, prime 26 -> 36 |
| Abilities | War Cry 40% -> 60% haste, 5 -> 6 s, radius 4 -> 5, up to 10 allies, cooldown 14 -> 12 s; Pixie Dust 15 -> 25%; Mirage Rush 25 -> 35%; tier 6 primes keep their tier 3 ability |
| Heroes | Chalk Witch 600/28 -> 750/32, Static Kid 650/24 -> 800/28 |

Results after the change:

- **Duels**: at equal head count every troop now scores between about -0.3 and
  +0.4 at 10v10 (was -0.54 to +0.71). Splash and ranged troops still do best
  in big 25v25 fights (Ink Mage +0.49, Ink Dragon +0.28), which is intended.
- **Per coin**: mixed lines now come 20 vs 11-14 instead of 20 vs 7-12. They
  are still worse per coin (-0.2 to -0.6) but better per troop, which pays
  off once the troop cap binds.
- **Towers vs siege**: towers now shoot siege. Trickled one every 5 s, a
  tower takes 14 Jeeps, 9 Rams or 29 Page Riders (was 4 each, none lost);
  tier 3 siege still needs only 3-6, and 10 Jeeps at once still win in 5 s.
- **Art Dealer**: Dealer + one tier 3 gallery costs 590 and pays back in
  about 6.5 min (was 5). Three maxed galleries (the cap) add 6 coins/s, four
  times base income, for 1,530 coins: 2,300 extra coins by minute 10 and
  5,900 by minute 20. Still a big lever, but no longer endless.
- **Abilities** (score with minus without, 10v10): War Cry +0.05 -> +0.28,
  Pixie Dust +0.04 -> +0.09, Mirage Rush +0.12 -> +0.19.
- **Heroes**: Chalk Witch and Static Kid now beat 1-4 tier 3 troops (was 1-3).


Numbers from `tools/balance_lab.gd` running the real simulation headless.
Raw results: `docs/balance/lab_results.json`. Rerun after any data change:

```sh
godot --headless --path . -s tools/balance_lab.gd -- --out=/tmp/lab.json
```

## How the tests work

- **Duels**: two armies of one troop type each, 10v10 and 25v25, on a flat
  bare lane (no towers), 8 tiles apart, melee ranks in front. Every pair of
  non-siege troops at the same tier, both sides swapped. **Score** = share of
  own HP left minus the enemy's share: +1 is a flawless win, -1 a flawless
  loss. Tier 10 is the tier 6 creature at rank 4 on both sides.
- **Cost-scaled**: the same pairs, but each side gets troops in proportion
  to how many it makes per coin: painting cost to reach the tier, times
  launch time (basic 4 s, advanced and mixed 6 s). The cheaper line gets 20.
  Only pairs from different painting classes differ, so only those ran.
- **Towers**: 10 troops at once against one enemy outer tower (1500 HP),
  then a trickle of one troop every 5 s (like one painting) until it falls.
- **Abilities**: each ability holder's duels rerun with its abilities removed.
- **Heroes**: a level 1 hero against growing groups of one tier 3 troop.
- **Economy**: a seat plays a real Art Dealer + gallery build order with real
  commands and banks the income for 20 minutes.

Limits: flat ground, single-type armies, no ranks unless noted, no towers in
duels. Real fights are mixed, so treat these as tendencies, not verdicts.

## Headlines

1. **Siege kills towers for free.** No tower ever hit a siege troop: 4 tier 1
   Jeeps sent 5 s apart flatten an outer tower with zero losses. Cause: siege
   reach (12) is measured to the tower's footprint edge, but the tower's reach
   (12) is measured from its centre to the troop, so siege always stands
   about half a tile outside tower range. Fix: tower reach 13, siege reach 11,
   or measure both the same way.
2. **Art Galleries are far too strong.** An Art Dealer plus one tier 3
   gallery (520 coins) pays itself back in under 5 minutes and then adds
   2.6 coins/s on top of the base 2/s (+130%). There is no gallery limit, so
   it snowballs: four galleries earn 4,100 extra coins by minute 10 (base
   income is 1,200), and an all-in dealer reached 15 galleries and
   20x base income by minute 10. **Yes, the economy builder is worth it, by a
   wide margin.**
3. **Splash is the strongest stat in the game.** The top 3 at every tier
   from 2 up all have splash. In a regression over all duels, splash is worth
   as much as roughly 4.5x a unit's HP x damage. Splash hits 3 more troops,
   and lanes are packed, so splash troops deal up to 4x damage.
4. **The Ink line (Fantasy: Ink Mage, Ink Dragon) is overpowered.** It wins
   every duel at tiers 2 and 3 (8/8), at both army sizes, and per coin it
   wins every matchup by +0.9 to +1.0. It stacks splash, range, blunt damage
   and an ability.
5. **Mixed paintings are bad value per coin.** They cost twice as much as a
   basic painting (160 vs 80) and launch 1.5x slower, so they make about a
   third as many troops per coin. Rivet, Bolter and Anvil win head to head
   but only break even per coin; Beacon, Prism and Sunburst lose badly both
   ways.
6. **Tier 6 primes have no abilities.** `abilities.json` only lists tier
   1-3 unit ids, so a Captain loses War Cry and a Guard line Shield Wall when
   the painting reaches tier 6. Probably unintended.

## Too strong

| What | Evidence | Suggested lever |
|---|---|---|
| All siege vs towers | 0 losses vs any tower; tier 1 siege kills an outer tower in 4 trickled troops | Tower reach > siege reach, measured the same way |
| Art Gallery | 520 coins pay back in ~5 min, then +130% income; no limit | Cap 1-2 galleries per seat, or income ~4/8/12 per 10 s, or price rising per gallery |
| Ink Mage (t2) | 8/8 wins, score +0.66/+0.80; per coin +0.97 | Lose splash or range, or slower attack (1600 -> 2200 ms) |
| Ink Dragon (t3), prime | 8/8 wins, +0.70/+0.84; per coin +0.97; beats 10 Anvils with 20 by +1.00 | Same as Ink Mage |
| Rivet (t1) | 5/5 wins, +0.71 at equal count | Fine per coin (cost-scaled +0.03); only strong once badges are in |
| Whirlwind / Spinner (Cartoon splash melee) | top 3 every tier; per coin +0.59 to +0.69 | Mildly strong; watch it |

## Too weak

| What | Evidence | Suggested lever |
|---|---|---|
| Captain line (Sci-fi heavy slashing) | 1/8 wins at t3, t6, t10; -0.32 to -0.54; War Cry adds only +0.06 | More hit, or medium armor (heavy armor eats the blunt bonus from most top units) |
| Iron Beetle line | 1-2/8 wins, -0.44 to -0.52 | Same: heavy + no splash |
| Demolisher line | 2/8, -0.30 to -0.40; the only tier 3 troop that never kills a tower trickled | More HP or padding |
| Starstorm line (piercing ranged) | 1-3/8, -0.18 to -0.47; good only vs Sunburst | Piercing only wins vs medium armor, and few troops wear it |
| Beacon / Prism / Sunburst (mixed ranged) | per coin -0.47 to -0.75, worst in every tier | Cheaper painting or faster launch |
| Spark (t1) | 0/5 wins at 10v10 | Fine per coin (+0.25), it's cheap |
| Level 1 heroes per coin | Chalk Witch / Static Kid (420 + unlock) beat only 1-3 tier 3 troops; a tier 3 basic painting (340) makes one every 4 s | They level up and take no troop slot, so maybe fine; the Parade Marshal (beats 6-13) is the best per coin |

## What makes a unit strong

A regression over all duel scores (tiers 1-6, R² 0.87) gives the weight of
each trait, on the score scale (-1 to +1):

| Trait | Weight |
|---|---|
| Splash | **+0.87** |
| log(HP x damage per second), relative to the tier | +0.58 per e-fold (2.7x) |
| Ranged | +0.39 |
| Has an ability | +0.15 |
| Light armor | +0.15 |
| Blunt attack | +0.13 |
| Heavy armor | -0.10 |
| Padding above tier average | +0.04 per point |

So: **splash first, then raw HP x DPS, then range.** Light armor scores well
and heavy poorly because blunt is the most common attack among strong
units, and blunt is the type that beats heavy. Padding matters little
against the big hitters that win fights.

Ability value (score with minus without, 10v10 / 25v25):

| Ability | Holder | Gain |
|---|---|---|
| Chain Lightning | Ink Mage | +0.23 / +0.09 |
| Shield Wall | Guard | +0.20 / +0.23 |
| Blood Moon | Ink Dragon | +0.15 / +0.06 |
| Mirage Rush | Mirage | +0.12 / +0.10 |
| Iron Plating | Anvil | +0.11 / +0.09 |
| Pack Hunger | Whirlwind | +0.09 / +0.09 |
| War Cry | Captain | +0.05 / +0.07 |
| Pixie Dust | Echo | +0.04 / +0.05 |

War Cry and Pixie Dust are nearly worthless; Shield Wall is the best aura.

## Duels at equal head count (mean score, wins)

Tier 1 (5 opponents each)

| Unit | 10v10 | 25v25 |
|---|---|---|
| rivet (mixed) | +0.71 5/5 | +0.68 5/5 |
| flicker (mixed) | +0.30 4/5 | +0.28 4/5 |
| beacon (mixed) | -0.09 3/5 | +0.16 3/5 |
| scout | -0.12 2/5 | -0.37 1/5 |
| mouse | -0.26 1/5 | -0.41 1/5 |
| spark | -0.54 0/5 | -0.33 1/5 |

Tier 2 (8 opponents)

| Unit | 10v10 | 25v25 |
|---|---|---|
| ink_mage | +0.66 8/8 | +0.80 8/8 |
| bolter (mixed) | +0.44 7/8 | +0.38 7/8 |
| spinner | +0.25 5/8 | +0.18 5/8 |
| echo (mixed) | +0.08 4/8 | +0.01 4/8 |
| guard | -0.17 3/8 | -0.22 3/8 |
| prism (mixed) | -0.19 3/8 | -0.00 3/8 |
| breacher | -0.23 3/8 | -0.40 2/8 |
| flurry | -0.40 2/8 | -0.25 3/8 |
| beetle | -0.42 1/8 | -0.51 1/8 |

Tier 3

| Unit | 10v10 | 25v25 |
|---|---|---|
| ink_dragon | +0.70 8/8 | +0.84 8/8 |
| anvil (mixed) | +0.51 7/8 | +0.43 7/8 |
| whirlwind | +0.36 6/8 | +0.30 6/8 |
| mirage (mixed) | +0.13 5/8 | +0.05 5/8 |
| sunburst (mixed) | -0.17 3/8 | +0.01 3/8 |
| demolisher | -0.30 2/8 | -0.40 2/8 |
| captain | -0.32 1/8 | -0.41 1/8 |
| iron_beetle | -0.44 2/8 | -0.52 1/8 |
| starstorm | -0.47 2/8 | -0.30 3/8 |

Tier 6 primes (tier 10, both sides at rank 4, scores within 0.05 of these)

| Unit | 10v10 | 25v25 |
|---|---|---|
| ink_dragon_prime | +0.54 6/8 | +0.80 8/8 |
| anvil_prime | +0.44 7/8 | +0.36 7/8 |
| whirlwind_prime | +0.40 7/8 | +0.31 6/8 |
| mirage_prime | +0.14 6/8 | +0.05 5/8 |
| sunburst_prime | -0.09 4/8 | +0.02 3/8 |
| demolisher_prime | -0.24 2/8 | -0.33 2/8 |
| starstorm_prime | -0.41 1/8 | -0.18 3/8 |
| captain_prime | -0.38 1/8 | -0.51 1/8 |
| iron_beetle_prime | -0.40 2/8 | -0.51 1/8 |

Ranged troops do better in big fights (25v25), melee non-splash worse.

## Per coin (army sizes scaled to troops made per coin)

Basic-painting troops come 3:1 against mixed ones at tiers 1-3 (20 vs 7,
9 or 10), 20 vs 12 at tier 6.

| Tier | Best per coin | Worst per coin |
|---|---|---|
| 1 | scout +0.43, mouse +0.42, spark +0.25 | beacon -0.75, flicker -0.37 |
| 2 | ink_mage +0.97, spinner +0.69, breacher +0.45 | prism -0.71, echo -0.54, bolter -0.25 |
| 3 | ink_dragon +0.97, whirlwind +0.59, demolisher +0.33 | sunburst -0.66, mirage -0.48 |
| 6 | ink_dragon_prime +0.90, whirlwind_prime +0.59 | sunburst_prime -0.47, mirage_prime -0.42 |

Late in a match the troop cap (300 per seat in 1v1) binds and quality per
troop matters more than per coin, which favours the mixed lines again.

## Towers (one outer tower, 1500 HP, padding 3)

| Troop | Tier | 10 at once | Trickled, 1 per 5 s |
|---|---|---|---|
| any siege, tiers 1-3 + paid | 1-3 | 2-6 s, 0 lost | 2-4 sent, 0 lost |
| mirage_prime | 6 | 13 s, 0 lost | 6 sent, 1 lost |
| other primes | 6 | 11-19 s, 0-1 lost | 7-9 sent, 1-5 lost |
| mirage | 3 | 16 s, 2 lost | 12 sent, 10 lost |
| captain | 3 | 29 s, 2 lost | 14 sent, 6 lost |
| anvil | 3 | 31 s, 2 lost | 15 sent, 6 lost |
| iron_beetle | 3 | 27 s, 4 lost | 18 sent, 15 lost |
| whirlwind | 3 | 38 s, 6 lost | 22 sent, 18 lost |
| sunburst | 3 | 17 s, 4 lost | 60 sent, 59 lost |
| demolisher | 3 | 25 s, 5 lost | never |
| ink_dragon, starstorm | 3 | 83% damage, all lost | never |
| every tier 1-2 non-siege | 1-2 | all lost (3-91% damage) | never |

Towers do their job against regular troops until tier 3; non-siege troops
below tier 3 can't take a tower alone. Siege ignores them entirely (headline 1).

## Heroes (level 1): tier 3 troops needed to beat one

| Hero (cost) | anvil | captain | demolisher | ink_dragon | iron_beetle | mirage | starstorm | sunburst | whirlwind |
|---|---|---|---|---|---|---|---|---|---|
| chalk_witch (420) | 2 | 2 | 2 | 3 | 2 | 1 | 3 | 2 | 2 |
| static_kid (420) | 2 | 2 | 2 | 3 | 2 | 1 | 3 | 3 | 2 |
| hall_monitor (420) | 4 | 4 | 3 | 5 | 4 | 3 | 5 | 3 | 4 |
| gear_queen (700) | 5 | 5 | 5 | 8 | 5 | 3 | 7 | 6 | 6 |
| parade_marshal (700) | 9 | 10 | 8 | 10 | 9 | 6 | 11 | 6 | 13 |

Mirage (fast, hasted slashing) is the best hero killer.

## Economy: Art Dealer and galleries

Base income is 2 coins/s (1,200 by minute 10). Dealer 120, gallery 100,
upgrades 120 and 180; a gallery pays 8 / 16 / 26 coins every 10 s.

Gallery income banked (real commands, greedy spending from 160 start coins):

| Plan | Coins spent | Gallery coins by min 5 | min 10 | min 20 |
|---|---|---|---|---|
| Dealer + 1 gallery, tier 1 | 220 | 208 | 448 | 928 |
| Dealer + 1 gallery, tier 3 | 520 | 554 | 1,334 | 2,894 |
| Dealer + 2 galleries, tier 3 | 920 | 852 | 2,412 | 5,532 |
| Dealer + 4 galleries, tier 3 | 1,720 | 1,028 | 4,138 | 10,378 |
| All-in (stopped at 15) | 6,120 | 1,028 | 9,156 | 32,556 |

- Payback: about 5 minutes for the dealer plus the first gallery, then
  about 2.6 minutes for each further tier 3 gallery (400 coins for
  2.6 coins/s).
- A tier 3 gallery earns the price of a basic painting every 31 s.
- The only risk is going without troops while the economy grows; galleries
  sit inside the walled grounds, so they are rarely reachable early.
- To target a ~7 minute payback for the whole chain, tier 3 should earn
  about 12 coins per 10 s, or keep the income and cap galleries per seat.

## v0.5.44 Ghosts, Bees and Dogs evened out (Mike: make sure everything equals out)

Round robin after the family builders were removed, each family alone, wins
of 24 (a draw counts half), Moderate bots:

| Family | Straight, seed 1 | U, seed 2 |
|---|---|---|
| Archers | 16 | 14 |
| Pirates | 14 | 16 |
| Bees | 14 | 15 |
| Soup | 16.5 | 12.5 |
| Sci-fi | 16 | 12 |
| Snowfolk | 14.5 | 13 |
| Ghosts | 12 | 14 |
| Balloons | 11 | 11 |
| Cartoon | 9 | 12 |
| Fantasy | 10 | 10 |
| Dinosaurs | 7 | 12.5 |
| Orchestra | 9 | 10 |
| Dogs | 10 | 9 |

- **Ghosts** (were 6 and 8): troops +8% HP, +5% hit.
- **Bees** (were 19 and 19): badgers -7% HP and hit and one every 5.5 s
  instead of 5; flying siege -6% HP, -4% hit.
- **Dogs** (7 and 4 in the round robin): troops +7% HP, +5% hit, siege +10%
  hit. Their row is a rerun after that change; the other rows were played
  against the weaker Dogs.
- One seed per map. A two-win gap means nothing: weakening the Bees' badgers
  once moved them from 16 to 20 on U.

## v0.5.61 family abilities for the other drawn roles (Mike)

Any drawn creature may carry a family's ability. Tank, DPS and siege pay for
it with stat points and get part of a Support's strength. Change in the
score of mixed fights (`--only=spells --role=ID`) against the even spread
without one, the points taken off evenly:

| Role | Cost, strength | Tier 1 | Tier 3 | Tier 6 |
|---|---|---|---|---|
| Tank | 3 points, 60% | -0.02 to +0.08 | -0.11 to +0.10 | -0.11 to +0.10 |
| DPS | 2 points, 80% | -0.05 to +0.10 | +0.04 to +0.10 | +0.07 to +0.12 |
| Siege | 1 point, 60% | +0.02 to +0.05 | see below | -0.02 to 0.00 |

- DPS at 3 points and 60% lost 0.04 to 0.19 everywhere.
- Healing is the weak end for tanks: these armies' Supports heal already, and
  auras of one kind don't stack. Speed bursts (Dogs, Pirates) are the best.
- The siege test at tier 3 only just brings the tower down, so any lost point
  of attack speed reads as -0.69 there. Tiers 1 and 6 are the ones to go by.
- Not tested: whole matches, and all four roles carrying different abilities.

## v0.5.52 support spells for the player-made family (Mike)

A Support picks one spell for free. Its stats stay as they were, already
well below the DPS painting's. Mixed armies of 12 to 15 troops
(`--only=spells`), change in the fight's score against Mending (+0.10 is
about a tenth of an army's health):

| Spell | Strength, tier 1 / 2 / 3 / 6 | Tier 1 | Tier 3 | Tier 6 |
|---|---|---|---|---|
| Mending | heals 4 / 7 / 10 / 14 a second | 0 | 0 | 0 |
| Shield | blocks 2 / 3 / 4 / 6 a hit | +0.04 | +0.10 | +0.07 |
| Haste | 18 / 20 / 22 / 24% faster | 0.00 | +0.07 | +0.11 |
| Lifesteal | 35 / 40 / 45 / 50% of hits | -0.07 | +0.02 | +0.07 |
| Rally | 32 / 33 / 34 / 36% faster, 6 s of every 12 | 0.00 | +0.07 | +0.08 |
| Frost | 35 / 38 / 41 / 45% slower for 3 s | -0.05 | 0.00 | +0.06 |
| No spell | | -0.13 | -0.10 | -0.08 |

Not tuned against the other families, which are about to be rebuilt.

## v0.5.43 stat points, four families, no family builders (Mike)

The player-made family has stat points (`points` in
`data/rules/families/custom.json`): base 3 per stat, at most 5, percent per
point below. Small mixed fights (`--only=points`) value one point of each
stat about the same; whole bot matches (`--only=league`) set the final steps.

| Painting | Percent per point |
|---|---|
| Tank | health 7, damage 9, attack speed 9, armor 13 |
| Support | health 14, damage 9, attack speed 9, healing 20 (spell power since v0.5.52) |
| DPS | health 12, damage 12, attack speed 12, range 6 |
| Siege | health 10, damage 5, attack speed 5 |

Matches won of 26, Moderate bots, both sides, Straight unless noted:

| Setup | Wins |
|---|---|
| Tank painting only, even / all attack / all toughness | 14 / 16 / 15 |
| Tank + DPS against 13 pairs of families, even points | 20 (U: 20) |
| same, all attack in every role / all toughness and range | 14 / 21 |
| Tank + support against the same pairs | 18 |
| Existing pairs in the same matches: Sci-fi + Fantasy, Dogs + Archers | 19 (U: 18), 18 |

- **DPS or support without tanks is weak** (about 8 and 10 to 14 of 26 alone),
  as for any back row.
- **Range is worth far more in matches than in small fights**: at 16% a point,
  health plus range won 21 of 26 for DPS alone and all attack 4.
- **Siege attack** at 7% a point won 24 of 26: siege is rarely hit, so its
  health is worth little.
- Tank move speed changed nothing at all, so the tank has armor instead.
- Not tested: H, M and S maps, tier 10, more than one seed per setup.

Removing the family builders changed everyone's pace. Round robin, each
family alone, wins of 24, Straight, seed 1: Bees 21, Archers 17, Soup 16,
Balloons, Sci-fi and Snowfolk 13, Pirates 12, Fantasy, Cartoon, Dogs and
Orchestra 9, Dinosaurs 8, Ghosts 6. Bees also won 21 with seed 11 and on U, so
their badgers lost about 5% HP and hit: now 19 on both maps, still the top.
Ghosts fell from 16. Both were fixed in v0.5.44.

## v0.5.40 badgers for the Bees (Mike: a ground troop option)

The Bees have a second troop painting, the Badger Burrow Landscape: honey
badgers that walk the road, launched every 5 s instead of 3. Bees alone
against every other family, both sides, two Moderate bots, seed 11:

| Bees, wins of 24 | Straight | U |
|---|---|---|
| Before (flyers only, v0.5.39) | 9 | 0 |
| First badgers (180 HP / 11 hit at tier 1), hive painted first | 9 | 0 |
| 210 / 14, badgers painted first | 19 | 20 |
| Shipped: 195 / 13, badgers painted first | 15 | 18 |

- Bots now paint the troop painting they have fewest of, and start with the
  one that walks: ground troops hold the road and escort the flying siege.
  Families with one troop painting play exactly as before.
- Equal-cost duels against the starters: badgers -0.13 to +0.13 per tier.
- A player who paints only the hive on U still meets the old problem.
- H, M and S are not tested, and seeds change little (see below).

## v0.5.39 family rebalance (Mike: fix whatever was too strong or weak)

A full round robin: every family alone against every other, both sides, two
Moderate bots, 24 matches per family. Wins (a draw counts half):

| Family | Straight, before | Straight, after | U, after |
|---|---|---|---|
| Pirates | 20 | 12 | 17 |
| Sci-fi | 19 | 16 | 16 |
| Archers | 17 | 15 | 12 |
| Ghosts | 15 | 16 | 18 |
| Balloons | 13 | 10 | 13 |
| Soup | 12.5 | 14 | 10.5 |
| Bees | 11 | 9 | 0 |
| Dogs | 10.5 | 9 | 7 |
| Orchestra | 10 | 9 | 12 |
| Dinosaurs | 10 | 11 | 11 |
| Snowfolk | 9 | 13 | 12.5 |
| Fantasy | 6 | 10 | 12 |
| Cartoon | 3 | 12 | 15 |

What changed, and why it worked:

- **Siege that shoots troops.** Siege opens fire from 11 tiles, so a pile of
  it wins the lane. Sci-fi, Pirate and Archer siege now hit for about a fifth
  less but have a higher building multiplier, so towers fall as before; they
  also have 5-12% less HP. Cartoon siege got the opposite trade.
- **Small fast hits against padding.** Flurry, Starstorm, Spinner and
  Whirlwind barely scratched a Guard (padding 6 plus Shield Wall). They now
  hit about 50-65% harder and 33-40% slower.
- **Sci-fi**: Guard line -6% HP, -10% hit; Shield Wall 3 -> 2.
- **Fantasy**: Spark +8%, siege HP +25%. **Cartoon**: HP +8-13%, Mouse hit 8 -> 9.
- **Archers** -8-15% hit, **Pirates** -4-5%, **Ghosts** -3% hit. **Dogs**,
  **Snowfolk**, **Orchestra**, **Bees** +3-5%.
- **Flying siege on bent maps** flies above the road while its side has ground
  troops. It used to cut straight across, reach the towers alone and die:
  on U with the new stats Sci-fi won 4.5 of 24 and Balloons 2.5.

Still open:

- (Answered in v0.5.40.) **Bees lose every match on U when played alone**: all their troops fly, cut
  across and reach the towers in ones and twos. With a ground family beside
  them their siege has an escort, but their fighters still cut across.
- **Bot difficulty**: High beats Easy in only 3 of 8 starter mirror-loadout
  matches, before and after this change. All difficulties buy the same things
  for the first five minutes, and most matches end by minute seven, so the
  families decide it. A second early painting made High worse (1 of 8).
- Bots repeat themselves, so these are tendencies, not win rates.
- Rerun one pair: `tools/balance_lab.gd -- --only=league --family=A --foes=B,C --map=u`.

## The ten unlockable families (v0.5.38, before that rebalance)

Experiment `league`: two Moderate bots with one family each on Straight,
both sides, seeds 11 to 13. Wins / matches of the row against the column.
Seeds change very little, so read each cell as about two different matches,
not six. Soup was retuned after the runs and has seed 11 only.

| Family | Fantasy | Cartoon | Sci-fi |
|---|---|---|---|
| Archers | 3 / 6 | 6 / 6 | 3 / 6 |
| Dogs | 6 / 6 | 5 / 6 | 0 / 6 |
| Soup | 0 / 2 | 2 / 2 | 2 / 2 |
| Bees | 6 / 6 | 6 / 6 | 0 / 6 |
| Snowfolk | 0 / 6 | 3 / 6 | 6 / 6 |
| Balloons | 6 / 6 | 6 / 6 | 0 / 6 |
| Ghosts | 6 / 6 | 6 / 6 | 0 / 6 |
| Pirates | 6 / 6 | 6 / 6 | 0 / 6 |
| Orchestra | 6 / 6 | 6 / 6 | 0 / 6 |
| Dinosaurs | 3 / 6 | 6 / 6 | 0 / 6 |
| Sci-fi | 6 / 6 | 6 / 6 | - |
| Cartoon | 6 / 6 | - | 0 / 6 |
| Fantasy | - | 0 / 4 | 0 / 4 |

- Alone, Sci-fi is the strongest starter and Fantasy the weakest. That was
  so before this change, and a loadout of three hides most of it.
- Soup sits on a knife edge: Warm Broth at 5 HP per second instead of 4 took
  it from losing most matches to winning nearly all. Healing auras need the
  smallest steps of any stat.
- Rerun: `tools/balance_lab.gd -- --only=families,league --family=ID --seed=N`.

## Four roles per family (v0.5.60)

Every family became one tank, one support, one DPS and one siege painting.
Families were first evened out in army fights, then checked with whole
matches: Moderate bots with one family each, all 91 pairings once per map.
Share of the match won (a quick win counts 1, a slow one closer to a half).
"Before" is v0.5.60 (seeds 31 and 32), "after" the follow-up that lifted the
weak families (seeds 51 and 52, with the new gallery numbers):

| Family | U before | Straight before | U after | Straight after |
|---|---|---|---|---|
| Soup | .77 | .63 | .68 | .68 |
| Orchestra | .68 | .61 | .72 | .65 |
| Pirates | .73 | .78 | .60 | .51 |
| Dogs | .60 | .80 | .60 | .55 |
| Snowfolk | .56 | .59 | .59 | .47 |
| Player-made | .53 | .47 | .58 | .58 |
| Archers | .64 | .55 | .53 | .58 |
| Cartoon | .25 | .40 | .51 | .37 |
| Fantasy | .41 | .51 | .45 | .49 |
| Balloons | .67 | .54 | .42 | .62 |
| Sci-fi | .34 | .44 | .39 | .38 |
| Dinosaurs | .22 | .17 | .38 | .33 |
| Ghosts | .43 | .33 | .33 | .39 |
| Bees | .17 | .19 | .23 | .41 |

- Matches last about five minutes. Melee families often win the first clash
  and then lose the long fight: their troops run out while the other side's
  shooters pile up. More HP for tanks and melee DPS is what helped.
- Bees stay weak on U, where their DPS flies ahead of the army.
- Rerun: `tools/balance_lab.gd -- --only=league --foes=all --one-way
  --map=u --seed=N --shard=I/4`.

## Art Galleries that pay off (Dec 23)

Moderate bots, the same family on both sides, all 14 families; one side
paints galleries early. Tier 1 now pays 12 coins per payout (was 6), tiers 2
and 3 pay 18 and 25 (12 and 20), and those upgrades cost 110 and 170 (150
and 220). The price stays 100 and the limit three per seat.

| Early galleries | Map | Won of 14 |
|---|---|---|
| Old numbers: one after two paintings | Straight | 3 |
| One after two paintings | Straight | 7 |
| One after two paintings | U | 7 |
| Three after two paintings | Straight | 5 |
| Two after three paintings | U | 6 |
| One after a single painting (income 12/17/22) | Straight | 3 |

- So a gallery is a real choice once two paintings protect it, and greed
  still loses.
- Rerun: `tools/balance_lab.gd -- --only=galleries --after=2 --galleries=1
  --map=u --seed=N`.

## Bot levels (v0.5.78, Mike: a bot must not beat its superiors)

`tools/bot_ladder.gd`, 1v1, families drawn as in the lobby, both sides of
the map. Before, all levels bought the same things for five minutes and the
family draw decided: Moderate won 4 of 4 against High on Straight.

| Final numbers, except as noted | Straight | U, H, S, M | 2, 3, 4 lanes |
|---|---|---|---|
| Insane beat High | 8 of 8 | 8 of 8 | 6 of 6 |
| High beat Moderate (62%, picking) | 4 of 4 | 2 of 2 (S) | 6 of 6 |
| Moderate (62%, picking) beat Easy | 12 of 12 | 2 of 2 (S) | 10 of 10 |
| High beat Moderate (65%, one family) | 8 of 8 | 8 of 8 | 6 of 6 |
| Moderate (65%, one family) beat Easy | 8 of 8 | 8 of 8 | 3 of 6 |

- The last change (Moderate picks its paintings) came after the 3 of 6, so its
  rows are smaller. Teams of bots were not measured.
- Budget alone does not do it: with one build for all, a level spending 60%
  still beat one spending 100% when it drew Soup against Snowfolk.
- What helps most: picking paintings that trade well (range counts for a
  lot), more troop paintings before siege, and for Insane three galleries
  after the first painting. Winning early is no use without siege: the troops
  walk into the towers and the other side snowballs.
- Not a guarantee: a few dozen matches per step. Rerun after stat changes.

## Galleries to tier 10, more for the smaller team (Dec 24)

Tiers 4 to 10 pay 33, 43, 55, 69, 85, 103 and 124 coins per payout and cost
240, 320, 420, 530, 660, 800 and 1,000, so each pays itself back in 5 to 8
minutes. A seat of the smaller team may own as many as its share of the
larger team's total, rounded up: 6 in 1v2, 12 in 1v4, 5 in 2v3, 4 in 3v4.

- Calculated, all coins into three galleries and never into troops: 15 coins
  a second at minute 5, 31 at minute 10, 39 from minute 15 (tier 3: 9.5).
- Early galleries after two paintings, Moderate mirror matches on Straight,
  seed 71, 13 of the 14 families (Cartoon was cut off by the time limit): one
  gallery won 7 of 13, three won 7 of 13. Still a choice, not a must.
- One High bot against two High bots lost all 4 matches in 3 to 4 minutes
  before painting a gallery, with or without the higher limit. The limit
  helps a side that survives the opening; it does not replace defending.

## Towers with ten tiers and stronger starts (Dec 24)

Outer towers start at tier 3, inner at 4, guards at 5, all go to 10. Damage
per second against the average troop of the same tier: lane towers about 2.7
times, guards 2, ridge towers 1.9 to 3.

- Moderate and High stalled at the stronger towers (3 of 18 matches had no
  winner after 25 minutes). 20% or 35% less tower HP did not help; one early
  gallery after three troop paintings did, with Moderate spending 72% and High
  90%. Then the higher level won 12 of 12 on Straight and Two Lanes, in 5 to
  17 minutes (they took 4 to 10 before).
- 4v4, one seat buying only towers and three opening with galleries: all of
  the team's towers stood for 4 to 8 minutes against four High bots (3
  matches; the team won the one that was played to the end).

## Bot levels again, and match lengths (v0.5.83)

After the ten-tier towers, 150-coin heroes, ten-tier galleries and 1200 troops
per team, the higher level won 39 of 42 1v1 matches on v0.5.82. Insane lost by
reaching the Masterpiece and then spending on siege upgrades while its troops
ran out. Now: Insane plans 12 troop paintings and two early heroes, High 8 and
one, Moderate spends 68% and paints siege as soon as it reaches the towers,
and bots that pick their paintings raise troops before siege.

| Won by the higher level | 1v1 | 2v2 | 4v4 (Straight) |
|---|---|---|---|
| Insane against High | 18 of 18 | 4 of 4 | 2 of 2 |
| High against Moderate | 28 of 28 | 8 of 8 | 2 of 2 |
| Moderate against Easy | 28 of 28 | 8 of 8 | 3 of 3 |

The 1v1 matches cover all eight maps. Moderate's last change (siege at the
towers, up to 6 paintings) came after 18 of the 28, 4 of the 8 and 4 of the 5
matches in its rows.

| Match length in minutes | 1v1 | 2v2 | 4v4 |
|---|---|---|---|
| Insane against High | 5 to 15 | 5 to 13 | 6 to 10 |
| High against Moderate | 5 to 14 | 6 to 9 | 7 |
| Moderate against Easy | 7 to 17 | 14 to 20 | 20 (37 and 38 before Moderate's last change) |
| Equal levels, one family draw | 6 to 12 | not run | not run |

- Moderate reaches Easy's inner towers early and then takes long to break them,
  so those matches are the longest.

## Flyers skip the road (Dec 26, v0.5.99)

Every flyer flies straight on U, S and M, siege included. No stats changed:
flyers are one part of a loadout, not a family that wins alone (Mike). Checked
with Moderate mirror matches of one family where one side's painting of a role
made another family's flyers instead, six families, both sides of the map:

| Swap | U | M |
|---|---|---|
| Ground siege for the Balloons' flying siege | won 8 of 12 | won 8 of 12 |
| DPS for Soup's flying DPS | won 4 of 12 | not finished |
| DPS for the Bees' flying DPS | won 5 of 12 | not run |

Alone, Bees and Soup lost all their matches on M. Bot ladder with all of the
Dec 26 changes, 3 seeds, both sides, Straight and M: the higher level won 36
of 36 (easy, moderate, high, insane, neighbours only).

## 20 more families and new abilities (Dec 26)

Every new family plays an ability no other family has. Numbers are Claude's,
from these checks; "same kind, same numbers" still holds.

**Support abilities** (`--only=spells`, the player-made Support, score against
Mending, average of tiers 1, 3 and 6). No ability at all scores -0.14.

| Range | Abilities |
|---|---|
| -0.05 to 0 | Lifesteal, rescue (Candy), sunder (Slimes), snare (Garden) |
| 0 to +0.05 | Shield, haste, rally, guardian (Cats), thorns (Cacti), mark (Chess), poison (Mushrooms), daze (Circus), ward (Ocean), might (Vikings), chain (Weather), farewell (Birds), dread (Witches) |
| +0.05 to +0.08 | Frost, dodge (Ninjas), volley (Cowboys), raise (Skeletons), fear (Monsters) |

Tower breaking (Builders), coins (Raccoons) and walking speed (Racers) do
nothing in this duel, they only show in whole matches. Mending and lifesteal
were too weak next to the new ones and went up (mending 4/7/10/14 to
6/10/15/22 a second, lifesteal 35-50% to 45-50%).

**Hero abilities.** Ready-made and drawn heroes now share one table per side.
Before, a ready-made Drum Roll was far stronger than any other hero ability
(28% damage and 40% speed at level 6; the drawn one 7% and 17%), and a
ready-made stun much weaker than the drawn one.

**Families.** A quick check of whole families (`--only=mixes`: tank, support
and DPS troops made in the same time, no economy) and Moderate league matches,
one family each, both sides in turn. The league does not follow the quick
check: Archers lose most duels and win most matches, Dinos the reverse, so
the league decided.

| League round | New families won |
|---|---|
| Straight, against Archers, Dinos, Pirates | 31 of 60 |
| U, against Ghosts, Snow, Cartoon | 38 of 60 |
| Straight, last round, against Archers, Dinos, Cartoon | 29 of 60 |

The first two rounds were played before the crowd fix of v0.5.105 and before
the last changes, the last round on top of both, except that Builders and
Ninjas (3 of 14 and 6 of 18 over the rounds so far) were raised again after
it. On Straight Builders then won 4 of 8 against eight older families; Ninjas
won 4 of 5 and were taken back a little, which was not played again.
Against the new families the older ones moved closer together: Archers from
winning 16 of 20 to 13 of 20, Dinos from 2 of 20 to 6 of 20, Cartoon from 3 of
20 (on U) to 12 of 20 (on Straight). Archers are still the strongest and
Dinos the weakest of those measured. A family has only 3 matches a round, so
one family's own share is a rough number.

## 20 more families (Dec 29)

Zombies, Vampires, Appliances, Games, Disco, Pajamas, Turtles, Cavemen,
Fireworks, Scientists, Doctors, Safari, Ants, Outer Space, Sports, Movies,
Office, Fast Food, Ancient Egypt and Fruits, each with a Support ability no
other family has. Themes and numbers are Claude's.

**Support abilities** (`--only=spells`, against Mending, tiers 1, 3 and 6):
all 20 land between about -0.05 and +0.11; no ability at all scores -0.12.

**Whole families** (`--only=mixes`, against 12 older families, before the
final changes): the new ones between -0.37 and +0.41, the older ones between
-0.66 (Archers) and +0.69 (Ghosts).

**Towers** (`tower_lab.gd`): the new ones between -28 and -18, the older ones
between -28 and -16. Six of the new ones were changed to get there. The
Mushrooms' tower went from 75 to 77% damage, because the average troop of
tier 2 got a little stronger.

**Whole matches** (Moderate bots, one family each, both sides in turn). The
older families played the same opponents, as a yardstick.

| Map and opponents | New families won | Older families won |
|---|---|---|
| Straight, against Dogs, Cats, Vikings | 48 of 120 | 15 of 36 |
| U, against Archers, Dinos | 31 of 80 | 9 of 24 |

The opponents are strong ones, so under half is normal for everyone. The
older yardsticks were Chess, Garden, Monsters, Ninjas, Ocean and Witches on
Straight, and Cats, Cowboys, Garden, Ninjas, Ocean and Witches on U. They
spread from Chess (0 of 6) to Ninjas (6 of 6) on Straight, so one family's
own share is a rough number.

Raised after losing too much: Cavemen, Pajamas, Safari, Turtles, Ants, Games,
Doctors, Disco, Movies, Appliances. Lowered: Vampires (8 of 10 before, 3 of 4
after). Ranged heroes with a fear spell (Movies, and drawn ones) now cast as
far as they shoot, 11 tiles instead of 7, like every other ranged hero.

The table is from before those last changes.

**Shooters and their opponents.** Appliances, Disco, Games, Movies and the
older Witches (DPS that shoots 7 tiles) first looked weak on bent maps, but
with the opponents swapped the map made no difference: against Archers and
Dinos they won 2 of 20 on Straight, against Dogs and Vikings 17 of 20 on U.
Archers outreach them and Dinos live through their shots, while fast light
melee falls to them. Against six more older families on U (Snow, Ghosts,
Ocean, Ninjas, Garden, Pirates) Disco won 8 of 12, Games 7, Appliances 4,
Movies 3 and Witches 2. The DPS of those last three got about 12% more damage
and then won 5 of 12 each. Nobody of the five beat Ghosts (0 of 16), who are the
strongest family in the quick check too.

## Ghosts dodge, Witches hex (Dec 30, v0.5.134)

Mike's idea: every Ghost dodges 10% of all attacks by itself, and their
Support, which used to let friends drain life, adds 12/14/16/18% for everyone
nearby. The Witches' Support, which used to weaken enemies by 12-18%, now
hexes up to 10 enemies every 5 seconds, who miss 20/22/24/26% of their attacks
for 5 seconds. Dodging and missing add up, to at most 75%.

| | Before | After |
|---|---|---|
| Ghosts alone, Moderate bots on Straight, 12 older families, both sides | 21 of 24 | 22 of 24 |
| Witches alone, the same | 7 of 24 | 7 of 24 |
| Ghosts as one of four families, Insane bots, the same 42 matches (8 minutes at most) | 10 won, 9 drawn | 10 won, 9 drawn |
| Another family in the Ghosts' place in those matches | 19 won, 7 drawn | |
| Ghosts and Witches together with two others, every painting in turn | | 5 won, 1 drawn of 14 |

As a spell in a mixed army (against Mending): the aura +0.02/+0.07/+0.12 at
tiers 1/3/6, the hex +0.08/+0.09/+0.13, both at the top of the usual range. A
hex on 4 enemies at 30-40% was +0.07/+0.14/+0.22 there and still won only 5 of
24 matches: in big armies the number of enemies counts more.

**More built-in dodge** (v0.5.135; Mike: raise it until they win about half as
one of four families). Insane bots, 8 minutes at most, a draw counts half:

| Built-in dodge | One of four, first 42 matches | One of four, 40 new ones | Only Ghosts painted, against four families (16) | Alone, simple test (24) |
|---|---|---|---|---|
| 10% | 35% (10 won, 9 drawn) | | 1 won, 10 drawn | 22 won |
| 20% | 32% (8, 11) | | see note | |
| **30%** | 44% (14, 9) | 51% (16, 9) | 13 won, 2 drawn | 24 won |
| 33% | | 54% (17, 9) | 16 won | 24 won |
| 40% | 62% (23, 6) | | | |

30% wins 48% over all 82 matches. A loadout makes only about a quarter of its
troops Ghosts, so what lifts it to half makes an army of nothing but Ghosts
very strong. Note: at 20% only Ghosts won 9 and drew 6 of 16.

**Too many Ghosts** (v0.5.136; Mike: keep 30%, weaken armies of nothing but
Ghosts). Once more than 66% of a player's troop paintings are Ghosts, their own
dodging falls evenly, to 10% when all of them are. The first four Ghost
paintings never count against it, and the Support's aura is untouched. The
same matches as above:

| | 30% without the rule | With it |
|---|---|---|
| Only Ghosts painted, against four families (16) | 88% (13 won, 2 drawn) | 53% (4 won, 9 drawn) |
| Ghosts as one of four families (82) | 48% (30 won, 18 drawn) | 46% (28 won, 20 drawn) |

35 of those 82 had at most four Ghost paintings, so the rule could not touch
them; their results were carried over and only the other 47 played again.

## Families that counter each other (Dec 30, v0.5.137)

Mike's idea: families should have matchups they win and matchups they lose, so
that a draft is about more than taste. Every ready-made family is now one of
five kinds, and five new families each bring a Support aura against one kind:

| Kind | Weak to | Edge, share of fights won |
|---|---|---|
| Slippery (Ghosts, Ninjas, Witches, Movies) | Detectives | +28 and +45 points |
| Shielded (Dinos, Cartoon, Turtles, Ocean, Knights) | Miners | +34 and +39 |
| Flyers (Bees, Birds, Vampires, Soup, Balloons) | Farm | +12 |
| Rushers (16 families) | Firefighters | +15 and +14 |
| Shooters (the other 28) | Knights | +7 and +7 |
| | Ninjas (as they were) | +5, +5 and +10 |

"Edge" is `tools/loadout_lab.gd --only=counters`: armies of four families
fight with the counter or a plain family on one side, and with two or three
families of the kind or plain ones on the other. The edge is what the counter gains
on top of its gain against plain families. 60 to 100 armies each, so about 5
points of noise; the Hospital, no counter to anything, got 0. The first figure for
Detectives and the Farm's are with two families of the kind on the other side,
the rest with three: a team with one of them feels a good deal less.

**Older families that looked like counters were not.** Measured the same way,
34 pairs, such as Weather, Cowboys and Space against slippery families, splash
(Candy, Fireworks, Pirates) against swarms, or Snow, Garden and Cacti against rushers,
stayed within the noise or did not hold up in a second run (Bees). Only Ninjas
against shooters held up in every run, so only they are named in the draft. Swarms were dropped as a kind.

**General strength.** Miners first gained 32-37 points against everybody, with
24-30% of the armor ignored; at 12-18% they gain what the Cavemen do, whose
numbers they share (+24-26 against +24: army fights overrate melee families).

Whole matches (Insane bots, 8 minutes at most, Straight and S): loadouts with
three of the five new families and one other against four random families won
13, drew 4 and lost 7 of 24, about 63%. That is within what 24 matches can
say about an even fight, but look here first if the new families feel strong.

## Eight kinds, two answers each (Dec 30, v0.5.139)

Mike's first draft with matchups: "out of the 12 families, like, 9 or 10 of
them were weak to ninjas. I got ninjas", and nobody was good against them. So
it was: 28 of the 58 families were one kind, shooters, which Ninjas and Knights
beat, and only Detectives beat Ninjas. This replaces the five kinds above. Now
each of eight kinds (5 to 9 families) beats two others and loses to two, and
ordinary hits on a kind that is beaten do 25% more. The auras of the five
counter families stay as they were.

Family drafts between a team that picks answers to the other's picks and one
that picks blindly (`tools/loadout_lab.gd --only=drafts`, 240 army fights, the
same for each row; the first team ends up with 5 more matchups won than lost):

| Extra damage | Fights won |
|---|---|
| none | 51% |
| **25%** | 65% (61% in 150 others, which gave 59% without) |
| 40% | 69% (65% in those others) |
| 60% | 74% |

## Tags: Undead and Holy (Dec 31)

`loadout_lab.gd --only=counters --counter=holy --against=ghosts,skeletons,zombies,vampires
--scale=2`, 100 army fights per number (about 10 points of noise). One family of
a mixed loadout is Holy or a random one:

| Undead families on the other side | with a random family | with Holy |
|---|---|---|
| 0 | 63-64% | 52-55% |
| 1 | 48% | 56% |
| 2 | 35% | 53% |

What was tried before: the same bonus on Holy's own troops only (25%) was hardly
felt, a bonus for the whole army of 30-60% was. A Support with nothing but the
bonus was dead weight elsewhere, so it mends a little too. A "Human" tag would
cover 22 of 58 families and 86% of random loadouts, so its counter would nearly
always be right.

**Four undead families together** win 90-97% of the army fights against random
loadouts, but not whole matches (Insane bots, 10 minutes at most, Straight and S): 6 wins, 2 draws and 8 losses of 16.

## Eight tags, eight elements, Electric and Dragons (Dec 31)

Every ready-made family now has one of eight tags, each beats one other, and 16
of the 61 have an element that is strong against one tag. To leave room for
that, a kind beats one other kind instead of two. A family beats 8 to 20 of the
60 others and loses to 9 to 17.

- **Drafts** (`loadout_lab.gd --only=drafts`, 160 army fights): the team that
  picks answers wins 59%, against 61-65% before. The goal is about 60%.
- **Whole families** (`balance_lab.gd --only=mixes`): Dragons +0.36, Electric
  -0.19; all families lie between -0.71 (Archers) and +0.64 (Ghosts).
- **Heroes** (`loadout_lab.gd --only=heroes`, melee and ranged at level 1, no ability -0.01
  and -0.07): chain +0.11 (other melee kinds +0.06 to +0.17), Lightning Storm
  +0.02 (other ranged kinds -0.01 to +0.12).
- **Drawn ranged hero**, tiers 1, 3 and 6: fork +0.06, +0.11, +0.05; the storm
  -0.14, -0.10, -0.08, so its bolts were raised by a fifth afterwards (not
  measured again).
- **Whole matches** (`loadout_lab.gd --only=matches`, 24 of 10 minutes at most
  against random loadouts): Electric, Safari, Movies and Mushrooms 8 wins,
  2 draws, 2 losses; Dragons, Archers, Fireworks and Bees 5, 3 and 4. Too few to
  tell how strong either family is; look at Electric first if it seems strong.
- **Bot levels** (`bot_ladder.gd --pairs=high:insane --seeds=12 --first=45`):
  Insane beats High in 23 of 24. It loses seed 51 on the left, where it draws
  Turtles, Farm, Detectives and Bees against a loadout with Ghosts.

## Iron, ground and rubber against lightning (Dec 31)

Lightning beats iron; ground (Miners, Garden) and rubber (Balloons and single
creatures) beat lightning and take nothing extra from it.

- Electric in army fights against Appliances, Knights, Miners and Balloons
  (`balance_lab.gd --only=mixes --foes=...`): -0.22, before -0.19. Weather -0.30,
  before -0.27.
- The same nine whole matches with Electric in the loadout: 6 wins, 2 draws, 1
  loss, before 7, 1 and 1. Few matches, and the loadouts differ in three other
  families too.
- A team that drafts answers wins 57.5% of 160 army fights (goal about 60%).

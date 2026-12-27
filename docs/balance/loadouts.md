# Loadouts of four and heroes (Dec 27, rules of v0.5.106)

33 ready-made families make 40,920 loadouts of four. Whole matches for all of
them are out of reach, so this has two parts, and they do not say the same:

- **Army fights** (estimate, every combination): the tanks, supports and DPS
  troops of all four families against another loadout's, without money, towers
  or siege. 40,920 fights of about 20 troops a side, every combination in two
  of them, and 2,400 with about 80 a side.
- **Whole matches** (Insane bots, 1v1, no match length, Straight twice and S
  once): 240 between random loadouts, 96 with the strongest and weakest ones.
  Matches were stopped after 8 minutes and judged as when time runs out. In 13
  matches that also ran on for 8.6 to 11.2 minutes the same side stayed ahead
  every time.

Tools: `tools/loadout_lab.gd`, tables by `tools/loadout_report.py`.

## No loadout dominates, about a quarter are weak

What decides is how many of the four families have DPS troops that shoot
(18 of the 33 families do). Whole matches, random loadouts:

| Families whose DPS shoots | Won | Loadouts of this kind |
|---|---|---|
| 0 | 17% of 15 | 1,365 |
| 1 | 36% of 100 | 8,190 |
| 2 | 50% of 173 | 16,065 |
| 3 | 59% of 149 | 12,240 |
| 4 | 64% of 43 | 3,060 |

The 8 loadouts rated highest and the 8 rated lowest (by matches and big army
fights together), each in 6 new matches against random ones:

| | Won |
|---|---|
| 8 strongest | 65% of 48 |
| 8 weakest | 21% of 47 |

Best: Anime, Candy, Pirates, Soup (5 of 6). Cats + Circus + Monsters + Snow,
Cats + Circus + Dogs + Monsters and Archers + Cats + Dogs + Racers won none of
6 each. Six matches say little about one loadout; the groups are solid.

## Families inside a loadout

Chance to win with the family and an average rest, from the 240 matches. One
family's number is good to about 8 points either way.

| Above 60% | Pirates 75, Candy 68, Soup 68, Cowboys 68, Anime 66, Mushrooms 66, Ocean 64 |
|---|---|
| 40 to 60% | Orchestra 60, Skeletons 57, Chess 56, Raccoons 52, Racers 52, Weather 51, Garden 50, Witches 50, Bees 48, Windup 47, Cacti 46, Dinos 46, Archers 46, Builders 45, Vikings 44, Cats 43, Dogs 43, Ninjas 42, Slimes 41, Birds 41 |
| Below 40% | Army 39, Balloons 38, Snow 37, Circus 34, Ghosts 32, Monsters 32 |

(Army is Sci-fi, Anime is Fantasy, Windup is Cartoon.)

- Army fights and matches disagree about melee families. Ghosts and Dinos are
  first and second in small fights and below average in matches; Ocean is last
  in small fights and does well in matches. Shooters gather behind the front
  over minutes, melee troops die at the towers. With 80 troops a side the
  fights come a little closer to the matches, but still not close.
- Weak in both: Monsters, Circus, Cats, Dogs, Snow. Strong in both: Soup,
  Candy.
- Which families stand together matters little: pairs explain 4 points more of
  a small fight's score than the single families do (61% against 57%).

## Heroes

Whole matches with the same loadout on both sides, one side without heroes.
The bots summon them once four troop paintings stand:

| Side with heroes | Won (a draw counts half) |
|---|---|
| Up to three heroes | 97% of 64 |
| One hero | 69% of 24 |
| Three heroes, spending 75% of its money | 46% of 24 |
| Three heroes, spending 55% of its money | 0% of 23 |

So three heroes, about 660 coins, are worth roughly what a third more income
is. They reached level 21 on average, 28 at most, in under 8 minutes. Level 100
does not come up in matches of this length.

Abilities, as the gain in the army's score over the same hero never casting
(12 armies, both sides, levels 1, 3, 6, 10, 30 and 100; good to about 0.01):

| Melee | | Ranged | |
|---|---|---|---|
| Burst (Weather) | +0.100 | Line, barrier, weaken | +0.063 to +0.065 |
| Guard (Candy, Mushrooms) | +0.084 | Storm, volley, heal | +0.057 to +0.061 |
| Execute, siphon, rally | +0.057 to +0.059 | Rally, plague, summon | +0.049 to +0.053 |
| Smash, summon, snare, fear, taunt | +0.047 to +0.051 | Mark | +0.045 |
| Stun | +0.037 | Snare, burst | +0.031 to +0.034 |
| | | Drain (Army, Birds, Ghosts) | 0.000 |

- Drain only touches enemy heroes who have mana, so it does nothing for the
  army. Its value against heroes who cast was not measured.
- At level 100 abilities add almost nothing, because they stop growing at
  level 6 while health and hits go on.

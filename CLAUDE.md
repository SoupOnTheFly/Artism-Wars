# Artism Wars: instructions for Claude

Multiplayer siege game built from the design document `Preschool_Wars_GDD.md`
(kept in the project's shared files). Working title: **Artism Wars**. The
final theme has players build paintings that spawn player-made drawings as
troops, so every name, color and shape lives in the presentation catalog.

## Pinned engine

**Godot 4.8-stable (official build `4.8.stable.official.6b1d9928d`), GDScript only.**
Do not upgrade the engine or open the project in a newer editor without a
decision from Mike. Linux build:
`https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip`

## Commands

```sh
godot --headless --path . --import                 # build the script class cache once
godot --headless --path . -s tests/run_tests.gd    # unit tests, exit code 0 on success
godot --headless --path . -s tools/bot_ladder.gd   # bot levels: the higher one must win
tools/net_smoke.sh                                 # two headless peers over ENet, compare results
MAP=lanes4 PRESET=mixed tools/net_smoke.sh         # the same on another map
DRAFT=1 REMATCHES=1 tools/net_smoke.sh             # the same with a family draft
tools/surrender_smoke.sh                           # surrender vote, guest leaving, host leaving
WAVES=easy,10 tools/net_smoke.sh                   # two players defend against boss waves
tools/tutorial_smoke.sh                            # the tutorial, played by following its own hints
tools/party_smoke.sh                               # three games: party, new leader, everyone follows
tools/rejoin_smoke.sh                              # drop, bot takeover and rejoin with a session token
godot --headless --path . -s tools/tower_lab.gd    # every family's tower in the same fights
godot --headless --path . -s tools/words.gd        # translations: how many texts each language has
godot --path .                                     # play (Singleplayer, Host or Join)
```

Automation flags for the game (after `--`) are documented at the top of
`src/ui/main.gd` (`--offline`, `--host`, `--join=ADDR`, `--auto-tents=N`,
`--sim-speed=N`, `--time-limit=M`, `--quit-on-result`, `--screenshot=PATH`,
`--language=CODE`, `--options=audio|video|game|access|keys`, `--set=section/key:value,...`, `--screen=home|loadout|shop|map_skins|artist_skins|achievements|mastery|first|lobby|studio`, `--skin=ID`, `--artist=ID`, `--no-hud`, `--auto-art`, `--waves=LEVEL,COUNT`, `--loadout=A,B,C`, `--profile=PATH`, `--drawings=DIR`, `--steam`,
`--tutorial[=auto|LESSON]`).
Automated runs use a throwaway profile, never the player's.

## Version number

`application/config/version` in `project.godot` (shown in the lobby, the
match HUD and the window title) is **0.<stage>.<n>**. Bump `n` in every PR
before it merges, so Mike can tell which build he has.

## Architecture rules

- `src/sim/` is the one simulation used by the host, offline play, the
  client's replay check and the tests. Integers only, no nodes, no wall
  clock, no `randf`. Same settings + same command log = same `state_hash()`.
- Rules live in `data/rules/*.json` and maps in `data/maps/*.json`, loaded and
  converted to ticks/units by `src/sim/catalog.gd`, which validates them.
  Never hard-code a price, time or stat in GDScript.
- Display names, colors and shapes live in `data/presentation/*.json` and are
  read only by `src/ui/`. Rules never reference presentation and vice versa.
- `src/net/net_session.gd` is the only networking code of lobbies and matches
  (parties have their own connection, see Parties). The host validates
  the sender's seat from the connection, never from the message. Troops are
  never commanded by players.
- Tick order, targeting and timing follow GDD section 18. When a rule needs a
  number the GDD does not give, put it in data and note it in the PR.
- Use `preload` constants, not `class_name`, so headless scripts work
  without an editor import.
- The match view is 2.5D (`src/ui/game_view.gd`): tile terrain from
  `src/ui/terrain.gd`, road coordinates mapped by `src/ui/route.gd`,
  billboard sprites from `src/ui/sprites.gd`. Sprites are optional PNGs named
  in the presentation catalog (`art/README.md`); placeholders are generated.
- Shared ridge geometry (GDD 10, 14) is in `data/rules/terrain.json`; each
  map only picks its `ridge_side`. Towers are in `defenses.json`; the sim
  keeps them in `state.structures`. Rule tests use `new_sim()` on a bare lane
  (settings `defenses: false`); pass `defenses = true` for the full field.
- Families (Mike, Dec 23): every family is exactly four paintings, one per
  `role` (tank, support, dps, siege), all open from the start; each is one
  line of four creatures (tiers 1, 2, 3 and 6) that gold upgrades. No badges,
  branches or mixed paintings. Ask the catalog, not ids: `painting_of(family,
  role)`, `line_of(building)`, `heroes_of(families)`, `signatures[family]`.
  Class is only the price group (`basic`, `advanced` for siege, `economy`,
  `hero`). The three starters live in the main rule files; every other
  family is one file in `data/rules/families/` (units, workshops, paid order,
  heroes, signature, abilities, tower) plus one in `data/presentation/families/`
  (names, color, blurb, art, its Artist skin, its tower). A new family is only those two files; the
  catalog checks the roles, the hero pair and the signature.
  `data/rules/progression.json` holds starters, loadout size, the
  one price of every family and the Paint rewards. A seat's `families` is its loadout: `in_loadout` guards building
  and hiring ("not_in_loadout"), `catalog.clean_loadout` repairs any list.
- Signature abilities: each family's `signature` lists one ability id per
  creature of its Support, the only ready-made troops with spells. Same kind = same
  numbers in every family, taken from the player-made family's spell list
  (`custom.json` "spells"). Auras reach past their Support's own
  shots (Mike, Dec 26; a test checks it), so the melee troops in front get
  them; `unit_sight_tiles` is the most an aura may reach. Traits (splash, flying, pursuit, bypass, the
  Balloons' pop) are not signatures and may sit on any role.
- Creatures without a role wait in `data/retired/creatures.json` (Wizard,
  Dragon, crossbows) with their names and stats; nothing loads that file.
- The player's Paint, unlocks and loadout are `src/ui/profile.gd`
  (`user://profile.json`, on the player's computer). The host trusts it: it
  checks that a loadout is legal, not that it was bought. The title, shop,
  loadout and first-pick pages are `src/ui/title_screen.gd`.
- Tower pictures (Dec 31): ask `game_view.gd _tower_picture(look)` for the
  height of the whole picture and `_tower_tall(look)` for the top of what is
  drawn (bars, shots, clicks); young stages leave the top of theirs empty. The
  Masterpiece's swirl is a white layer (`paint`) in the team's color, so it
  follows the player's palette: never put a team color into a building's PNG.
- ChatGPT art prompts (Mike, Dec 29) are built by `tools/art_prompts.py OUT_DIR`
  from `art/prompts/`; a new family also needs its block of 22 lines there and
  the page updated. Code 19 of a family is its tower. Never write "wind-up"
  for a pose: ChatGPT draws gears. Prompts whose pictures are in the game
  (group "done" in `other.json`) stay as they are.
- The Bees' tank walks (badgers) because flyers cannot hold the road (Mike,
  Dec 22: give Bees ground troops).
- Ability kinds added with the families: "chill" (hits slow), "burst" (pops
  on death, `_death_bursts`) and aura stat "mend" (HP per second).
- 20 more families (Mike, Dec 26), each with a Support ability of its own:
  aura stats thorns, swift, might, dodge, wreck and dread (falls on enemies);
  hits that poison, mark or sunder; ward, rescue, snare, fear, daze and
  volley as casts; farewell, guardian, raise and bounty when something falls.
  Heroes got 14 kinds more (`HERO_SPELL_KEYS`). All hero abilities of a kind
  and side have the same numbers, ready-made and drawn. A new kind needs its
  keys in `catalog.gd` (`SPELL_KEYS`, `ABILITY_NEEDS` or `HERO_SPELL_NEEDS`,
  `SPELL_CAPS` for percents), its rule in the simulation, its words in
  `src/ui/ability_text.gd` and `ability_kinds`, and a test in
  `test_more_abilities.gd`. Effects on a troop sit in its `fx` as [amount,
  start, end], go through `_afflict` or `_hinder`, change damage only in
  `_through_fx`, and show as signs over it (`troops.gd EFFECTS`).
- 20 more families (Mike, Dec 29), again each with a Support ability of its
  own, tested in `test_third_abilities.gd`. Aura stats luck, frenzy and cull
  add to one attack (`_extra_power`), mirror hurts shooters, drowsy slows
  attacks; hits blind, sap or juice (`HIT_KINDS`), or leave a fuse or an
  infection behind (`PLANTED`: the `fx` entry also says who left it); casts
  brace, charge, cure, transfuse, stomp, snipe, shrink and call; grudge and
  feast answer a fall (`FALL_KINDS`). "Badly hurt" is `low_health_pct` in
  `abilities.json`.
- Matchups (Mike, Dec 30: families win some matchups and lose others; reworked
  the same day because Ninjas "beat" 28 of 58 and only one family beat them).
  Every ready-made family is of one kind, `matchup` in its rules file (the
  starters under `matchups` in `buildings.json`). `matchup_kinds` there says
  which kind each of the eight beats: one, in a circle, since tags and elements
  joined (Dec 31; two before, which made a third of all pairs a counter). Ordinary hits
  of its troops and heroes on those do `matchup_bonus_pct` more
  (`catalog.matchup_pct`, by creature; spells, towers and drawn families have
  none). Keep the kinds of similar size: `test_draft.gd` fails when a family
  beats or fears fewer than 8 or more than a third of the others. The draft
  cards and family details show all of it (see Hints), and bots with
  `drafts_answers` in `ai.json` pick by it. Tune with `tools/loadout_lab.gd --
  --only=drafts` (a team that drafts answers against one that picks blindly
  should win about 60 in 100; `--whole=1` for whole matches).
- Five counter families (Dec 30, `test_counters.gd`) with auras of their own,
  on top of their kind's matchups: Detectives
  (aura "aim": never misses, whatever dodges, hexes or stands uphill), Miners
  ("breach": the target's friends no longer protect it, and part of its own
  armor), Knights ("cover": shots do less, those of towers too), Firefighters
  ("parry": the same for blows from up close) and the Farm ("flak": more
  against flyers, a fifth of that against the rest). New ways to protect a
  troop belong in `_is_shielded`, new ways to miss must respect "aim".
- Tags (Mike, Dec 31: "Every tag should have a counter and something it's
  strong against"; who has which tag is Claude's pick). Every ready-made family
  has exactly one `tag` in its rules file: undead, mechanical, tasty, animals,
  warriors, workers, performers or magic. `tag_kinds` in `buildings.json` says
  which one each beats: a circle, like the kinds. Drawn families have none.
  No "Human" tag: it would cover 22 families, so its counter would always be
  right. Holy's aura `smite_undead` is a tag bonus for the whole army; it and
  the ordinary matchup bonus don't add up, the bigger one counts.
- Elements (Mike, Dec 31): eight, each strong against one tag (`elements` in
  `buildings.json`; lightning against mechanical, light against undead, shown
  as "Radiance" because "Light" is an armor). A family may have an `element`:
  its ordinary hits do `matchup_bonus_pct` more on that tag, damage of its
  abilities `element_bonus_pct`. An ability may name its own `element`, which
  drawn creatures that borrow it keep. In the sim ask `_element_pct`, and pass
  the ability on in new code that deals ability damage. Kind, tag and element
  never add up on one hit. After giving a family a tag or element, run
  `test_draft.gd` and `test_elements.gd`.
- Materials (Mike, Dec 31: iron is weak to electricity; rubber is a tag some
  families and single units have besides their own). `materials` in
  `buildings.json`: lightning beats iron, ground and rubber beat lightning, fire
  beats rubber. A creature is made of its family's element, its family's
  `materials` (Balloons are rubber) and the `tags` of its own unit entry (a
  Washing Machine is mechanical and rubber). What beats an element also takes
  nothing extra from it, for whatever reason: a rubber machine takes plain
  damage from Electric. Ask `made_of(unit)`; a new material needs a name and
  hint under `tags` in the presentation catalog.
- Hints about matchups must be right (Mike, Dec 31): they are counted from the
  same table as the damage, creature by creature. `family_lead(a, b)` is 100 when
  all of a are ahead, less when only some are ("Beats in part"); `family_beats`
  is a lead of 50 or more, for the bots and the limits. The draft counts units
  per tag against the enemy's picks so far (`counter_counts`), in Mike's words:
  "1 unit in this family counters x tag. Enemies have y". It never names the best
  pick: he wants the choice too deep to solve within the clock.
  `test_hints_match_the_damage` fails when a hint and the damage disagree.
- Lightning and fire (Dec 31, `test_elements.gd`): troop kinds "fork" (Electric)
  and "breath" (Dragons, everyone in a line); hero kinds "chain", "fork" and
  "tempest", a storm that hangs where it was cast and strikes until it ends or
  its hero falls (unit key `tempest`). Storm bolts are the visual event "bolt".
- Dodging and hexes (Mike, Dec 30): every Ghost, heroes and siege included,
  dodges `dodge_pct` (30%) of all attacks by itself, less once more than 66% of
  its seat's troop paintings are Ghosts, 10% when all are (`dodge_crowd` in
  `abilities.json`, `catalog.crowd_dodge`; in the sim always ask
  `own_dodge(u)`). Its Support's aura "phase" adds to that (Ninjas' "dodge" is for shots only; the stronger aura counts).
  The Witches' "hex" makes enemies miss (`fx` "curse", as "blind" does). A miss
  and a dodge add up, to at most `miss_cap_pct` in `abilities.json`
  (`_dodges`). Spells and splash of towers ignore dodging. "dread" has no
  family any more, "lifesteal" only the player-made one.
- Called troops (raise, infect, call, summon) carry `ends`, the tick they
  vanish; they need room under the troop cap like any other.
- Balance: `balance_lab.gd -- --only=spells --no-power --role=ID` compares
  abilities, `--only=mixes --foes=...` whole families in about a minute; then
  confirm with the league on a straight and a bent map.
- Whole loadouts and heroes: `tools/loadout_lab.gd` (all combinations of four
  in army fights, random bot matches, hero abilities, heroes against none) and
  `tools/loadout_report.py`; findings in `docs/balance/loadouts.md`. Small
  army fights overrate melee, so use `--scale=4` and confirm with `matches`.
- `tools/placeholder_art.py` draws the placeholder SVGs of those families
  and the menus, `placeholder_art_more.py` those of the 20 families of
  Dec 26 (a body, a hat and something to hold per creature, `LOOKS`),
  `placeholder_art_third.py` those of Dec 29, the five of Dec 30, Holy, Electric and Dragons (more bodies and hats for the
  same tool);
  Godot's SVG importer ignores nested `<svg>` elements.
- Options: `src/ui/user_settings.gd` holds every option with its default and
  allowed values (`user://settings.cfg`; automated runs neither read nor
  write it), `src/ui/options_menu.gd` is the menu. Never test a `KEY_*` in
  match code: add an action to `src/ui/keybinds.gd`, use `action_for` or
  `held`, and `label(action)` in texts. Sounds play on the "Effects" bus,
  music on "Music"; the Music slider shows once the presentation catalog's
  `sounds` has a `music` entry.
- Languages (Mike, Dec 27): ten, picked on the title page behind the globe
  button (`title_screen.gd _build_languages`), each under its own name; until
  then the game follows the computer. `src/text/words.gd` lists them and
  translates; `data/lang/CODE.json` maps the English text to the other
  language. Every text a player reads goes through `Words.t("Whole sentence
  with %s", [args])`: whole sentences, never glued pieces, and no texts in
  `const` tables unless `word_list.gd TABLES` names them. Texts of
  `data/presentation/` are translated while loading (`presentation.gd
  READ_KEYS`). The simulation, commands and logs stay English; a text the
  host sends to others goes as `Words.pack` and is read with `Words.unpack`.
  Bots are named through `Words.seat_name`. A translation may reorder its
  values as `%1$s`. **A new or changed text needs all nine translations**:
  `tools/words.gd -- --list=FILE --missing=de` writes what is missing,
  `--apply=FILE --to=de` adds it, and `tests/test_words.gd` fails until it is
  done. Japanese, Korean and Chinese have cut-down fonts; when that test
  misses a character, rerun `tools/lang_fonts.py`. A change of language
  reloads the scene, so it is refused in a party. Look at new screens with
  `--language=de` and `--language=ru`, the longest.
- Volume and accessibility (Mike, Dec 27): speaker buttons (title, lobby,
  match) open the Audio page; `HudIcon` "sound" is crossed out while nothing
  can be heard. The Accessibility page is section `access`. Team colors are
  `team_palettes` in the presentation catalog, on the player's own screen
  only: always ask `team_color`, `team_name`, `good_color`, `bad_color`
  and, for health bars, `view.health_color`, never write red or green, and
  never tell things apart by color alone. `main.gd _recolor` applies a change
  in the middle of a match. New flashes, spins or shakes must check
  `GameView.calm()` ("access/calm"). Large interface sizes shrink the menu
  pages back until they fit (`_fit_pages`: a new full-screen page goes on its
  list), while the match uses the full size.
- Match length (Mike, Dec 24): the host picks minutes (or no limit) in the
  lobby; `match_length` in `economy.json` turns them into a pace
  (`catalog.match_pace`): money, and the health and hits of the fixed towers
  and the Masterpiece. No limit is the plain rules, and all balance numbers
  are for it. In the sim pay coins through `paced()` and read fixed towers
  through `fixed_ranks()`. The last stretch is the final push
  (`in_final_push`): towers stop mending, defenses take more damage. At zero
  the healthier Masterpiece wins, then the healthier fixed towers; only an
  exact tie is a draw (this replaces the GDD's draw on time). Tune with
  `tools/bot_ladder.gd -- --length=N --pace=M,D,H`.
- Play screen (Mike, Dec 24): no dropdowns in menus. One of several is a
  `src/ui/choice_row.gd`, a row of buttons with the picked one filled in;
  long lists open a page of buttons (`shot_menu.gd`, `ability_menu.gd`).
  Things that belong together share a card with its own color
  (`main.gd _card`, `LOBBY_TINTS`), and text keeps a margin to the edge of
  its box (`_roomy`). The page shrinks to fit small windows.
  Picking something never moves the page (Mike, Dec 28): what only battles or
  only boss waves have shares a place with something of the other's
  (`main.gd _slot`, `src/ui/slot_box.gd`), which is as big as the bigger one.
- Leaving and surrender (Mike, Dec 22): both live in the options menu
  (`main.gd _match_actions`). Votes are counted by `src/sim/surrender.gd` on
  the match host, outside the simulation; only a passed vote enters the
  command log, as the host-only command "surrender". More than half of a
  team's connected humans must agree; bots and dropped seats don't count.
  Timings are `surrender` in `economy.json`. Only that team sees its vote.
- Match setup is `src/sim/lobby.gd` (four slots per team, presets from
  `data/rules/lobby.json`, GDD 2 start checks). Seat id = slot index, so team
  1's seats are 4-7. Each seat has its own yard; the view places them with
  `terrain.yard_offset()`.
- Big armies (Mike, Dec 24: 1200 live troops per team, `troops_per_team` in
  `economy.json`, split over the team's seats by `troop_cap(seat)`). Measure
  with `tools/army_lab.gd` (budget 50 ms per tick); its hash must not change
  when only speed was worked on. The hot loops read packed arrays
  (`_index_bodies`, `_buckets`, `_home_view`), never other troops'
  dictionaries. `net_session.gd` runs the match and a guest's replay on a
  worker thread: orders go through `_inbox`, and anything else that touches
  `match_host` or `_replay` calls `_wait_for_job()` or `_catch_up()` first.
  Snapshots pack troops in columns (`to_columns`); a new per-troop key the
  picture doesn't need belongs in `UNIT_NOTES`. Troops have no nodes:
  `src/ui/troops.gd` draws them all in a few batches, bars and marks
  included, prepared on a thread; ask `view.troops.spot_of(id)`.
- Finding a road coordinate from a map point (`map_to_road`, `half_of`,
  `route.gd local_of`) walks every segment of the road, over a hundred on M
  and S. The sim's search skips far stretches (`_nearest_road`) because free
  flyers need it each tick (`_flown` keeps their last answer); still, never do it per troop per update or over many spots per tick: troops
  know their `pos`/`lat` (`terrain.height_on_road`), and bots use the kept
  `sim.yard_cells`. One tick over 50 ms shows as all troops freezing and then
  shooting forward.
- Heroes stand out (Mike, Dec 26): bars and a bordered name plate above the
  head (`game_view.gd _draw_hero_tag`), a bordered star on the minimap. The
  camera looks down steeply and pictures face it, so the top of a picture is
  found along the camera's up (`_over_head`), never by adding to world y.
- Text on the battlefield always has an outline (Mike, Dec 28): draw it with
  `game_view.gd _write`, never with a bare `draw_string`.
- Combat and movement scan neighbours through road-position buckets
  (`_bucket`); any change to targeting must keep "nearest, ties by lowest
  index" so replays and hashes stay identical.
- Spotting (Mike, Dec 26): troops never let an enemy pass. With nobody within
  `unit_sight_tiles`, a troop on foot (siege too) goes for the nearest enemy
  up to `unit_spot_tiles` along the road, ahead or behind, across the whole
  lane and its grass (`_spot_foe`, one answer per square of buckets). The
  tower or Masterpiece it may attack counts as an enemy too: the nearer one
  comes first, and an enemy behind the tower waits until the tower is down
  (`_objective_first`). Not for flyers off the
  road, which keep their straight line. Troops with nobody close walk back
  into the lane (`_back_to_lane`). Check with `tools/pass_lab.gd`: hardly
  anyone may walk past.
- Ridges and walking troops (Mike, Dec 26: troops got stuck on the platforms):
  the grass ends where the raised bank is drawn (`_bank_span`, the bank's
  `bank_extra_tiles` included) and narrows at 45 degrees before it
  (`_lat_limit`). Only climbers (`detour`) go up, by the ramps
  (`_detour_goal` lines them up with the ramp first); troops painted behind a
  ridge walk around it (`_join_goal`).
- Stage 4 rules are in `data/rules/assaults.json` (workshop HP, the
  starters' heroes). Heroes join `catalog.units` with `kind` "hero"; every live unit carries
  its own `max_hp`. Heroes keep `xp`, `level`, `mana`, `cast_ready` and
  timed effects in `fx`.
- Heroes (Mike, Dec 23): the Hero Painting (`hero_painting`, one per seat)
  summons one melee and one ranged hero per loadout family, one at a time,
  up to three alive, each once. It works alone: the job sits in the
  painting's `upgrade` as {hero, price, start_tick, finish_tick} and
  `cancel_upgrade` cancels it. Heroes stay when the painting is lost. All
  heroes share one price (150; the painting itself is
  free: Mike, Dec 24) and one stat block per side; abilities differ. A hero is
  a cheap gamble: weak at level 1, very powerful if it lives (`*_gain_per_level_pct`). Read
  price, time and ability through `hero_rules(seat, id)`, fighting stats
  through `unit_rules`. The player draws those of their own family (Drawn heroes).
- Hero levels (Mike, Dec 26): up to 100, the first ten quickly. `level_xp` in
  `assaults.json` lists the first ten; `late_levels` makes the rest (each a
  little longer, with smaller gains). The Hero Painting has ten tiers
  (class `hero` in `buildings.json`): `start_level` is the level its heroes
  arrive at, `xp_pct` how fast all of the seat's heroes learn while it stands,
  those already out included (`hero_start_level(p)`, `hero_xp_pct(seat)`).
  XP comes from every enemy death on the map, split evenly among the team's
  living heroes. Upgrading and summoning share the painting's `upgrade` slot, so they take
  turns. Bots go up to `hero_tier` in `ai.json`.

- Neutral monsters (Mike, Dec 27), a match option, off by default: one creature
  at a time in the middle of the road hits both teams, and the team whose blow
  fells it gets gold or a blessing for all its troops. Rules in
  `data/rules/monsters.json`, looks under `monsters` in the presentation
  catalog. It is not a unit: it lives in `state["monsters"]`, a key that only
  exists while the option is on, so matches without it keep their hashes. It
  is solid like a tower (`_solid`); troops hit it when no enemy, tower or
  painting is in reach and walk to it when it is nearer than their enemy
  (`_goes_for_monster`). Damaging hero spells (`MONSTER_SPELLS`) hit it when
  they land the last blow or find no enemy troops (`_cast_at_monster`). Ask `boon_of(team, t)` for a blessing. The next one's
  kind and lane come from the seed (`monster_plan`). Lobby options go into the
  match settings through `lobby.options()`. Check changes with
  `tools/monster_lab.gd`; `MONSTERS=1 tools/net_smoke.sh` over the network.
- Match statistics (Mike, Dec 23): `src/sim/tally.gd` counts what each seat
  did while the simulation runs (`sim.tally`). It is outside `state`, so it
  never touches hashes or snapshots; a guest reads its own replay's. Credit
  goes by what a troop does (hits, auras, haste, chill, stun), never by unit
  or family id, so a new ability kind that helps or hinders others needs a
  line there. Gold from galleries counts as `gold`, shown as points in the
  Economy column (`tally.economy`; Mike, Dec 26). The score weights and Paint bonus (percent of the match's
  Paint) are `performance` in `progression.json`; check them with
  `tools/mvp_lab.gd`. The ceremony and page are `src/ui/match_report.gd`.
- Achievements and family mastery (Mike, Dec 27; the framework, art comes
  later): `data/rules/achievements.json` lists what is counted, the
  achievements (one stat, one goal, Paint once) and the mastery levels; words
  are in `data/presentation/trophies.json`. `src/ui/trophies.gd` counts, inside
  the profile (`profile.record_match`, called beside `award`). A new feature
  adds its stat to the JSON and calls `profile.count(stat, n)`. Pages and the
  end screen's row are `src/ui/trophy_page.gd`. Mastery gives looks only,
  never strength. All of a player's own families share one mastery
  (`catalog.mastery_family`). Rewards show as soon as a picture with their id
  is in `art/trophies/`; frames hang on paintings (`sprites.set_frames`), and
  the levels travel as the seat setting `mastery`, which the rules never see.
- Gallery of Shame (Mike, Dec 27): between the MVP ceremony and the statistics
  the players' drawings of that match hang on a wall and everyone votes for the
  best and the worst. `src/net/art_vote.gd` picks what hangs and holds the
  rules of the vote, `net_session.gd` collects it on the host and closes it
  when everyone is through or after `vote_seconds` (`gallery` in
  `progression.json`), `src/ui/shame_gallery.gd` shows it. Outside the
  simulation. No drawings, no gallery. Only humans vote, except in
  Singleplayer, where the bots do. `--vote-art` votes in automated runs.
- Chat (Mike, Dec 23): `NetSession.say` and the `chat` signal, always through
  the host, one UI (`src/ui/chat_box.gd`) moved between the match and the
  statistics page. Only slurs are hidden (`src/net/word_filter.gd`, list in
  `data/moderation/slurs.json`). Input code must check `chat.typing()`.
- Player names (Mike, Dec 23): the Steam profile's name and picture, and a
  typed name whenever Steam or its add-on is missing (tests, GitHub, Android).
  `src/platform/` (`player_identity.gd`, `steam_party.gd`) is the only code
  that knows Steam; another store plugs in there. The App ID is `steam/initialization/app_data/app_id`
  in `project.godot`, 480 (Valve's test app Spacewar) until the game has its
  own. The add-on is `addons/godotsteam` (see its README). Automated runs
  leave Steam alone unless given `--steam`. Every name goes through
  `WordFilter.clean_name`, again wherever one from another player is shown.

- Parties (Mike, Dec 27): whoever sends the first invite leads, and the
  party follows its leader into every lobby. `src/net/party_state.gd` holds
  the rules, `src/net/party.gd` the party node ("/root/Main/Party", a
  multiplayer connection of its own that outlives lobbies),
  `src/platform/steam_party.gd` the Steam kind (an invite-only Steam lobby;
  its owner is the leader; matches then run through `SteamMultiplayerPeer`),
  `src/ui/party_ui.gd` the panels and the following. The "address" kind needs
  no Steam and runs on the computer of the player who opened it, so it ends
  when they leave. The leader's game publishes `net.place()`; every move has a
  number, and a member follows each number once, never out of a match and not
  while the leader is in one. Only the leader may promote or move. The Steam
  kind is tested against a fake Steam only (`tests/test_party.gd`).

- Boss waves (Mike, Dec 27, reworked Dec 28): one to four players defend
  together against waves with giant bosses. Rules in `data/rules/waves.json`,
  code in `src/sim/waves.gd` (`sim.waves`, null in a battle, so guard with
  that), screens in `src/ui/wave_ui.gd`. The lobby's `mode` "waves" adds the
  match setting `waves` and a seat of kind "waves" on team 1, which owns the
  creatures, has no Artist and gives no orders. What changes is in
  `state["waves"]`. A boss is a hero of the wave's family with `giant`
  ([size, hit] percent): stats through `unit_stats`, never stunned, rooted or
  frightened, `giant` armor. New ways to hold a troop must skip `giant`.
  Neutral monsters are for battles only (`lobby.options()`). No clock; Paint
  per beaten wave (`per_wave`, `waves_bonus`).
  - Defenders: with nobody to go for they `line_up` in rows, melee in front,
    shooters behind, siege last; until the wave is beaten nobody walks back.
    They see the whole road, and `goes_after` says which enemies they go for:
    everyone up to the leash, further out only next to a fight or the last few
    of a wave. All three came from troops that piled up, froze or turned
    their backs, so check those tests after changing it.
  - Waves: `kinds` (mixed, horde, elite, siege), half of each steps out of the
    grass on both sides (`entry_at`; on maps with lanes the lanes are the
    angles), bosses down the middle. Extra per player in `teams`. `heat` makes
    them bigger for an army that is full. A creature's `wild` is the percent
    its difficulty puts on its hits.
  - Bots paint no siege here (`bot.gd`).
  - Tune with `tools/wave_lab.gd`: a bot should win about half on its own
    level, and strong armies should not sit at the troop cap.

- Map skins (Mike, Dec 23): looks only, the same rules and lines in every
  skin. `src/ui/ground.gd` and `ground.gdshader` paint the terrain grid with
  the skin's six tiles and place its props; a skin is a JSON, a rules entry
  and pictures (`art/README.md`), no code. Skins are sold by kind:
  `catalog.skins(kind)`, `profile.owns_skin/buy_skin/choose_skin(kind, id)`,
  `title_screen.gd SKIN_PAGES`.
- Family draft (Mike, Dec 27): lobby choice `draft`. Before the match everyone
  picks families in turns, each family once, from all ready-made ones in a
  scrolling list (Mike, Dec 30: he wants to see them all, so no random pool).
  `src/sim/draft.gd` holds the rules (numbers: `draft` in `lobby.json`; the
  teams alternate and every round runs the other way), the host runs it in
  `net_session.gd` (`_step_draft`), guests get copies, and
  `src/ui/draft_page.gd` shows it. The picks become the seats' `families`, so
  the simulation never knows. While `net.draft` runs the lobby is locked
  (`_lobby_open()`: use it for every new lobby edit). Every ready-made family
  is there, bought or not; player-made ones are not. Alone there is no
  clock. A guest who leaves ends the draft, back to the lobby. Check with
  `DRAFT=1 tools/net_smoke.sh`; flags `--draft`, `--auto-draft`.
- Skin vote (Mike, Dec 23): only humans vote, for any skin someone in the
  lobby owns. Every vote is a ticket in one draw (`lobby.gd roll_skin`), so 3
  of 5 votes win 3 times in 5. The result travels in the match settings
  (`skin`, `skin_votes`, `skin_ticket`), which the simulation ignores;
  `src/ui/skin_roll.gd` shows the roll during the opening pause.

- Tutorial match (Mike, Dec 27): a button on the title page, green for someone
  who has never played (`profile.is_new()`). An offline match with its own
  settings (`match_host.gd tutorial_settings`, numbers in `lobby.json`
  "tutorial", bot level "tutorial" in `ai.json`, which waits for the player's
  second painting). The lessons are `src/ui/tutorial_guide.gd`: each hint is
  worked out from the match and what is selected, never from a script of
  clicks. `src/ui/tutorial.gd` shows it and finds the button to press by the
  card action's `family`, `building` or command, so a changed menu needs a
  look there. It pays Paint once (`tutorial_paint`) and doesn't count as a
  match. Rerun `tools/tutorial_smoke.sh` after changing the command card.

## Decisions from Mike that differ from the GDD

- Theme: the lead builder is the **Artist**; workshops are paintings that are
  portals to the Sci-fi (GDD Army), Fantasy (GDD Anime) and Cartoon (GDD
  Wind-Up) dimensions. The stronghold is the **Masterpiece**. Rule ids keep
  the GDD names; only `data/presentation/` uses the theme names.
- No plots: paintings go anywhere on the field that
  `Simulation.placement_block_reason` allows (off the lane, off the ridge,
  apart from other paintings and towers; `economy.json` "field"). The yard
  grid only seeds home points and bot choices. The lane's half width is
  `lane_half_width_tiles` (1v1) plus `lane_extra_per_seat_tiles` per seat
  past the first on the larger team (`catalog.match_map()`, which also pushes
  the yards clear of it). Producers carry `at` ([x, y] map units) plus road
  `pos`/`lat`; troops hit enemy paintings within reach of the lane.
- Workers are field entities: `at` in map units, straight-line walks, HP
  and armor, shot by towers when no troop is in reach, respawn at the home
  point after `builders.respawn_ms` (job refunded like a cancel).
- Walled grounds: each team's grounds (everything closer than
  `base_wall.d_tiles` to its gate, measured along the road) are closed by a
  cliff wall (`terrain.json`), open only for the lane and its verge.
  `Simulation.grounds_of`, `walk_route` (workers walk out through the
  opening; jobs carry `via` waypoints) and `placement_block_reason(x, y,
  team)` ("enemy_grounds", "near_wall"). Troops joining from a painting in
  their own grounds walk straight out to the lane.
- Own half only (Mike, Dec 23): a team paints only on its half of the map,
  split at the road's midpoint (`Simulation.half_of`, "enemy_half"; walking
  past is fine). `route.gd half_of` is the view's copy of the rule and
  `terrain.gd` paints the red and blue halfway line from it; a test compares
  the two, so change them together.
- Opening pause (`warmup_ms` in economy.json, 10 s): walking, cancels and
  lane choices (`Simulation.PAUSE_COMMANDS`) work, and orders sent with
  `queue: true` go on the worker's list, so everyone plans the first move at
  once (Mike, Dec 23). Nothing starts or is paid until it ends; then a
  planned order also turns a walking worker round. Bots wait too. `new_sim()` turns it off with
  settings `warmup: false`.
- No family builders (Mike, Dec 22): the Artist does every family's work.
- No paid troops (Mike, Dec 26): the Artist never paints a single creature;
  siege comes only from siege paintings. The old ones wait in
  `data/retired/creatures.json`.
- No Art Dealer (Mike, Dec 23): nobody is hired, the Artist is a seat's only
  worker and paints the galleries too (class `economy`, `income` per tier,
  coins per minute in the data, paid every second with the trickle: Mike,
  Dec 26, no payout cycle. Fractions wait in the seat's `coin_part`).
- Order lists (Mike, Dec 22): a command in `Simulation.LISTED` sent with
  `queue: true` goes on a busy worker's `queue` (up to
  `builders.queue_max`). Nothing is paid until the order starts; the worker
  waits for coins, and an order that became impossible is dropped with an
  `order_dropped` event. `unqueue` takes one off. A fallen worker keeps its
  list.
- Screen space is king (Mike, Dec 23): no full-width bottom bar. The bottom
  right corner (`main.gd` `console`) holds the selection panel and the
  command card; both hug their content, vanish when empty, and rows of the
  card without a button take no space. Long help goes in the tooltip
  (`_show`'s last argument), never on the panel. The minimap sits top right,
  shaped like its map; the bottom left corner belongs to the chat.
- The command card is 4 x 3 (`command_card.gd`): one row 1 button per
  family of the loadout, then the Hero Painting, the tower, the gallery and
  Stop in row 3 (row 2 is empty there and takes no space). The card_
  actions in `keybinds.gd` keep the numbers of the old 5-wide card, so saved
  keys still fit.
  A family's page shows its four roles; the Hero Painting's page has a column
  per family, melee above ranged.
- Melee troops outlast ranged ones at every tier (at least 150% of the
  toughest ranged HP and more padding; checked by the catalog). Matchups
  are +35%; siege does half damage to troops. Towers carry padding, mend a
  per mille of max HP each second, and every tower has 10 tiers.
- Towers (Mike, Dec 24): the fixed ones begin at `start_tier` (outer 3, inner
  4, guards 5) and climb `fixed_upgrades`. They hit hard for their tier: about twice the damage
  per second of the average troop of that tier or more (a test checks it, so
  rerun after unit changes). One player can be the team's tower builder: any
  seat may pay for any tower of its team. Built towers have no limit (Mike,
  Dec 28), only the ground: never on the enemy's half. Bots build one each. A
  fixed tower's damage counts for the seat that last upgraded it (`paid_by`).
- Built towers (Mike, Dec 28): one kind, the Lookout, anywhere a painting may
  go (`build_tower` with `at`; `field_tower_block_reason`) or on a ridge pad
  (`pad`), which is only the high ground now. Its first upgrade picks a family
  of the paying player's loadout, the rest of the series follows
  (`tower_<family>_<tier>`, tiers 2-10). Prices, HP and damage per second are
  the shared `steps` in `defenses.json`; a family only has a style, `tower` in
  its rules file (the starters' under `series`): `damage_pct`, shots, splash,
  chain, an `effect` on whom it hits, an `aid` for friends (`TOWER_KEYS` in
  `catalog.gd`; words in `src/ui/tower_text.gd`, colors `tower_effects`). No two
  families may share a style. In the sim they are kind "ridge" with
  `at` and pad -1, never part of `objective_group`: troops storm those they
  can reach from the lane (`_fort_to_storm`). Ask `structure_point(st)` for the
  spot. The Artist's card has one button that starts placing; standing towers
  are selected on the field only, never from the Artist's card. After changing
  a style run `tools/tower_lab.gd`: all should score within about 8 points.
- Troops step out of their own painting (`_painting_spawn`) and walk in
  from the grass while marked `joining`; troops of no painting (tests)
  appear at the rally point. Troops look `steer_look_tiles` ahead and veer around
  friendly ground bodies that hold still or are slower. `flying` troops
  (the Hangar Mural line) ignore all body collision.
- Reach (Mike, Dec 26): ordinary ranged troops < siege = ranged heroes < towers;
  the catalog checks it. So the drawn ranged hero has no "range" stat point,
  and a ranged hero's ability reaches as far as its shots, or it would stand
  too far back to cast.
- Melee DPS troops are fast (speed 5), light and tough so that they reach
  shooters alive; loadouts without shooters need it (`docs/balance/loadouts.md`).
- Siege reaches as far as towers (catalog checks siege > every ordinary troop);
  heroes use the even-handed "heroic" attack and armor.
- Bent maps (H, M, S) round every corner of `path_tiles` into an arc of
  `corner_radius_tiles` (catalog `_round_corners`, integer `road_units` plus
  per-vertex `normals`); lateral offsets blend along each bent segment so
  road coordinates stay continuous round a bend. Keep the radius above the
  widest 4v4 half lane (the verge is trimmed on the inside of bends,
  `_bend_cap`), and each home leg straight past the ridge.
- Siege can be countered (Mike, Dec 26: it lived forever in a useless wall).
  Every siege troop, and nobody else, wears `siege` armor (`damage.json`,
  checked by the catalog): slashing, blunt and heroic deal double, siege
  wrecks siege, piercing (the towers) stays about where it was, and siege
  still does half to every other troop. With `siege_press` it walks on while
  it shoots when more siege waits behind it (`_friends_wait`). Check changes with
  `tools/siege_lab.gd`.
- Maps: `straight`, `u` (the GDD's H without its entrances; Mike calls it
  U), `h` (Mike's H: the crossbar is the road, each Masterpiece stands at
  its junction, yards sit at the top and bottom leg tips, map `legs`), `m`
  (lowercase m from Mike's sketch) and `s`.
- Maps with several lanes (Mike, Dec 23): `lanes2`, `lanes3`, `lanes4`, key
  `lanes` in the map file. The road stays one straight frame, so `pos`,
  `lat` and all distances work as before; a lane is a centerline and half
  width beside it, tabled by `catalog._lane_tables`. In the sim always ask
  `lane_center(lane, pos)` and `lane_half(lane, pos)`, never
  `lane_half_width_units` (that is the shared road at the gates), and use
  `sim.terrain`, not `catalog.terrain`: ridges and lane towers move out past
  the fan. Troops, paintings and lane towers carry a `lane` only on these
  maps; heroes take their Hero Painting's. The command `set_lane` (on the
  painting) is the toggle on the command card: free, and only new troops follow. Troops stay in their lane, and so do flyers. Each
  lane has its own ridge (`lane_of_pad`), outer and inner tower
  (`defense_pct` weakens them, `fixed_ranks`); the guards are shared, and
  `objective_group(team, lane)` opens the Masterpiece to any lane that is
  through. `route.gd` reads the same tables for the picture.
- Spawn switch (Mike, Dec 26): command `set_spawns` (`on`) sets a troop
  painting's `paused`; free, at any time. A paused painting finishes one troop
  and holds it (`waiting`), as at a full cap, and upgrades go on. Bots never
  pause; a takeover bot switches spawns back on. Check over the network with
  `SPAWNS_OFF=1 tools/net_smoke.sh`.
- Selling asks first (Mike, Dec 26): Sell on any painting turns the command
  card into Yes and No (`main.gd _sale_question`, `selling`), away from the
  Sell slot so a double press never sells. Esc means No.
- On bent maps flyers leave the road and fly straight at their goal
  (`_fly`, unit field `at` in map units; pos/lat follow from it). The view
  draws any unit with `at` there. Every flyer does, siege
  included (Mike, Dec 26: a counter to walls of ground siege).
- Bot levels (Mike, Dec 23): a bot must not beat its superiors. All numbers
  are in `ai.json` (its `_comment` explains them): lower levels leave a share
  of their coins unspent (`spend_pct`, nobody gets bonus income), all but
  Easy pick paintings against the enemy's (`bot.gd _best_troops`), Insane
  opens with three galleries, High and Moderate with one after three troop
  paintings, and High and Insane summon heroes early. Rerun `tools/bot_ladder.gd` after changing
  bots, stats or prices; results are in `docs/balance/`. The balance lab sets
  `spend_pct` to 100 so its numbers stay comparable.
- Easy opens tank, DPS, siege, then tier 2, the support and tier 3; where a family's DPS flies off on its own, the support comes
  before it (`bot.gd _roles`).
- A ground troop that neither moves nor attacks for `idle_wander.after_ms`
  (economy.json) gets a `wander` goal out onto its side's verge for up to
  `for_ms`, then rejoins (`_note_idle`; attacking or moving clears it).
- Progression: everyone starts with the same three families, picks any
  one more free on the first launch, brings four to a battle (Mike, Dec 22;
  `loadout_size`) and earns Paint win
  or lose. Built towers upgrade along the loadout's families (see Built towers). Every family costs the same
  (`family_price`; Mike, Dec 23: about 3-5 wins or 7-10 losses each), so a
  family is variety, not strength: check new ones with `tools/balance_lab.gd --
  --only=families,league --family=ID`.
- Art studio (Dec 22, `src/ui/art_studio.gd`): players draw creatures and tag
  hands, body and legs. `src/art/drawing.gd` is the picture plus a part per
  pixel, `puppet.gd` cuts it into a 3 x 2 sheet (legs step, hands strike),
  `drawing_library.gd` saves them (see Drawing files). Looks only: the sim
  never sees a drawing. `sprites.set_skin` swaps the art per seat (seat -1 =
  my menus). Drawings reach other players over their own RPC channel after
  the match starts; treat them as untrusted.
- Keeping drawings in shape (Mike, Dec 23): `src/art/parts.gd` keeps a fill
  and the line around it in one part, both when filling or tagging and for
  older drawings when the sheet is cut. The puppet only turns and moves
  pieces, never bends them. A drawing carries its `walk` and `attack`
  (`drawing.gd` WALKS and ATTACKS, motions in `puppet.gd`); they are saved
  by position, so only add at the end.
- Studio tools (Mike, Dec 23): pen, line, shape (`src/art/shapes.gd`), fill,
  eraser, color picker, symmetry. The brush size sets a shape's size
  (`draw_canvas.gd SHAPE_GROW`). Lines and shapes land on release. Each
  mouse button has its own color, with a Swap button for touch. The
  background color is the option `studio/paper`, never part of a drawing.
- Projectiles (Mike, Dec 23): a drawing also carries what its creature
  shoots: `shot` (`drawing.gd` SHOTS, saved by position, only add at the
  end) and, for one the player drew, `shot_art` and `shot_spin`. The ready-made ones
  are painted from `data/presentation/projectiles.json` by
  `src/art/projectiles.gd`. A drawn projectile is a drawing of its own in
  the library (`flies`, its own PNG file, tab and entry in the Projectile
  menu, for any creature). Creatures carry a copy in `shot_art` with its
  `shot_id`; `_pass_on` and `link_shots` keep the copies up to date once the
  projectile is saved. In the
  studio `_item` is always a creature, `_shot` the projectile on the paper
  and `_paper()` whichever is being drawn. Looks only, and only for units the rules call
  `ranged`; siege always lobs. Saving a projectile gives it to the creature
  it was drawn for at once, without that creature's other changes
  (`_pass_on`; Mike, Dec 26: his unit went on without the one he saved).
- Projectiles of ready-made creatures (Mike, Dec 26: siege seemed to have
  none): `shot` in the unit's look, an id from `projectiles.json`. Every
  siege unit must name one, others may; without it they shoot the bolt. The
  picture grows with the tier. `game_view.gd _shoot` shows it for every kind
  of attack and for misses; a new attack event must be in
  `NetSession.VISUAL_EVENTS` (`tests/test_shots.gd` checks all of this).
- Drawing files (Mike, Dec 23): each drawing is a PNG in the player's
  documents, folder "Artism Wars Drawings" (not "Artism Wars", which is
  Mike's copy of this repository); without a usable documents folder,
  `user://drawings`. `src/art/drawing_file.gd` keeps the whole drawing in a
  private PNG chunk; a picture without it loads as a new, untagged drawing
  and its file is never overwritten. Family slots point at the id in the
  file, not its name, so files may be renamed or copied. "Save as" goes
  on with the new file, like Paint's. Older JSON files move in
  on start and end up in `user://drawings/moved`. Test with
  `--drawings=DIR`.
- Player-made family (Mike, Dec 22): drawings never go into existing
  families, only into the player's own, rule id `custom`
  (`player_made: true`: free, always owned, never drawn by bots). Four
  paintings, tank, support, DPS and siege, with preset stats for now.
  `catalog.drawn_lines()` lists the units a drawing may fill, and the host
  refuses any other. `user://my_family.json` keeps the families' names and
  which drawing is which creature; an empty stage borrows the nearest one in
  its line. In the studio you pick a role and a tier, then "Save as DPS
  Tier 1" puts the open drawing there, and "Take previous tier data" starts a tier
  from its own copy of the one before (Mike, Dec 23). Names belong to the
  unit (role and tier, `unit_names` in `my_family.json`), saved with "Save
  name"; one without takes its drawing's name and counts up (`names()`); bringing the family to
  battle happens only on the loadout page.
  Clicking a role or tier opens its drawing (Mike, Dec 23), each open
  drawing in a tab that keeps its own undo (`_open`). "Save to" puts the open
  one in any other place.
- No autosave in the studio (Mike, Dec 23): players choose when to save.
  Each tab draws on `work`, a copy; the library's `drawing` is what was last
  saved, and the family, the menus and matches only ever see that. Read the
  paper with `_work(it)`, change the panel's creature through `_editing()`,
  and save with `_save_item`. Stat points and abilities wait in `_points`,
  typed names in `_drafts`. "Save and update DPS Tier 1" saves all of a unit.
  Closing a tab, the studio or the game with unsaved work asks first
  (`_ask_to_save`). A new kind of setting must follow the same rule.
- Artist skins (Mike, Dec 23): looks of the Artist, skin kind "artist" in
  `progression.json`, names and 3 x 3 sheets in `artist_skins` of
  `data/presentation/default.json`; a new one is an id, an entry and a PNG in
  `art/workers/`. Every family has one (Mike, Dec 26): the starters' are the
  Illuminator, Futurist and Cartoonist, any other family's has the family's id
  and its look under `artist` in the family's presentation file
  (`one_per_family`; a test checks it). `tools/artist_skin_art.py` and `artist_skin_art_third.py` draw the
  placeholders. "mine" is the player's own: a drawing in the library's
  slot "lead" (the studio's last place, `ARTIST_LINE`), baked by
  `Puppet.bake(d, true)` with paint and bow rows instead of an attack. The
  skin id travels with the loadout as the seat setting `artist`, the drawing
  with the others, only while it is worn. Draw any Artist through
  `sprites.worker_*` with the seat. The rules never see either.
- Several families of their own (Mike, Dec 26): up to `copies` in `custom.json`
  (12; the same number and a color each in the presentation file).
  `src/sim/family_copies.gd` clones the one file while loading: family
  `custom2`, unit `custom2_tank_1`, painting `custom2_1_tank`. Rules, points
  and prices are the same in all; abilities are shared. So never test for
  "custom": ask `progression["player_made"]`, `drawn_lines(families)`, and
  `distinct_families()` where copies must not count double (bots, balance).
  `my_family.json` holds which exist (`families`), their `family_names`, and
  the slots, names and points of all side by side; the first keeps its old
  ids. `profile.set_mine` takes a deleted one out of the loadout. Any number
  of them fit in a loadout, and only those in it travel to a match
  (`main.gd _pack_drawings`). In the studio `_family` is the picked one and
  `_lines_of` has them all: unsaved work and "used for" texts cover every
  family. The loadout page lists the player's own on top, with a card that
  starts a new one.
- The studio's save buttons sit below the scrolling part of the right panel,
  so they are always in sight.
- Stat points (Mike, Dec 22): each of those paintings has points to spread
  over its stats. `points` in `custom.json` gives every stat its base points
  and percent per point; the printed stats are the base spread. The spread
  is saved in `my_family.json`, travels with the loadout as the seat setting
  `points` (`catalog.clean_points` repairs it) and gives the seat its own
  unit rules: in the sim always read stats through `rules_of(u)` or
  `unit_rules(seat, id)`, never `catalog.units` directly. The catalog checks
  Mike's stat rules at both extremes. After changing numbers rerun
  `tools/balance_lab.gd -- --only=points` and the league with `--points=`.
- Support spells (Mike, Dec 23): the player-made Support picks one spell for
  free (`spells` in `custom.json`: mending, shield, haste, lifesteal, rally,
  frost), the same for every tier and stronger each tier. The choice is saved
  and sent as `spell` inside the painting's stat points; the stat
  `spell_power` scales any spell through `catalog.spell_amount(ability,
  rules)`, so never read an ability's `amount`, `haste_pct`, `slow_pct` or
  chain `damage` directly. After changes run `tools/balance_lab.gd --
  --only=spells [--spell=ID]`.
- Family abilities (Mike, Dec 23): owning a family unlocks its signature
  ability for the player's own creatures. `catalog.spells[line]["choices"]`
  gets every family's signature under the family's id, so a new family adds
  one by itself. Any role may carry one; for the others it takes `cost`
  points and works at `strength_pct` (`spells` in `custom.json`). `afford()`
  takes the points off the highest stats. The host checks that it is legal
  and paid for, not that the family is owned: `art_studio.battle_points()`
  leaves locked ones out. The list is `src/ui/ability_menu.gd` (search and
  kinds, built for hundreds); kinds are explained by `ability_kinds` in the
  presentation catalog.
- Drawn heroes (Mike, Dec 23): the player-made family has one melee and one
  ranged hero (`heroes` in `custom.json`), each a line of its own in
  `catalog.drawn_lines()` (`hero` = its side, one creature, no tiers). Stat
  points and spells are keyed by the hero's id beside the paintings' ones.
  Its choices (`hero_spells`) are whole hero abilities and free, never the
  troops' signatures; `HERO_SPELL_KEYS` says
  which numbers spell power scales. In the sim ask `hero_rules(seat, id)` or
  `_ability(u)`, never the roster. After changing numbers rerun
  `tools/balance_lab.gd -- --only=spells --quick --role=custom_hero_melee`
  (and `_ranged`).
- Test builds: `all_free` in `progression.json` opens every family to
  everyone and hides the shop and the first pick (Mike, Dec 21). Set it to
  false to bring prices back; saved Paint and purchases are untouched.
- Balance (Dec 21, `docs/balance/`, rerun `tools/balance_lab.gd` after stat
  changes): towers outreach siege (catalog check), splash extra targets take
  `splash.damage_pct`, galleries are capped per seat (`max_per_seat`,
  "building_limit"); when to paint them should stay a real choice.
- Galleries (Mike, Dec 24): ten tiers like the troop paintings, and a seat of
  the smaller team may own more (`share_with_larger_team`), so that both teams
  can own as many in total. Ask `sim.building_limit(seat, id)`, never
  `max_per_seat`.
- Units have round bodies and never stand inside each other (Mike, Dec 26:
  "Units are STACKED"). A troop with a shorter reach may pass through friends
  with a longer one, but only when `_room_beyond` finds it a free place behind
  them. While it overlaps somebody it carries `inside`; if it stops there,
  `_step_apart` makes the longer-reaching friend step aside, or the troop
  itself, or squeezes both outward. New code that can put a ground troop on
  top of another must set `inside`. Body size is `unit_body_radius_units`,
  picture size `sprite_height_tiles` "unit": pictures much taller than two
  bodies look stacked again. Check with `tools/stack_lab.gd` (also
  `--crowd=600 --picture=1`): under 5% inside another.

## Delivery stages (GDD 22)

1. Two clients (done)
2. Production: upgrades, refunds, sale, every family's four paintings (done)
3. Defense: terrain, towers, armor classes, elevation roll (done)
4. Assaults: paid reinforcements, yard damage, heroes (done)
5. Review build: AI, 1v4, timers, LAN/internet, rejoin, rematch, 8 seats

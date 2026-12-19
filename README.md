# Artism Wars

A multiplayer siege game for Godot 4.8. Players own buildings; each team's
CPU owns the army. Buy a workshop, it launches troops on its own, and your
team's CPU marches them down the lane to break the enemy stronghold.

This is the **Stage 1 prototype** from the design document: the Straight
map, the Army Tent, CPU-controlled Scouts, income, the stronghold and
two-player multiplayer over ENet. All art is placeholder shapes.

## Play

1. Install [Godot 4.8-stable](https://godotengine.org/download/archive/4.8-stable/) (standard build, not .NET).
2. Open `project.godot` in Godot and press Play, or run `godot --path .`.
3. Choose one:
   - **Singleplayer vs Easy bot**: offline, same rules as multiplayer.
   - **Host**: shares UDP port 7777 by default. Your friend picks **Join**
     with your address and port. Press **Start match** once they appear.
     Playing over the internet may need UDP port forwarding on the host's router.

In a match, click a plot in your yard (left side for Red, right for Blue)
and press **B** or the build button to buy an Army Tent for 80 coins. You
start with 160 coins and earn 2 per second. Each Tent launches a Scout every
4 seconds for free. Scouts fight automatically.

Keys: **B** build, **Space** your yard, **F** the front line, **WASD** pan,
mouse wheel zoom.

On a client, the top bar shows **Replay check**: the client re-simulates the
host's command log and compares state hashes every second. The result
screen confirms the result and final hash match the host.

## Develop

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run_tests.gd   # 25 rule and determinism tests
tools/net_smoke.sh                                # host + client over localhost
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

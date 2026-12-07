# 燈塔守夜人 · Lighthouse Night Watch

A single-screen roguelite. You turn a lighthouse beam with the mouse to burn what crawls out of the dark, and survive five nights.

This repository holds the **phase 1 prototype** from the design doc 《燈塔守夜人》遊戲設計文件. The doc's roadmap scopes phase 1 as the beam and focus, 3 enemies and 8 upgrade cards. Its gate: 7 of 10 playtesters choose to play again.

![Title](docs/screenshots/title.jpg)

| Night 4, prism focus | Level-up |
| --- | --- |
| ![Night 4](docs/screenshots/night4-prism.jpg) | ![Level-up](docs/screenshots/level-up.jpg) |

## Run it

1. Install [Godot 4.5](https://godotengine.org/download) (standard build, not .NET).
2. Open `project.godot` in Godot and press **F5**.

A first run starts with the doc's night-1 tutorial: 3 mistworms with the timer paused, a shard hint, and a crab at 0:30 that teaches focus. After night 1 is cleared, the tutorial does not show again.

## Controls

| Action | Mouse + keyboard | Gamepad / Steam Deck |
| --- | --- | --- |
| Turn the beam (max 180°/s) | Move the mouse | Right stick |
| Focus (uses fuel) | Hold left click | Hold RT |
| Pick a card | Click, or 1 / 2 / 3 | Left stick or D-pad + A |
| Reroll cards | R | Y |
| Pause | Esc | Start |

## What's in the prototype

Every number below comes from the doc's tables, unless it is listed under "Differences from the doc". All numbers live in [`scripts/data/game_data.gd`](scripts/data/game_data.gd).

- **Beam:** normal 30° / 400 px / 20 DPS; focus 12° / 520 px / 60 DPS, ignores armour. Damage ticks every 0.1 s.
- **Fuel:** 100 max, drains 10/s while focusing, regenerates 5/s starting 0.5 s after focus ends. Running dry locks focus until fuel is back to 30.
- **Light shards:** they fly home only once a beam touches them, and fade after 10 s in the dark. Level n→n+1 costs 10 + 5(n−1) shards.
- **Level-ups:** 0.5 s of slow motion, then 3 distinct cards weighted 60/30/10 by rarity, with 1 reroll per run. Cards that hit their stack cap stop appearing.
- **Nights:** 180 s each. Spawn rate is threat per second and ramps from 50% to 150% across the night. The 5-night curve and HP multipliers are Grey Cape's (灰岬). Each night heals 10.
- **Enemies:** 霧蟲 mistworm, 影鴉 shadow crow, 甲殼蟹 shell crab (armoured).
- **Cards:** 寬鏡, 長焦, 熾芯, 節油, 厚牆 (common); 雙光, 熱點 (rare); 三稜鏡 (legendary).
- **Screens:** title (the beam follows the cursor over the menu), HUD, night banner and 3 s summary, level-up cards, pause, result (黎明已至 / 燈火熄滅, with retry one click away).
- **Languages:** 繁體中文 and English, switchable on the title screen. The bundled font is a small subset of Noto Sans TC.
- **Placeholder audio:** synthesised at startup and panned by position. It covers the shard "ding" that climbs in pitch, enemy burn pops, hurts, the level-up bell and the beam hum.

## Differences from the doc

| Area | Doc | Prototype | Why |
| --- | --- | --- | --- |
| Crab HP | 90 | 68 | The doc's armour balance relies on lamps (油燈 ignores armour). With no lamps and 90 HP, the bot won 0 of 8 runs. At 68 it wins most runs with little health left. Restore 90 when lamps land. |
| Night 5 | Boss 深淵之眼 at 0:90 | Ends like nights 1–4 | The boss is phase 3 content. |
| Between nights | Day phase: whale oil, lamps | 3 s summary, then the next night | Lamps, oil and the day phase are later phases. |
| 雙光 Twin Beam | "DPS 為主光束的 40%" | 40% of the *normal* beam | It never focuses, so it scales with the normal beam. Easy to change in `sim.gd`. |
| Every card maxed | (not covered) | Further level-ups heal 10 | Only 8 cards exist, so a full run (~Lv 27) runs out of picks. |
| Night end | (not covered) | Leftover shards fly home at dawn | Avoids losing shards the moment the last enemy dies. |

Not built yet: lamps and whale oil, wicks and the workshop (meta progression), items, 5 more enemies, 16 more cards, 2 more islands, endless mode, settings menu, the real art, music and SFX.

## Tests and balance

Tests run without a window and need only the Godot binary:

```sh
godot --headless --path . --script res://tests/sim_test.gd       # rules checks + 6 bot runs
godot --headless --path . --script res://tests/balance_sweep.gd  # compare rule variants
```

`sim_test.gd` checks the doc's formulas: turn rate, fuel, armour, shards, levels, offers, cards and the tutorial. Then an autopilot plays six full runs. Latest result: the bot won 5 of 6 runs, ending around **Lv 27** after about 16.5 minutes of night time. The doc predicts a run of ~1,980 threat reaches ~Lv 27. The bot aims perfectly but plays naively, so treat its win rate as a rough upper bound for a first-time player.

## Debug flags

Pass these after `--` on the command line, or set them in Godot under *Project Settings → Editor → Run → Main Run Args*:

```
--night=3                 start at night 3
--cards=prism,ember_core  start with these cards (ids in game_data.gd)
--night-length=20         20-second nights for quick checks
--hp=5                    start with 5 health
--autoplay                the bot plays (attract mode, recordings)
--seed=42  --lang=en  --tutorial  --no-tutorial
```

## Layout

```
scripts/data/game_data.gd   every balance number, with doc references
scripts/sim/                the rules: no nodes, deterministic per seed
  sim.gd                    beam, fuel, spawning, damage, shards, levels, nights, tutorial
  autopilot.gd              the bot used by tests and --autoplay
scripts/view/world_view.gd  procedural placeholder art in the doc's palette
scripts/ui/                 HUD, cards, title, pause, result
scripts/loc.gd              strings (繁中 / English)
scripts/sfx.gd              synthesised placeholder sounds
tools/build_fonts.py        rebuilds the font subset after any Chinese text changes
```

The sim never touches nodes. The view only reads the sim's state and drains its event list. So art, UI and audio can be replaced without changing the rules, and the rules can be tested headless.

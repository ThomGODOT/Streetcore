# Race System — Godot 4.x

Checkpoints → lap timing → medal tiers → currency reward, wired to the
`Garage` autoload from the upgrade system.

## What's included

```
scripts/checkpoint.gd                Area3D trigger, detects the player car
scenes/checkpoints/Checkpoint.tscn   Reusable checkpoint template
scripts/race_manager.gd              Core state machine: order, laps, timing, medals, reward payout
scripts/race_hud.gd + scenes/ui/RaceHUD.tscn         Live timer/lap HUD
scripts/results_screen.gd + scenes/ui/ResultsScreen.tscn   Finish screen with medal + reward
scripts/track_controller_example.gd  Example wiring - adapt into your track's own script
```

**Requires the Garage system from before** (`Garage.gd` autoload) — race
rewards call `Garage.add_currency()` directly.

## Install steps

1. Copy `scripts/`, `scenes/`, `themes/` into your project (skip
   `mobile_theme.tres` if already installed).

2. **Tag your car.** Select your `SVD_BODY` car's root node → Node dock →
   Groups tab → add it to a group called `player_car`. (Or call
   `add_to_group("player_car")` in your car's `_ready()`.)

3. **Build your track's checkpoints.**
   - Create an empty `Node3D` in your track scene, name it `Checkpoints`.
   - Duplicate `Checkpoint.tscn` around your track, as children of
     `Checkpoints`, **in driving order**. Resize each `CollisionShape3D` to
     span the track width.
   - On the **last** checkpoint (the finish/start line), tick
     `is_finish_line = true` in the Inspector.
   - Set each checkpoint's `collision_mask` to match whatever physics layer
     your car's RigidBody3D is on (defaults to layer 2 — change if yours
     differs).

4. **Add the RaceManager.** Add a plain `Node` to your track scene, name it
   `RaceManager`, attach `race_manager.gd`. In the Inspector:
   - `Checkpoints Parent` → drag your `Checkpoints` node in
   - `Total Laps` → however many laps
   - Tune `gold_time` / `silver_time` / `bronze_time` (total race time in
     seconds) and the reward amounts to fit your track length

5. **Add the HUD and Results screen** as children of a `CanvasLayer` (or
   plain `Control`) in your track scene:
   - Instance `RaceHUD.tscn` — set `race_manager_path` to your `RaceManager`
     node, or just add `RaceManager` to the group `race_manager` and the HUD
     will find it automatically.
   - Instance `ResultsScreen.tscn` — starts hidden, call `show_results(result)`
     on it when the race finishes.

6. **Wire them together.** Use `track_controller_example.gd` as a template —
   copy its `_ready()` logic into your track's own controller script (or
   just use that script directly if you don't have one yet). It connects
   `RaceManager.race_finished` → `ResultsScreen.show_results()`, and hooks
   up the Retry/Garage/Menu buttons.

## How the reward works

`RaceManager` compares total race time against `gold_time` / `silver_time` /
`bronze_time` and calls:

```gdscript
Garage.add_currency(base_reward + medal_bonus)
```

Default: base $500, +$1000 gold / +$500 silver / +$200 bronze. Missing all
three thresholds still pays `base_reward` — tune this in the Inspector or
directly in `race_manager.gd`'s `@export` values.

## Anti-cheese built in

- Checkpoints must be hit **in order** — driving backwards through one or
  skipping ahead does nothing until you come back and hit the correct next
  one.
- The race clock only starts once checkpoint 0 is crossed, so players can
  free-roam before starting without it counting.

## Extending later

- **Placement/AI opponents:** not included — this is a solo time-trial
  reward loop. If you add AI racers, `race_finished` result dict is a good
  place to add a `"placement"` key and scale the reward off that too.
- **Per-track best times:** `RaceManager` doesn't persist best times between
  sessions yet — if you want a local leaderboard, save `best_lap_time` /
  total time to a `ConfigFile` keyed by track name, same pattern as
  `Garage.save_game()`.

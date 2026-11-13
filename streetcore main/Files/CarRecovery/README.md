# Car Recovery (Flip Respawn) — Godot 4.x

The "car flipped over, respawn it" mechanic, same idea as NFS. Auto-detects
being upside down for a sustained moment, plus a manual reset button for
whenever the player wants it. Respawns at the last checkpoint passed, not
back at the start line.

## What's included

```
scripts/car_recovery.gd        NEW - flip detection + respawn logic
scripts/recovery_button.gd     NEW - manual "reset car" button controller
scenes/ui/RecoveryButton.tscn  NEW - the button itself
scripts/race_manager.gd        PATCHED - tracks the last checkpoint's transform
scripts/car_spawner.gd         PATCHED - wires CarRecovery to the spawned car automatically
```

## Install steps

1. Copy `scripts/car_recovery.gd`, `scripts/recovery_button.gd`,
   `scenes/ui/RecoveryButton.tscn` into your project.
2. Overwrite `race_manager.gd` and `car_spawner.gd` with these patched
   versions.
3. In each track scene, add a plain `Node` (a sibling of `CarSpawner` works
   fine), name it `CarRecovery`, attach `car_recovery.gd`. Set **Race
   Manager Path** in the Inspector to your `RaceManager` node.
4. On your `CarSpawner` node, set the new **Recovery Path** export to that
   `CarRecovery` node.
5. Add `RecoveryButton.tscn` into the same `CanvasLayer` as your other race
   UI. Set its **Car Recovery Path** to the same `CarRecovery` node.

That's the whole wiring - no signals to connect by hand.

## How the auto-detect works

Every physics frame, it checks the car's "up" direction against world up
(`Vector3.UP`) using a dot product. Below `flip_dot_threshold` (default
`0.2`, meaning tilted more than ~78°) counts as flipped. It has to stay that
way for `flip_hold_time` (default `1.5` seconds) before auto-respawning -
long enough that a normal jump/landing wobble won't falsely trigger it, short
enough that being actually stuck upside down doesn't feel like forever.

## Where it respawns

- If the car has passed at least one checkpoint this race, it respawns at
  that checkpoint's exact position/rotation.
- If the race hasn't started yet (no checkpoint crossed), it respawns at
  `CarSpawner`'s own position - basically back to the start grid.
- Either way, it's lifted `respawn_height_offset` (default `1.0`m) above
  that point so it doesn't clip into the road surface on landing.

## What it does NOT reset

Only position, velocity, and angular velocity. Lap count, checkpoint
progress, and the race timer are untouched - recovering just gets you back
on track, it doesn't cost you your race progress. This matches how NFS and
similar games handle it.

## Tuning

- `flip_dot_threshold` — lower it (toward `-1.0`) if it's triggering too
  eagerly on ramps/jumps; raise it (toward `1.0`) if it's too forgiving of
  being flipped.
- `flip_hold_time` — how long to wait before auto-respawn kicks in.
- `respawn_height_offset` — raise this if the car still clips into the
  ground on respawn on bumpy sections of track.

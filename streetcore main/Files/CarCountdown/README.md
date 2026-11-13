# Start Countdown — Godot 4.x

3-2-1-GO before the race starts. Freezes the car so nobody (including you,
testing solo) can jump the start.

## What's included

```
scripts/countdown_overlay.gd
scenes/ui/CountdownOverlay.tscn
```

## Install steps

1. Copy `scripts/` and `scenes/` into your project.
2. Add `CountdownOverlay.tscn` as a child of the same `CanvasLayer` in your
   track scene that holds `RaceHUD`, `ResultsScreen`, and `PauseOverlay`.
3. Select it, set **Car Path** in the Inspector to your `SVD_BODY` car node
   (drag it in from the scene tree).
4. That's it - on scene load it freezes the car, counts `3, 2, 1, GO!`, then
   unfreezes it. Driving forward after GO crosses checkpoint 0 like before
   and starts the race timer exactly as it already does.

## Important assumption

This uses the built-in `freeze` property, which only exists on
`RigidBody3D`. Your `SVD_BODY` needs to actually extend `RigidBody3D` (not
`CharacterBody3D` or a plain `Node3D`) for `_car.freeze = true` to work. Given
what's in `car.gd` (uses `apply_central_impulse`, `mass`, etc.) it should be —
but if you get an error on that line, open `car.gd` and check the `extends`
line at the top to confirm.

## Order of operations if you're also using PauseOverlay

No conflict - `CountdownOverlay` only touches `freeze` on the car itself. It
doesn't touch `get_tree().paused`, so the two systems don't interfere with
each other. Just don't let the pause button be tappable during the
countdown if you want to be strict about it — not required, just a nice-to-have
(hide `PauseOverlay`'s pause button until `countdown_finished` fires, if you
want that polish).

## Tuning

- `Counts` (Array) — change the text sequence, e.g. add a `"Ready?"` before
  `"3"` if you want a longer wind-up.
- `Seconds Per Count` — default 1.0s per number.
- `Hide Delay After Go` — how long "GO!" stays on screen before the overlay
  disappears completely.

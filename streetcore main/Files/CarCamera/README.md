# Chase Camera Upgrade — Godot 4.x

Replaces your `cam.gd` with a smoothed chase cam (speed FOV + shake support)
and adds a touch-drag rotation toggle.

## What's included

```
scripts/camera_rig.gd            REPLACES cam.gd - same node type (Marker3D), same core exports
scripts/camera_touch_control.gd  Toggle button + drag-to-orbit logic
scenes/ui/CameraTouchControl.tscn
```

## Install steps

1. **Replace your existing `cam.gd`** with `camera_rig.gd` (same script,
   attached to the same Marker3D node you already have — just swap the file
   contents, or delete the old script and attach this one). Your existing
   `car`, `enabled`, and `self_align` Inspector values carry over unchanged.

2. **Make sure a `Camera3D` exists as a child** of that Marker3D node. If you
   don't already have one there, add one — FOV effects need it. Positioning
   still works fine without it (you'll just get a warning in the Output
   panel).

3. New tunables appear in the Inspector under **Follow**, **Speed Effects**,
   and **Look Ahead** groups — defaults are reasonable, but worth playing
   with `position_smoothing` / `rotation_smoothing` (higher = snappier,
   lower = floatier) to match your car's feel.

4. **Add the touch rotation toggle:** put `CameraTouchControl.tscn` in the
   same `CanvasLayer` as your other race UI. Select it, set **Camera Rig
   Path** in the Inspector to your camera Marker3D node.

## About the drag area placement

`DragArea` (the invisible region that captures the rotate-drag) is set to
cover roughly the **top 55% of the screen** by default — deliberately kept
away from the bottom half, where your steering wheel/pedals/joystick touch
controls already live, so they don't fight for the same touches. If your
control layout is different, adjust `DragArea`'s anchors in the scene to
whatever region is actually clear in your HUD.

## How the toggle works

- **Off (default):** camera behaves like before — snaps behind the car's
  heading, `self_align` respected.
- **On:** dragging anywhere in `DragArea` orbits the camera horizontally.
  It holds wherever you release it — drag again to keep adjusting. Toggling
  back off returns to auto-align smoothly (via the same rotation smoothing
  as normal following).

## Triggering camera shake

Not wired to anything automatically (there's no "hard landing" or "wall
hit" event in your current scripts to hook it to). When you're ready, call
this from wherever that moment happens — e.g. inside `car.gd` if you add a
collision-impact check, or from `RaceManager` on certain events:

```gdscript
camera_rig.trigger_shake(0.6, 0.3)  # strength, duration in seconds
```

`shake_enabled` in the Inspector turns it off entirely if you'd rather skip
this for now.

## Notes

- FOV smoothing and shake both run in `_process()` (visual-frame rate),
  while positioning stays in `_physics_process()` to stay in sync with the
  car's physics — this avoids camera jitter when your project's physics
  tick rate differs from the render frame rate.
- `look_ahead_amount` defaults to `0` (off). It's there if you want the
  camera to peek slightly into corners based on the car's turn rate — try
  `0.5–1.5` if you want to experiment with it later.

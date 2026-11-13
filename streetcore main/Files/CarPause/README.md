# Pause Menu — Godot 4.x

Touch-friendly pause button + full pause panel (Resume / Restart / Settings /
Main Menu / Quit), using Godot's real `SceneTree.paused` — so your car
physics, RaceManager, and checkpoints all freeze automatically with zero
changes needed on your end.

## ⚠️ Includes a required patch: race_manager.gd

Your original `RaceManager` measured race time with `Time.get_ticks_msec()` —
real wall-clock time. That keeps ticking even while `get_tree().paused = true`,
so without this patch, pausing would silently still count against your race
time. The patched version in this package accumulates time via
`_physics_process(delta)` instead, which Godot automatically skips while the
tree is paused. **Replace your existing `race_manager.gd` with the one in
this package.** Nothing else about its API changed — signals, exported vars,
and `get_elapsed_time()` all work exactly the same from the outside.

## What's included

```
scripts/race_manager.gd       PATCHED - replaces the one from the race system package
scripts/pause_overlay.gd      Pause button + panel logic
scenes/ui/PauseOverlay.tscn   The scene itself
```

## Install steps

1. Copy `scripts/pause_overlay.gd` and `scenes/ui/PauseOverlay.tscn` into
   your project.
2. **Overwrite** `res://scripts/race_manager.gd` with the patched version
   here.
3. In your track scene, add `PauseOverlay.tscn` as a child of the same
   `CanvasLayer` that holds your `RaceHUD` and `ResultsScreen`.
4. That's it — no signals to wire manually. It finds `SettingsMenu.tscn` and
   pauses/resumes the whole tree on its own. Just double check
   `main_menu_scene_path` in the Inspector points at your actual
   `MainMenu.tscn` path.

## How it avoids the "menu is paused too" trap

A common bug: pause the tree, and now your pause menu's own buttons stop
receiving input because they're paused too. This is handled by setting
`process_mode = Node.PROCESS_MODE_ALWAYS` on the `PauseOverlay` root in
`_ready()` — everything under it (the buttons, the settings panel) inherits
that by default, so it keeps working while the rest of the game is frozen.
You don't need to touch process_mode anywhere else; your car, RaceManager,
and checkpoints use the default (`PROCESS_MODE_INHERIT`), which is exactly
what makes them correctly stop.

## Back button / Esc support

`_unhandled_input()` listens for the built-in `ui_cancel` action, which maps
to Esc on desktop and the Android back button out of the box — so both open
the pause menu (or resume, if already paused) without extra setup. If you've
remapped `ui_cancel` in Input Map, this still works the same way.

## Notes

- Settings changed mid-race (graphics quality, etc.) apply immediately via
  the same `GraphicsSettings.apply_all()` call as the main menu — no special
  handling needed here.
- Restart reloads the whole scene (`reload_current_scene()`), which resets
  `RaceManager`'s state naturally since it's re-instanced from scratch.

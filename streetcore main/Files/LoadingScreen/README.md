# Loading Screen — Godot 4.x

Async loading screen for the one transition in your game heavy enough to
need it: Track Select → race track. Real progress bar backed by Godot's
threaded resource loader, not a fake animation.

## Why only this one transition

Menu-to-menu swaps (Garage, Car Select, Settings, back to Main Menu) are
light UI scenes - they load near-instantly, and routing them through a
loading screen would just be an unnecessary extra tap with nothing to show
for it. Your track scenes are the heavy ones (3D environment meshes, the
spawned car model, physics setup) - that's where a frozen frame or a hitch
would actually be noticeable, and where an async load actually helps.

## What's included

```
autoload/SceneLoader.gd         NEW - hands off which scene to load
scripts/loading_screen.gd       NEW - does the actual async loading + progress
scenes/ui/LoadingScreen.tscn    NEW - the screen itself
scripts/track_select.gd         PATCHED - routes track loads through SceneLoader
```

## Install steps

1. Copy `autoload/SceneLoader.gd`, `scripts/loading_screen.gd`,
   `scenes/ui/LoadingScreen.tscn` into your project.
2. Register the autoload: Project Settings → Autoload → path
   `res://autoload/SceneLoader.gd`, name `SceneLoader`.
3. Overwrite `track_select.gd` with this version - the only change is that
   tapping a track card now calls `SceneLoader.goto_scene(...)` instead of
   `get_tree().change_scene_to_file(...)` directly.

That's it - no other scene needs touching.

## How it works

`SceneLoader.goto_scene(path)` stores the target path, then swaps to
`LoadingScreen.tscn` (which loads instantly - it's a tiny UI scene).
`LoadingScreen` then calls `ResourceLoader.load_threaded_request()` on the
real target, polls its progress every frame, updates the bar, and once
fully loaded, switches to it with `change_scene_to_packed()`. The car,
track, physics - none of it blocks the main thread while this happens, so
the UI (and the "Loading..." text) stays responsive the whole time.

A `minimum_display_time` (default `0.5`s) keeps the screen up briefly even
if the load finishes instantly (e.g. already cached) - stops it from
flashing on and off, which reads as more of a glitch than a loading screen.

## The spinner

`Spinner` is a `TextureRect` with no image assigned by default - drop any
icon (a ring/circle graphic works well) onto it in the Inspector and it'll
spin automatically. If you leave it empty, that's fine too: the "Loading..."
text already cycles through dots (`Loading.` → `Loading..` → `Loading...`)
as a built-in indicator that doesn't need an image asset at all.

## Rotating tips

Edit the `TIPS` array in `loading_screen.gd` - one is picked at random each
time the screen shows. Good place to reinforce mechanics players might miss
(the recovery button, checkpoint order, drag-to-look camera, etc.).

## Optional follow-on (not included)

`Retry` on your results screen calls `get_tree().reload_current_scene()`,
which reloads the same track but doesn't go through this loading screen.
That's a smaller hitch than a fresh track load (assets are likely still
cached), so I left it as-is - but if you notice a stutter on Retry too, the
fix would be routing that through `SceneLoader.goto_scene()` as well instead
of `reload_current_scene()`.

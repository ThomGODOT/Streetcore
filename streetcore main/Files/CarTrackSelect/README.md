# Track Select Screen — Godot 4.x

A grid of track cards (name, lap count, best time), tapping one loads that
track directly. Includes a small persistent best-times system.

## What's included

```
scripts/track_entry.gd         Resource: one per track (id, name, scene path, thumbnail, laps)
autoload/TrackRecords.gd       Stores + persists best time per track
scripts/track_select.gd        Builds the grid from your configured tracks
scenes/ui/TrackSelect.tscn     The screen itself
scripts/main_menu.gd           PATCHED - Play now opens Track Select instead of one fixed track
scripts/race_manager.gd        PATCHED - adds "Track Id" so results feed into TrackRecords
```

## Install steps

1. Copy `scripts/`, `autoload/`, `scenes/` into your project.

2. **Register the new autoload:** Project Settings → Autoload:
   - Path: `res://autoload/TrackRecords.gd`
   - Node Name: `TrackRecords`

3. **Overwrite** `main_menu.gd` and `race_manager.gd` with the patched
   versions here. Nothing else in either file changed besides what's
   described below - your existing Inspector values on those nodes still
   apply.

4. **Configure your tracks.** Select the `TrackSelect` root node in
   `TrackSelect.tscn`, find the **Tracks** array in the Inspector, and add
   one entry per track:
   - `id` — any unique short string, e.g. `"street_circuit"`
   - `display_name` — shown on the card, e.g. `"Street Circuit"`
   - `scene_path` — e.g. `"res://scenes/world.tscn"` (your first track) and
	 your second track's path
   - `thumbnail` — optional; leave empty for a plain placeholder card
   - `laps` — informational label only, doesn't control the actual race

5. **Match each track's RaceManager to its TrackEntry.** In each track
   scene, select the `RaceManager` node and set **Track Id** to the same
   string you used for that track's `id` above (e.g. `"street_circuit"`).
   This is what lets best times show up on the right card.

6. **Set the Main Menu's Play button target.** It already defaults to
   `res://scenes/ui/TrackSelect.tscn` — just confirm that matches where you
   put the file.

## How it flows now

```
MainMenu → [PLAY] → TrackSelect → [tap a card] → that track's scene
														│
											  race finishes → results screen
											  → TrackRecords saves best time
											  (if it beat the previous one)
```

## Notes

- If `scene_path` is wrong or the file doesn't exist, tapping that card logs
  an error in the Output panel instead of silently failing — check there
  first if a card doesn't load.
- Best times persist across sessions the same way `Garage` does (a small
  `ConfigFile` in `user://`), so no extra save wiring needed on your end.
- Leaving a `RaceManager`'s `track_id` blank just skips recording — useful
  for a test/practice track you don't want cluttering the select screen's
  times.

# Car Ownership, Selection & Buying — Godot 4.x

This is the biggest patch yet — it changes how cars get into your track
scenes. Read the whole thing before installing; a few steps are manual scene
edits I can't do for you.

## What's included

```
autoload/PlayerCars.gd           NEW - car catalog, ownership, selection
autoload/Garage.gd               PATCHED - upgrades are now per-car, not global
scripts/car_upgrade_applier.gd   PATCHED - reads per-car multipliers
scripts/garage_menu.gd + GarageMenu.tscn   PATCHED - shows/edits the selected car's upgrades
scripts/car_select.gd + CarSelect.tscn     NEW - dealership + car picker
scripts/car_spawner.gd           NEW - spawns the selected car into a track
scripts/camera_rig.gd            PATCHED - adds set_car() for dynamic spawning
scripts/countdown_overlay.gd     PATCHED - adds begin() for dynamic spawning
scripts/main_menu.gd             PATCHED - adds a Cars button
scripts/track_select.gd          PATCHED - fixed Back button (see note below)
```

## ⚠️ Read first: a pre-existing bug this fixes

The Back buttons on `GarageMenu` and `TrackSelect` previously only emitted a
signal that nothing was listening to — since those are full scene swaps, not
panels embedded in a parent, the signal had no effect and Back likely did
nothing. Both now call `get_tree().change_scene_to_file()` directly. If you'd
already wired something else to `back_pressed` yourself, that still fires
too — this is additive, not a replacement of your wiring.

## Install steps

### 1. Autoloads — order matters here

Project Settings → Autoload. **`PlayerCars` must be listed above `Garage`**
(drag to reorder if needed) — `Garage`'s save-migration logic reads
`PlayerCars.get_selected_car_id()` once at startup, so it needs to already
be initialized.

- `res://autoload/PlayerCars.gd` → name `PlayerCars`
- `res://autoload/Garage.gd` → **replace** your existing `Garage` autoload's
  script with this patched version (same node name, just swap the script)

### 2. Replace patched scripts/scenes

Overwrite: `car_upgrade_applier.gd`, `garage_menu.gd`, `GarageMenu.tscn`,
`camera_rig.gd`, `countdown_overlay.gd`, `main_menu.gd`, `track_select.gd`.

### 3. Add the new files

Copy `PlayerCars.gd` (done in step 1), `car_select.gd`, `CarSelect.tscn`,
`car_spawner.gd` into your project.

### 4. Set up your car catalog

Open `autoload/PlayerCars.gd`, edit `CAR_CATALOG`. You said you've got a few
car scenes ready — for each one, add an entry:

```gdscript
"supra": {
	"name": "Turbo Supra",
	"price": 15000,
	"scene_path": "res://cars/supra/car.tscn",   # that car's own scene
	"thumbnail": null,
	"description": "Higher base power, pricier upgrades.",
},
```

**Requirements for each car's scene:**
- Root node must be `SVD_BODY` (same as your existing car)
- Should NOT already have an `UpgradeApplier` child — `CarSpawner` adds one
  automatically and removes any pre-existing one first, so it's safe either
  way, but cleaner to leave it out
- Exactly one entry should have `"price": 0` — that's the free starter car
  every new player begins with

### 5. Add a "🚗 CARS" button to MainMenu.tscn

In the editor: select `GarageButton` under `MainPanel`, duplicate it
(Ctrl+D), rename the duplicate `CarsButton`, change its text to `🚗 CARS`,
make sure it has `unique_name_in_owner` enabled (right-click → Access as
Unique Name), and position it in the button order wherever you like.

### 6. The big one: swap fixed cars for CarSpawner in each track scene

For **every track scene** (both of yours):

1. Note your current car node's exact position/rotation.
2. Delete the fixed car node (or disable it — your call, but it can't stay
   in the tree alongside the spawned one or you'll have two cars).
3. Add a `Marker3D` at that same transform, name it `CarSpawner`, attach
   `car_spawner.gd`.
4. In the Inspector, set:
   - `Camera Rig Path` → your `CameraRig`/camera Marker3D node
   - `Countdown Overlay Path` → your `CountdownOverlay` node
5. On your `CameraRig` node, **clear the `car` NodePath field** in the
   Inspector (leave it empty) — `CarSpawner` assigns it at runtime via
   `set_car()` now.
6. On your `CountdownOverlay` node, **clear the `car_path` field** too, same
   reason — `CarSpawner` calls `begin()` on it directly.
7. Your `RaceManager`/checkpoints need no changes — they already detect
   whatever's in the `player_car` group, and `CarSpawner` adds the spawned
   car to that group automatically.

## How it all connects now

```
CarSelect → pick/buy a car → PlayerCars.selected_car_id updated
                                        │
Track scene loads → CarSpawner reads selected_car_id → instances that
car's scene at the spawn point → tags it player_car → attaches
UpgradeApplier(car_id) → hands it to CameraRig + CountdownOverlay
										│
GarageMenu → upgrades apply to Garage.owned_tiers[selected_car_id]
			 (completely separate from any other car's upgrades)
```

## Your existing save data

If you've already got Garage upgrade progress saved from before this patch,
`Garage.load_save()` detects the old flat format automatically and migrates
it onto your starter car's `car_id` the first time it loads — you won't
lose your existing upgrades.

## Buying a car later becomes cheap to expand

Adding car #3, #4, etc. going forward is just one more `CAR_CATALOG` entry
in `PlayerCars.gd` plus that car's own scene file — no other script needs to
change.

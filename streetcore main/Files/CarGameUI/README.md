# Car Game UI Kit — Godot 4.x

A modern mobile-friendly main menu + advanced graphics settings system.

## What's included

```
autoload/GraphicsSettings.gd     Singleton: applies, saves, loads all graphics options
scripts/main_menu.gd             Main menu logic (Play/Garage/Settings/Quit + animations)
scripts/settings_menu.gd         Settings UI logic, bound to GraphicsSettings
scenes/ui/MainMenu.tscn          Main menu scene
scenes/ui/SettingsMenu.tscn      Settings scene (instanced inside MainMenu, tabs ready for more)
themes/mobile_theme.tres         Shared dark theme: rounded buttons, sliders, tabs
```

## Install steps

1. Copy the whole `autoload/`, `scripts/`, `scenes/`, `themes/` folders into your project's
   `res://` directory (merge with existing folders if you already have them).

2. **Register the autoload.** Project → Project Settings → Autoload tab:
   - Path: `res://autoload/GraphicsSettings.gd`
   - Node Name: `GraphicsSettings`
   - Click Add.

3. **Set MainMenu as your start scene** (or open it directly to test):
   Project → Project Settings → Application → Run → Main Scene → `res://scenes/ui/MainMenu.tscn`

4. **Point the buttons at your real scenes.** Select the `MainMenu` root node in the editor
   and set the exported fields in the Inspector:
   - `Play Scene Path` → your track/gameplay scene
   - `Garage Scene Path` → your car customization scene

5. **Hook up graphics settings to your 3D scene.** In whatever script controls your
   race/gameplay scene (not the menu), call this once when the scene loads:

   ```gdscript
   func _ready() -> void:
	   GraphicsSettings.register_scene_nodes($WorldEnvironment, $Camera3D)
   ```

   This lets the settings system control bloom, SSAO, reflections, view distance,
   and FOV on your actual camera/environment. Without this call, window-level
   settings (VSync, FPS cap, resolution scale, AA, shadow atlas size) still work
   fine — only the WorldEnvironment-specific effects need the reference.

## Graphics options covered

- Quality presets: Low / Medium / High / Ultra / Custom (auto-switches to Custom
  the moment you touch an individual slider)
- Render resolution scale (0.5x–2.0x) — huge FPS lever on mobile
- Anti-aliasing: Off / FXAA / MSAA 2x-8x / TAA
- Shadow quality (atlas size) + shadow distance
- View/draw distance
- Bloom, SSAO, reflections toggles
- Motion blur toggle + amount
- Field of view slider
- Brightness
- VSync, FPS cap (30/60/90/120/144/Unlimited), window mode

Settings persist to `user://graphics_settings.cfg` automatically on Apply/Back.

## Customizing the look

Everything visual lives in `themes/mobile_theme.tres` — edit the `StyleBoxFlat`
colors there (currently a dark charcoal + red-orange accent) to match your game's
branding. All buttons, sliders, and tabs pull from this one theme.

## Extending the Settings menu

`SettingsMenu.tscn` already uses a `TabContainer` with one "Graphics" tab —
add "Audio" and "Controls" tabs alongside it the same way; they'll pick up the
theme automatically. Add matching sections in `settings_menu.gd`'s `_ready()`
following the same load/connect/apply pattern used for Graphics.

## Notes on mobile

- Buttons use a 64–76px minimum touch height and press-scale animation.
- `MarginContainer` "SafeArea" nodes leave generous top/bottom padding for
  notches and gesture bars — tweak the margin constants per your target devices.
- Default FPS cap is 60 (battery-friendly); Ultra preset doesn't force higher.

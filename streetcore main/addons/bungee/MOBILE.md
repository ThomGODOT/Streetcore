# Mobile (Android / iOS) and Web

The native `BungeeEngineNode` only exists as a Windows DLL. This fork adds a pure
GDScript replacement, `bungee_engine_node_gd.gd`, so the addon works on every
platform without the GDExtension.

## What changed
- `bungee_engine_node_gd.gd` (new): GDScript granular synth with the same API as the native node.
- `bungee_engine_audio.gd`: no more `BungeeEngineNode` type hints. `_create_engine_node()` uses the
  native node when the extension is loaded (Windows), otherwise the GDScript one.
  New inspector option **Synth Backend - Mobile > Force GDScript Synth** to test the mobile path on PC.
- WAV lookup strips `.import` / `.remap`, so sound banks are found inside exported packages.
- Presets are read from `res://` on mobile and custom presets are saved to `user://`.
- The export plugin no longer copies "open content" next to the executable for mobile/web exports.

## Setup
1. Copy `addons/bungee` into the project and enable the plugin.
2. Export > Resources > **Filters to export non-resource files**: add `*.json` (vehicle presets).
3. Make sure the WAVs are imported as uncompressed PCM (not QOA / ADPCM).
4. Touch controls: the simulator reads the input actions `gastrigger`, `braketrigger`,
   `handbraketrigger`, `shiftuptrigger`, `shiftdowntrigger`. Give a `TouchScreenButton` one of those
   names in its **Action** property, or call `update_live_inputs(...)` from your own code.

## Notes
- Expect a console message that no GDExtension library exists for android/ios. It is harmless.
  Delete `addons/bungee/bin` in mobile-only projects to silence it.
- The GDScript synth costs more CPU than the native one and sounds slightly simpler. If a phone
  struggles, drop the engine to one WAV pair (ACC+DCC), disable the transmission whine, and turn off
  features you don't need (turbo, backfire, skid).
- Decoding the WAVs happens once when the engine loads (cached afterwards), so load it during a loading screen.

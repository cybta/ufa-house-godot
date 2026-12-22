# Ufa House (Godot)

Desktop version of the `3d-ufahouse` web app, for Godot 4.8 (Forward+). Open this folder in Godot and press F5.

From a terminal, both full screen (Alt+F4 quits, `--windowed` for a window):

- `.\tools\run_game.cmd`: full resolution, sharpest
- `.\tools\run_game_67.cmd`: 3D at 67% resolution, smoother

## Controls

| Key | Action |
|---|---|
| Click / Esc | Capture / release the mouse |
| WASD + mouse | Walk and look |
| Tab | House tools: Sun, Wallpapers, Measure, Tours |
| E | Open or close the door you are aiming at; with Wallpapers on, change the wall |
| Shift+L | Wall materials and areas |
| M / V | Leave measuring / replay the last tour |
| L | Open-space lamps on/off |
| H | Furniture on/off |
| K | Bedroom A wardrobe lighting on/off |
| E at Bedroom A wardrobe | Slide the selected lower door sideways. Press again to close before choosing another bay. |
| N | Night (or day, after dark), then back to the real time |
| F | Dark / light floor (remembered) |
| P | Entrance mirror / print (remembered) |

## How it is built

- `data/scene.json`: placements, lights, wall finishes, doors and windows, exported from the web app.
- `models/generated/`: doors, windows, lamps, mirrors and entrance tiles, which the web app builds in code.
- `tools/model_import.gd`: runs on every `.glb` import (materials, light units, collision).
- `tools/build_materials.gd`, `tools/build_scene.gd`: write `materials/` and `scenes/main.tscn`.
  **`build_scene.gd` overwrites `main.tscn`, including changes made in the editor.**
- `tools/capture.gd`: renders the views in `data/shots.json`, to compare with the web app.
- `tools/walk_test.gd`: walks from the garden to the upper floor and checks doors and stairs.

## Sun and sky

The game starts at the current date and time in Ufa and follows it, whatever the computer's time zone.
Tab > Sun shows another date or time; closing the panel returns to the real one.

- `scripts/sun.gd`: the sun's position for Ufa and the plan's 17 degree turn from north. It places the sun.
- `addons/sky_3d`: [Sky3D](https://github.com/TokisanGames/Sky3D) 2.1.0 (MIT), unmodified. It draws the sky, clouds, moon and stars.
  Its own clock stays off; `scripts/lighting.gd` sets it. The clouds are decoration, not the real weather.
- `tools/sky_setup.gd`: makes the Sky3D node when the scene is built.

## Recording a tour

Videos always use the same spring daylight, at any hour.

`.\tools\record_tour.ps1 -Tour guest` writes `captures/guest.mp4` in 1080p. Without `-Tour` it records the whole house.

## Your own wallpapers

Tab > Wallpapers, aim at a wall, press E, then **Import a picture from this computer**. Set the real width of the
picture in centimetres; **Edit** in the same menu changes it later or deletes the wallpaper. A picture made to repeat
(seamless) looks best. Pictures are copied to `user://wallpapers`, at most 2048 pixels on the long side.

## Saved choices

Wall finishes, floor and entrance wall are kept in `user://settings.cfg` (Project > Open User Data Folder).

## Not ported

The sun map page, the placeholder pop-up on light switches, and the typed command box (Tab opens a menu instead).


## Run the game
.\tools\run_game_67.cmd

## Bedroom A

The source is in `ref/Bedrooms/Bedroom-A/Bedroom-A.blend`. The oak texture is packed.
The room reference, ceiling and glass preview are Blender guides. The game uses the existing house
and radiator, with one reflection camera shared by all five glass panes.
`scenes/bedroom_a.tscn` places the furniture relative to the corner where the low wall meets the window wall.

From the project root, `blender -b --factory-startup -P tools/bedroom_a.py` regenerates both the Blender source
and `models/big-room/bedroom-a.glb` using Blender 4.4. This overwrites manual edits to those files.
Reimport the GLB in Godot after rebuilding.

- Run `godot --headless --fixed-fps 60 -s tools/test_bedroom_a.gd` to check the passage, lighting and collisions.
- Run `tools\run_game.cmd --windowed --resolution 1920x1080 -s res://tools/render_bedroom_a.gd` for screenshots in `ref/Bedrooms/Bedroom-A/game`.

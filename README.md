# theHouses (Godot)

Desktop version of the `3d-ufahouse` web app, for Godot 4.8 (Forward+). Open this folder in Godot and press F5.

Choose **Bikhanov's Appartment** or **Saad's House** on the opening screen.
Use **Tab → Choose another home** to switch. Only the selected scene loads.

## Bikhanov's Appartment

`scenes/douna_house.tscn` starts in an enclosed landing. Press **E** to open the
entrance door, then click to capture the mouse and walk in. **H** hides the
living room furniture, including the dining set by the window. The other rooms
are empty. **F** cycles through laminate finishes. Wall, door and floor choices are saved
separately for each home. The entrance print, beds and wardrobe controls below
apply only to Saad's House.

The layout follows `ref/douna-house/house/house_plan_measured.svg` at 1 mm per
drawing unit. The cropped sides are closed. The added landing has a clear
width of 1.66 m and depth of 3.43 m. The 2.8 m ceiling, window heights and low
exterior parapets are estimates. The apartment uses ambient and directional
light without Sky3D.

Run `godot --headless -s res://tools/build_douna.gd` to regenerate the apartment.
This overwrites only `scenes/douna_house.tscn`. Run
`godot --headless --fixed-fps 60 -s res://tools/test_douna.gd` to check the selector,
doorways, table clearance, lighting, finishes and tours.

## Launchers

From a terminal, both full screen (Alt+F4 quits, `--windowed` for a window):

- `.\tools\run_game.cmd`: full resolution, sharpest
- `.\tools\run_game_67.cmd`: 3D at 67% resolution, smoother

## Windows installer

From the project root, run `installer\build_installer.bat -Version 0.0.1`.
This needs Godot 4.8 with the Windows x64 release template and Inno Setup 6.
Set `GODOT` to the Godot console executable if installed elsewhere.
Share `installer\Output\theHousesSetup-0.0.1.exe`. It includes both homes,
installs for the current Windows user and offers an optional desktop shortcut.

## Controls

| Key | Action |
|---|---|
| Click / Esc | Capture / release the mouse |
| WASD + mouse | Walk and look |
| Shift + WASD | Run. Look down to see the animated body |
| Tab | House tools: Sun, Wallpapers, Materials, Measure, Tours |
| E | Open or close a door, sit on a chair or sofa, or stand up. With Wallpapers on, change the wall you are aiming at. |
| E, ← / → | Open a TV photo album in Saad’s House, then browse with the arrow keys. Esc closes it. |
| Shift+L | Wall materials and areas |
| M / Esc | Reset the current measurement / return from Measure to the tools menu |
| V | Replay the last tour |
| L | Open-space lamps on/off |
| H | Furniture on/off |
| K | Bedroom A wardrobe lighting on/off |
| E at Bedroom A wardrobe | Slide the selected lower door sideways. Press again to close before choosing another bay. |
| N | Night (or day, after dark), then back to the real time |
| F | Cycle laminate finishes (remembered) |
| P | Entrance mirror / print (remembered) |

## How it is built

- `data/scene.json`: placements, lights, wall finishes, doors and windows, exported from the web app.
- `models/generated/`: doors, windows, lamps, mirrors and entrance tiles, which the web app builds in code.
- `tools/model_import.gd`: runs on every `.glb` import (materials, light units, collision).
- `tools/build_materials.gd`, `tools/build_scene.gd`: write `materials/` and `scenes/main.tscn`.
  **`build_scene.gd` overwrites `main.tscn`, including changes made in the editor.**
- `tools/capture.gd`: renders the views in `data/shots.json`, to compare with the web app.
- `tools/walk_test.gd`: walks from the garden to the upper floor and checks doors and stairs.

## Garden

Run `blender --background --python tools/garden.py` from the project root to rebuild
`models/generated/garden.glb` and the editable `captures/garden.blend`. The latter
contains the garden, closed steel workshop and window surrounds. The house is a separate Godot asset.
The Blender script uses metres in the order east, south, height.
Rebuilding uses the modern fire pit lounge, swing set, sandbox and kids' house from
CS Environment Elements, including the playground models' original materials.
The eight trees in `tools/garden_trees.py` use the plugin's oak and maple growth
rules and scanned bark maps. Their curved foliage meshes share the existing
`textures/ground/apple.png` image. Tree positions and seeds live in `tools/garden.py`.
Set `CS_ENV_ROOT` to the directory containing `cs_environment_elements` if it
is outside `C:/cybta/blender-plugins/cs-environment-elements`. Godot uses the
exported GLB directly and runs without the Blender plugin.

Godot loads the garden through `scenes/main.tscn`. The script `scripts/garden.gd`
uses the original land collision and applies the exterior materials. ChatGPT Image
textures in `textures/ground/` include `apple.png` for the foliage, `garden.png` for
grass, gravel, timber and plaster, and `lounge.png` for stone, oak and upholstery.
After importing, run `tools\run_game.cmd --windowed --resolution 1152x864 -s tools/render_garden.gd`
for daylight and dusk views under `captures/` and per-view rendering counters.

All GLB imports enable mesh LODs. Godot skips surfaces too small to simplify.
The garden uses separate fence and planting sections for frustum culling.
Occlusion culling uses the exterior wall triangles and a plane inside the carport roof.
Mirror viewports drop to 2 x 2 pixels after three inactive seconds and return to full
resolution when visible in their active area. Hidden models remain loaded.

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
Use `.\tools\record_tour.ps1 -HomeName Bikhanov` for the apartment. Its room
tours are `entrance`, `open-space`, `dining`, `guest` and `bedroom-a`.

## Your own wallpapers

Tab > Wallpapers, aim at a wall, press E, then **Import a picture from this computer**. Set the real width of the
picture in centimetres; **Edit** in the same menu changes it later or deletes the wallpaper. A picture made to repeat
(seamless) looks best. Pictures are copied to `user://wallpapers`, at most 2048 pixels on the long side.

## Materials and saved choices

Open **Tab > Materials** in either home. Click a laminate swatch to change all
laminate flooring. Tiles, balcony floors and the separate upstairs bathroom
floor keep their original finishes. Under **Doors & frames**, choose one opening
or all of them. **Original** restores the selected opening's authored materials.
Glass, hardware and skirting keep their finishes. **Edit wallpapers** returns
to wall selection. Aim at a wall and press **E**.

Each home remembers its own choices in `user://settings.cfg` (Project > Open
User Data Folder). **Export JSON** saves a snapshot of every wall face, the
laminate and all door and frame choices for the current home. Save different
filenames to compare designs. **Load JSON** checks the home, layout and finishes
before asking to replace the current choices. Imported wallpaper images are
referenced by ID and must still be in the local wallpaper library.

Run `godot --headless -s res://tools/test_materials.gd` to test both homes
with a separate settings file.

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

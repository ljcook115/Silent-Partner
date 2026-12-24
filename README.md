# Silent Partner

Top-down 3D stealth action in Godot 4.8. Double-click `Play.cmd` to play, or import `project.godot` in Godot to edit.

## Where things are

| File | What it does |
| --- | --- |
| `scripts/sim.gd` | All rules: player, guards, combat, accuracy, cover, vaulting, perks. Tuning numbers are at the top |
| `scripts/level.gd` | Random floor generator, wall materials, line of sight, pathfinding |
| `scripts/main.gd` | Game flow, input, camera, effects. Turns rule events into animation, ragdolls and sound |
| `scripts/figure.gd` | Character animation: foot planting, arms, leaning, vaulting, weapons in hand and their attachments |
| `scripts/moves.gd` | Fight choreography: strikes, finishers, bat swings and how people reel, as keyed poses |
| `scripts/torso.gd` | The outline of each clothed body, so arms and guns rest against it |
| `scripts/ragdoll.gd` | Falling bodies, including through glass |
| `scripts/gore.gd` | Blood spatter, pools, footprints, bullet holes, broken glass |
| `scripts/vision.gd` | Darkens whatever the player's character can't see |
| `scripts/level_view.gd`, `decor.gd`, `flora.gd` | Builds the 3D floor, the wall finishes and pictures, and the fractal plants |
| `scripts/models.gd`, `wardrobe.gd` | Loads people and guns. Clothes, skin and hair colours are in the wardrobe |
| `scripts/hair.gd` | Strand hair. Long styles are simulated on the graphics card by `shaders/hair_sim.glsl` |
| `scripts/hud.gd`, `status.gd`, `light_meter.gd`, `radar.gd`, `overlay.gd` | Menus and upgrade cards, weapons and ammo, the light meter, radar, crosshair and prompts |
| `scripts/lighting.gd`, `light_panel.gd` | Every lighting setting with its range and default, and the F1 window that adjusts them |
| `scripts/sound.gd` | Layered music mix that follows the tension, silenced shots, positional effects |

## Rebuilding assets

`tools/make_models.ps1` rebuilds every person, hairstyle and gun. Add `-only guard_a` for one person, `-only gun` for the guns, or `-textures` to recopy textures.

| File | What it holds |
| --- | --- |
| `tools/Cast.cs` | Who is in the game: body, face, clothes, hairstyle. Start here to change a character |
| `tools/Human.cs` | Shapes the body, fits the clothes, poses it for the game |
| `tools/Groom.cs` | Grows hair, beards and eyebrows |
| `tools/Tailor.cs` | Long tie, armoured coat, ballistic vest |
| `tools/Sculpt.cs` | Guns: Beretta 92, 1911, TEC-9 and the guards' weapons |
| `tools/human` | Source bodies, clothes and skins from MakeHuman |

`tools/make_icons.gd` redraws the menu portraits and weapon pictures in `ui/` from the models: `godot --path . --script tools/make_icons.gd`.

`tools/make_audio.ps1` rebuilds music and effects. Edit the note patterns there, or add `-fx` for effects only. Loudness and equaliser settings are in `tools/Synth.cs`. `tools/check_audio.ps1` measures every sound and the music in each state.

## Tests

| Command | Checks |
| --- | --- |
| `tests/run.ps1` | Rules, floor generation, and bots that play random floors |
| `tests/keys.gd` | Real keyboard and mouse input |
| `tests/lighting.gd` | The lighting window, and that every control changes the picture |
| `tests/ui.gd` | Every screen and upgrade card: no text leaves its box |
| `tests/moves.gd` | Film strips of every strike, finisher and swing |
| `tests/arms.gd` | Arms and hands stay outside the body in every pose |
| `tests/drops.gd` | Everyone drops their own gun when they die, and guards' guns can be picked up |
| `tests/sound.gd` | Records the game's output and checks the balance |
| `tests/guns.gd` | Renders each gun from four sides |
| `tests/portrait.gd` | Renders characters up close in a studio |
| `tests/demo.gd` | Plays the game in a window and saves screenshots and frame times |

## Credits

Bodies, clothes, skins and faces are built from [MakeHuman](https://static.makehumancommunity.org/) assets, released under CC0. Clothing by Margaret Toigo, spamrakuen, culturalibre and the MakeHuman team; skin detail by Mindfront.

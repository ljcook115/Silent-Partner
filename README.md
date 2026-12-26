# Silent Partner

Top-down 3D stealth action in Godot 4.8. Double-click `Play.cmd` to play, or import `project.godot` in Godot to edit. It needs Godot 4.8 (`winget install GodotEngine.GodotEngine`) and Windows. The first launch of a new download takes about a minute to prepare, and the first one after an update a little longer than usual.

## Where things are

| File | What it does |
| --- | --- |
| `scripts/sim.gd` | All rules: player, guards, combat, accuracy, cover, vaulting, perks. Tuning numbers are at the top |
| `scripts/level.gd` | Random floor generator, wall materials, window panes, line of sight, pathfinding |
| `scripts/masonry.gd` | The exact shape of every inside wall: where it starts, stops and turns, so nothing sticks out at a corner |
| `scripts/main.gd` | Game flow, input, camera, effects. Turns rule events into animation, ragdolls and sound |
| `scripts/figure.gd` | Character animation: foot planting, arms, finger poses, hands on other people, rolling, vaulting, weapons in hand and their attachments |
| `scripts/moves.gd` | Fight choreography: strikes, finishers, chokes, neck snaps, bat swings and how people reel, as keyed poses |
| `scripts/torso.gd` | The outline of each clothed body, so arms and guns rest against it |
| `scripts/ragdoll.gd` | Falling bodies, including through glass |
| `scripts/gore.gd` | Blood spatter, pools, footprints, bullet holes, broken glass |
| `scripts/vision.gd` | Darkens whatever the player's character can't see |
| `scripts/level_view.gd`, `decor.gd`, `flora.gd` | Builds the 3D floor, the wall finishes and pictures, and the fractal plants |
| `scripts/models.gd`, `wardrobe.gd` | Loads people and guns. Clothes, skin, haircuts, hair colours and mask hides are in the wardrobe |
| `scripts/props.gd` | Loads the furniture and worn accessories made in Blender. Every furniture colour and finish is in its table |
| `scripts/hair.gd` | Strand hair. Long styles are simulated on the graphics card by `shaders/hair_sim.glsl` |
| `scripts/story.gd` | Every line anybody says: the lift phone calls, the targets on each floor, and what guards shout |
| `scripts/hud.gd`, `overlay.gd`, `radar.gd` | What the menus and readouts have to say, the crosshair, prompts and speech, and the radar |
| `scripts/look.gd`, `look_paper.gd`, `look_neon.gd`, `look_clean.gd` | How all of that is drawn. Three directions: Paper Trail, After Hours and Nothing Personal. F2 switches between them |
| `scripts/icons.gd` | Pictures of weapons and upgrades, shared by every interface |
| `scripts/lighting.gd`, `light_panel.gd` | Every lighting setting with its range and default, and the F1 window that adjusts them |
| `scripts/sound.gd` | Which music plays where, the layered mix that follows the tension, silenced shots, positional effects |

## Rebuilding assets

`tools/make_models.ps1` rebuilds every person, hairstyle and gun. Add `-only guard_a` for one person, `-only gun` for the guns, or `-textures` to recopy textures.

| File | What it holds |
| --- | --- |
| `tools/Cast.cs` | Who is in the game: body, face, clothes, hairstyle. Start here to change a character |
| `tools/Human.cs` | Shapes the body, fits the clothes, poses it for the game |
| `tools/Groom.cs` | Grows hair, beards and eyebrows |
| `tools/Tailor.cs` | Long tie, armoured coat, ballistic vest |
| `tools/Sculpt.cs` | The player's guns, the bat, the bull mask and gun attachments |
| `tools/human` | Source bodies, clothes and skins from MakeHuman |

`tools/make_icons.gd` redraws the menu portraits and weapon pictures in `ui/` from the models: `godot --path . --script tools/make_icons.gd`.

`tools/make_props.ps1` rebuilds everything modelled in [Blender](https://www.blender.org/) (5.3 or later): furniture, doors, the guards' guns and what people wear over their clothes. Add `-blend` to also save `.blend` files to look round in Blender. Run it again after `make_models.ps1` changes someone's shape, so their accessories still fit.

| File | What it holds |
| --- | --- |
| `tools/blender/furniture.py` | Every desk, chair, sofa, machine and piece of clutter |
| `tools/blender/guns.py` | The guards' pistol, submachine gun and shotgun |
| `tools/blender/trinkets.py` | Badges, scarves, chains, back patches and other details for each character |
| `tools/blender/kit.py` | The modelling tools they share, baked shading, and export |

The `.blend` files are for looking at. Changes made in them are not read back into the game.

`tools/make_audio.ps1` rebuilds music and effects. Add `-fx` or `-music` for one of them, or `-only hostile` for one track. The music is the album in [album/](album/README.md): its songs are cut into the six layers the game fades by `album/Loops.cs`. Effects, and the loudness and equaliser settings of every layer, are in `tools/Synth.cs`. `tools/check_audio.ps1` measures every sound and the music in each state.

`tools/make_trailer.ps1` films the gameplay trailer: the game acts out each shot in `tools/trailer.gd`, and [ffmpeg](https://ffmpeg.org/) cuts them to the music. Add `-shots guns,bat` to film only those again. The result goes in `build/`.

## Tests

| Command | Checks |
| --- | --- |
| `tests/run.ps1` | Rules, floor generation, how walls and windows join on 120 floors, and bots that play random floors |
| `tests/keys.gd` | Real keyboard and mouse input, the lift phone, and that the camera stays on a finisher |
| `tests/lighting.gd` | The lighting window, and that every control changes the picture |
| `tests/ui.gd` | Every screen and upgrade card, in each of the three interfaces: no text leaves its box |
| `tests/moves.gd` | Film strips of every strike, finisher, choke, roll and swing |
| `tests/arms.gd` | Arms and hands stay outside the body in every pose |
| `tests/drops.gd` | Everyone drops their own gun when they die, and guards' guns can be picked up |
| `tests/sound.gd` | Records the game's output and checks the balance, that shots stand out over every track, and which music plays where |
| `tests/guns.gd` | Renders each gun from four sides |
| `tests/walls.gd` | Draws whole floors from above, and close-ups of the places where walls meet |
| `tests/portrait.gd` | Renders characters up close in a studio |
| `tests/demo.gd` | Plays the game in a window and saves screenshots and frame times |

## Credits

Bodies, clothes, skins and faces are built from [MakeHuman](https://static.makehumancommunity.org/) assets, released under CC0. Clothing by Margaret Toigo, spamrakuen, culturalibre and the MakeHuman team; skin detail by Mindfront.

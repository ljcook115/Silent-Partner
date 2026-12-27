# Silent Partner

Top-down 3D stealth action in Godot 4.8. Double-click `Play.cmd` to play, or import `project.godot` in Godot to edit. It needs Godot 4.8 (`winget install GodotEngine.GodotEngine`) and Windows. The first launch of a new download takes about a minute to prepare, and the first one after an update a little longer than usual.

## Weapons

You carry two. Guards bring a mix of guns to every floor, wider the higher you go, and drop them when they fall: `E` picks one up.

| Kind | Guns | What they're for |
| --- | --- | --- |
| Submachine guns | MP5, Uzi, P90, Boardroom SMG | Pistol rounds and a lot of them. Wide of the mark further off |
| Assault rifles | M4 carbine, AK-47, AUG | Straight, and a bullet carries on through the first body. Heard from furthest away. Guards with one hang back |
| Shotguns | Pump shotgun, Sawn-off, SPAS-12, Striker | Shells. Guards with one come looking for you |

Whatever you carry into the lift comes up to the next floor with a full magazine. Loose rounds stay behind. If you leave your own gun, the one with your attachments, it is waiting in the next lift.

What each gun does is in `WEAPONS` at the top of `scripts/sim.gd`, and who is given which, from which floor, is in `ISSUE` below it.

## Keys, sound and screen

Options, on the title screen and in the pause menu, has the volumes (master, music, effects and voices), full screen, and every key. Each action can have two keys or mouse buttons, and everything on screen that names a key keeps up. `F11` or `Alt`+`Enter` switches full screen at any time.

## Combos

Put somebody down and you have three and a half seconds to put down the next. While the combo lasts its points add up, and when it ends they are multiplied by how many people went down in it. A finisher is worth most, then a quiet takedown, then a head shot or the bat, then a body shot, and your target is worth 500 on top. Leaving somebody reeling keeps a combo going. Points only count once you clear the floor. The numbers are in `WORTH` in `scripts/sim.gd`.

## Slow motion

When you are spotted, time slows for everybody else. Your hands don't: you aim, shoot, strike, reload and switch weapons at full speed. With Cold Blood it lasts twice as long and you move at full speed too.

## Breaking walls

The cut top of a wall shows what is inside it. Drywall, the thin kind with studs, comes down if you shoot or hit it enough, and leaves a hole you can walk, see and shoot through. Guards can do the same to you. Brick and concrete only lose their finish. Corners, door frames and the wall behind a lift always hold.

| Weapon | Brings down a piece of drywall in |
| --- | --- |
| Sawn-off | 1 shell |
| Other shotguns | 2 shells |
| Baseball bat | 2 or 3 swings |
| Assault rifles | 5 or 6 rounds |
| Pistols | 8 to 14 rounds |
| Submachine guns | 12 to 14 rounds |

Kicks and punches work too, slowly, and you can dive through a wall that is already half gone. How much each weapon does is its `wreck` number, and how it spreads is in `Level.batter`.

## Where things are

| File | What it does |
| --- | --- |
| `scripts/sim.gd` | All rules: player, guards, weapons, combat, accuracy, cover, vaulting, perks. Tuning numbers are at the top |
| `scripts/level.gd` | Random floor generator, wall materials, window panes, line of sight, pathfinding |
| `scripts/wreckage.gd`, `shaders/damage.gdshaderinc` | Walls coming apart: cracks, holes, studs, falling plaster and pictures. Every part of a wall reads one map of the damage, so it all breaks along the same line |
| `scripts/elevator.gd` | The lifts: shaft, car, sliding doors and floor number |
| `scripts/wounds.gd`, `shaders/wound.gdshader` | Bullet holes in people, cut from their own clothes at the spot the bullet met them |
| `scripts/masonry.gd` | The exact shape of every inside wall: where it starts, stops and turns, so nothing sticks out at a corner |
| `scripts/main.gd` | Game flow, input, camera, effects. Turns rule events into animation, ragdolls and sound |
| `scripts/keys.gd` | Which key does what, and what each is called |
| `scripts/figure.gd` | Character animation: foot planting, arms, finger poses, hands on other people, rolling, vaulting, weapons in hand and their attachments |
| `scripts/moves.gd` | Fight choreography: strikes, finishers, chokes, neck snaps, bat swings and how people reel, as keyed poses |
| `scripts/torso.gd` | The outline of each clothed body, so arms and guns rest against it |
| `scripts/ragdoll.gd` | Falling bodies, including through glass |
| `scripts/gore.gd` | Blood: what each kind of hit throws, wounds that pump in time with the music, pools, footprints, smears, and the bullet holes and broken glass |
| `shaders/blood_sim.glsl`, `stain.gdshader`, `blood.gdshaderinc` | The blood itself. The first moves every drop on the graphics card: squirts, splashes, runs down walls. The others draw it, and make its reflections throb with the music |
| `scripts/vision.gd` | Darkens whatever the player's character can't see |
| `scripts/level_view.gd`, `decor.gd`, `flora.gd` | Builds the 3D floor, the wall finishes and pictures, and the fractal plants |
| `scripts/models.gd`, `wardrobe.gd` | Loads people and guns. Clothes, skin, and each character's haircut and hair colour are in the wardrobe, and so are the Broker's masks and their colours, the only things a player can change |
| `scripts/props.gd` | Loads the furniture and worn accessories made in Blender. Every furniture colour and finish is in its table |
| `scripts/strip_hair.gd` | Hair: painted strips with fine hairs over them. `shaders/hair_strip.gdshader` and `hair_fine.gdshader` draw it, and `hair_leads.glsl` swings long cuts on the graphics card |
| `scripts/haircuts.gd` | Who wears which haircut and how each is drawn |
| `scripts/partner_body.gd` | Skin, eyes and fabric for the four partners. `shaders/partner_skin.gdshader`, `partner_cloth.gdshader` and `partner_eye.gdshader` draw them |
| `scripts/story.gd` | Every line anybody says: the lift phone calls, the targets on each floor, and what guards shout |
| `scripts/hud.gd`, `overlay.gd`, `radar.gd` | What the menus and readouts have to say, the crosshair, prompts and speech, and the radar |
| `scripts/look.gd`, `look_neon.gd` | How all of that is drawn. The interface is called After Hours |
| `scripts/icons.gd` | Pictures of weapons and upgrades |
| `scripts/lighting.gd`, `light_panel.gd` | Every lighting setting with its range and default, and the F1 window that adjusts them |
| `scripts/sound.gd` | Which music plays where, the layered mix that follows the tension, silenced shots, positional effects |

## Rebuilding assets

`tools/make_models.ps1` rebuilds every person, hairstyle and gun. Add `-only guard_a` for one person, `-only gun` for the guns, or `-textures` to recopy textures.

| File | What it holds |
| --- | --- |
| `tools/Cast.cs` | Who is in the game: body, face, clothes, hairstyle. Start here to change a character |
| `tools/Human.cs` | Shapes the body, fits the clothes, poses it for the game |
| `tools/Strips.cs`, `strips.py`, `fur.py` | Cuts everyone's hair, paints the strips it is made of, and grows the bull's coat |
| `tools/Groom.cs` | Grows beards and eyebrows, and holds the tools haircuts share with them |
| `tools/Tailor.cs` | Long tie, armoured coat, ballistic vest |
| `tools/Partners.cs`, `drape.py`, `drape_join.py` | The four partners' bodies, and the cloth simulation that gives their clothes real folds |
| `tools/grain.py` | Paints the grain of leather, wool and skin |
| `tools/Sculpt.cs` | The player's guns, the bat, the bull mask and gun attachments |
| `tools/human` | Source bodies, clothes and skins from MakeHuman |

`tools/make_icons.gd` redraws the menu portraits and weapon pictures in `ui/` from the models: `godot --path . --script tools/make_icons.gd`. Add `-- mp5,ak` to redraw only those guns, or `-- faces` for only the portraits.

`tools/make_bodies.ps1` rebuilds the four partners in about a minute, and needs Blender. `make_models.ps1` runs it for you. Add `-who player_red` for one of them, or `-paint` to repaint the grain.

`tools/make_hair.ps1` rebuilds every haircut and beard, in about half a minute. Add `-who guard_a` for one person, `-cut side,beard` for some of their cuts, or `-paint` to repaint the strips.

`tools/make_props.ps1` rebuilds everything modelled in [Blender](https://www.blender.org/) (5.3 or later): furniture, doors, the guards' guns and what people wear over their clothes. Add `-only guns` to rebuild just the guns, or `-blend` to also save `.blend` files to look round in Blender. Run it again after `make_models.ps1` changes someone's shape, so their accessories still fit.

| File | What it holds |
| --- | --- |
| `tools/blender/furniture.py` | Every desk, chair, sofa, machine and piece of clutter |
| `tools/blender/guns.py` | Every gun the guards carry |
| `tools/blender/trinkets.py` | Earpieces, badges, scarves, chains, back patches and other details for each character |
| `tools/blender/kit.py` | The modelling tools they share, baked shading, and export |

The `.blend` files are for looking at. Changes made in them are not read back into the game.

`tools/make_audio.ps1` rebuilds music and effects. Add `-fx` or `-music` for one of them, `-guns` for just the guards' guns, `-building` for walls and lifts, or `-only hostile` for one track. The music is the album in [album/](album/README.md): its songs are cut into the six layers the game fades by `album/Loops.cs`. Effects, and the loudness and equaliser settings of every layer, are in `tools/Synth.cs`. `tools/check_audio.ps1` measures every sound and the music in each state.

`tools/make_trailer.ps1` films the gameplay trailer: the game acts out each shot in `tools/trailer.gd`, and [ffmpeg](https://ffmpeg.org/) cuts them to the music. Add `-shots guns,bat` to film only those again. The result goes in `build/`.

## Building the game to share

`godot --path . --export-release Windows` makes `build/Silent Partner/Silent Partner.exe`: one file, about 400 MB, that runs on any 64-bit Windows PC without Godot. It needs Godot 4.8's Windows export templates (Editor > Manage Export Templates). Its settings are in `export_presets.cfg`. A model file with a new extension has to be added to `include_filter` there.

## Tests

| Command | Checks |
| --- | --- |
| `tests/run.ps1` | Rules, every weapon in both pairs of hands, breaking walls, the lifts, floor generation, where plants stand, how walls and windows join on 120 floors, and bots that play random floors |
| `tests/keys.gd` | Real keyboard and mouse input, changing and saving keys, the lift phone, turning the character on the title screen, and that the camera stays on a finisher |
| `tests/lighting.gd` | The lighting window, and that every control changes the picture |
| `tests/ui.gd` | Every screen and upgrade card, and the title screen for all four characters: no text leaves its box, the buttons stay put, and every mask and colour is named |
| `tests/moves.gd` | Film strips of every strike, finisher, choke, roll and swing |
| `tests/arms.gd` | Arms and hands stay outside the body in every pose, with any gun |
| `tests/drops.gd` | Everyone drops their own gun when they die, and guards' guns can be picked up |
| `tests/sound.gd` | Records the game's output and checks the balance, that shots stand out over every track, and which music plays where |
| `tests/gore.gd` | Film strips of every kind of hit, that all blood lands on something solid, and that it brightens on the beat |
| `tests/guns.gd` | Renders each gun from four sides |
| `tests/wreck.gd` | Pictures of a wall being shot down with any gun, and of the lifts, the title screen and the phone call |
| `tests/wounds.gd` | Shoots every kind of guard in every part of the body and checks where the holes are, and that the laser stays parallel to the barrel |
| `tests/gait.gd` | How long every kind of step is, and that no foot gets left behind |
| `tests/hair.gd` | Watches a head from the game camera for flashes |
| `tests/walls.gd` | Draws whole floors from above, and close-ups of the places where walls meet |
| `tests/portrait.gd` | Renders characters up close in a studio |
| `tests/demo.gd` | Plays the game in a window and saves screenshots and frame times |

## Credits

Bodies, clothes, skins and faces are built from [MakeHuman](https://static.makehumancommunity.org/) assets, released under CC0. Clothing by Margaret Toigo, spamrakuen, culturalibre and the MakeHuman team; skin detail by Mindfront.

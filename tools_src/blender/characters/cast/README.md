# GRAVELIGHT character gallery

[Watch the 44-second cast reel](cast.mp4) or run [PreviewCast.bat](../../../../PreviewCast.bat) on the project PC. The reel uses Godot poses rendered in Blender at a common viewing scale. It shows the 88 new models in groups of four. The Godot gallery also includes the [Winder operator](../winder/README.md), the carters’ Noriker, Das Totenross and the Nachtmahr. Those three creatures use their existing project models and movement systems.

[See all 88 characters on one labeled sheet](lineup.jpg).

## Inspect a model

Use the menu in the upper right or **Q / E** to change character. **Left / Right** changes the clip, **Space** pauses, **R** switches humanoids to their arms-down rest pose, dragging orbits, the wheel zooms and **Esc** closes the gallery. The rest pose persists between humanoids. Switch to another clip or press R again to resume.

For a specific actor, run `PreviewCast.bat --actor=jakub --clip=look_around` from the repository root. Alternatively open [winder_gallery.tscn](../../../../tools/winder_gallery.tscn) in Godot 4.7.2 and press F6. The scene starts on the Winder by default. The cast launcher starts on Dutch.

## Design and model index

Each group link opens the front A-poses and matching portraits. Each rear sheet contains two groups. Character IDs link to packed, editable Blender files. The corresponding runtime models live in [assets/ours/characters/cast](../../../../assets/ours/characters/cast) as `char_<id>.glb`.

| Reel | Front and portrait | Rear row | Blender files in screen order |
|---|---|---|---|
| 00:00 | [The squad](refs/squad.png) | [Top](refs/rear0.png) | [dutch](blends/dutch.blend) · [peg](blends/peg.blend) · [deacon](blends/deacon.blend) · [wren](blends/wren.blend) |
| 00:02 | [Crossroads Inn](refs/inn.png) | [Bottom](refs/rear0.png) | [jakub](blends/jakub.blend) · [rother](blends/rother.blend) · [kubiak](blends/kubiak.blend) · [pohl](blends/pohl.blend) |
| 00:04 | [Inn regulars](refs/upstairs.png) | [Top](refs/rear1.png) | [trudi](blends/trudi.blend) · [sobotta](blends/sobotta.blend) · [wiesner](blends/wiesner.blend) · [brandt](blends/brandt.blend) |
| 00:06 | [Field crew](refs/crew.png) | [Bottom](refs/rear1.png) | [kroll](blends/kroll.blend) · [ammer](blends/ammer.blend) · [petersen](blends/petersen.blend) · [jette](blends/jette.blend) |
| 00:08 | [Bank staff](refs/bank.png) | [Top](refs/rear2.png) | [teller](blends/teller.blend) · [teller_jessen](blends/teller_jessen.blend) · [teller_ruhland](blends/teller_ruhland.blend) · [teller_pruitt](blends/teller_pruitt.blend) |
| 00:10 | [Hangar and aid station](refs/hangar.png) | [Bottom](refs/rear2.png) | [ogpohl](blends/ogpohl.blend) · [selwyn](blends/selwyn.blend) · [riedl](blends/riedl.blend) · [medic](blends/medic.blend) |
| 00:12 | [Salt works](refs/salt.png) | [Top](refs/rear3.png) | [miners](blends/miners.blend) · [miner_b](blends/miner_b.blend) · [miner_c](blends/miner_c.blend) · [radio](blends/radio.blend) |
| 00:14 | [Kaltenbrunn](refs/village.png) | [Bottom](refs/rear3.png) | [deserter](blends/deserter.blend) · [widow](blends/widow.blend) · [courier](blends/courier.blend) · [dee](blends/dee.blend) |
| 00:16 | [Factory and railway](refs/works.png) | [Top](refs/rear4.png) | [hale](blends/hale.blend) · [siedlung_father](blends/siedlung_father.blend) · [railwayman](blends/railwayman.blend) · [harms](blends/harms.blend) |
| 00:18 | [Coastal survivors](refs/coast.png) | [Bottom](refs/rear4.png) | [bartsch](blends/bartsch.blend) · [lenz](blends/lenz.blend) · [schramm](blends/schramm.blend) · [kahlke](blends/kahlke.blend) |
| 00:20 | [Allied patrols](refs/allies.png) | [Top](refs/rear5.png) | [pietsch](blends/pietsch.blend) · [partisan](blends/partisan.blend) · [soviet_scout](blends/soviet_scout.blend) · [volkssturm](blends/volkssturm.blend) |
| 00:22 | [Relief crews](refs/relief.png) | [Bottom](refs/rear5.png) | [commando](blends/commando.blend) · [shore_party](blends/shore_party.blend) · [paratrooper](blends/paratrooper.blend) · [mp](blends/mp.blend) |
| 00:24 | [The fallen](refs/fallen.png) | [Top](refs/rear6.png) | [soldier](blends/soldier.blend) · [villager](blends/villager.blend) · [miner](blends/miner.blend) · [labstaff](blends/labstaff.blend) |
| 00:26 | [Harbour](refs/port.png) | [Bottom](refs/rear6.png) | [technician](blends/technician.blend) · [sailor](blends/sailor.blend) · [dockworker](blends/dockworker.blend) · [nurse](blends/nurse.blend) |
| 00:28 | [The returned](refs/returned.png) | [Top](refs/rear7.png) | [soviet](blends/soviet.blend) · [soviet_tunic](blends/soviet_tunic.blend) · [soviet_burial](blends/soviet_burial.blend) · [fire_zombie](blends/fire_zombie.blend) |
| 00:30 | [Flooded works](refs/flood.png) | [Bottom](refs/rear7.png) | [drowned](blends/drowned.blend) · [drowned_diver](blends/drowned_diver.blend) · [bellringer](blends/bellringer.blend) · [glasshide](blends/glasshide.blend) |
| 00:32 | [Air crew](refs/flight.png) | [Top](refs/rear8.png) | [airship_crew](blends/airship_crew.blend) · [bordschuetze](blends/bordschuetze.blend) · [jumpjockey](blends/jumpjockey.blend) · [duesenlaeufer](blends/duesenlaeufer.blend) |
| 00:34 | [Test range](refs/range.png) | [Bottom](refs/rear8.png) | [suited](blends/suited.blend) · [burrower](blends/burrower.blend) · [canary](blends/canary.blend) · [backorder](blends/backorder.blend) |
| 00:36 | [Pit bosses](refs/pit.png) | [Top](refs/rear9.png) | [foreman](blends/foreman.blend) · [screamer](blends/screamer.blend) · [der_kielholer](blends/der_kielholer.blend) · [der_koloss](blends/der_koloss.blend) |
| 00:38 | [The Cousins and Paul](refs/homage.png) | [Bottom](refs/rear9.png) | [cousin_hammer](blends/cousin_hammer.blend) · [cousin_reach](blends/cousin_reach.blend) · [cousin_alix](blends/cousin_alix.blend) · [paul](blends/paul.blend) |
| 00:40 | [Command](refs/finale.png) | [Top](refs/rear10.png) | [kranfuehrer](blends/kranfuehrer.blend) · [bordwart](blends/bordwart.blend) · [account_manager](blends/account_manager.blend) · [testpilot](blends/testpilot.blend) |
| 00:42 | [Night watch](refs/watch.png) | [Bottom](refs/rear10.png) | [the_slender](blends/the_slender.blend) · [fuhrmann](blends/fuhrmann.blend) · [villager_f](blends/villager_f.blend) · [ganger](blends/ganger.blend) |

## What the gallery covers

* The 48 living designs cover the squad, named people, companions, map survivors, extras including all three miners, and the living relief kits. They use original stand, walk and look-around cycles. Jakub always uses this bank.
* The other 40 designs cover the humanoid enemy kits and bosses, including the risen airship crew, the Cousins and the dismounted Fuhrmann. They use the existing zombie clip library. The [MoCap Online recordings](../../../../assets/zombies/anims/SOURCE.txt) stay separate from all models.
* [The catalog](../../../../tools/cast_catalog.gd) resolves the two Pohl identities separately. Ruhland and Jessen share their named teller entries. Kielholer and its diver use the drowned types. The shield cell is an orb. The gallery covers distinct bodies and archetypes, with a representative outfit per kit. Voice-only roles, vehicles and randomized outfit permutations are outside this set.

The gallery previews the original GLBs. Gameplay builds its own surfaces from those fitted portraits, with facial poses, wardrobe, damage and boss attachments supplied by the live character systems. After a GLB update, run the [runtime geometry bake](../../../../docs/CHARACTER_PIPELINE.md#runtime-portraits-and-fitted-enemy-kits) before testing in-game. Long coats and skirts use bone weights. Deep crouches and extreme poses can produce clipping. Check the sides of headwear, fingers and torn hems in particular when polishing the projected textures.

## Build process

[designs.json](designs.json) stores the OpenAI image generation prompts. Each front prompt takes the four numbered descriptions in order. The rear prompt takes the preceding pair of front sheets in index order. All 33 reference files are original outputs. [fits.json](fits.json) stores eye centre X and Y, mouth Y and half the eye spacing in a 640-pixel-wide coordinate system, followed by hem height as a percentage down the full body and optional headwear profile.

[build_cast.py](build_cast.py) measures silhouette spans on those sheets. It fits closed strips to the shared [Winder geometry](../winder/build.py), blends projections and bakes one padded 1024² atlas per actor. Each mesh has one material, 19 named joints and 10,184 to 11,180 triangles. The packed Blender files keep editing bone directions. The exporter aligns glTF rest axes with ZombieRig. The embedded texture stays in the imported scene.

From the repository root with Blender 5.1 and Godot 4.7.2 on the path, rebuild one actor and check the gallery with the following commands.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools_src/blender/characters/cast/build_cast.py -- dutch
godot --headless --audio-driver Dummy --path . --import
godot --headless --audio-driver Dummy --path . res://tools/audit/bake_cast.tscn
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://gravelight/tests/unit/test_cast.gd,res://gravelight/tests/unit/test_winder.gd -gexit
python -I tools/assets_manifest.py --check
```

Replace `dutch` with one or more character IDs or sheet stems such as `squad`. Omit the IDs to rebuild the full set. Adding `--save-blend` after the separator replaces the selected editable files, including manual changes. The GLBs can be rebuilt without that flag. The review video is a separate render.

# Crossroads Inn · Winder operator

[Watch the motion study](preview.mp4) or [inspect the four views](turnaround.png). The study renders the Godot idle, walk and chase poses in a Blender mine set. The playable gallery uses plain studio lighting for inspection.

## Preview in Godot

Run [PreviewWinder.bat](../../../../PreviewWinder.bat) on this Windows setup or open [winder_gallery.tscn](../../../../tools/winder_gallery.tscn) in Godot 4.7.2 and press F6. Left and right select a clip. Space toggles pause, dragging orbits, the wheel zooms and Esc closes the viewer. The gallery keeps the character in place and repeats one-shot clips. To start on a particular recording, add `-- --clip=mco_chase` to the Godot command.

For a scene without lights or UI, instance [winder.tscn](../../../../gravelight/enemies/winder.tscn). Its AnimationPlayer uses the shared `ZombieClips` library. The scene starts on `mco_idle` when available and falls back to the project's `idle`. It has no gameplay controller or spawn registration. The gallery also exposes the project's own idle, shamble, walk and swipe.

## Model and source

* [Front A-pose](front.png), [back](back.png), [side](side.png), [face](face.png) and [profile](profile.png) are the original OpenAI-generated references. [Prompts](prompts.md) records the inputs.
* [winder.blend](winder.blend) contains an editable mesh, packed colour atlas and conventional armature. The [GLB](../../../../assets/ours/characters/winder/char_zombie_winder.glb) contains one material, 10,672 triangles and 19 skin joints. The rest pose has the arms down to match ZombieRig. The GLB contains no recordings.
* [build.py](build.py) uses measured profiles with closed cross sections, separate fingers and a weighted jaw. It blends the reference projections into one 2K atlas using Cycles. The Blender file keeps the editing bone directions. Export aligns the bone axes to the identity rest rotations used by the project clips.
* Motion comes from the project's existing MoCap Online Zombie Starter 2.7 conversion. See the [source notes](../../../../assets/zombies/anims/SOURCE.txt) and [license record](../../../../assets/zombies/anims/LICENSE.txt). Keep the recording files separate.

## Rebuild

From the project root, run the following with Blender 5.1 and Godot 4.7.2 on the path. The first command recreates the GLB from the references and the project's `rig.json`. Append `-- --save-blend` only to regenerate the editable file, which replaces edits to that file.

```sh
blender -b --factory-startup --python-exit-code 1 -P tools_src/blender/characters/winder/build.py
godot --headless --audio-driver Dummy --path . --import
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gselect=test_winder -gexit
```

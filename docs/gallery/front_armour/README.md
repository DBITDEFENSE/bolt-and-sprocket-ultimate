# Heavy armour on The Front

The Tiger has interleaved road wheels, rear exhaust towers and a welded drum turret. The IS-2 has a low cast turret, a longer gun and external fuel tanks. Both show the vulnerable engine behind a glowing rear grille. Both new models have unmarked armour.

| Vehicle | Forward quarter | Engine |
| --- | --- | --- |
| Original roadside IS-2 | [Bow](../../../morning/screenshots/u39/armour/before_is2_bow.jpg) | [Rear](../../../morning/screenshots/u39/armour/before_is2_rear.jpg) |
| Roaming Tiger | [Bow](../../../morning/screenshots/u39/armour/tiger_bow.jpg) | [Rear](../../../morning/screenshots/u39/armour/tiger_rear.jpg) |
| Roaming IS-2 | [Bow](../../../morning/screenshots/u39/armour/is2_bow.jpg) | [Rear](../../../morning/screenshots/u39/armour/is2_rear.jpg) |

There was no earlier Tiger to photograph. The original scripted IS-2 still runs on its classic route and appears here under the same two cameras as a reference.

## Geometry and budget

The scoped [Godot asset report](asset_report.md) measures the six imported scenes. Each scene stores one road wheel and one track shoe. Godot draws the repeated parts with two MultiMeshes, switches the six meshes in place at 25 and 60 metres and preserves the gun aim. The outer levels keep the continuous tread band and drop the individual shoes.

| Model | Imported triangles, near / middle / far | Triangles with repeats | Authored surfaces |
| --- | --- | --- | --- |
| Tiger | 10,728 / 5,136 / 1,288 | 20,160 / 7,404 / 2,116 | 17 / 13 / 11 |
| IS-2 | 9,764 / 5,212 / 1,196 | 17,788 / 6,872 / 1,800 | 17 / 13 / 10 |

The generic 3,000-triangle prop warning in the report applies to both near and middle models. These are explicit exceptions for one active heavy vehicle. The generator enforces caps of 18,000, 8,000 and 3,000 triangles on the imported masters. With all 16 wheels and 144 shoes, the near Tiger accounts for up to 5.04% of the 400,000-triangle desktop view target before any automatic mesh simplification. These counts measure geometry only. The report's zero imported texture bytes reflect named slots that use the existing material library at runtime.

## Rebuild

From the project root, run the following with Blender 5.1 and Godot 4.7.2 available. Imported presets use the prop profile. The last command captures six images to `.smoke_logs/front_armour/` for review.

```text
blender --background --factory-startup --python-exit-code 1 --python tools_src/blender/world/front_armour.py
godot --headless --audio-driver Dummy --path . --script res://tools_src/apply_import_presets.gd -- --root=res://assets/ours/world/front_armour
godot --headless --audio-driver Dummy --path . --import
godot --headless --audio-driver Dummy --path . res://tools_src/asset_report.tscn -- --root=res://assets/ours/world/front_armour --out=res://docs/gallery/front_armour/asset_report.md
godot --windowed --position -4000,-4000 --resolution 1280x720 --audio-driver Dummy --path . res://gravelight/tools_src/gallery_front_armour.tscn
```

The [source register](../../ASSETS.md) links the local model and capture terms. The generator and the gallery used existing tools and assets. No new third-party content was imported.

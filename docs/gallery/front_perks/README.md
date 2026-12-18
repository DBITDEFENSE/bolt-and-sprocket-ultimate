# Helvetia dispensers on The Front

The joined map uses 15 new cabinet designs. Classic maps keep the original ten GLBs and five procedural dispensers. The same camera shows three machines at a time. The upper sign and price plates use the game’s current lettering. The bottle, hatch and shape-specific controls have their own pivots.

| Cabinets, left to right | Before | After | Selling | Mains off |
| --- | --- | --- | --- | --- |
| Ironhide Stout, Second Wind, Trigger Tonic | [Classic](../../../morning/screenshots/u39/perks/1_classic.jpg) | [Front](../../../morning/screenshots/u39/perks/1_front.jpg) | [Hatches](../../../morning/screenshots/u39/perks/1_vend.jpg) | [Power](../../../morning/screenshots/u39/perks/1_off.jpg) |
| Twin Barrel, Marathon Malt, Hawkeye Brandy | [Classic](../../../morning/screenshots/u39/perks/2_classic.jpg) | [Front](../../../morning/screenshots/u39/perks/2_front.jpg) | [Hatches](../../../morning/screenshots/u39/perks/2_vend.jpg) | [Power](../../../morning/screenshots/u39/perks/2_off.jpg) |
| Packmule Porter, Blastproof Bock, Overclock Cordial | [Classic](../../../morning/screenshots/u39/perks/3_classic.jpg) | [Front](../../../morning/screenshots/u39/perks/3_front.jpg) | [Hatches](../../../morning/screenshots/u39/perks/3_vend.jpg) | [Power](../../../morning/screenshots/u39/perks/3_off.jpg) |
| Skyhook Sekt, Magpie Mead, Ledger Lager | [Classic](../../../morning/screenshots/u39/perks/4_classic.jpg) | [Front](../../../morning/screenshots/u39/perks/4_front.jpg) | [Hatches](../../../morning/screenshots/u39/perks/4_vend.jpg) | [Power](../../../morning/screenshots/u39/perks/4_off.jpg) |
| Rocket Man, Cutthroat Kirsch, Mole Rat Rum | [Classic](../../../morning/screenshots/u39/perks/5_classic.jpg) | [Front](../../../morning/screenshots/u39/perks/5_front.jpg) | [Hatches](../../../morning/screenshots/u39/perks/5_vend.jpg) | [Power](../../../morning/screenshots/u39/perks/5_off.jpg) |

The selling frames invoke the real dispenser animation after 21 frames at 60 Hz. Purchase cost, ownership and the second counter are covered by the gameplay smokes. Rocket Man is self-powered, so the last row shows it lit even with the mains off.

## Geometry

Each model has near, middle and far GLBs. They use the same named attachment points, mechanical pivots and separately switched Neon and Backlight pieces. At the longest distance the silhouette, cap, sign panel, tray and local controls remain. Godot maps the material slots to the existing world library. No texture is embedded in a model.

The [Godot report](asset_report.md) records all 45 imported models. The generator checks the bounds, contact with the ground, layer budgets of 3,000 / 1,500 / 600 triangles, and identical rigid hierarchies across each set. The [asset register](../../ASSETS.md) links the model source and licence pairs and the screenshot terms.

## Reproduction

From the project root with Blender 5.1 and Godot 4.7.2 available, run the following. Import new folders under the prop preset. The gallery saves twenty images to `.smoke_logs/front_perks/`. The report lists all world objects, from which this gallery includes the `front_perk_` rows.

```text
blender --background --factory-startup --python-exit-code 1 --python tools_src/blender/world/front_perks.py
godot --headless --audio-driver Dummy --path . --script res://tools_src/apply_import_presets.gd -- --root=res://assets/ours/world
godot --headless --audio-driver Dummy --path . --import
godot --headless --audio-driver Dummy --path . res://tools_src/asset_report.tscn -- --root=res://assets/ours/world --out=res://.smoke_logs/perks_report.md
godot --windowed --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 --audio-driver Dummy --path . res://gravelight/tools_src/gallery_front_perks.tscn
```

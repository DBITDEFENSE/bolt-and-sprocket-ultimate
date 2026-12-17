# Crossroads | Part 6

## 6.1 Reconcile the character inventory with the live rigs and check the import pipeline

Rechecked the [inventory](../character_models.csv) against GLB accessors. All 133 character models match. Added two missing runtime paths for ten total, corrected horse joint counts, and updated the [audit](../character_audit.md) and [replacement guide](../CHARACTER_PIPELINE.md). The separate motion carriers each contain a clip and a dummy mesh.

The existing Godot validation and cache tools in tools/audit and Blender retargeter already support individual replacements. bake_cast --check accepted 89 fitted models with LODs. zombie_mocap_check accepted all 30 converted clips. The Vulkan runtime cast check wrote 11 images with no reported issues. [Squad](cast_squad.png) · [Human and undead](cast_mix_a.png) · [Bosses](cast_cousins.png). No new downloads.

# Crossroads | Part 6

## 6.1 Reconcile the character inventory with the live rigs and check the import pipeline

Rechecked the [inventory](../character_models.csv) against GLB accessors. All 133 character models match. Added two missing runtime paths for ten total, corrected horse joint counts, and updated the [audit](../character_audit.md) and [replacement guide](../CHARACTER_PIPELINE.md). The separate motion carriers each contain a clip and a dummy mesh.

The existing Godot validation and cache tools in tools/audit and Blender retargeter already support individual replacements. bake_cast --check accepted 89 fitted models with LODs. zombie_mocap_check accepted all 30 converted clips. The Vulkan runtime cast check wrote 11 images with no reported issues. [Squad](cast_squad.png) · [Human and undead](cast_mix_a.png) · [Bosses](cast_cousins.png). No new downloads.

## 6.2 Check fitted horde variation, foot speed, melee contact and varied deaths

Kept the fitted bodies from 9f1c748f8. cast_zombie.gd varies shoulders and body width along with seeded heads, uniforms and tint. zombie_body.gd layers wound relief, blood, grime, cloth and leather maps over the local atlases. Skin relief fills in for missing portrait normals. zombie.gd blends strides by measured travel, tracks the target nearby and preserves directional hit and death reactions. This branch also stops evaluating settled corpses and prepares the most frequent body variations before spawning.

The rendered smoke_zombie_anim run checked ten movers from shamble to sprint in Totenhafen. Each median animation / travel speed ratio was 1.000. That measures pace, so individual foot contacts on steps still deserve a look. A 4 m climb finished in 3.9 s. Knockdown returned to pursuit in 1.9 s. Eight deaths used four clips and at most six live ragdolls. Gaze and IK switched off at 40 m. All 27 body, animation and fitted horde tests passed, including rake contacts, variant repeatability and cuts.

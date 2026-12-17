# Crossroads | Part 6

## 6.1 Reconcile the character inventory with the live rigs and check the import pipeline

Rechecked the [inventory](../character_models.csv) against GLB accessors. All 133 character models match. Added two missing runtime paths for ten total, corrected horse joint counts, and updated the [audit](../character_audit.md) and [replacement guide](../CHARACTER_PIPELINE.md). The separate motion carriers each contain a clip and a dummy mesh.

The existing Godot validation and cache tools in tools/audit and Blender retargeter already support individual replacements. bake_cast --check accepted 89 fitted models with LODs. zombie_mocap_check accepted all 30 converted clips. The Vulkan runtime cast check wrote 11 images with no reported issues. [Squad](cast_squad.png) · [Human and undead](cast_mix_a.png) · [Bosses](cast_cousins.png). No new downloads.

## 6.2 Check fitted horde variation, foot speed, melee contact and varied deaths

Kept the fitted bodies from 9f1c748f8. cast_zombie.gd varies shoulders and body width along with seeded heads, uniforms and tint. zombie_body.gd layers wound relief, blood, grime, cloth and leather maps over the local atlases. Skin relief fills in for missing portrait normals. zombie.gd blends strides by measured travel, tracks the target nearby and preserves directional hit and death reactions. This branch also stops evaluating settled corpses and prepares the most frequent body variations before spawning.

The rendered smoke_zombie_anim run checked ten movers from shamble to sprint in Totenhafen. Each median animation / travel speed ratio was 1.000. That measures pace, so individual foot contacts on steps still deserve a look. A 4 m climb finished in 3.9 s. Knockdown returned to pursuit in 1.9 s. Eight deaths used four clips and at most six live ragdolls. Gaze and IK switched off at 40 m. All 27 body, animation and fitted horde tests passed, including rake contacts, variant repeatability and cuts.

## 6.3 Validate the squad outfits, gun hand sockets and independent head bob

The project already has sleeve and glove dyes linked to the outfit, cloth and leather shading, weapon sway, articulated forearms and a head bob switch in Accessibility. See arms.gd, arms.gdshader, weapon_holder.gd and portrait_mesh.gd in 3b1c0ed24.

smoke_weapon_grips sampled 101 stages on each of 66 weapons. All 6,666 kept the firing hand seated and the support hand finite. It checked both ends of the reload, pump travel and the detachable magazine phases where applicable. All 49 camera, reload, body and people tests passed. [Rendered hip poses](part2_viewmodels.csv) also clear the central reticle. The three fixed grip radii cannot reproduce individual finger movement.

## 6.4 Test the local body at measured 80 and 110 degree camera settings

The smoke used to change Camera3D.fov for a single frame. Movement could overwrite it with the profile setting. smoke_body_view now starts at a known setting, waits for the real FOV transition, asserts both rendered angles and verifies the return to normal.

The live run found all four local uniforms and a complete shadow caster. Standing and crouched sole offsets were under 1 mm. The first-person suit in first_person_body.gd and local_stride.gd stayed visible during walk, sprint, jump and ladder movement. The collar stayed below the camera. Jacket texture stretches at extreme downward pitch. The suit is intentionally hidden while prone, sliding, downed or riding. All 19 ADS and takedown tests passed.

[80°](body_stand.png) · [110°](body_wide.png) · [Crouch](body_crouch.png) · [Jump](body_jump.png) · [Sprint](body_sprint.png) · [Ladder](body_ladder.png)

## 6.5 Reuse fitted body geometry on hits and verify all three detail bands

The earlier [full character comparison](../part3_playtest.md) measured 231.33 → 214.59 FPS (−7.2%). That includes the character changes already on master. This pass isolates the materials using bench_horde at real-time simulation speed, Vulkan 1280×720 Ultra with VSync off. Compare [older materials](part6_reference.png) and [current materials](part6_surface.png). AI positions were fixed. Twenty-four bodies in view, each animating and casting a shadow. Sixteen used near and eight middle detail. After timing, all eight in the rear row moved to far detail at 35 m and returned to middle detail at 21 m on each run.

The [four measurements](part6_materials.json) used an A B B A order with eight seconds per view. A uses --legacy-zombie-materials. Pooled rates were 180.32 FPS for A and 180.33 FPS for B. No material slowdown was measurable. Graphics quality and full animation distance remain available. These figures do not measure combat or late rounds.

The comparison precedes a separate combat fix. Fitted characters tried to retrieve worker results that only the survivor pipeline schedules, then read geometry back from the renderer on first limb loss and repeated partial cuts. cast_zombie.gd now shares the CPU slices, build shapes and bone assignments. zombie_body.gd uses them for cuts. zombie_gore.gd skips unused complete pieces after earlier damage. These caches follow existing mesh variants, independent of kill count.

Vulkan GUT passed 41/41 after the change. test_fitted_horde.gd compares the new vertex and index arrays with the old readback path on three builds including a jaw removed before the head. smoke_zombie_anim repeated the live dismemberment and ragdoll tests. This avoids a synchronization point. No timing improvement for the worst hitch is assumed.

### Round and map verification

Both smoke_field_rounds waves cleared. The [route and floor report](part6_routes.json) counts paths with all doors open. It records possible collision issues separately. [Horde on the runway](part6_horde.jpg) · [Horde in the mine](part6_hub_horde.jpg).

[Frame log](part6_frames.json) from NVIDIA GeForce RTX 5090 at 1280×720 Ultra on vulkan. Rates are throughput at fixed simulation ticks with VSync off. The longest frame includes transient stalls.

| Station | Living | FPS | p95 ms | Max ms |
|---|---:|---:|---:|---:|
| Inn | 0 | 89.6 | 17.12 | 18.611 |
| Airfield | 0 | 274.4 | 4.58 | 5.212 |
| Mine | 0 | 106.9 | 10.96 | 13.258 |
| Runway horde | 24 | 104.9 | 9.7 | 194.081 |
| Shaft III | 0 | 259.3 | 4.72 | 5.333 |
| Shaft III horde | 24 | 109.3 | 10.68 | 13.657 |

### Playtest together

- Compare the four uniforms on a peer, then look down and reload at both FOV extremes.
- Sprint, crouch, jump and climb the tower ladder. Try head bob off. Check the remote body and shadows on the second screen.
- Bait a runner into a swipe. Verify the impact timing. Shoot different limbs, including two hits on the same chain. Watch a full horde approach from 35 m under lamps.

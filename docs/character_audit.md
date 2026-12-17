# Grave Light character audit

**Part 6 re-audit.** The current cast is stylized and relatively low-poly. Its painted faces, clothing folds and rigid hand poses will still look stylized up close after a lighting pass. The live game now uses a cropped first-person body, fitted build variation and distance-dependent material detail. Photorealistic close-ups need new art.

[The model inventory](character_models.csv) lists 133 source GLBs and ten runtime assemblies or fallback paths. Counts come from the GLB accessors, primitives, materials, skins, images and animations. They include every optional kit, hand pose and authored LOD in a file. They measure source geometry, so do not use them as per-frame triangle counts. Blank cells identify script-built assemblies. All 133 models have zero embedded clips. The animation column describes the external system used by each family.

## Bodies, materials and variants

| Family | Mesh detail | Appearance and use |
|---|---|---|
| Fitted cast | 88 files in `assets/ours/characters/cast`, each 10,184–11,180 triangles, 5,897–6,497 vertices, one primitive | One 1024² color atlas each. Runtime skin and kit surfaces share the paint. Winder has a separate 10,672-triangle model and 2048² atlas. |
| Playable squad | Dutch 10,496, Peg 10,568, Deacon 10,256, Wren 10,328 triangles | Fitted bodies for peers and bots. FirstPersonBody drives a cropped suit with PersonRig and local_stride.gd. The complete body casts a shadow behind the separate first-person arms. |
| Named fallbacks | 25 GLBs in `characters/people`, 17,432–19,450 triangles each | Body, hair, kit and parts carry vertex colors. Runtime skin and clothing shaders apply palettes. `PeopleBodies` also maps 19 portrait aliases and can dress risen survivors. The old primitive puppet remains a missing-model or `--legacy-people` fallback. |
| Modular bases | Six humans and six zombies, male and female in thin, medium and heavy builds | Each file contains a roughly 7,200-triangle body, two reduced bodies, hair, parts and nine human or twelve zombie kits. Each family has 1024² albedo, normal and packed ORM PNGs in its own `*_base` folder. |
| First-person arms | `assets/ours/arms` has the four squad members plus Bolt and Vendelin. Each file has 14 meshes and 52,144–53,596 triangles across all poses. | A sleeve, forearm and twelve rigid hands. Right fist/trigger and left fist/open each have three grip sizes. Named materials get skin grain, cloth, leather and dyes in `arms.gdshader`. No finger joints or recorded reloads. |

The fitted portraits have no matching skin normal or roughness textures. cast_mesh.gd accepts optional _normal and _orm sidecars for replacement art. The existing base maps use different UVs. Applying them directly would put features in the wrong places. Zombie skin uses paint, procedural normal and roughness detail, stains, blood and eye effects. Clothing uses project Fabric031 and Leather014 detail, grime and frost. The editable sources are in `tools_src/blender/characters`. Cached geometry in `cast/geometry` preserves imported LODs through the face and clothing split.

## Enemies and exceptions

- **Horde.** `gravelight/enemies/cast_zombie.gd` mixes four military and eight civilian portraits, with nurse and female villager options. Miner variants include Winder. Soviet uniforms, drowned Kielholer and divers have distinct kits. Seeded clothing, gear, height and tint already vary. Thin, medium and heavy builds reshape the fitted torso and shoulders. Rest normals are corrected for the new widths.
- **Specials.** Screamer, Bordschuetze, Suited, Bellringer, Glasshide, Fire Zombie, Duesenlaeufer, Burrower, Canary, Backorder, Jumpjockey and Soviet Scout keep their own fitted silhouettes. Relief squads can rise in their kit. `SoldierKits.portrait_id` selects the fitted relief portraits. Airship crew currently take the dressed base path despite an available crew GLB.
- **Humanoid bosses.** Hammer, Reach and Alix use porcelain skin, expressions and period kits. Der Koloss, Paul, The Slender, Der Kielholer, Kranfuehrer, Bordwart and Testpilot use fitted bodies with boss actions and costume parts. Foreman synchronizes a scaled skeleton to his scripted machinery and armor. Slender decoys are simple existing silhouettes with flickering lanterns.
- **Account Manager.** Her portrait exists, but `map04/account_manager.gd` returns false from `modelled()`. The live assembly uses a thin female villager with ledger and servo parts. Shield Cells hide the soldier body and display a glowing violet sphere that orbits the boss.
- **Horses.** Totenross and Der Fuhrmann share a generated undead horse with ten material categories, vertex colors and a dedicated 34-joint flat skeleton. `HorseRig` solves hoof positions, gaits, rearing, kicks, staggering and collapse. The separate 11,000-triangle Fuhrmann rider poses in the saddle, uses a whip and becomes a walking zombie when thrown.
- **Flying enemies.** Totenvogel is a rigid scripted airship with three envelope LODs, vertex colors, glow, moving turrets, propellers, gondola and destruction sequences. Nachtmahr and Snatcher share 11,934 triangles, nine rigid parts and 24 solid-color, glass or neon materials. Scripts move wings, eyes and jaw. A single capsule is the existing missing-file fallback.

## Rig and animation

All 126 humanoid source bodies use the 19-joint `ZombieRig`. The hierarchy in `data/gravelight/anim.json` includes Root, Hips, Spine, Chest, Neck, Head, Jaw and paired upper/lower arms, hands, upper/lower legs and feet. It has no finger or toe joints.

- **Zombies.** `zombie_clips.gd` and the AnimationTree cover three shambles, three walks, two jogs, three runs, two sprints, two crawls, turns, eleven attacks, barricades, climbing, emergence, flinches, stagger, falls, recovery and nine standing deaths plus crawler death. Foot locking, head tracking, speed matching, distance-based animation updates and capped ragdolls already exist. Humanoid bosses add scripted poses.
- **Recorded motion.** The local MoCap Online Zombie Starter 2.7 library has 26 in-place and 26 root-motion FBXs. `data/gravelight/zombie_mocap.json` defines 30 converted clips in `assets/zombies/anims`, including idle, swipe, turn and death takes. `--recorded-zombies` selects the recorded locomotion comparison. The repository contains 30 converted clip carriers with dummy meshes. Keep the paid source collection private and confirm distribution rights before release.
- **Players.** `person_rig.gd` and `remote_body.gd` animate locomotion, crouch, downed crawl, actions, fidgets and foot planting. FaceDriver can blink, open the jaw and express fear, determination, pain or a smile. `arms.gd` and `weapon_holder.gd` solve arm reach and choreograph reloads using the rigid hand poses.

## Upgrade choices

See [the verification report](reports/PART_6.md) for rig, material, grip, animation and visibility tests. The full model casts the shadow. The first-person crop excludes head and arms.

**Shopping list for close-up realism, subject to approval**

1. Four realistic squad bodies, modular undead heads, bodies and uniforms, and distinctive boss outfits. Request skinned glTF 2.0 GLBs with editable sources, matching lower LODs, separate head and arm regions and compatible expression shapes.
2. Matching first-person sleeves, gloves and hands with finger bones and weapon grip and reload poses. Include editable hand sockets. Finger motion needs its own animation layer.
3. UV-matched base color, tangent-space normal and packed occlusion/roughness/metallic maps, plus skin, decay, wound and dirt masks. Request close-up texture resolution for faces and hands. For realistic horses or flying enemies, commission meshes with their existing custom joints or rigid part pivots.

For the least fitting work, supply the exact names, parenting, joint positions and identity rest rotations from the [character pipeline](CHARACTER_PIPELINE.md). Use meters, +Y up, −Z forward, arms hanging along −Y and up to four influences per vertex. A Godot Humanoid BoneMap can transfer animation. Body replacement also needs compatible weights, UV or surface masks, eye and jaw placement, attachment points, hitboxes, gore regions and LODs. Validate one sample in motion before commissioning the rest.

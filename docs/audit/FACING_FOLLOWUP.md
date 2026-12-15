# Static follow-up on the 13 facing flags

The map survey measures approach samples on navigation polygons. A failed reachability sample does not demonstrate a wrong rotation. This follow-up read the current TSCN transforms and BoxShape3D bounds, generator code, configuration and archived reports in `docs/captures/fernflug/`. The geometry review is static. The two tests in `test_groom_generator_face.gd` exercise the cabinet mount and interaction volume in Godot. The live Groom Lake world smoke test passed all 57 checks, including power-on, four lit towers, the radar, dialogue and perk cues.

## One confirmed visual reversal

On Groom Lake, `Gameplay/Generator` at (−64, 0, 99.3) has yaw 180°. The cabinet's local −Z front points toward the inner face of `D_N_0` at Z 99.85. The opposite edge of the strip is `NavBlock_GenShed` at Z 98.4. The available width is 1.45 m. `docs/FERNFLUG_PLANE_PASS.md` lines 83–100 documents this obstruction.

The switch script in `gravelight/world/power_switch.gd` adds a local mounting transform only to the `map04c` switch named `Generator`. The model, procedural fallback, animated lever, labels, lamp meshes and beacon rotate together, facing −Z into the strip. The visual mount moves 0.12 m toward its wall. The GLB body's accessor bounds are local Z −0.275 to +0.403616, putting its back at 99.824 and front at 99.145. The use volume remains centred at Z 99.60 with near edge 99.15. The static survey continues to report the same missing navigation path. That limitation is genuine. The original node, interactions, prompts, lights' switching rules, geometry and navigation are unchanged.

## Remaining flags

| Scene and interaction | Finding and disposition |
|---|---|
| Crossroads `Crate_GuestBed` | At (22, 3.8, 0.8) the front points +Z into the 1.15 m gap before `Bed3`. The back faces `UpN_end` at Z 0.15. The same transform scored OK in the archived other-maps report. Reachable now, narrow approach. Keep orientation. |
| Crossroads `Perk_skyhook_sekt` | Yaw 90° points −X into the yard, away from `YardFence4` at X 33.9. `NavBlock_PerkSpot_yard_east` and `YardTrough` constrain the samples. Reachable. The archived scene placed this perk elsewhere. Keep orientation. |
| Crossroads `Ho229` | Omnidirectional rule. The survey runs before `ho229.gd` assigns the much larger 5 × 3.2 × 7 m use volume. `gen_map00_airfield.gd` explicitly excludes its footprint from baked navigation. Verify actual use around the footprint if needed. No directional diagnosis. |
| Kaltenbrunn `Cylinder3`, `Radio_radio_admin_fasbender`, `Radio_radio_lab_intake` | All three use omnidirectional rules. Their origins sit 1.0, 0.8 and 0.9 m above the local floor. The two quest scripts assign 0.7 × 0.6 × 0.7 m use volumes at runtime. The archived report also flagged these three on the shelves. No rotation remedy. Player and bot use remain unverified here. |
| Totenhafen `Door_PenHall_W` and `Door_PenHall_E` | The two-sided doors are centred in the two 2 m wide passages at Z 31.5. Static slab faces span Z 30–33. The present TSCN uses 0.25 m door thickness, so the trigger depth is 0.55 m. An aligned eye at Z 29.9 is 1.325 m from the trigger, within the ordinary 2.3 m reach. No yaw change. |
| Werk Thalbach `AmmoBox_Halle` | Correctly faces +X away from `H_W_end`. It is under the west ramp starting at Z 150.5. At the box centre Z 153, the walking surface is roughly 1.46 m up. The archived report identifies access from the foot only. A clearance/layout problem. |
| Kranich `AmmoBox_Galley` | Its corrected −X front is away from the wall. The box and radio desk nav blocks overlap by 0.42 × 0.52 m. The actual desk and felt top extend to Z 50.0 and 50.05 in `detail_map04b.gd`. Moving only the crate mesh to Z 50.6 would separate it from its body. A future art-only option is to notch the desk and shorten its upper cabinet, then rebake the dressing while retaining both colliders. This cannot widen the approach. |
| Groom Lake `Part_ls_part_cradle_dish_gimbal` | The item at (45, 1, 120) is inside `Tower_Mast` and its steel visual core, X 44.1–45.9 and Z 119.1–120.9. No meaningful front. Moving the tiny art onto the outer face would separate it from its 0.8 m wide use box. A future visual-only option is a recessed opening at the foot of the steel dressing. Verify the ray independently before editing. |
| Groom Lake `ExfilPoint` | Free-standing at (−38, −6, 176), facing +X with 1.8 m to `Rocket_Base`. The archived check recorded 0.33 frontal and 1.0 on each other side. It remains reachable. No unambiguous corrective yaw. |

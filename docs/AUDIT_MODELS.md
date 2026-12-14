# Claude Zombies model audit

Snapshot of `e9dc80cfd` before the immersion pass. The campaign contains seven maps. Follow the inventory links for individual model paths, triangles, materials, skeletons and animation sources. Rows for instanced things describe one instance. Runtime variation and scene totals are identified separately.

| Inventory | Coverage |
| --- | --- |
| [Actors and animation](audit/ACTORS.md) | Playable cast, story actors, companions, cinema roles, enemies, bosses, special rigs, procedural combinations, gear, clip list and all 89 imported humanoids |
| [Items](audit/ITEMS.md) | First and third person, pickups, upgraded variants, source files, procedural assemblies and wall placements |
| [Interactions](audit/INTERACTABLES.md) | Campaign objects and controllers, machines, dispensers, wall purchases and dynamically created objects including The Deep |

The audit uses Godot's imported meshes and runtime constructors. An interaction script can own several props or share one with another interaction. An empty controller contributes no geometry. Do not add rows across inventories to estimate a frame. See [performance measurements](PERF_BASELINE.md) for actual rendered costs. The inventory scripts and table writers are under `tools/audit/`.

## Reference model recipe

The Winder and the cast work through `af5960fc6` were available in the preview gallery. Live bodies still came from the older character builders, with procedural costume parts, facial expressions, dismemberment, glow and separate equipment. Directly replacing the entire scene with the gallery would lose those systems.

1. Start from the project's own [Winder source](../tools_src/blender/characters/winder/README.md) and [cast sheets and packed Blender sources](../tools_src/blender/characters/cast/README.md). The front, back and portrait projections supply the silhouette and surface colour. There is no external image-to-mesh service in this build.
2. In Blender 5.1 the Winder builder lofts closed sections at measured profiles. The cast builder measures spans on the sheets and fits the same strips, fingers, head, separate jaw, boots, hair, hats and hems to the actor. This creates clean topology directly. Check silhouette, overlaps, seams and joint bends in side, crouch and arms-down poses. Budget roughly 11k triangles at full detail. The cast ranges from 10,184 to 11,180 and Winder has 10,672.
3. Project and blend onto the reserved UV islands with padded edges. Use one embedded colour atlas and one material per imported model. Cast maps are 1024 square. Winder uses a 2048 square Cycles bake. Additional surface response comes from game materials. Inspect fingers, torn hems, headwear and projection boundaries.
4. Weight clothing and limbs to the 19 named ZombieRig joints, including the jaw. Preserve the editing rig in the packed blend. Convert the rest axes to identity on glTF export, arms down. Check each bind by name against the runtime skeleton. Retarget once into the shared clip library following [the animation spec](../ZOMBIE_ANIM_SPEC.md). No per-model animation tracks ship in the GLB.
5. Godot 4.7.2 imports scenes at applied root scale 1 with named skins, tangents, automatic LODs, surface deduplication and shadow meshes enabled. Compression is allowed, light baking and animation import are off. LOD breakpoints are generated from edge error at import. There are no separate artist-authored LOD files. Test a reconstructed ArrayMesh for retained index levels since copying just surface arrays loses these.
6. Regenerate with `tools_src/blender/characters/cast/build_cast.py` and selected IDs in background Blender. Use `--save-blend` only to intentionally replace editable sources. Import headlessly, check `test_cast.gd` and `test_winder.gd`, then inspect the gallery and the game separately.

Model-specific limits and placement exceptions are recorded in each inventory. The three nonhumanoid creatures retain their own movement systems. The setting uses fictional markings throughout.

See the [review of 13 uncertain or unreachable approach probes](audit/FACING_FOLLOWUP.md) for the later visual correction on Groom Lake and remaining clearance issues.

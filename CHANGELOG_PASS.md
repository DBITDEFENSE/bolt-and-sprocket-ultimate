# Claude Zombies immersion pass

Branch `pass/immersion-overhaul` starts at `e9dc80cfd` in the standalone Gravelight worktree. The pass stays on this branch. Existing campaign changes in the starting revision remain in place.

## Phase 0 · Inventory and baseline

- [Model audit](docs/AUDIT_MODELS.md) separates live and gallery models and links the three detailed inventories. The existing art source is the project-owned fitted Winder and cast pipeline. It requires no hosted conversion, license purchase or external installer.
- [Benchmark](docs/PERF_BASELINE.md) uses the real campaign, local ENet and a fixed seed. Slot zero and the first client render offscreen. Remaining peers are headless to avoid measuring four competing renderers. The 5090 in this machine is outside the requested mid-range hardware class. A short debug horde sample cannot certify a continuous 30-round playthrough.
- The profile measures the existing Medium settings at 1080p. User profile and settings writes are redirected to benchmark-specific paths. Early calibration at desktop resolution was discarded.
- The Deep's 35 generated interaction checks passed. Preserve their positions. Other uncertain or unreachable probes are listed in the interaction audit.
- A preliminary loopback run exposed client flag conversion errors on Groom Lake and oversized unreliable world snapshots. Investigate during phase 5. Script and engine warnings are recorded separately from GUT assertion outcomes.

- The unmodified suite reports 3,860 passing tests in 368 scripts. The first three-seat cold start lost a peer. The benchmark now grants ENet a longer loading timeout, and can repeat the client's ready signal before play. This does not alter game settings. Renderer teardown warnings and the Groom Lake client errors were visible on the original revision.

## Phase 1 · Fitted cast and horde

- Fitted gallery art now feeds the runtime rigs, including the squad, story portraits, relief, the horde and specialist encounters. The fitted Cousins use emissive eyes without the old overlapping facial shell. The Foreman's existing hierarchy still drives its effects and collision. The ridden carter and presentation crowds use the fitted source too.
- Keep atlas seams, skin binds by joint name, import-generated LOD index buffers, the head and coat shader slots, six speech and expression shapes, existing gear sockets, wounds, colour wear and cut parts. A deterministic pool supplies heads without consuming gameplay randomness. A climber sends one optional visual flag with spawn.
- Unnamed cinematic stand-ins retain their authored costumes with derived LODs and facial poses. The three nonhumanoid animals retain their dedicated rigs. An intercom voice stays off camera.
- Early Vulkan preview processes exited unexpectedly during portrait assembly. After removing the GPU geometry readback path, three cold starts completed all 11 captures. The original native fault has not been isolated further. The headless bake now records 89 compressed CPU geometry resources, 25.4 MiB in all, while live bodies keep their source atlas. The progression fixture now saves and restores campaign flags to remove a dependency on test order.
- No external model purchases. Check projected seams and long clothing in extreme poses during the art review.
- GUT passed 3,869 tests.

## Phase 2 · Movement and reactions

- The licensed Starter 2.7 recordings now contribute upper-body movement aligned to gait contact windows. Existing foot tracks and root speeds drive the stride. Directional reactions, head tracking, terrain contact, speech and remote interaction poses use the same rig.
- Retain authored motion where the installed takes lack a matching action, including barrier work and vaulting. The original pose library is the fallback on machines missing the licensed files. No new mocap files are distributed. The full run passed 3,872 of 3,874 on the first attempt. Two failed fixtures then passed on rerun after normalizing ledger line endings and pruning freed ragdolls before test setup.
- GUT passed 3,874 tests.

## Phase 3 · Held props and world displays

- Reuse the 31 shared prop families and upgraded variants across held, remote and world presentations. Refine the surface shader, silhouette details, chalk display, movement accents and idle inspection without modifying weapon data or simulation timings. The inspect gesture runs after an idle interval to avoid changing the input map.
- The numeric tuning scan caught moved source ranges. The updated ranges include the original pose blocks and new interpolation, with inspection thresholds and smoke drift in the existing feel table. The failing scan and presentation tests were rerun after correction. The six runtime-built models keep the project geometry path. Existing effects, recoil, reload timings and moving pieces remain the underlying systems. These are presentation changes, without a new bespoke mocap take or new asset pack for every family.
- GUT passed 3,883 tests.

## Phase 4 · The Deep

- Dress the 26 procedural bays with local wet and grime bands, work lights, fog lighting, dust, vent steam, water and occluders. Use the existing GI and shadow budgets. Ground the desk, dial and valve details that had small gaps. Preserve the collision layout, navigation, gates and spawn logic.
- The full underground smoke returned PASS, including 34 facing checks in the live scene. Two Vulkan room captures exited during loading while the suite was running. The third run produced all 46 powered and unpowered views, including the Pump Hall and Brine Cistern reviewed here. Continue investigating native startup stability in phase 5. A facing check cannot certify every viewing angle, dark corner or texture seam.
- GUT passed 3,889 tests.

# Claude Zombies immersion pass

The pass started at `e9dc80cfd` on `pass/immersion-overhaul` in the standalone Gravelight worktree. The owner approved the game and *Winter Skies* News post for Stable through a pull request into `master`. The release includes the existing Crossroads work in the starting revision.

## Final status

All nine phases are on the pass branch. **3,934 GUT tests passed** including the [sky and rocket follow-up](#follow-up--winter-sky-and-rocket). The earlier debug sweep completed rounds 1–31 on all seven maps in solo and four-player loopback sessions. See the [scope and acceptance checks](#acceptance-checks-and-limits) for coverage, remaining art issues and review needs.

**The performance target remains open.** The [last four-player comparison](docs/PERF_RESULTS.md#final-four-player-timing-check) met both targets on five host maps and six rendered-client maps on this RTX 5090. The host missed at Crossroads and Kaltenbrunn. Round 30 host figures compare the original game with the last graphics, sound and feedback revision.

| Host | Mean FPS | 1% low | Sent KiB/s |
| --- | ---: | ---: | ---: |
| Crossroads | 44.1 → 38.2 | 30.7 → 30.3 | 65.0 → 47.2 |
| Kaltenbrunn | 95.2 → 64.5 | 63.8 → 41.7 | 63.7 → 48.4 |

The second Crossroads check with three headless peers reached 53.3 FPS with a 32.3 low. These measurements include contention between processes and do not establish the result on separate PCs. The declining frame rates in the final comparison warrant further profiling.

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

## Phase 5 · Frame time and co-op replication

- Baseline evidence points to CPU and draw submission pressure in Crossroads. In round 30, going from solo to three seats increased the host frame from 15.77 to 20.87 ms. GPU time only rose from 2.14 to 2.41 ms. Around 2,780 draws and 3.7 million primitives remained visible at the spawn. The same machine running several processes adds contention. This does not isolate the cause of a particular internet session.
- The host broadcast all zombie poses at 20 Hz. World packets exceeded the ENet MTU, and fast clients could report ready before the host had a session, causing a wait for the 45-second load timeout. Structured metadata triggered boolean callbacks on Groom Lake.
- Cap sends, send only changed records per peer with a periodic refresh, preserve a final stop sample for interpolation, favour nearby and forward actors and bypass throttling on state changes. Each pose is independently decodable. Keep reliable events and the host authority model. Bound world snapshot decompression and keep metadata separate from quest signals. Retry initial readiness until acknowledged.
- Reduce Crossroads Medium shadow work. Stagger animation evaluation across the horde. Submit live instances from the casing, gore and snow pools and put idle flashes to sleep. Keep the existing pathfinding budget, staggered updates, object pools, instancing, LOD and occlusion systems. Reducing every gameplay tick rate would change simulation timing.
- GUT passed 3,903 tests.

## Performance comparison

These are Phase 5 results at round 30 with four processes on the 5090. Numbers show before → after. The [complete results](docs/PERF_RESULTS.md) include the CPU and GPU timings, all seats and methodology.

| Seat | Scene | Average FPS | 1% low FPS | TX KiB/s |
| --- | --- | ---: | ---: | ---: |
| Host | map00_crossroads | 44.1 → 44.4 | 30.7 → 33.1 | 65.0 → 46.9 |
| Host | map01_kaltenbrunn | 95.2 → 89.7 | 63.8 → 53.3 | 63.7 → 48.0 |
| Host | map02_totenhafen | 141.2 → 131.0 | 71.1 → 64.4 | 62.9 → 40.7 |
| Host | map04a_thalbach | 180.7 → 189.4 | 90.1 → 91.2 | 60.3 → 45.2 |
| Host | map04b_kranich | 233.7 → 208.9 | 128.1 → 115.6 | 58.4 → 43.3 |
| Host | map04c_groomlake | 172.4 → 176.8 | 96.1 → 96.2 | 61.2 → 40.4 |
| Host | map04d_mondlicht | 270.1 → 259.7 | 147.1 → 125.6 | 57.9 → 41.2 |
| First client | map00_crossroads | 48.0 → 49.4 | 29.2 → 35.7 | 1.2 → 1.2 |
| First client | map01_kaltenbrunn | 111.0 → 102.8 | 67.1 → 68.9 | 1.2 → 1.2 |
| First client | map02_totenhafen | 159.7 → 154.3 | 79.8 → 70.7 | 1.2 → 1.2 |
| First client | map04a_thalbach | 180.9 → 195.4 | 94.4 → 88.6 | 1.2 → 1.2 |
| First client | map04b_kranich | 254.3 → 230.9 | 135.9 → 143.0 | 1.2 → 1.2 |
| First client | map04c_groomlake | 214.0 → 213.5 | 120.4 → 129.5 | 1.2 → 1.2 |
| First client | map04d_mondlicht | 260.8 → 262.9 | 161.0 → 136.5 | 1.2 → 1.2 |

The host met both thresholds in 6 of 7 samples. Misses were map00_crossroads.

The rendered client met both thresholds in 6 of 7 samples. Misses were map00_crossroads.

## Additional checks

The original two-seat Crossroads host averaged 54.1 FPS and the new one averaged 47.1. At three seats it averaged 47.9 then 33.4. At one seat it improved from 63.4 to 80.6. The load was variable, and the repeated multi-process runs competed for physical RAM. Windows reported just 395 MiB available and 6,556 pages read per second during the three-seat group. A four-second counter sample between the second and third four-seat Crossroads results showed 284 MiB available. The memory numbers in the tables are engine counters and exclude other applications, drivers and some per-process memory.

A separate five-second round 30 Crossroads check rendered only the host with three headless peers. It recorded **63.2 FPS with a 36.9 low**, 2241 draws and 49.0 KiB/s outbound. Reproduce with `python -I tools/audit/pass_bench.py --run hostview --seconds 5 --seats 4 --render 0 --maps map00_crossroads`. The original two-renderer measurements remain the basis for comparison.

The measured runs completed all 210 samples without a GDScript error or ENet MTU warning. The engine still logged light unpairing errors on scene teardown, also seen at baseline. The short samples do not certify sustained play. A separate physical client PC and a mid-range host with free RAM are needed for a representative hardware check.

## Phase 6 · Launcher and graphics settings

- The Electron launcher and Video menu share the game's config and expose Performance, Low, Medium, High, Ultra, Custom and the existing Handheld mode. Resolve defaults using hardware information, preserve manual overrides and expose frame caps. Keep head and clothing LODs paired when a very coarse imported level drops the face. Texture quality adjusts mip bias. The project still relies on its existing resource loader.
- Preserve the launcher safeguard against editing a running game's config. It refreshes on focus and game exit. The renderer uses the project's available upscaler and quality fallbacks. Five launcher config tests and the launcher check script passed. The hidden Electron test also changed the preset and FPS cap in a temporary profile and verified the display refreshed on focus. The old animation timing fixture now pins Medium explicitly. Its original assertions remain, with an added cadence check for Performance, Medium and Ultra.
- GUT passed 3,909 tests.

## Phase 7 · Sound and spatial mix

- Twelve project-generated sound layers augment the current bank. Use the existing room routing, positional attenuation, surface footsteps, voices, ambience, music and stingers. Rank pooled one-shots, preserve the ray budget and filter the downed mix. Source, license and regeneration script accompany the new WAVs.
- The existing synthesized dialogue remains placeholder VO for the owner's recording sessions. No final voice performances were recorded or purchased. The generated effects reproduce byte for byte and the license manifest is current. The first run caught tuning literals for sprint strain. Those values now live in the shared movement audio table. All runs used silent audio. Speaker balance and audible clipping are unverified.
- GUT passed 3,917 tests.

## Phase 8 · Combat feedback

- Resolve the local hit, headshot and kill confirmation once per event with the existing cues. Add a bounded headshot accent, pooled points labels, close blast grime and a round lighting cue timed with the existing score. Retain comfort and accessibility controls and gate new feedback. No change to the points or damage rules. The source ranges for the numeric tuning guard moved by six lines with the old duplicate audio block. The guarded pose code is unchanged.
- The [facing review](docs/audit/FACING_FOLLOWUP.md) confirmed one reversed panel in the 13 flagged approaches. Face the Groom Lake cabinet into the strip without moving its use volume. Keep the navigation gap and three existing clearance or overlap problems documented.
- GUT passed 3,928 tests.

## Acceptance checks and limits

The nine phase commits run from `44786efff` through `cf65a976c`. The game started with 3,860 tests. After the Phase 8 QA fixes, GUT passed **3,930 of 3,930** across 379 scripts. The compile check loaded 1,459 scripts with zero failures. The project asset manifest verified 117 folders. The Node configuration tests, existing launcher checks and hidden Electron test passed with an isolated profile.

The final cast check rendered 11 stills using the game constructors, with no automated failures. The running soldier's coat can intersect the raised knee. Some extreme poses still need cloth and hand contact review. The held-prop checks and the separate underground review sampled real scenes. The Deep smoke test passed 153 checks and the Groom Lake world smoke test passed 57. During earlier cast and underground checks some rendering processes exited unexpectedly, including while several test workers were running. Later isolated renders completed. The cause of the native exits remains uncertain. The final sweep still logged 44 engine errors about unpairing geometry from lights at scene changes. The same error appeared during baseline runs. The script and cast checks also logged cleanup warnings at exit.

The final timing logs exposed a projected HUD marker that could lose polygon precision and console input arriving before the mode installed its bindings. Skip wholly offscreen or invalid marker projections, preserve partially visible ones and ignore console input until its binding exists. Added two regression tests. The post-fix sweep did not log either error. The timing comparison predates those two guards.

### Debug horde sweep

Run `python -I tools/audit/pass_bench.py --run finalwaves --sweep --seats 1 4 --render 0 1`. The host and first client render offscreen. The other two clients are headless. The multiplayer run uses the actual game with loopback networking. The host uses the debug director to advance and reseed each wave, up to 24 requested actors. Waves use twenty physics ticks before inspection and five ticks for recycling. A second pose sample covers another full animation update for suspected bind or T-poses. This measures short debug waves through round 31. It cannot establish the result of an uninterrupted human playthrough, all possible camera views, internet latency, or stability on mid-range hardware.

All 1,085 expected round and process records were present. The 217 solo and 868 network samples covered 20,063 rig observations. Pose rechecks cleared 5 initial candidates. The checks found no missing material or atlas on the inspected surfaces, incorrect limb box or persistent T-pose. No sweep process crashed or logged a script, shader or oversized packet error.

| Campaign scene | Solo rigs | Four-player rigs across all four processes | Second pose samples |
| --- | ---: | ---: | ---: |
| map00_crossroads | 578 | 2298 | 4 |
| map01_kaltenbrunn | 574 | 2278 | 1 |
| map02_totenhafen | 575 | 2300 | 0 |
| map04a_thalbach | 573 | 2292 | 0 |
| map04b_kranich | 573 | 2292 | 0 |
| map04c_groomlake | 573 | 2292 | 0 |
| map04d_mondlicht | 573 | 2292 | 0 |

The rig count is the sum of observations, including repeated actors. The checks cover spawned humanoid zombie bodies with live rigs, arm rotations, material and atlas references, bone-local hitbox positions and dimensions. The Foreman, horses and actors without the standard zombie rig are outside that automated scan. Use the separate model inventory, cast renders and unit tests for other actors. The [interaction review](docs/audit/FACING_FOLLOWUP.md) covers the uncertain approach tests. The three existing placement conflicts and the Groom Lake navigation gap need a future layout decision.

### What remains

- Check [the final timing rows](docs/PERF_RESULTS.md#final-four-player-timing-check) on separate PCs. Crossroads had the highest draw submission cost and missed the Phase 5 target. These short local samples do not establish a stable 60 FPS with lows above 45 on mid-range hardware.
- No new licenses, asset packs or hosted conversions were required. Existing generated dialogue is temporary. Record the final dialogue against the existing cue IDs. The mix needs a listening pass for attenuation, indoor reflections, overlapping voices and peak levels. All automated runs used the silent driver.
- The source rig, portrait atlas and kit system remain the character workflow. Authored clips still cover actions missing from the licensed local motion set. The presentation work uses existing procedural reload and handling systems. It does not include a new mocap session, fresh sculpt for every role or a new baked lighting solution.
- The game update delivers the News post and in-game settings. The Electron settings panel and carousel fixes require a separate launcher build.

## Follow-up · Winter sky and rocket

[Crossroads from the inn](docs/captures/immersion_skyline/crossroads.png) · [Night preview](docs/captures/immersion_skyline/night.png) · [Paint close-up](docs/captures/immersion_skyline/enamel.png)

- The shared winter dome covers Crossroads, Kaltenbrunn and Totenhafen. Keep the other four skies distinct. Per-pixel view rays and a precomputed weather texture remove the triangular cloud seams. The cloud banks, wind-driven lower wisps and thin high layer shade and scatter the existing moon and daylight. Small detail fades into haze before reaching the horizon. The Compatibility renderer converts the linear palette for its contrast pass.
- The original rocket art had a wider middle panel where the expected paint split was missing. Restored the four bands, smoothed the curved silhouette and beveled the painted side panels. Shared mesh resources include three additional detail levels on the curved surfaces. Paint has edge wear, frost and fine panel relief. Its texture moves with the prop. No new insignia, collision, timing or network changes.
- Two early sky previews exited with a Windows heap error. The first texture required a GPU format conversion. The new field uses RGBA8 to avoid that conversion. Another capture exited with the same error while five GUT workers were active. No native cause is confirmed. An isolated verbose Crossroads run subsequently completed all 12 captures. The live map still logs the previously observed renderer cleanup warnings at exit.
- The Crossroads capture ran on Forward+. Separate daytime, night and material previews ran on both Forward+ and OpenGL Compatibility. The gameplay frame is from the campaign. The night and close views use the same runtime assets with isolated preview lights. Reproduce with `tools/audit/skyline_check.tscn`. Rebuild the texture with `tools/audit/bake_weather.gd`. The [asset ledger](ASSETS.md#winter-sky-and-crossroads-rocket-exterior) includes source and usage records.
- The first full suite exposed an unrelated deferred HUD label callback running after the old HUD was freed. It now expires with that HUD. A regression test covers placement and immediate teardown. The other new tests cover the image mip chain, material bindings, shared meshes, UVs, band boundaries and LOD geometry. GUT passed **3,934 of 3,934** across 380 scripts. The performance tables and seven-map sweeps above predate this art follow-up.

## Follow-up · Launcher News

- At diagnosis, the installed game and Stable both pointed to `b6265933f`. The launcher was checking successfully. Stable's feed still led with *The Crash Trail*, and the overhaul existed only on the pass branch.
- Added *Winter Skies* to [the feed](launcher/feed.json) with the two unedited preview renders. Stable readers receive the story on the first check after the branch reaches `master`. Launcher 1.3.2 may need a restart after the game update to show the new pictures.
- The launcher source now selects the new lead on refresh, preserves the current slide on a repeat check and retries cached fallback artwork when the installed revision changes. These interface changes ship with a launcher rebuild. No changes to the installed launcher, channel or game files.
- The launcher core, graphics and hidden Electron tests passed. The UI test starts on the previous feed, receives a simulated update, opens the article, navigates the gallery and checks that the new art appears after checkout.

## Follow-up · After the Fall on Crossroads

### Inn and surface damage

- The five reference shots showed people, glassware and supplies suspended above the wreckage. The [ruins](docs/captures/crossroads_aftermath/inn_yard.jpg) now retire the old room, its lights, debris, interactions and overhead wander targets. Carter’s widow walks and talks on the ground. The [radio shelf](docs/captures/crossroads_aftermath/shelf.jpg) holds uncollected pages. Supply drops, the mystery crate and map markers move with the scene. Returning players see the settled ruins. A second hit cannot collapse the building twice.
- At the start of rounds 8, 16, 24 and every eighth round thereafter, the host chooses a surface district and a random point within it. This gives the smaller districts a chance alongside the long runway. The siren and map marker give eight seconds of warning. This also works during special rounds and before the launch desk is available. A separate manual selection still works. Departure ends the cycle.
- I interpreted “any area” as the playable surface of Crossroads. The inn fully collapses and unlocks Hangar 02. Elsewhere, impacts cut [roof spans](docs/captures/crossroads_aftermath/stable.jpg) and their collision, remove nearby breakable scenery and leave scorched ground. The underground routes, stair covers, objectives, aircraft, progression gates and walkable floors stay usable. These changes last for the match. The latest eight ground marks remain visible, and earlier roof cuts persist.
- Rejoining clients receive the impact history once and any outstanding warnings. A sequence check prevents a live hit arriving during map loading from displacing an older cut. The host still owns damage, progression and evacuation.

### Aircraft, horse and tunnel shops

- Rebuilt the [evacuation bomber](launcher/assets/news/crossroads_bomber.jpg) with a furnished cabin, moving hatch, propellers and exterior trim. Updated the [Ho 229](launcher/assets/news/crossroads_wing.jpg) cockpit, instruments, panel work and distance meshes. The original Blender generators are included.
- Direct flight now follows the mouse aim point. Keyboard and controller input remain available. Older Direct profiles get the new default once because the old menu always wrote the stick choice. Choose **Direct mouse steering → Mouse as stick** to keep the old feel. The selection survives changing assist levels.
- The [horse](docs/captures/crossroads_aftermath/horse.jpg) has a more defined face and coat, fitted bridle, saddle blanket, shoes, panniers, hoofprints and a revised rider pose in co-op.
- Five new wall buys bring the underground total to six. [Lamplighter](docs/captures/crossroads_aftermath/tunnel.jpg) costs 700 on the south church passage. [Bellwether](docs/captures/crossroads_aftermath/drift.jpg) costs 1,800 in Salt Drift. They use existing credited meshes with distinct finishes, inventory entries, handling, sounds and upgrades (*Last Light* and *The Ninth Toll*). The north passage, Well Drift and Rail Gallery add the Sten, FG42 and Bren. Both new items are in the training room, with all existing board positions preserved.
- *After the Fall* is prepared for launcher News with two unedited game captures. No changes were made to the installed game or its selected channel. This follow-up has no purchase or recording requirement.

### Verification

- Godot 4.7.2 tested the live and restored inn, the human and interactive props, ride and flight circuits, tunnel facing, collision and access. The impact scene checked rounds 7, 8, 16 and 24, two simultaneous warnings, duplicate history, repeated hits, four damaged buildings and the extraction unlock. Run `gravelight/tools_src/smoke_impact_cycle.tscn` with `-- --shots --news` for the camera views.
- A two-process loopback host and client shared one round-eight event, a client-selected inn collapse, a mid-flight state replay, a vote, departure and results. This exercised the replay packet within a live connection. A separate-machine disconnect and rejoin was outside this check.
- The initial full run caught a Heavy timing mismatch and two missing training room entries. Both fixes passed the focused tests and a 3,953-test rerun. Three additional tests cover an overlapping roof cut, solid stair covers and furniture just inside an intact wall. Launcher checks passed for the core, graphics and hidden Electron UI. This follow-up does not refresh the earlier four-player performance measurements.
- Final GUT result **3,956 of 3,956** across 384 scripts. The asset manifest covers 117 folders. The default Forward+ run passed 31 checks, including a [ground-level view of the widow](docs/captures/crossroads_aftermath/widow.png). It exited with code 0. Godot logged two light cleanup errors after the pass. Some headless tests reported objects left at shutdown. An early rendered run exited with a native heap error while other tests were active. That did not recur on the isolated runs. The separate render thread logged empty-image updates that were absent from the final default run.

## Follow-up · Faster Crossroads impacts

- Random hits still start every eighth round. The siren now gives **five seconds** of warning, down from eight. The last **0.90 seconds** are the visible descent, down from three. Player-selected impacts share the faster approach. The launch sequence, interception opportunity, damage, affected area, scoring and evacuation rules are unchanged.
- Both views follow the same accelerating animation even when a player reconnects. The launch desk refreshes its live picture more frequently through contact and the first burst. A client removes the incoming prop at the end of the animation while the host confirms the impact.
- An immediate flash gives way to a fast ground wave, airborne earth, tumbling chunks and sparks, then fire and dark smoke. Roof hits skip the floating ground ring. The inn tears apart over 0.27 seconds with one main flash. Secondary impacts throw rubble without repeating the screen pulse or sound mix.
- The close sound starts with a crack. A lower blast follows 75 ms later and the rumble enters at 245 ms. This mix borrows three voices from the existing pool. The close shake peaks higher and falls off sooner. Impact Effects, motion reduction, camera sway and the shake slider control the extra movement and light. The new particle batches scale with graphics quality.
- [Watch the yard impact](docs/captures/crossroads_aftermath/impact.mp4) at normal speed with game audio. The fixed camera shows the effect without the first-person shake. The [asset ledger](ASSETS.md) records the capture, shader, new effects and reused sound layers. No purchases, downloads or new audio samples.
- GUT passed **3,962 of 3,962** across 385 scripts. The real map passed 37 timing and damage checks and 69 evacuation checks. A loopback host and client saw one shared hit and completed evacuation after replaying a live countdown. The audio check measured a peak of −4.7 dBFS on the encoded preview, with no listening pass.
- The pause menu opened after the preview interval during the first 60 fps movie recording. The test timed out while the game was paused. The capture tool now ignores pause input for this off-screen test only and tracks the specific plume until it is freed. The 30 fps recording and final 60 fps rendered check completed cleanup at 7.63 and 7.62 seconds respectively. Godot continued to log two light cleanup errors at shutdown.

## Crossroads playtest update | 17 December

- End waves from the living roster, recover stranded zombies, connect airfield routes and clear ladder landings.
- Restore flak gun operation and both Totenvogel endings. Improve mine collision, the west runway approach and mobile boss spawns.
- Restore ammo to the lower right. Show health, the remaining wave and quest hints. Clarify digging and queue opening dialogue.
- Reframe 13 weapon families, improve grips and movement, show the first-person uniform and tune horde detail by distance.
- Add speed-based road kills, collision damage, field repairs and four upgrade tracks at the Krad garage.

See the [playtest guide](docs/grave_light_playtest.md) for controls, test results and the remaining art and performance limits.

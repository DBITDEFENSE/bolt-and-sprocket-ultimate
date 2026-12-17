# Crossroads | Part 5

## 5.1 Remove the runtime rubble bake from the first rocket impact

Previously the launch desk animated the last 117 m on a timer and resolved the selected position. Keep the launch, chart, inn override and interceptable powered flight. In 8bd84fb78, impact_cycle.gd and launch_desk.gd changed the final 0.90 s into an accelerating descent from about 1,060 m. The authority sweeps the nose from the last position through the next. First collision overrides the aim point. Speed, radii, shake, attenuation and sound delay live in data/gravelight/v2_intercept.json under impact.

The map flash precedes the fireball, ground wave, soil, embers and a lingering column. A separate pair of reusable impact stages handles successive strikes. The boom takes 65 ms plus distance divided by 343 m/s, with a short muffled interval up close. The 18 m core kills ordinary surface targets. Damage, stagger and impulse extend to 37 m. Player exposure falls to zero at 24 m, with existing perk exceptions. Keep underground cover. Damage can cut supported roofs and leave a raised mark on solid ground. It does not excavate the terrain mesh.

smoke_v2_pressure caught a 35 mm roof in a single dropped frame. The outer survivor staggered, the distant target was untouched, the near player lost health, a loose prop moved, and one kill paid once and reduced the remaining count by one. smoke_impact_cycle exercised the warning, rejoin, repeated chart strikes, scar and inn destruction through the extraction unlock.

### First contact at 720p Ultra

An initial 126.19 ms frame prompted a separate instrumented run. Of 104.16 ms, 84.46 ms went to impact_ground.gd. Prewarm the vertex-color shader in hitch_warm.gd and write rubble transforms to two MultiMeshes instead of baking 37 temporary meshes on contact. Keep the terrain samples and hit resolution synchronous. Ground work fell to 1.24 ms. The contact frame measured 18.87 ms and the following 120-frame sample including contact averaged 94.6 FPS, p95 13.07 ms, maximum 21.41 ms. The short approach averaged 57.5 FPS. A headless suite shared the machine. Run smoke_impact_cycle.tscn with -- --burst --profile for timings without image readback.

[Approach](impact_burst_approach.png) · [Flash](impact_burst_hit.png) · [0.1 seconds](impact_burst_010.png) · [0.3 seconds](impact_burst_030.png) · [0.7 seconds](impact_burst_070.png) · [1.4 seconds](impact_burst_140.png) · [5 seconds](impact_burst_500.png)

The headless and Vulkan impact suites both passed 14/14. Vulkan also checked transform readback. A separate timed flyby captured the frames above and verified effect cleanup.

## 5.2 Record the rebuilt flying wing and verify the canopy hinge and pilot view

The former pale bubble and paired bars moved as a unit. In ae75228a6 the project’s Blender generator tools_src/blender/world/ho229.py lofts a sealed hood and separate fixed windscreen. Rebuilt in Blender 5.1.2 and reimported as assets/ours/world/ho229/model.glb. The original GLB backup's SHA-256 matches the LFS object at ae75228a6^ (cdab4e21…0bcef7b). No new third-party model.

ho229_model.gd uses angle-dependent reflections, wear and scratches. The frame opens progressively through 52° and reuses the mechanical sound bank. Geometry includes seals, fasteners, straps, pedals, sight, instrument faces, throttle, stick and wiring. The cockpit is a game model with simplified fittings. The glass uses a shader approximation and the moving gear sound stands in for a recorded canopy latch.

| Camera | Before | After |
|---|---|---|
| Exterior | [Original](ho229_before_exterior.png) | [Closed](ho229_after_exterior.png) · [Lifting](ho229_after_lifting.png) · [Open](ho229_after_open.png) |
| Pilot seat | [Original](ho229_before_cockpit.png) | [Sightline](ho229_after_cockpit.png) |
| Panel | [Original](ho229_before_controls.png) | [Pedals and controls](ho229_after_controls.png) |

Matched 1600×900 runtime captures. smoke_ho229_canopy passed hinge travel, fixed screen, reseating and hiding the pilot at the eye. Model and camera GUT passed 26/26. The near model remains inside the 35,000 triangle budget.

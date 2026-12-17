# Crossroads | Part 5

## 5.1 Remove the runtime rubble bake from the first rocket impact

Previously the launch desk animated the last 117 m on a timer and resolved the selected position. Keep the launch, chart, inn override and interceptable powered flight. In 8bd84fb78, impact_cycle.gd and launch_desk.gd changed the final 0.90 s into an accelerating descent from about 1,060 m. The authority sweeps the nose from the last position through the next. First collision overrides the aim point. Speed, radii, shake, attenuation and sound delay live in data/gravelight/v2_intercept.json under impact.

The map flash precedes the fireball, ground wave, soil, embers and a lingering column. A separate pair of reusable impact stages handles successive strikes. The boom takes 65 ms plus distance divided by 343 m/s, with a short muffled interval up close. The 18 m core kills ordinary surface targets. Damage, stagger and impulse extend to 37 m. Player exposure falls to zero at 24 m, with existing perk exceptions. Keep underground cover. Damage can cut supported roofs and leave a raised mark on solid ground. It does not excavate the terrain mesh.

smoke_v2_pressure caught a 35 mm roof in a single dropped frame. The outer survivor staggered, the distant target was untouched, the near player lost health, a loose prop moved, and one kill paid once and reduced the remaining count by one. smoke_impact_cycle exercised the warning, rejoin, repeated chart strikes, scar and inn destruction through the extraction unlock.

### First contact at 720p Ultra

An initial 126.19 ms frame prompted a separate instrumented run. Of 104.16 ms, 84.46 ms went to impact_ground.gd. Prewarm the vertex-color shader in hitch_warm.gd and write rubble transforms to two MultiMeshes instead of baking 37 temporary meshes on contact. Keep the terrain samples and hit resolution synchronous. Ground work fell to 1.24 ms. The contact frame measured 18.87 ms and the following 120-frame sample including contact averaged 94.6 FPS, p95 13.07 ms, maximum 21.41 ms. The short approach averaged 57.5 FPS. A headless suite shared the machine. Run smoke_impact_cycle.tscn with -- --burst --profile for timings without image readback.

[Approach](impact_burst_approach.png) · [Flash](impact_burst_hit.png) · [0.1 seconds](impact_burst_010.png) · [0.3 seconds](impact_burst_030.png) · [0.7 seconds](impact_burst_070.png) · [1.4 seconds](impact_burst_140.png) · [5 seconds](impact_burst_500.png)

The headless and Vulkan impact suites both passed 14/14. Vulkan also checked transform readback. A separate timed flyby captured the frames above and verified effect cleanup.

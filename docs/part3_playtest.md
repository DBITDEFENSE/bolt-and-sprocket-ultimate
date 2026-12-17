# Character playtest

Start with [the model audit and shopping list](character_audit.md). The changes use the supplied cast. Check the fitted heads, body widths, uniform colors, surface wear and wounds under a lamp. Stylized silhouettes, painted faces and fixed finger poses remain visible up close. The rig uses the current grips and magazine poses. Individually animated fingers and photorealistic skin need new art.

* Watch the transition from a shamble to a run, melee contact, a shot reaction and kills from different angles. Check special enemies separately. Machine bosses, custom rigs and scripted deaths retain their own motion.
* Look down and turn fully left and right with each uniform, sprint, crouch, jump and climb. Try reloading, pumping and aiming on a ladder approach. The first-person suit is cropped at the collar and yields to the weapon pass. The full rig supplies the shadow. The suit is hidden in prone, slides and vehicle poses. Check texture stretch at extreme pitch.
* Try Head bob in Accessibility. Graphics quality and animation distance control distant motion. Body detail switches at 14 and 30 m when moving away from the camera and returns at 12 and 26 m. Small wounds drop out past 24 m. Nearby gear and the full body cast shadows.

## Render cost

Run gravelight/tools_src/bench_horde.tscn on Crossroads at 1280 x 720, Vulkan Forward+, Ultra, VSync off. The RTX 5090 rendered all 24 active zombies with their animation running every frame. Rows were 6.5, 11.5 and 21 m ahead. The bench holds AI positions and hides the gun. It measures character rendering and animation in a controlled view. Live combat will vary.

| Build | Frames | Seconds | Average FPS |
| --- | ---: | ---: | ---: |
| Before character work | 1,851 | 8.002 | 231.33 |
| After character work | 1,717 | 8.001 | 214.59 |

One paired sample after three seconds of warm-up measured a 7.2% FPS drop. All 24 bodies cast shadows, 16 used the near detail band and 8 used the middle band. The test did not sample the far band.

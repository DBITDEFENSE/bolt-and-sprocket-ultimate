## First-use checks on Crossroads

The 1280 x 720 Vulkan Forward+ High run used three bots, seed 385, VSync off and a 60 Hz fixed simulation. These are excerpts of the game output. Each session starts fresh and ambience timing is independent of the bot seed. Diagnostic runs time every process script individually, which adds overhead. Use the final run for throughput. The full suite shared the machine during parts of these runs.

### Before preparing the sky and debris

The first 40 seconds with script timings show a six-node debris frame and a formation frame followed by twenty surface compilations.

~~~
SLOW t=21.47 146.6 ms (split 10.9/102.5/27.4/5.8) gpu 3.6 render-cpu 7.5 compiles(mesh,surface,draw,spec) (0, 0, 0, 0) res +0 nodes +6 |  |  | prof: pose 0.49, loco 0.46, act.fight 0.26, pose.rig 0.21, loco.body 0.19, z.dead.anim 0.15 | scripts: patron_body.gd 0.65, zombie.gd 0.47, casing_pool.gd 0.36, lamp_glow.gd 0.33, face_driver.gd 0.33
SLOW t=33.52 228.2 ms (split 10.8/2.3/0.5/214.6) gpu 3.0 render-cpu 7.4 compiles(mesh,surface,draw,spec) (0, 0, 0, 0) res +6 nodes +9 |  |  | prof: warm.tick 0.87, loco 0.44, pose 0.32, loco.body 0.21, loco.steer 0.11, act.ee_task 0.11 | scripts: map_ambience.gd 206.92, vo_manager.gd 0.93, patron_body.gd 0.89, face_driver.gd 0.57, zombie.gd 0.45 | new in cache: gravelight/audio/vo/peg/PEG_CMD_TRAIN_02.ogg, gravelight/audio/vo/peg/PEG_CMD_TRAIN_03.ogg, gravelight/audio/vo/peg/PEG_CMD_TRAIN_04.ogg
SLOW t=33.53 24.2 ms (split 15.0/2.9/0.6/5.7) gpu 2.9 render-cpu 7.0 compiles(mesh,surface,draw,spec) (0, 20, 0, 0) res +6 nodes +0 | pipelines compiled x1 |  | prof: warm.tick 0.72, loco 0.53, pose 0.35, loco.body 0.24, pose.rig 0.14, loco.steer 0.13 | scripts: vo_manager.gd 0.77, face_driver.gd 0.45, patron_body.gd 0.39, weapon_holder.gd 0.29, lamp_glow.gd 0.27 | new in cache: gravelight/audio/vo/peg/PEG_CMD_BUY_PERKS_01.ogg, gravelight/audio/vo/peg/PEG_CMD_BUY_PERKS_02.ogg, gravelight/audio/vo/peg/PEG_SQ3_CMD_BUY_PERKS_01.ogg
~~~

### With aircraft prepared

The 65-second run with script timings still has a stall at the first broken board.

~~~
HitchWarm at load: { "draws": 5, "pool_draws": 5, "aircraft": 3, "aircraft_ms": 28.4, "cards": 4, "cards_ms": 44.6, "cast_slices": 28, "cast_ms": 554.6, "far_ms": 41.4 }
SLOW t=14.62 140.3 ms (split 10.2/99.1/26.6/4.5) gpu 2.7 render-cpu 6.8 compiles(mesh,surface,draw,spec) (0, 0, 0, 0) res +0 nodes +6 |  |  | prof: loco 0.43, pose 0.29, loco.body 0.18, loco.steer 0.12, pose.rig 0.08, act.follow 0.07 | scripts: patron_body.gd 0.72, face_driver.gd 0.36, weapon_holder.gd 0.27, lamp_glow.gd 0.27, flicker_light.gd 0.19
frames 3900, mean 17.21 ms, p50 17.38, p95 22.88, p99 26.31, p99.9 33.80, worst 140.3 ms
frames over 16.7 ms: 2198, over 20: 802, over 33.3: 5, over 50: 1
~~~

### With aircraft and board fragments prepared

The 65-second run without per-script sampling records the event timers separately. Times in the event breakdown are CPU work inside the named function. The frame includes rendering and the rest of the game.

~~~
HitchWarm at load: { "draws": 5, "pool_draws": 5, "board_lengths": 1, "board_ms": 41.2, "aircraft": 3, "aircraft_ms": 27.0, "cards": 4, "cards_ms": 40.1, "cast_slices": 28, "cast_ms": 551.9, "far_ms": 44.7 }
SLOW t=18.73 19.1 ms (split 10.1/2.6/0.5/5.8) gpu 3.1 render-cpu 7.2 compiles(mesh,surface,draw,spec) (0, 0, 0, 0) res +6 nodes +6 |  |  | prof: warm.tick 1.10, loco 0.45, pose 0.23, loco.body 0.22, board.split 0.15, z.dead.anim 0.13 | new in cache: gravelight/audio/vo/dea/DEA_INN_RISE_01.ogg, gravelight/audio/vo/dea/DEA_SQ6_PLAQUE_01.ogg, gravelight/audio/vo/dea/DEA_SQ6_PLAQUE_CRUCIBLE_01.ogg
frames 3900, mean 15.48 ms, p50 14.83, p95 21.09, p99 26.48, p99.9 33.36, worst 40.0 ms
frames over 16.7 ms: 1199, over 20: 330, over 33.3: 4, over 50: 0
FPS from the frame times: mean 64.6, 1% low 37.8
  prof board.split            0.0007 ms/tick, 19 calls, 0.1577 ms each, worst 0.216 ms, over 2 ms 0
  prof sky.bombers            0.0001 ms/tick, 1 calls, 0.2770 ms each, worst 0.277 ms, over 2 ms 0
end: round 2, zombies up 2
~~~

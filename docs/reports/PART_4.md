# Crossroads | Part 4

## 4.1 Keep firing sounds, cycling and reloads with the correct weapon

In weapon_holder.gd, anonymous timers could reload a partially empty replacement gun. A buffered burst could follow a swap. Keep pending actions on the equipped instance, cancel on rebuild and reread the slot after selection. gunfeel.json gives the three pistols that shared a fallback distinct reports using the existing bank. Kept recoil, light, muzzle FX and brass responses. The final tuning check exposed a fixed line-number range that had drifted. Widened the check through the entire cycle pose. Moved muzzle variation, support-hand angles, reach and damping defaults into gunfeel.json under viewmodel_fit. The gallery now owns the exact height test for footsteps. The 37-script rerun passed 373/373 along with the live weapon and field rounds scenes.

Godot smoke_feel passed Heavy fire and actual input swaps, including swap-back, last shells, launcher, burst, reload controls and both sound layers. smoke_brass passed the surface cases. Audio ran on Dummy, so volume balance needs a listening pass.

## 4.2 Match hit flashes to the strongest confirmation in a burst

hud.gd used a different priority rule from combat_feedback.gd. A piercing shot with a second body kill could lose its headshot color. Keep matching priority through this burst only. weapon_holder.gd now carries the contact point from the winning pellet to kill splatter and pop effects. Existing GunFx surface sparks, stone puffs, wood chips, blood and directional flinches remain active.

The live smoke_hud_playtest MP40 trace hit arm, torso and head hitboxes, checked flinch clips, HUD states and audio allocation through the fatal shot. Gun feel, gore, VFX and feedback suites passed 37/37. [Staged kill frame](part4_marker.png) shows HUD readability with the boss bar and forced notifications. Compare [the previous HUD](part2_hud.png).

## 4.3 Smooth rail crossings and match footsteps to the actual deck

Two 8.5 cm rail heads jerked the sprint camera 6.4 cm in one tick. rail_cart.gd now spans the sleepers with a single shallow convex bed. The measured maximum fell to 2.8 cm at a sprint and 1.4 cm walking. Kept the solid buffers. player.gd carries fractional stride across gait changes, ignores floor-snap taps and consumes a pending step on an audible landing. surface_table.gd and crossroads_line.gd identify the finish under a player, remote body or zombie on the shared mine collider.

smoke_move_feel measured Heavy at six ticks to 95% speed and stop distances of 26 cm walking and 50 cm sprinting. Stairs and ramps passed in both presets. 56/56 GUT tests passed across footsteps, gallery surfaces, camera, VO rooms and movement. The existing footfall fixture reported 53 orphan nodes. The 24-attacker rail run, cart ride and [map sweep](track.json) passed.

## 4.4 Build the score with crowd size and preserve dialogue ducking

AudioDirector used only the round number. Stinger and VO tweens also wrote competing volume targets. Keep the music playing and add independently eased gains for the crowd, VO, stingers and the existing depth envelope. Positional enemy audio and the heartbeat use their existing buses.

smoke_score_pressure checked the actual player levels for round three. They rose from −31.3 dB to −25.3 dB and eased back to −35.3 dB for the break. All 19 checks passed, including overlapping stinger and VO, restored user volume and continuous playback. smoke_hud_playtest verified the heartbeat started on damage and stopped on healing. Audio bank, mix, pool and immersion GUT passed 24/24. Listening on speakers and headphones remains a playtest task.

## 4.5 Mark cleared rounds and punctuate grouped Scrip rewards

hud.gd turns the existing number and border gold on clear and returns to red on the next stinger. A new group of positive receipts gets one quiet register tick. Kept the existing signed popups and local and peer purchase/deny sounds in Interactable, the wall-buy ammo cue and the machine hums.

smoke_hud_playtest exercised an actual door purchase in the same tick as a gain, checked both receipts and debit, and cleared the wave by freeing the last enemy. Verified the gold and red states. Economy and feedback tests passed 15/15.

## 4.6 Prove the rail, shuttle and lift switches are safe to disable

The generator and the entrances now read the same rail setting. With the extension disabled a ray on the Rope Well seam at z=38 returned a horizontal side normal. Overlap the slabs by 3 cm on each side just like the drifts. Without rides, the signs now direct people to the winch hall and south drift.

smoke_rail_line with --no-rail tested the restored wall with bullets, capsule and actual walking, the five original exits and z=38. With --no-rides the player crossed the threshold, the closed lift rail held and all five crossings and both ramps remained intact. Both modes passed and are part of verify_crossroads.ps1 -Deep. The normal map tour retained all 14,688 connections.

## 4.7 Bound kill history and warm the first two waves of character variants

The visible hitch on a new zombie was often a first load of a cast GLB, slicing the head and clothing and reshaping the coat. hitch_warm.gd now prepares the reachable heads, clothing and build variations at Crossroads startup on Forward+. cast_zombie.gd shares those parts across combinations and assembles the mesh on demand. Kept Compatibility's existing memory profile. A separate FearDirector issue retained every kill above ground until entering the mine. Its KPM score saturates at eight kills. Retaining just the newest eight preserves the score including expiry. A 10,000-kill regression test covers this.

### Profiling the match

The 65-second hitch_probe replay ran three bots at 720p High, seed 385, with 3,900 ticks per run. [Before](hitch47.json) and [after](retest47.json) are two live matches. Bots took different actions. These measurements include startup work after the initial settle.

| Metric | Before | After |
|---|---:|---:|
| FPS | 61.3 | 66.8 |
| p95 wall time | 23.04 ms | 20.26 ms |
| Frames over 16.67 ms | 1,590 | 906 |
| First spawn frame | 69.7 ms | 21.5 ms |
| Average appearance setup | 17.22 ms | 3.59 ms |
| Worst frame | 201.45 ms | 200.41 ms |

The second trace caught a separate 41 ms cold load of char_soviet_tunic on round two. The final build includes the three Returned outfits in the warm pass too. The paired timings precede this last addition. The initial trace did not identify the worst frame.

### Separate flight and barricade investigation

[Frame samples and event timings](first_use.md) identified a 206.92 ms map ambience call and a separate 140 ms frame on a first barricade break. The first formation was building aircraft and duplicating haze materials for every plane. The first broken plank switched from imported wood to procedural fragments with their own material. HitchWarm now draws three aircraft and both halves of all four cuts in two finishes during loading. The new work took 27 and 41 ms respectively. No event spawns early or advances the random sequence.

With both changes the 65-second replay reached round two, with a 0.277 ms bomber spawn and 19 board tears taking at most 0.216 ms each. The worst frame was 40.0 ms, down from 200.41 ms. Mean throughput was 64.6 FPS with a 37.8 FPS 1% low. There were 1,199 frames over budget and four over 33.3 ms. This run improved the extremes while missing the steady-frame target. Some of the test suite ran concurrently. Recheck on the target machines with longer sessions.

The [fixed-night diagnostic](marks47.json) cycled 88 deaths, retired all 32 pooled actors and reused 40 ragdolls. The first and last full groups measured 120.9 and 78.9 FPS. After cleanup a still view measured 142.6 FPS before hiding the 24 active decal projectors and 142.7 and 143.4 during the two hidden intervals. The rate jumped to 263.8 when restored despite identical draws and triangles. GPU time stayed near 2 ms. Rendering CPU time changed from 4.03 to 1.31 ms. This did not establish decals as the cause. Keep them enabled.

The [two-worker test](limited47.json) ran the 24-enemy group at 127.3, 85.4, 73.8 and 76.7 FPS. Its p95 still exceeded budget, so leave that option for driver recovery. The final fitted horde, hitch and fear suites passed 32/32. To repeat the gameplay checks run tools_src/verify_crossroads.ps1 -Feel -Endurance -DiagnoseLate.

### Round and map verification

Both smoke_field_rounds waves cleared. The [route and floor report](part4_routes.json) counts paths with all doors open. It records possible collision issues separately. Compare the [Part 2 runway](part2_horde.jpg) and [occupied bridge](part3_hub_horde.jpg) with the [runway](part4_horde.jpg) and [bridge](part4_hub_horde.jpg) from this run.

[Frame log](part4_frames.json) from NVIDIA GeForce RTX 5090 at 1280×720 Ultra on vulkan. Rates are throughput at fixed simulation ticks with VSync off. The longest frame includes transient stalls.

| Station | Living | FPS | p95 ms | Max ms |
|---|---:|---:|---:|---:|
| Inn | 0 | 90.3 | 16.75 | 18.353 |
| Airfield | 0 | 267 | 4.8 | 5.968 |
| Mine | 0 | 117 | 9.78 | 10.359 |
| Runway horde | 24 | 125.6 | 9.45 | 29.989 |
| Shaft III | 0 | 265.7 | 4.41 | 5.563 |
| Shaft III horde | 24 | 116.6 | 10.03 | 11.582 |

### Playtest together

- Switch out of an empty shotgun, fire a burst and sprint up the inn stairs. Try a suppressed sidearm, last-round launcher and interrupted reload.
- Check a piercing kill through a second enemy. Listen for separate head and kill cues. Repeat with hit sounds and motion off.
- Check tread, wood, stone and water across Shaft III with a teammate. Compare low-health pulse, dialogue and the wave score.
- Have one player earn while buying a door. Confirm the gold clear stamp returns to red on the next round.
- Play at your normal resolution. Log the worst hitch and round near the inn, then repeat on the runway after a few dozen kills.

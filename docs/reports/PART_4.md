# Crossroads | Part 4

## 4.1 Keep firing sounds, cycling and reloads with the correct weapon

In weapon_holder.gd, anonymous timers could reload a partially empty replacement gun. A buffered burst could follow a swap. Keep pending actions on the equipped instance, cancel on rebuild and reread the slot after selection. gunfeel.json gives the three pistols that shared a fallback distinct reports using the existing bank. Kept recoil, light, muzzle FX and brass responses.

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

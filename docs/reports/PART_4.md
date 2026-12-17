# Crossroads | Part 4

## 4.1 Keep firing sounds, cycling and reloads with the correct weapon

In weapon_holder.gd, anonymous timers could reload a partially empty replacement gun. A buffered burst could follow a swap. Keep pending actions on the equipped instance, cancel on rebuild and reread the slot after selection. gunfeel.json gives the three pistols that shared a fallback distinct reports using the existing bank. Kept recoil, light, muzzle FX and brass responses.

Godot smoke_feel passed Heavy fire and actual input swaps, including swap-back, last shells, launcher, burst, reload controls and both sound layers. smoke_brass passed the surface cases. Audio ran on Dummy, so volume balance needs a listening pass.

## 4.2 Match hit flashes to the strongest confirmation in a burst

hud.gd used a different priority rule from combat_feedback.gd. A piercing shot with a second body kill could lose its headshot color. Keep matching priority through this burst only. weapon_holder.gd now carries the contact point from the winning pellet to kill splatter and pop effects. Existing GunFx surface sparks, stone puffs, wood chips, blood and directional flinches remain active.

The live smoke_hud_playtest MP40 trace hit arm, torso and head hitboxes, checked flinch clips, HUD states and audio allocation through the fatal shot. Gun feel, gore, VFX and feedback suites passed 37/37. [Staged kill frame](part4_marker.png) shows HUD readability with the boss bar and forced notifications. Compare [the previous HUD](part2_hud.png).

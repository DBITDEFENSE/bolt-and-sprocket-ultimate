# Crossroads | Part 4

## 4.1 Keep firing sounds, cycling and reloads with the correct weapon

In weapon_holder.gd, anonymous timers could reload a partially empty replacement gun. A buffered burst could follow a swap. Keep pending actions on the equipped instance, cancel on rebuild and reread the slot after selection. gunfeel.json gives the three pistols that shared a fallback distinct reports using the existing bank. Kept recoil, light, muzzle FX and brass responses.

Godot smoke_feel passed Heavy fire and actual input swaps, including swap-back, last shells, launcher, burst, reload controls and both sound layers. smoke_brass passed the surface cases. Audio ran on Dummy, so volume balance needs a listening pass.

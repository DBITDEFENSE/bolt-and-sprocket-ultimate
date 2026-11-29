# Morning report: 2026-11-29, late (flamethrower, co-op perk tiers)

- **Flamethrower**: reaches 13 m (upgraded 18), stops at walls, and keeps killing in late rounds (its damage follows
  the round's zombie health). Zombies it hits now visibly burn (flames, embers, smoke) for 4 s and the fire jumps to
  zombies pressed against them. Your co-op partners see the flames too.
- **Co-op perks**: when a friend bought a tier, it did apply, but their perk icons showed YOUR perks, so nothing
  seemed to change. Their icons now show their own perks. A friend's own perk mastery now unlocks tiers for them
  (before, only the host's counted).

# Morning report: 2026-11-29, night (jetpack zombies, the airfield, the Ho 229, flying demons, MERGED)

**Merged to master and pushed.**

- **Jetpack zombies** (from round 8 on Map 0, a few at a time): outdoors they flare their thrusters (an orange ring
  shows where they will land), hop at you and slam down. Never indoors or under a roof. Shoot them in the air.
- **The airfield**: through a new gate in the west fence (1500), past the woods: a runway, a control hut and two
  hangars. The second hangar needs the field generator cranked first.
- **The Ho 229**: a wrecked flying wing in hangar one. Find its five parts (both engines, canopy, nose and main gear;
  one is back on the grounds by the hay wagon), fit them, then hold F to fly.
- **Flying**: Shift/C throttle, W/S A/D or the mouse to steer, left mouse cannon, right mouse bombs, V for the cockpit,
  hold Space to bail out. Fuel runs out in about 3 minutes; land on the runway (slow and level) to refuel.
  Flying demons come for you in waves; turn inside them and shoot them head-on.

# Morning report: 2026-11-29, evening (climbing, tower zip lines, ray gun, Rocket Man, MERGED)

**Merged to master and pushed.**

- **Climb walls and fences with the movement perks**: Marathon Malt climbs up to 3 m, Skyhook Sekt up to 3.5 m; a
  fence or thin wall is climbed over and you drop down the far side. Never into a locked area or over the map's edge.
- **Tower zip lines**: up and down work on all three; the bottom post is now easy to use from any side, says why
  when it is locked, and the prompts say which way you go. Zombies climb both ladders to the top (checked).
- **Ray gun**: it pointed 32 degrees off to the left at the hip; now it points at the crosshair.
- **Rocket Man**: press **X** (pad: **D-pad left**) to rocket jump, on the ground or once in mid-air, with a blast
  at your feet. A how-to pops up when you buy it; rebind it in Settings > Controls.

# Morning report: 2026-11-29, later (smoother Use, NPCs walk about, parkour checked, MERGED)

**Merged to master and pushed**, with the parkour work below.

- **Holding F is easier**: you no longer have to stand on one spot and look exactly at the thing. Use reaches a bit
  further (2.8 m, was 2.3), picks whatever is nearest your crosshair in a cone (wider when you are right next to it),
  and once you start holding it stays locked on even if your aim drifts. The Mystery Crate works while looking
  straight ahead. Still never through a wall.
- **NPCs walk about**: the standing people you can talk to stroll a few steps round their spot, pause, look round,
  and go back. They stop and turn to you when you come within 3 m, and hide when zombies come.
- **Parkour checked**: an independent review found five bugs, all fixed: buying a wall gun through a thin wall,
  co-op guests not getting trick-shot Scrip, being thrown off zip-line towers after a wall jump, a ladder grabbed
  mid-air sending you back, and a wall run that could get stuck.

# Morning report: 2026-11-29 (parkour, zip lines up, trick shots, quieter bots)

**On branch `claude/parkour`, not merged yet: play it first** (see NEEDS_DEVIN). Headless only, nothing on your screen.

- **Wall run**: sprint-jump alongside a tall wall: you run on it for about a second, gun up, view tilted. Let go of
  forward to drop off.
- **Wall jump**: jump next to a wall in the air, or off a wall run: you kick away and keep your speed. Two per jump,
  and never twice off the same wall, so you can't climb one wall.
- **Mantle**: you climb ledges up to 2 m now (was 1.3). Sprint into a waist-high rail or crate and you vault it
  without pressing jump, at full speed. Crouch in the air at speed and you slide out of the landing.
- **Trick shots**: mid-air shots are accurate when aimed (hip fire in the air spreads less too). Bonus Scrip for kills
  on a wall run (+30), on a zip line (+30), mid-vault (+20), in the air after a wall jump / wall run / slide-jump /
  zip drop (+25), sliding (+10); x1.5 on a headshot. Shows as "+75  TRICK SHOT x3".
- **Zip lines go up**: hold Use at the bottom post and the winch hauls you to the tower deck. Jump while riding to let
  go mid-line. A ride up is only offered once the tower's area is open.
- **No cheese**: a parkour landing on a roof, outside the map or in a locked area puts you back where you last stood.
- **Bots talk less**: "window's open" at most twice a round from round 4 (45 s apart, only near you); fewer reload /
  board / cover / chatter lines from round 4; the more bots, the longer the gap between lines. Downs, revives and
  boss calls are unchanged.
- Bots move exactly as before (parkour is for players only).

Checks: script check clean; unit tests 2,728: 2,727 passing, 1 risky (the known one), 0 failing (one old flaky test fixed on the way);
smokes pass: ladders (every zip line ridden down and back up), movement feel x2, squads, interact, after-launch.

---

# Morning report: 2026-11-25/26 (tank view, explosions, rocket site, U-boats, frame rate, scarier zombies)

**Seven jobs merged and pushed to master.** Nothing was shown on your screen: pictures came from software renders under
WSL, everything else ran headless. Last full unit run on master: 2,703 tests, 2,702 passing, 1 risky (the known one);
smoke tests pass on every map with the new physics engine.

## 1. Tank: World of Tanks view (T-278)
- Climb into the Sherman: the camera sits behind and above it and orbits with the mouse; the turret follows where you
  look at its own speed (it lags, like WoT), a marker shows where the gun really points, a ring shows the reload.
- Wheel: zoom 5-16 m; wheel all the way in or Shift: the gunner's sight (x4). Tab cycles three distances.

## 2. Explosions (T-280)
- Every blast in the game: a flash, a fireball rolling into dark smoke, a drifting column, dirt or snow thrown up,
  debris, sparks, a dust ring, a scorch, screen shake, and a crack + boom + distant rumble. Small pops stay small.
- About 0.1 ms a blast; built once at load.

## 3. Rocket site, second pass (T-279)
- Camo nets, sandbag walls, detailed fuel and launch trailers, wire with warning plates, a phone line, a slit trench,
  a guard post, cables, clutter, tyre tracks. Paths and the launch are unchanged.

## 4. U-boats no longer see-through (T-282)
- The hulls were drawn inside out. Both U-boats, their towers, the patrol boat and the cutter are solid now.

## 5. Lag with many zombies (T-281, T-283)
- Cause: each zombie's own engine work (animation, skeleton, 18 hit areas, movement, physics), growing with the count;
  the crowd at the inn windows made physics grow faster than that.
- Fixed: the Jolt physics engine (about 20 % faster frames, worst frames halved), skeletons update only when the
  animation moves, far zombies animate at a lower rate (full within 12 m), a grenade into a pack no longer spikes
  (the kill frame 32-42 ms -> about 20 ms).
- Kaltenbrunn hits the target; Map 0 with 48 zombies is close. **Real 60 FPS on your PC is not measured** (see list).

## 6. Scarier zombies (T-284)
- Glowing violet eyes (some amber), rot and wet skin, a head snap and scream when one first spots you, twitches,
  breathing up close, a death gurgle, and horde moments (fog thickens, lamps flicker, a swell of voices).
- No change to speed, damage or AI. Off switch: `CZ_T284_OFF=1`.

## 7. Also done (2026-11-26)
- **Trailers (T-285):** `build/trailers/teaser_1080p.mp4` (67 s, slow dread, mostly Higgsfield footage made in the game's
  places) and `gameplay_1080p.mp4` (86 s, all real gameplay). 443 credits spent, 521 left. Not watched with sound yet.
- **Launcher 1.2.0 (T-289):** the "game doesn't start" was most likely its window opening behind other programs; the
  launcher now waits for it, logs every start, explains an early exit (safe mode / repair), never starts it twice, and
  plays the trailers in its news. **Install it by hand:** `build\launcher\ClaudeZombiesLauncher-Setup-1.2.0.exe`.
- **Grenade throw (T-288):** pin, draw back, cook pose with a tremor, release, follow-through; same timing as before.
- **U-boat plating (T-287):** riveted, seamed, rust-streaked steel instead of stripes.
- **Bots on Totenhafen (T-286):** bot squads could not buy the signal tower door since Nov 15 (players were fine); fixed.
- **Jolt physics back (T-291):** it had been rolled back because players could not climb stairs under it; fixed for
  both engines (stairs are smoother than before on either), Jolt back on.

Nothing is running. Details: `docs/DECISIONS.md` T-278 to T-291. Your list: `morning/NEEDS_DEVIN.md`.

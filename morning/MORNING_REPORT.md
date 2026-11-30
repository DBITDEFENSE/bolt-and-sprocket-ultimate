# Morning report: UPDATE 22 "THE SQUAD" (player cards, progression for squads, outfits, the After-Action Report)

**State: merged to master and pushed (T-297..T-306).** §10 online records (optional, flag off by default) was
left for later at your word ("if its just testing finish up and merge"). Details: DECISIONS T-297..T-306,
`docs/u22/`, the design `docs/gravelight/MULTIPLAYER_PROGRESSION.md`.

**Try first**
- **Customize** (main menu, after Loadout): Player Card (background, emblem, title, squad tag, 3 showcase slots,
  Save as PNG to `user://cards/`), Outfits (7 per survivor), Camos, Charms, Kill Stamps, Gestures, Chalk Marks,
  Quick Chat. Locked items say how to unlock them.
- **A co-op lobby with a bot**: the squad stands in 3D with cards above them; host settings (tags, map vote,
  Classic Rules, Egg Mode), Kick, Copy invite.
- **Play a match**: squad intro, medals in the feed, hold Ctrl for the new Scoreboard (cards, kills, heads, downs,
  revives, medals, ping), Y = gesture wheel, U = quick chat, J = chalk mark.
- **End a match**: the After-Action Report: everyone's XP bar fills at once, squad awards, Squad Orders and the
  Deployment, then the Play Again vote (same squad, same code).
- **Stats page**: Veteran Level, tokens, the Deployment "The Road North" (claim tiers), medals, map mastery.
- **Challenges**: Daily / Weekly / Squad / Career / Sealed tabs.

**What your squad now sees**: your card, rank, outfit, camo, charm and kill tally (sent once in the lobby,
checked by the host, kept through a rejoin). Rank and cosmetics are trusted from each player's own profile (fine
among friends; nothing with a gameplay effect is trusted).

**Your save**: profile v4 (your v3 profile was the test fixture; nothing lost), 3 rolling backups, Settings >
Profile > Export / Import to move it between PCs.

**Stubbed / not done**
- §10 online records (optional) not built.
- Outfits are colourways of the existing kits; new outfit geometry (hero kits) needs a Blender build and your look.
- Nothing in UPDATE 22 was seen in a rendered window: cards, outfits, wheels, the Scoreboard and the report were all
  checked headless (sizes, data, smokes). Please look once.
- Quick-chat voices are TTS placeholders (recording script in NEEDS_DEVIN).
- No default pad buttons for gestures / quick chat / chalk (every pad button was taken); rebind in Settings > Controls.

**Checks**: smokes webrtc (identity, cards, medals, Squad Orders, outfit and camo on a teammate, gestures / chalk /
quick chat, kick, Play Again, the report on both peers), lobby, coop, customize, card, campaign and menus all PASS;
the full GUT result after the last merge is in the DECISIONS closing note.

**Also tonight**: T-296 online lobbies were down because Supabase paused the free project; restored, and a GitHub
Action now pings it every 2 days. T-297 usernames on the HUD, Jakub and Trudi no longer "Dutch".

**Next**: UPDATE 24 "The War Room" (queued: `docs/work_orders/UPDATE_24.md`).

---

# Morning report: UPDATE 23 "WINGS" (the Ho 229, the world from the air, the hangars, the nights)

**State: merged to master and pushed, except section 8 (see "Not done").** Details: DECISIONS T-330..T-338,
`docs/u23/`.

**What was wrong, in one line each**
- "The map despawns": two things. The map's bounds guard thought a flying pilot had fallen off the map and
  **flashed the screen black every check, the whole flight**. And from above 125 m the fog hid everything: the map
  was a grey disc. Both fixed; the country now runs out 3.4 km with clouds at 380-500 m.
- "Flight feels off": it was a rate model (fixed turn rates, self-levelling, no stall). Now a real one: angle of
  attack, speed lost in hard turns, engines that take 6 s to spool, gear, flaps, airbrake, a stall you can feel.
- "Hangar graphics": hangar one was black inside by day and by night. Now lit (hanging lamps, two work lights),
  dressed (benches, engine stands, a chalkboard that ticks off the parts), and the runway has lights.
- "Too dark at night": every map's night lifted (outdoors 45-75 on the luma scale, was 26-55), with a moon that has
  a direction, not flat grey. New setting: Video > **Night visibility** (Off / Low / High, default Low).

**How to fly it now**
- **Mouse-aim (default):** move the mouse to where you want to go. A white circle is your aim; the green cross is
  where the guns point. The jet turns itself onto the circle and will not stall or hit the ground (gear up).
- W / S add pull / push, A / D roll, Q / E the drag rudders, **Shift / C throttle** (or the wheel), hold **Alt** to
  look round.
- **G** gear, **Z** flaps (up, take-off, landing), hold **B** airbrake (wheel brakes on the ground), **I** engines.
- Take-off: the engines start by themselves; hold Shift; the crew lets go when they are up; pull the mouse up.
- **Landing: come in from the EAST, heading west**, down the lane of lights. G, Z twice, about 250 km/h on the HUD,
  throttle back near the ground. Throttle forward on the runway = go round again.
- Settings > Controls > "Flying (the Ho 229)": Direct mode (mouse is the stick), stability assist, auto gear.
- The HUD's km/h is doubled for feel (top speed reads about 860).

**Look at** (`morning/screenshots/u23/`, before / after)
- `flight/grounds150_chase_h12.png` and `_h00`: the map from 150 m, day and night.
- `hangars/h1_door_night.png`, `h1_inside_night.png`; `nights/02_m00_yard_inn.png`, `15_m02_quay.png`.
- `ho229/map_apron_front_quarter_day.jpg`, `studio_cockpit_flying_day.jpg`.
- `feel/chase_fireturn_day.jpg`, `feel/chase_dmg_engine_fire_night.jpg`, `feel/gunsight_strafe_day.jpg`.
- Flight logs: `before/flight_log_before.csv`, `after/flight_log_after_mouse_aim.csv`.

**If it feels off, the numbers** (`data/gravelight/jet.json`; the table at the end of `docs/u23/flight_model.md`)
- Too floaty: `handling.pitch_damp` up, `handling.roll_peak_deg` down.
- Too heavy: `handling.pitch_stiff` and `roll_peak_deg` up.
- Too fast / too slow: `engine.thrust_lapse` (up = slower top speed). The HUD number only: `hud.speed_scale`.
- Turns bleed too much speed: `aero.k_induced` down.
- Nights still too dark: Night visibility High, then `data/gravelight/day_cycle.json` > `maps.<map>.night` >
  `exposure_scale` (+0.1 is about +5).

**Not done**
- **Section 8** (demons retuned as proper dogfighters, co-op partners seeing the demons, the landing guide, the
  engine-start sequence): its worker was stopped by the model's safety filter and I did not redo it. The demons
  still fly and fight (a quick retune), but only the pilot sees them, as before. See NEEDS_DEVIN.
**Also in (section 3, the feel):** the chase camera looks where you aim and the jet swings in the frame; hold
**Caps Lock** for a zoomed gunsight view; V is still the cockpit. The cannon fires real rounds now (tracers, a little
drop, lead your target: the HUD shows where to shoot at a demon). Damage is by part: an engine smokes, burns, then
quits (press **I** to shut the engines down and put a fire out), a shot-up wing pulls to one side, a holed tank leaks.
New sounds for the engines, wind, gear, flaps, airbrake and cannon. New HUD with a small plan of the jet showing what
is hit. Weak spots I saw in the captures: the cockpit view's frame and dark panel, engine smoke that is faint by day.

**Tests:** see the end of DECISIONS T-331 / T-332 and PROGRESS. Every capture is GPU-rendered (none software).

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

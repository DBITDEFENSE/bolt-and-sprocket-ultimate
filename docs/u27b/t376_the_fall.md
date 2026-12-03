# T-376: the fall (UPDATE 27b): eject, the canopy, the demons on the way down

Branch `u27b-4-fall`, base `u27b-lead` d5d97d38. Commits start "T-376:"; see the log.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-376 (UPDATE 27b, the fall):** holding the bail key now starts a fight on the way down. The jet's HUD says
HOLD [key] EJECT once the airframe is finished (under 30 points, an engine out or burning), plus an EJECT NOW row in
the key strip if `JetKeyHints` is in the build; under 60 m the canopy opens late and the landing hurts. The empty jet
noses over burning and goes in below the pilot in about 7 s. The canopy opens with a jolt after 1.6 s of free fall;
the fall's length comes from the height (45 s at 250 m up to 90 s at 1200 m, by the canopy's sink). Then about 6 s of
quiet (wind, the lines creaking, one wingbeat), then they come: the jet's hunters plus new ones (3 / 4 / 5 at most)
circle out of sight 55 to 80 m out, now and then one passes close and is heard, and one (Easy) or two (Assisted,
Direct) at a time commit. A commit is a TELL from where the demon really is (it holds, flares, glows, screeches:
`jet_fall_screech`, 1.3 / 1.0 / 0.8 s), then a DIVE at the pilot from any side, below and behind included. The pilot
fights with the gun in hand (the seat pack's flare pistol, 4 rounds, if there is none or it runs dry); enough damage in
one dive breaks it off. A dive that gets through is claws (health, the view thrown), a canopy tear (a gore opens, the
canopy sinks faster and swings more) or a latch (it holds on at the face, the screen goes red, HAMMER [melee] 4 / 6 / 8
times before 3 / 2.6 / 2.2 s or it bites); the latch is announced by silence (the wind drops out for 1.6 s). In the
last 40 m they break off. A torn canopy lands hard. Health 0 in the air is held at 1 and the pilot is downed at the
landing spot, through the normal `take_hit` (revivable as anywhere). Regen is held under the canopy. The threat drives
a heartbeat loop and the HorrorLayer's breathing (`fall_threat`); there is no BEHIND YOU text, only an optional faint
edge darkening on the side a dive comes from (`fall_cues`, default on for Easy only). The fall's director
(`FallDemons`) steps the canopy, the demons and the flares together on a 60 Hz grid, so a fall plays the same at 30,
60 and 144 Hz. Everything is in `data/gravelight/jet_bailout.json`. Co-op: the falling pilot's machine simulates the
fall (as T-368 does for the jet's demons) and every other machine draws the demons through `DemonMirror`; a partner's
hand gun can hit them (`Nachtmahr._on_hand_shot`). That differs from the brief's "the host decides" on purpose (the
lead kept it): the demons already live on the hunted pilot's machine and a latch must answer the pilot's own keys
without a round trip. The host's `JetHub` counts a parachutist as in the air (`in_air`: flying, or inside the 90 s
parachute window after a flight that ended in the air) for the demon channels and for hits, and lets anyone shoot a
falling pilot's demons (`falling_pilots_demon`). At night the shot's flash is the scare: each round lights what is
inside about 20 m for two 60 Hz steps (one pooled OmniLight, no shadow, `flash` in the table) and the demon's glow
drops out for that instant, so the body shows; a flare lights the whole scene round the canopy for its burn (120 m).
Under a canopy the minimap and its location plate are off and the Inn's opening chatter waits for the landing. The
Nachtmahr's own screech (it played the event name "screamer", which is no sound) now plays `jet_fall_screech`.

## Numbers

`gravelight/tools_src/fall_probe.tscn` (headless, `--fixed-fps 60`): falls from 400 m on a flat floor, 10 seeds per
level and pilot. "defender" = `FallDefender` (reacts to each tell 0.35 s after it starts, aims at the demon with 2
degrees of wander re-rolled every 0.5 s, fires within 3 degrees, the start loadout's pistol; on a latch hammers the
melee key five times a second after the same 0.35 s). "none" = a pilot who does nothing. Health and canopy are at the
landing; a down counts a pilot at 0 health in the air or at the landing. The Easy rows are from the run after the Easy retune
(below); Assisted and Direct were not touched by it. Logs: `.smoke_logs/t376/probe_400*.log` (worktree, ignored).

| level | pilot | dives | beaten off | health at landing (mean / min) | canopy at landing | downs | fall length |
|---|---|---|---|---|---|---|---|
| Easy | defender | 5.8 | 5.6 (97 %) | 99 % / 90 % | 98 % | 0 of 10 | 52.9 s |
| Easy | none | 5.6 | 0 | 46 % / 7 % | 63 % | 0 of 10 | 47.8 s |
| Assisted | defender | 7.8 | 7.1 (91 %) | 96 % / 82 % | 98 % | 0 of 10 | 52.6 s |
| Assisted | none | 7.3 | 0 | 4 % / 1 % | 55 % | 8 of 10 | 46.5 s |
| Direct | defender | 10.2 | 8.4 (82 %) | 75 % / 28 % | 88 % | 0 of 10 | 51.3 s |
| Direct | none | 9.4 | 0 | 1 % / 1 % | 40 % | 10 of 10 | 44.6 s |

Against the brief's targets: the defender lands with most of its health on every level (Direct costs a quarter on
average, one fall in ten came down at 28 %); the pilot who does nothing lands badly hurt or downed on Assisted (8 of 10
downed) and Direct (10 of 10), and hurt on Easy (46 % on average, none downed). Easy was retuned once for that
(claws 0.12 -> 0.10 of max health, bites 0.30 -> 0.25, latch weight 0.05 -> 0.03): before it, one Easy pilot in ten
who did nothing was downed. An undefended fall is shorter because torn canopies sink faster.

`smoke_bailout` (Map 0, the real jet boarded, bail at 400 m with a wave hunting it; the last run, after the Easy
retune): defended on Easy: 6 dives, 5 beaten off, 1 claw, 90 % health, canopy whole, 51.7 s; undefended on Assisted:
8 dives, 0 beaten off, 7 claws, 1 latch, 1 % health, downed at the landing spot, 52.3 s. The empty jet went in 6.8 /
7.1 s after the bail. (The real map's fall is not seeded, so the numbers move from run to run; the probe's are.)

Tests (second round, after merging `u27b-lead`): `test_u27b_fall` 20/20, `test_u27_demons` 16/16, `test_t295_flight`
20/20, `smoke_bailout` PASS, `smoke_bailout_online` PASS (the host sees the client's two fall demons 2 and 4 m from
where the client has them, six pistol rounds from the host hurt one, credited to the host's player, and the mirrors go
when the fall ends), `smoke_jet_demons_online` PASS, `check_scripts` 1282 scripts, 0 failed. First round also:
`test_u11_egg_guard` 1/1, `smoke_jet_flight` PASS (377 s), the licence gate current.

## Not done

- **The canopy is not mirrored to partners** (not wanted now; for the owner). Partners see the demons round the
  falling pilot (DemonMirror) and the pilot's body, not the canopy cloth.
- No menu row for `fall_cues` (T-374 owns `menu_settings.gd`; the lead adds it after that merge); the setting works
  from the settings file and the table default.
- The cloud deck seen from inside at about 570 m on Map 0 looks like a hard white seam (for the owner; not wanted now).
- `JetHub.in_air` is also true for up to 90 s after a flight that *landed* (`_end_here` opens the parachute window on
  every end, and only `play_space_has` closes it on a floor), so for that time the host would accept a landed client's
  demon snapshots (it has none) and its jet-target hits from the ground. Harmless as far as I can see; tightening it
  means changing `_end_here`, which other code relies on.
- The canopy is flat-shaded grey cloth, no texture; the rags of a torn gore read as dark slabs (for the owner; not
  wanted now).
- The scripted defender only proves the fight can be won with the hand pistol; nobody has played it with a mouse.

## Only the owner can

- Play a fall with sound and say whether it frightens (the quiet, the silence before a latch, the heartbeat), and
  whether HAMMER [melee] 6 times in 2.6 s on Assisted is fair with a real hand.
- Say whether a fall of about a minute from a usual height is too long or too short (`length.len_min_s` / `len_max_s`).

## For the lead

1. Done in the second round with the lead's leave: `JetHub.in_air` / `falling_pilots_demon` (above);
   `smoke_bailout_online` proves a client pilot's fall reaches the host and the host's pistol reaches it back.
2. `test_u27_demons`' "a hit keeps its line" draws the global RNG through the audio director's no-repeat pick; with the
   screech now a real two-file sound the two runs drew differently. The test now clears `AudioDirector._last_pick`
   with its `seed(21)` (one line).
3. `audio.json`: my 7 sound entries (`jet_fall_*`, 12 files) are appended at the end of `"sounds"`; other workers who add sounds will
   conflict there (keep both).
4. After the merge run the editor's `--import` (the new `gravelight/audio/jet/jet_fall_*.ogg` files need their
   ignored `.import` sidecars).
5. A `fall_cues` row in the settings menu (bool; absent = the table's default by level), after T-374.

## Captures

`gravelight/tools_src/fall_shots.tscn` under WSL + Xvfb (the render lock taken, 30 GB free; two runs, the second
after the glow fix), copied to the main checkout's `morning/screenshots/u27b/after/fall/` (10 frames, 1280x720,
Assisted, the bail at 600 m, god mode on for the shots):

- `hang_night` / `hang_day`: the quiet. At night almost nothing: black, the suspension lines faint at the top right,
  the pistol in hand. By day the pilot hangs at the world's cloud deck (about 570 m on Map 0): a white sheet above
  and a streaked white wall below, no ground. That is the deck the brief asked for, but its hard horizontal edge seen
  from inside looks like a rendering seam; a bail under 500 m is under it.
- `tell_night` / `tell_day`: the tell 25 m out: a warm glow from its real direction in the dark (the body itself not
  readable at night); by day the glow over a small dark shape. First run: the glow hid the body completely, which is
  why it now fades close (`demons.glow_near_m` / `glow_far_m` / `glow_close`).
- `flash_night` / `flash_day`: the frame the pistol fires at a dive. By day (inside 14 m) it reads well: the demon,
  wings spread, lit red-orange, dead ahead. Night, first round: only a red glow, the shot lit nothing. Night, second
  round (the muzzle light and the glow dropping out in the flash, a dive inside 8 m): the demon lit warm out of the
  black, both wings spread with their membranes lit, the body, the legs hanging, the horned head; the hand and the
  pistol lit by the same flash. The face is small at that range (horns and head shape, no features); a blue smoke
  puff of the shot sits above it.
- `torn_night` / `torn_day`: looking up at the canopy with two gores gone: the gores, the gaps, the lines all read by
  day (flat grey cloth, the rags as dark slabs); at night a dark shape against a dark sky.
- `latch_night` / `latch_day`: one on the face: the red vignette, HAMMER [V] and the six press pips, the body and
  wings spread across the view. First run: its glow, 0.4 m from the eye, washed the whole screen yellow; now the glow
  is out while latched.
- Second round, the five night frames again (`fall_shots --night`, two renders, the lock taken each time): the
  minimap and its "CROSSROADS INN, Ground floor" plate are gone and no chatter subtitle shows; the weapon bar, ammo
  and Scrip stay. The five day frames are still the first round's (minimap and chatter on in them).

## Wiki

**Bailing out.** When your jet is finished the HUD says HOLD [Space] EJECT. Hold it. You are thrown clear, the
canopy opens with a jolt, and for a few seconds there is only the wind. Then something beats its wings out in the
dark. They circle where you cannot see them. When one commits you hear it scream and see it glow, from where it
really is: turn to it and shoot. Hit it hard enough and it breaks off; let it through and it claws you, tears your
canopy (you fall faster and land hard) or grabs your face: hammer the melee key to knife it off before it bites. In
the last forty metres they leave you. No gun? The seat pack has a flare pistol with four flares. Out of health in the
air and you land downed, where your friends can reach you. Bail too low and the canopy opens late.

## Morning report lines

- Bail out of the Ho 229 now: hold Space, the canopy opens, a minute's fall, and the Nachtmahr come for you on the way
  down. Shoot them off, knife off the one on your face, land hurt or downed.
- The fall is fair by the numbers: a scripted defender lands with 75 to 99 % health; a pilot who does nothing lands at
  46 % on Easy and is downed 8 of 10 times on Assisted, every time on Direct.
- In co-op the falling pilot's demons show on every screen and a friend on the ground can shoot them off; at night a
  muzzle flash shows the thing for an instant.

Settings to tweak first (all `data/gravelight/jet_bailout.json`):
1. `demons.dive_gap_s` (seconds between dives, per level): the pace of the fight.
2. `demons.outcome_w` (claws / canopy / latch per level): how often a dive becomes the latch.
3. `demons.latch_presses` and `demons.latch_s`: how hard the latch is to knife off.
4. `stages.quiet_s`: the quiet before they come (6 s).
5. `length.len_min_s` / `len_max_s`: how long a fall lasts (45 to 90 s).

## Per-frame cost

Headless, `fall_probe`, `Time.get_ticks_usec` round `FallDemons.advance` (the canopy's step, the director, every
demon's 60 Hz brain, the flares) on every physics frame of 60 falls: 73 to 183 us a frame on average (more on Direct:
more demons alive). The worst single frames were 2 to 16 ms (most likely a new demon being instanced) and 58 to 83 ms
once per process, on its first fall (first loads). No per-frame allocation in the step; no tree search (the HorrorLayer
is found once through its group); the ground under the canopy is one long ray every 0.5 s and an exact ray only in the
last 30 m; the cloud density is read four times a second; the flare's light casts no shadow.

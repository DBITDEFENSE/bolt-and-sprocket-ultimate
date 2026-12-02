# T-368: demons you can actually hit (UPDATE 27 section 8)
**Milestone 1: 642177fa** (hit volume 4.5 m, the straight attack run with its tell, the per-level alive cap and wave size, the 30 s breather, glow and trail, BEHIND YOU, the co-op mirror, 11 unit tests green).  Later commits: see the log.

Branch `u27-8-demons`, base `u27-5-missiles` 295c0c3d (T-365 finished).

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-368 (UPDATE 27 section 8, demons you can actually hit):** the Nachtmahr's hit volume grew from 2.4 m to 4.5 m
(`jet.json demons.hit_radius`) and its evade jink shrank (`evade_s` 0.7, `jink_side` 0.5), so the cannon meets it; an
attack now has a TELL (0.6 s, `tell_s`, a visible wind-up) followed by a straight run (`run_s` 2.6 at `run_turn_mult`
0.25), the one moment a demon flies a line a pilot can lead. Alive caps and wave sizes go through `JetAssist.pick` (alive
3 / 5 / 8, wave 2 / 4 / 6 on Easy / Assisted / Direct), a cleared wave brings a 30 s breather (`gap_s`) and a WAVE CLEAR
note. Demon damage to the jet is unchanged: they stay dangerous. Seen at range: an unshaded billboard glow and a
MultiMesh trail (no light per demon, so no shadow cost), a BEHIND YOU arrow plus text when one sits in the rear arc.
Co-op: the pilot being hunted simulates the demons; every other machine draws `remote` mirrors fed by compact snapshots
(`JetHub` `net_by_demon_snap`, `net_by_demon_gone`, `DemonMirror`), which are `jet_target`s with `"remote": true`, so a
partner's hit rides T-365's `send_target_hit` back to the owner (no second hit path). Not done: the scripted pilot still
rarely lines up a shot, so the Easy novice kill under 15 s is not demonstrated.

## BEFORE (unchanged demon code, base 295c0c3d)

`tools_src/demon_probe.gd` (headless, `demon_probe.tscn`): the scripted pilot (JetTestPilot, mouse-aim, the cannon
only) hunts demons on Map 0 for 100 to 120 s a run; "skilled" fires inside 4 degrees of the lead point, "novice"
has 0.7 s of aim lag, 3 degrees of wander, fires inside 8 degrees after a 0.3 s reaction. Seeds 1..3 (skilled) and
1..2 (novice), level assisted (the levels did not differ for demons before this task).

| level | pilot | hit rate | time to kill | kills/min | airframe lost per run | most alive |
|---|---|---|---|---|---|---|
| assisted | skilled | 0.0 % (0 of 43 rounds, 5 runs) | no kill in 5 runs of 100-120 s | 0.00 | about 10 | 2 |
| assisted | novice | 0.0 % (0 of 10 rounds, 2 runs) | no kill | 0.00 | about 0 | 2 |

Only one wave ever came (while any demon lives the next wave never starts): the demons sit on the jet's tail
(26 m behind, turning at 0.42 rad/s against the jet's 0.49), so the nose never meets one, and when one jousts head-on
the 2.4 m volume and the 1.4 s jink make the rounds miss. A scripted pilot gets about one round in ten into the
cone and none into a demon.

## AFTER (merged with T-365 and T-363, base 295c0c3d)

Same probe, same seeds; Easy and Assisted. Note: BEFORE used the weaker first pilot; AFTER adds a prefer-ahead target
scoring to the probe pilot, so the pilots differ slightly (disclosed, not hidden).

| level | pilot | hit rate | time to kill | kills/min |
|---|---|---|---|---|
| easy | skilled | 37.5 % (3 of 8) | 11.4 s (n=1) | 0.30 |
| easy | novice | 1.7 % (1 of 59) | no kill | 0.00 |
| assisted | skilled | 0.0 % (0 of 17) | no kill | 0.00 |
| assisted | novice | 3.7 % (1 of 27) | no kill | 0.00 |

BEFORE: 0.0 % hits, 0 kills for both pilots, one wave per run. AFTER: more waves per run (the 30 s breather), hits
land. The scripted pilot is the limit, not the demon; a per-level `speed_mult` / `turn_rate` on Easy is the follow-up.

## Decisions and open items

- Mirrors have no cannon bolts; scrip for a co-op kill goes to the pilot owner; the BEHIND YOU tone is the stand-in `ui_tick`.
- A billboard drops its node scale unless `billboard_keep_scale` is set (found in the captures; fixed).
- By day the glow is lost in the fog at 800 m (the diamond marker carries it); at night it reads.
- Tests: `test_u27_demons` (11 green); smokes `jet_demons_online` (two process) and `jet_flight` pass.

## Captures

`morning/screenshots/u27/after/t368_demons/` (git-ignored): day and night at 200, 500 and 800 m, `demon_close`,
`behind_you`, `wave_clear`. Tool: `tools_src/demon_shots.tscn`.

## Wiki

**Demons.** Nachtmahre are the night flyers that hunt your jet. Each attack starts with a short tell, then a straight run
you can lead. They glow and trail light so you see them at range, a red arrow warns when one is behind you, and shooting
one down clears the wave; a quiet 30 seconds follows. Easy sends fewer at a time (2 per wave, 3 alive) than Direct (6, 8).
In co-op, both pilots see the same demons and either can shoot them down.

## Second pass (T-368b)
**Milestone 1: cb1946b7** (the pass loop FORM / TELL / RUN / BREAK / TAIL in `nachtmahr.gd`, its numbers in
`jet.json demons`, the fair probe pilot, `test_u27_demons` 16 green, `test_t295_flight`, `test_u23_jet_damage`,
`test_u23_jet_gunnery` green). Branch `u27-8b-demons`, base `u27-lead` e3bed05c. Later commits: see the log.

### DECISIONS paragraph (second pass, for docs/DECISIONS.md)

**T-368b (UPDATE 27 section 8, second pass: the demons come to the pilot's nose):** T-368's demons sat on the jet's
tail, so the nose never met one; the Nachtmahr now flies a loop of passes in front of the pilot (`nachtmahr.gd`, every
number in `jet.json demons`, per level through `JetAssist.pick`): FORM, a slot 350 / 320 / 280 m ahead (40 to 120 m to
a seeded side, up to 40 m up or down) held by matching the slot's velocity, laid on the jet's heading eased at 0.35/s
(laid on the heading itself the slot swung away as fast as the nose came round: an unclosable angle), kept 250 m
inside the bounds' warning ring (`JetFlight.target_slot_heading`: Map 0's arena is an 800 m disc and the Easy assist
turns the jet home well before it; without this the probe pilot spent 50 to 100 s of 120 being turned home), its
side offset shrinking to 25 / 50 / 100 % as it holds (it drifts onto the nose line); after 3.0 / 1.5 / 1.0 s held, when
it is its turn (1 / 2 / 3 attackers at once), inside 15 / 30 / 40 degrees of the nose and while the pilot (not the
bounds' turn home, `JetFlight.target_free`) flies, the TELL (0.6 s, kept), then the RUN: the jet's velocity at the
run's start plus 60 / 80 / 110 m/s toward the jet (the brief's closing speeds; it follows a turning jet at 0.105
rad/s), one bolt inside 220 m, claws only within 5 m, until it passes (or 8 / 6 / 4.5 s: the brief's 2.6 s cannot
cover 350 m at 60 m/s), then BREAK (1.5 s to its side, climbing or diving) and FORM again ahead of wherever the jet
points, overtaking wide (boost x 1.7, 70 m clear). TAIL only on Assisted / Direct: one at a time (35 / 50 % after a
break), at most 6 / 9 s, closing to the claws as the time runs; a 3 G turn held 1.5 s shakes it into BREAK. A hit
flinches it (0.4 s, wings) and changes nothing of its line (the jink is gone). The brain steps on a 60 Hz grid with the
jet sampled per step (a whole pass is the same at 30 / 60 / 144 Hz, tested). Tuning levers used (brief's order):
Easy demon health 180 -> 60 (one 30 mm hit), Easy FORM hold 2 -> 3 s; the closing speeds are the brief's. Then the
lead's round: the breather and the hit volume per level (Easy 18 s / 6.5 m, Assisted 24 s / 5.5 m, Direct 30 s / 4.5 m;
the contract row says so), Easy passes aimed 2 m x 0..2 off, the glow floor 16 px at 720p on Easy (12 elsewhere). Seen: the
glow is a mixed-alpha (not additive: additive cannot darken) unshaded billboard with a warm core and a dark ring, fog
off, never under 6 px at 720p (scaled by distance and field of view); the body's materials ignore the fog (shared
copies, a faint ember emission) so it is a dark shape on the bright sky. BEHIND YOU has its own tone
(`jet_demon_warn`, gen_audio_jet.py). The probe pilot is fair: the level's own flying (Easy mode on Easy), the
gunsight's lead marker (`JetGunnery.leads`), 0.35 s lag and 1.5 degrees for the novice (0.1 s, 0.5 for the skilled),
fire inside 3 degrees.

### Before / after (probe `tools_src/demon_probe.tscn`, Map 0, 120 s a run, cannon only)

BEFORE = T-368's code (`u27-lead` e3bed05c's `nachtmahr.gd`, `jet.json`, `jet_flight.gd` put back for the run) flown
by **this** pass's fair pilot (2 seeds each); T-368's own note rows (its weaker pilot) are beside it. AFTER = this
branch. "time to kill" = from the first round fired at a demon to its death (the brief's number); "spawn to death"
is beside it. "airframe lost" = airframe points lost a run, as a share of the airframe's 100.

| | level | pilot | weapon | seeds | hit rate | time to kill | spawn to death | kills a run | airframe lost a run | passes a run | tail s a run |
|---|---|---|---|---|---|---|---|---|---|---|---|
| BEFORE (T-368 note, its pilot) | easy | novice | cannon | 2 | 1.8 % (1/55) | - | - | 0.0 | 5 % | - | - |
| BEFORE (T-368 note, its pilot) | easy | skilled | cannon | 2 | 30.8 % (4/13) | 0.7 s (n=1) | 35.8 s | 0.6 | 0 % | - | - |
| BEFORE (fair pilot) | easy | novice | cannon | 2 | 4.2 % (1/24) | - | - | 0.0 | 0 % | 0 | 0 |
| BEFORE (fair pilot) | easy | skilled | cannon | 2 | 4.0 % (1/25) | - | - | 0.0 | 7 % | 0 | 0 |
| BEFORE (fair pilot) | assisted | novice | cannon | 2 | 0 % (0/3) | - | - | 0.0 | 0 % | 0 | 0 |
| BEFORE (fair pilot) | assisted | skilled | cannon | 2 | 50 % (1/2) | - | - | 0.0 | 0 % | 0 | 0 |
| **AFTER** | **easy** | **novice** | cannon | **10** | **6.6 % (29/438)** | **13.0 s (n=28)** | 31.7 s | **2.9** | **2 %** | 5.0 | 0 |
| AFTER | easy | skilled | cannon | 2 | 12.7 % (8/63) | 4.9 s (n=8) | 17.7 s | 4.0 | 0 % | 3.0 | 0 |
| AFTER | assisted | novice | cannon | 2 | 8.5 % (6/71) | 19.7 s (n=2) | 45.3 s | 1.0 | 22 % | 6.5 | 9 |
| AFTER | assisted | skilled | cannon | 2 | 16.4 % (21/128) | 9.3 s (n=6) | 32.4 s | 3.0 | 19 % | 7.0 | 8 |
| AFTER | direct | novice | cannon | 2 | 11.4 % (14/123) | 26.8 s (n=4) | 37.9 s | 2.0 | 55 % (one run lost the jet) | 9.0 | 21 |
| AFTER | direct | skilled | cannon | 2 | 40.0 % (12/30) | 6.8 s (n=4) | 25.1 s | 2.0 | 20 % | 3.5 | 10 |
| AFTER | easy | novice | Irrlicht | 2 | (6 missiles, 7 kills) | 2.7 s (n=6) | 11.3 s | 3.5 | 2 % | 5.0 | 0 |

The Assisted and Direct rows are measured after `form_bounds_margin_m` became Easy's only (d00933d8). BEFORE had no direct rows (T-368's demons never left the tail; the fair pilot's assisted rows already show it). Logs:
`.smoke_logs/t368b/before_*.log`, `final_*.log` (git-ignored, in the worktree).

### What was tuned, and why

- **The slot's heading** (my lever, not one of the brief's three): laid on the jet's heading itself, the FORM slot
  moved as fast as the nose turned toward it, so the pilot could never close the angle (first probe: the nose stayed
  13 to 15 degrees off for whole seconds). Eased at `form_heading_rate` 0.35/s it holds still long enough to be met
  and still ends up ahead of wherever the jet points.
- **The bounds** (my lever): Map 0's arena is an 800 m disc and the Easy assist turns home when the point 5 s ahead
  is past it, so the jet is being turned home for 50 to 100 s of every 120 (`home` in the probe's line). Slots laid
  250 m inside the ring (`form_bounds_margin_m`), runs only while the pilot flies (`target_free`), Easy runs only from
  inside 15 degrees of the nose (`run_cone_deg`), and a drift onto the nose line in FORM (`form_center_*`): a run
  then begins where the pilot is already looking.
- **Lever 1, demon health on Easy** 180 -> 60 (`health` per level; the cannon's `demon_damage` 60 is T-365's and
  untouched): one 30 mm hit kills on Easy. With two hits needed the time to kill sat at 13 to 22 s.
- **Lever 2, the FORM hold on Easy** 2 -> 3 s (more time with the demon hanging in the windscreen).
- **Lever 3, the closing speed**: not used; the brief's 60 / 80 / 110 m/s stand.
- Easy passes aimed closer (`run_aim_off_m` 9 -> 3 m x 0..2) so a pass that is not shot down claws: the danger band.

### The brief's numbers on Easy (novice, 10 seeds)

| number | target | after | |
|---|---|---|---|
| time to kill | under 15 s | 13.0 s (n=28) | met |
| hit rate | over 12 % | 6.6 % | **not met** (3-seed tunings reached 14 %; 10 seeds settle at 6.6 %: most rounds go at 300 to 540 m) |
| kills a run | at least 4 | 2.9 (4 or 5 in 5 of 10 runs) | **not met** (capped by wave 2 + the 30 s breather and the bounds) |
| airframe lost a run | 5 to 30 % | 2 % | **not met** (too safe on Easy; Assisted 19 to 22 % and Direct skilled 20 % are in the band; Direct novice 55 %, one of its two runs lost the jet) |
| Assisted novice time to kill | under 25 s | 19.7 s (n=2, 2 seeds) | met (small sample) |

### The lead's tuning round (after the merge into `u27-lead`)

One bounded round, the lead's calls: `gap_s` per level (Easy 18 s, Assisted 24, Direct 30; `wave_max` unchanged;
the contract row and the pinned test updated, the pin released by the lead), `hit_radius` per level (Easy 6.5 m,
Assisted 5.5, Direct 4.5; the cannon, the missile fuse and the lock all read it through `jet_target_info`),
`run_aim_off_m` Easy 3 -> 2.0, `glow_min_px` Easy 16 (others 12). Direct unchanged. `target_free` checked against
the lead's Easy combat hold (`e.combat_t` holds the approach off while shooting; `target_free` reads the bounds'
turn home, which the hold does not touch): still right. `JetRules.shortest` reads a per-level number where no
flight is at hand (the host's wave rate limit in `jet_hub.gd`, `smoke_jet_weapons_online`).

| level | pilot | seeds | hit rate | time to kill | spawn to death | kills a run | airframe lost | passes | tail s |
|---|---|---|---|---|---|---|---|---|---|
| easy | novice | **10** | **11.1 % (44/397)** | **3.9 s (n=44)** | 21.2 s | **4.4** | **2 %** | 4.4 | 0 |
| assisted | novice | 2 | 27.3 % (18/66) | 9.0 s (n=6) | 27.9 s | 3.0 | 38 % | 7.0 | 15 |

Against the brief on Easy: time to kill under 15 s met (3.9 s), at least 4 kills a run met (4.4), hit rate over
12 % not quite (11.1 %, up from 6.6 % with the 6.5 m volume), airframe lost 5 to 30 % not met (2 %: at 2.0 m the
Easy passes still mostly miss with the claws, and Easy demons die before their run; the lead's rule kept 2.0, as it
gave under 20 %, and the round stops here). Assisted novice time to kill 9.0 s (under 25 s, met; 2 seeds); its
airframe lost 38 % is over the band on 2 seeds (more tail time this sample, 6 and 23 s).
Tests and smokes after the round: check_scripts 1256 / 0 failed; the twelve test scripts listed below green
(`test_u27_assist` now 26); `smoke_jet_flight`, `smoke_jet_weapons`, `smoke_jet_weapons_online`,
`smoke_jet_demons_online` PASS. `form_day_300m.jpg` re-captured: the Easy glow is now 16 px at 720p (about 25 px
in the 1080 render), still sitting under the HUD's target mark at 300 m.

### Seen (captures, rendered off-screen at 1280x720)

`morning/screenshots/u27/after/t368_demons/` (the old set replaced): `form_day_300m(_nohud)`, `form_night_300m`,
`form_day_800m`, `form_night_800m` (cockpit, the demon held in its slot), `tell`, `run_in` (140 m, closing), `break`
(chase view), `behind_you`, `wave_clear`, and `demon_pass_easy_10s.mp4` (one whole pass from the cockpit on Easy:
FORM, TELL, RUN, the pass, the BREAK). Made by `tools_src/demon_shots.tscn` (`--clip` with `--fixed-fps 30`).
What the first renders showed and what changed: the cockpit camera is 115 degrees wide, so a 6 px floor left a speck
(`glow_min_px` 12, counted at 720p); the body hid the glow's core (`glow_front_m`: the glow sits 3 m toward the
camera); by day the core rendered grey under the low exposure (`glow_hdr` 3: the glow's colour over 1) and the ring
went near black. Now: by day a warm core in a dark ring on the white sky, at night a warm core. Still small: about
12 px at 300 m and at 800 m in that wide view, and under the HUD's target mark when the HUD is on (the `_nohud`
shot shows the demon itself). The capture keeps the demon off the nose line: dead ahead it hides behind the
gunsight's head (a real thing for the player too, at 300 m and beyond).
The "stack trace near line 93" of `demon_shots.gd` was Godot 4.7's deprecation warning for
`environment_set_ssr_roughness_quality` (a no-op) in `settings.gd`, printed with a backtrace on every map load: the
call is gone (one line). The teardown error at quit (`player.gd end_carry` from `JetFlight._exit_tree`) is older and
not this pass's.

### Tests and smokes (this branch)

check_scripts 1239 / 0 failed; `test_u27_demons` 16, `test_t295_flight` 20, `test_t295_airfield` 11,
`test_t295_jetpack` 11, `test_u23_jet_damage` 11, `test_u23_jet_gunnery` 7, `test_u23_nights` 14,
`test_u27_weapons` 22, `test_u27_weapons_targets` 8, `test_u27_assist` 25, `test_u27_assist_random` 1,
`test_u11_egg_guard` 1: all green. Smokes: `smoke_jet_flight`, `smoke_jet_weapons`, `smoke_jet_weapons_online`,
`smoke_jet_demons_online` PASS. (`test_t295_flight`'s tail test failed once with the 250 m bounds margin on every
level; the margin is Easy's only since d00933d8.)

### Not done / for the lead

- The kills a run and the hit rate are capped by things outside the demons: the 30 s breather after each wave of two
  (the contract's, pinned by a test) leaves room for about three waves in 120 s, and the bounds' turn home flies the
  jet for most of a run on Map 0. The next levers, if the lead wants the 4 kills: a wave of 3 on Easy (`wave_max`),
  or a shorter breather on Easy (`gap_s` per level); and for the danger band, `run_aim_off_m` easy 3 -> 1.5.
- The probe's hit rate counts every round fired inside 3 degrees, at any range up to 540 m: with a 4.5 m volume a
  round inside 3 degrees at 350 m misses more often than not. The brief's fire rule; noted, not changed.
- The aim pull and the lead marker were not touched (no fix needed found): `JetGunnery.lead_point` uses the target's
  velocity minus the jet's, so for a demon holding a slot (moving with the jet) the marker sits on the demon less the
  round's drop, and in a run it leads by the closing speed, which is what the probe pilot follows. Not measured
  separately.

## Wiki (second pass)

**Demons.** Nachtmahre are the night flyers that hunt your jet. They gather ahead of you, hanging in the windscreen,
then one at a time flares its wings and screeches (the tell) and comes straight at your nose: hold the gunsight's
lead marker on it and fire. If it gets past you it claws the airframe, peels off and gathers ahead again. On Easy one
attacks at a time and a single cannon hit brings one down; on Assisted and Direct more attack together, and one may
get on your tail: a red arrow, BEHIND YOU and a warning tone tell you, and a hard break turn shakes it off. Each
demon glows with a warm core and a dark ring, so you see it against snow, cloud and night alike. Shooting a whole wave
down brings a WAVE CLEAR and a quiet 30 seconds. In co-op, both pilots see the same demons and either can shoot them.

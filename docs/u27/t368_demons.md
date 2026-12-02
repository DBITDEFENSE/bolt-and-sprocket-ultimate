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

(Work in progress: the DECISIONS paragraph, the before / after table and the tuning follow.)

# T-368: demons you can actually hit (UPDATE 27 section 8)
**Milestone 1: 642177fa** (hit volume 4.5 m, the straight attack run with its tell, the per-level alive cap and wave size, the 30 s breather, glow and trail, BEHIND YOU, the co-op mirror, 11 unit tests green).  Later commits: see the log.

Branch `u27-8-demons`, base `u27-5-missiles` 295c0c3d (T-365 finished).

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

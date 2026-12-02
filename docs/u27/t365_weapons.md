# T-365: missiles, lock-on, target marks and the bomb sight (UPDATE 27 section 5)

(Work in progress: the full note follows when the section is done.)

## Milestone 1

Commit `0646b2e3` on branch `u27-5-missiles` (base `u27-lead` 2edea2f4): **JetTargets is the one path.** Merge it
when you need the group to work:

- `JetGunnery` resolves every round against every node in group `jet_target` (read once a tick: `JetTargets.all_with`)
  as well as the flight's demons and the dead on the ground; the hit is `JetTargets.hit(n, cannon.demon_damage, pid,
  &"cannon")`. Demons behave exactly as before (same radius, same damage; `test_u23_jet_gunnery` 7/7,
  `test_t295_flight` 20/20).
- `JetTargets.burst(tree, at, radius, amount, by, kind)` hits every live target within `radius` + its own radius;
  the bomb's burst calls it (kind `bomb`).
- `JetGunnery.lead_target` / `leads` and `JetFlight._feel_readout` work for any hostile air target, not only demons.
- `Nachtmahr`: in the group, `jet_target_info()`, `take_hit(amount, by, kind := &"cannon")`; a `missile` hit kills an
  ordinary demon whatever its health (T-368: keep or grow this, it is three small blocks).
- Remote targets: a target whose info says `"remote": true` is a mirror of one another machine simulates; its hits go
  through `JetHub.send_target_hit` (client -> host `net_by_target_hit`; the host applies it, or passes it on with
  `net_target_hit` when its own copy is a mirror too) and the host announces a kill with `net_target_killed` (the
  mirror's optional `jet_target_killed()`). Such a node needs the same name and path under the map on every peer.
- `JetTargets.line_clear(ctx, from, to, near_m, samples)`: line of sight through the world, the doors and the open
  country (a hit within `near_m` of the target counts as seen: a part with its own collider).
- A plain test target: `gravelight/tests/fixtures/jet_target_dummy.gd`.

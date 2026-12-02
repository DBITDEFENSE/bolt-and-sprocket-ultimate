# Brief: T-368, section 8 "Demons you can actually hit" (Sonnet, effort medium)

Read `docs/u27/WORKER_RULES.md` and `docs/u27/CONTRACT.md` first (binding), then `docs/work_orders/UPDATE_27.md`
(all once, section 8 closely) and `docs/work_orders/UPDATE_23.md` section 8 (its open items are yours now: the
co-op mirroring of the demons). Your note is `docs/u27/t368_demons.md`.

**Read the code you stand on:** `gravelight/enemies/nachtmahr.gd` (all), `data/gravelight/jet.json` `demons`, in
`gravelight/world/jet/jet_flight.gd` the functions `_demon_waves`, `spawn_wave`, `spawn_demon`, `demon_list`,
`on_demon_killed`, `_clear_demons`, `is_hunted`, `target_pos / fwd / vel`, `take_damage`; `jet_hub.gd`
(`net_by_wave`, `net_by_demon_kill`, the followers); `jet_gunnery.gd` (`_resolve`, `lead_target`);
`gravelight/tools_src/jet_test_pilot.gd`; `docs/u23/t333_feel.md`; DECISIONS T-295, T-331, T-338.

**Measure BEFORE first** (on your base commit, before any change): a headless tool (`tools_src/demon_probe.gd`)
in which the scripted pilot (`JetTestPilot`, mouse-aim, the cannon only) hunts demons for a fixed time over several
seeds: hit rate (rounds that hit / rounds fired), time to kill per demon, kills per minute, damage taken. Keep the
tool; the same run gives AFTER, and the lead's flight soak reuses it.

**Build:**
- Bigger and steadier targets: the hit volume about 4.5 m (from 2.4), the jink about halved, a straight attack run
  of at least 2.5 s in which a demon is easy to shoot, and a tell (about 0.6 s: a wing flare, a screech, a glow
  pulse) before every turn or break. They must still be dangerous: keep their claws and bolts; do not make them
  harmless.
- Easier to see: a glow and a trail that read at 800 m by day and by night (cheap: an unshaded billboard and a
  short ribbon or a few pooled quads; no light per demon), and a "behind you" warning (a HUD arrow and a tone, your
  own Control added for the local pilot; `JetHud`'s colours) when one sits on the tail inside its attack range.
  The HUD diamonds, the distance, the off-screen arrows and the lead marker on every demon are **T-365's**
  (`jet_target_hud.gd`): you only make each demon a `jet_target` (`add_to_group(JetTargets.GROUP)`,
  `jet_target_info()`, the third `kind` argument on `take_hit`; one Irrlicht (`kind == &"missile"`) kills an
  ordinary demon whatever its health). T-365 may already have added a minimal version of those three: merge
  `u27-lead` and keep one implementation.
- The soft aim pull is **T-363's**; nothing to do beyond the target info being right (`pos` its centre, `vel` its
  true velocity).
- Flow: clearer waves with a breather (about 30 s) and a "wave clear" note; per assist level the most alive at once
  (`{"easy": 3, "assisted": 5, "direct": 8}`) and the wave size, through `JetAssist.pick(flight, ...)` on keys in
  `jet.json demons`.
- Co-op: every player sees the same demons in the same places (UPDATE 23 section 8's open item). The pilot's
  machine simulates them today; mirror them through `JetHub` to the host and the other peers (spawn, a compact
  position stream a few times a second with interpolation, the death) so a partner on the ground or in a second
  jet sees them and can shoot them (a hit from another peer goes back to the simulating machine the way demon kills
  go to the host today). Test with two peers in one process the way `smoke_coop` does.
- Tuning target: on Easy a scripted new-player pilot (slow to aim: give the probe a "novice" setting with aim lag
  and error) downs a demon in under 15 s on average. Put the before and after table (hit rate, time to kill,
  damage taken, per level) in your note.

**Tests:** `test_u27_demons.gd` (the hit volume, the straight run and the tell by the clock, the alive cap by
level, the breather, the missile kill, target info, frame-rate independence of a demon's path at 30 / 60 / 144 Hz
within a small error, the mirror's packing), the co-op smoke, and the existing `test_t295_*` demon tests and
`smoke_jet_flight` still green (update a pinned number honestly where your tuning moves it).

**Not yours:** the demon model's look beyond the glow and trail; `jet_gunnery.gd`; the target HUD.

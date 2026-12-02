# Brief: T-369, section 9 "The airship Totenvogel" (Opus builds the lead's design, effort high)

Read `docs/u27/WORKER_RULES.md` and `docs/u27/CONTRACT.md` first (binding), then `docs/work_orders/UPDATE_27.md`
(all once, section 9 closely), then **`docs/u27/t369_totenvogel_design.md`: the design you build**. The design's
numbers are first targets; its shape (four phases, parts as `jet_target`s, tells, the ground players' part, the
boarding, the two endings, the fail-safes) is the order. Your note is `docs/u27/t369_totenvogel.md`.

**Read the code you stand on:** the shared boss framework (`gravelight/enemies/homage/homage_encounter.gd`,
`homage_boss.gd`, `boss_fx.gd`, `gravelight/ui/dread_fx.gd`, `docs/BOSS_REWORK.md`, `data/gravelight/bosses/*.json`:
health by player count, `bots_alone`, the title card, the boss bar, the leave timer), a non-walking boss already in
the game if one exists (the Sherman on round 30, the dive bomber: how they sit beside the framework), the jet side
(`jet_targets.gd`, T-365's weapons and bomb sight in `docs/u27/t365_weapons.md`, T-368's demon spawning and
mirroring in `t368_demons.md`, `jet_hub.gd`, the parachute `parachute.gd`, `JetFlight.bail`), T-367's perk award
function (`t367_v2.md`), the airfield (`gen_map00_airfield.gd`, `airfield_lights.gd`), `Ho229Model` (how a big
procedural model with LODs and a damage look is built: `docs/u23/t335_ho229.md`), the pooled explosions
(`BlastFx`, DECISIONS T-280), mounted weapons already in the game (the tank's gun, the trapped pilot's gun) for the
flak emplacement, medals / Archive / calling cards (UPDATE 22), the scripted pilot (`jet_test_pilot.gd`).

**Order of work (commit at each step; the fight must be testable headless from step 2 on):**
1. The rules as pure code + data (`gravelight/enemies/totenvogel/totenvogel_rules.gd`,
   `data/gravelight/bosses/totenvogel.json`): parts, armour by phase, phase changes, fail-safes, health by player
   count, the reward plan. Unit tests first.
2. The ship as a moving node with its parts as `jet_target`s, its path, the phases, the encounter (when it comes,
   the dev console verb, the title card, the boss bar with the part pips), hits through `JetTargets.hit`, bombs on
   the spine (a collider the bomb's ray and T-365's sight both see). A grey-box hull is fine here.
   `smoke_totenvogel` with the scripted pilot passes on the grey box.
3. Its attacks and their tells; the escort through T-368's spawn calls; the fall, the air kill, the ground wave.
4. The ground players' part: the airfield flak gun and the two searchlights (players and bots), the crew drops.
5. The boarding path and the gondola interior with the Kapitän.
6. The model (procedural, LODs, the damage look per phase, the shadow blob, fire and smoke from pools), sound
   (generated: the engines' drone, the horn, the bell, the flak, the hull's groan), the squad's lines, the Archive
   log, the medal and the calling card. Rendered off-screen captures of every phase from the jet and from the
   ground, day and night; look at them.
7. Online (the host owns it; a two-peer smoke), performance numbers (headless tick cost and one rendered run; the
   min-spec / web profile's LOD cap), rewards wired (the jet upgrade for the rest of the match, the perk tier for
   every player).

**Acceptance:** beatable on Easy by one pilot with bots (the scripted pilot's smoke, 6 to 9 minutes), each phase
reached in the smoke, the ground-wave outcome, the boarding path, the online smoke, every attack has a tell, a
match never stalls on it, no real insignia, the Easter egg guard green.

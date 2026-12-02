# T-369 design: the airship TOTENVOGEL (UPDATE 27 section 9; the lead's design, the builder's brief)

A huge black airship that carried STAUB toward the front on 20 December and never landed. Its crew are still at
their stations. It is the demons' nest. It is a capital ship: too big to shoot down with guns alone, so the pilot
takes it apart, part by part, while the players on the ground hold the airfield. (UPDATE 26's ace DER NACHTJÄGER is
a different boss: if it exists in the tree, do not change it.)

Everything below is a first target. Every number goes in `data/gravelight/bosses/totenvogel.json`; tune freely, keep
the shape of the fight.

## Scale and place
- The play space is a disc 800 m (warned) / 900 m (turned home) round (12, 20), ceiling 700 m. The jet cruises at
  85 m/s, tops out at 120, and turns about 230 m across at 4 G.
- **The ship: 170 m long, 27 m across**, gondola under the bow third, four engine pods on outriggers (two a side),
  a dorsal walkway along the spine. Built procedurally in code like `Ho229Model` (no downloaded model, no real
  insignia: a black doped hull, pale ribs showing through, the game's own mark where a mark is wanted).
- It enters from beyond the north-east edge, crosses the grounds so its **shadow crosses the map** (a soft dark
  blob projected on the ground under it: a decal or a big unshaded quad, not a real shadow cascade), then flies a
  slow racetrack 450 m out from the centre at 320 m height, 14 m/s. Each dead engine takes a quarter of its speed.

## When
- `HomageEncounter`-style special round at the airfield (`gravelight/enemies/homage/homage_encounter.gd`: health by
  player count, `bots_alone`, the title card, the boss bar, a fail-safe; build on it or beside it with the same
  services, whichever is honest for a boss that is not a walking body).
- Condition: the jet has flown at least once this match, and the round is `first_round` (14) or later; then every
  `every_rounds` (12). Also startable from the muster's challenge board if that exists as a hook, the dev console
  (`totenvogel`, `totenvogel phase <n>`) and a dev-launcher scene argument.
- Arrival (about 20 s): the airfield siren, both searchlights sweep up, the title card, a squad line, the shadow.

## Parts (each a `jet_target`, see `docs/u27/CONTRACT.md` `JetTargets`)
| Part | Count | kind | Lock | Notes |
|---|---|---|---|---|
| Flak turret | 6 (2 dorsal, 2 ventral, bow, stern) | `flak` | yes | about 2 s of cannon on target, or one Irrlicht |
| Engine pod | 4 | `engine` | yes | armoured (x0.25) until phase 2; about 2 Irrlicht, or 8 Hagel, or 5 s of cannon |
| Gas cell | 5 under the spine's armour | `gas_cell` | no | hidden until phase 3; a bomb within its blast or about 3 s of cannon along the spine |
| Gondola | 1 | `gondola` | yes | armoured until phase 4; the last health bar |
| Demon bay | 2 ventral doors | not a target | | where the escort launches |

The boss bar shows the current phase's parts as pips (6 turrets, 4 engines, 5 cells, then the gondola's bar).
Health scales with the player count the framework's way; with one human pilot and bots the totals above hold.

## The fight
1. **The escort.** Demons launch from the bays in small waves (through T-368's spawn calls; the level's alive cap
   holds). The turrets track the jet. **Goal: destroy the flak turrets** (4 of 6 ends the phase; the rest stay).
   Fail-safe: after 150 s the turrets overheat in turn and phase 2 opens anyway.
2. **The engines.** The pods' shutters open. Each pod killed: the ship slows, a fire trails from it, and the
   turrets on that side lose power for 15 s (the gap in its fire). All four ends the phase. Fail-safe: after 180 s
   a pod seizes every 20 s.
3. **The spine.** The dorsal armour opens along the top (plates fold out: visible from far) and the gas cells
   glow. The ship sinks to 220 m and drifts at 3 m/s. **Bomb it from above** (the bomb sight shows the impact point
   on the hull: the spine deck is a collider the bomb's ray and the sight both see), or fly its length strafing.
   The boarding window is open in this phase (below). Fail-safe: after 200 s a cell bursts every 25 s.
4. **The fall.** It burns and comes down at about 4 m/s toward a crash point in the grass 150 m north of the
   runway (never on the runway, the hangars or the apron). The gondola is exposed. **Finish the gondola before it
   lands** (about 50 to 60 s): it breaks up in the air. If not, it lands, burns, and its crew attack on foot: a
   hard ground wave (about 24 crew risen and 2 gun-crew elites from the field's own spawn points, scaled by players).
   Both ends defeat the boss; the air kill pays more (below). A match never stalls on it: the framework's leave
   timer ends the encounter if nothing dies for too long.

## Its attacks, each with a tell
| Attack | Phase | Tell | Effect |
|---|---|---|---|
| Flak burst | 1 to 3 | the turret's lamp beam swings onto the jet and narrows for 1.2 s, a rising whine | 5 time-fused shells led at the jet; each blooms as a dark puff 0.5 s before it hurts (about 6 airframe points within 12 m). Easy: 2 turrets active at once, slower tracking |
| Demon launch | 1 to 2 | the bay doors glow red for 2 s, a horn | 2 to 3 Nachtmahr |
| Broadside | 2 | a bell, lamps run along the hull for 1.5 s on the side the jet flies along (within 150 m) | a rolling line of puffs down that side: fly over or under, not alongside |
| STAUB vent | 3 | the vents under the tail open with a pale glow for 2 s | a hanging dust curtain behind and below for 12 s: inside it the view dims and the engines spool down for 2 s (never a kill by itself) |
| Crew drop | 1 to 3, every 40 s | canopies opening under the gondola | 4 to 6 crew risen land by parachute round the airfield for the ground players |
| Debris | 4 | burning ribs break off the stern | falling pieces to fly round (about 10 points) |

## For the players on the ground
- **The airfield flak gun**: an emplacement by the control hut. Use it to sit on it; it fires led shells at
  `jet_target`s (kind `flak` for its hits); a squad bot mans it when no player does (`bots_alone` keeps it firing).
- **Two searchlights**: Use to take one and steer it. A part held in a beam takes 25 % more damage and a turret held
  in a beam shoots wide. A bot takes the free one.
- **The dropped crew and the demons that land** are theirs to fight. The crew are ordinary risen in a flight-crew
  kit (takedowns work on them).
- **Boarding (optional, phase 3)**: a pilot (or a passenger who bails) who comes down by parachute onto the open
  spine inside the marked hatch ring is taken into **the gondola**: a small interior set (about 12 x 5 m, built
  outside the play space and lit as the ship's cabin, the sky in its windows) with 6 to 8 crew at their stations
  and **the Kapitän**, a mini-boss (a boss takedown fits here: `takedowns.json boss`). Killing him takes half the
  gondola's health off the ship, pays 1500 Scrip and a free perk tier to the boarder, and opens the floor hatch:
  jump, and the parachute brings you down on the field. 75 s inside at most; if the ship starts its fall you are
  thrown clear with the parachute. Never required to win.

## Rules
- Beatable on Easy, and by one pilot with bots: a sortie carries 4 Irrlicht, 24 Hagel, 360 cannon rounds and 6
  bombs; during the encounter the ground crew's turnaround is 8 s. Target length for one pilot: 6 to 9 minutes with
  one or two rearms. The scripted pilot's smoke is the proof.
- The jet's loss does not end it: the airframe returns to the hangar after the usual wait (shortened in the
  encounter) and the ship holds its phase.
- Online: the host owns the ship's position, its parts' health, the phase and every hit; clients send their hits
  through the JetHub the way demon kills go today and see the same ship in the same place.

## Rewards
- Air kill (the gondola destroyed before it lands): **a jet upgrade for the rest of the match** (6 Irrlicht instead
  of 4, the turnaround halved), a guaranteed perk tier for every player (through T-367's award function: the cap and
  tier rules), the Archive entry (the airship's log: five short entries, the last dated 20 December), the medal
  "Vogelfänger" and the calling card "Totenvogel".
- Ground-wave end: the perk tier and the Archive entry; no jet upgrade, no medal.

## Performance
- Three LODs: under 400 m about 25k triangles, to 900 m about 6k, beyond about 1.2k; the min-spec and web profiles
  never go above the middle one. One material set, vertex colours for the ribs.
- Flak puffs, fires and debris come from pools (the `BlastFx` pattern); no per-frame allocation; the escort obeys
  the demons' alive cap. Measure the fight's frame cost headless and in one rendered run and put the numbers in the
  note.

## Tests
`test_u27_totenvogel.gd` (parts and phases by rule, health by player count, fail-safes, the reward plan, the
boarding window) and `smoke_totenvogel` (a scripted Easy pilot through all four phases and the air kill; the same
with bots only on the ground; a forced fail of phase 4 into the ground wave; the boarding path; a two-peer run).

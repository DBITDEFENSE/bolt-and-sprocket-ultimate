# Brief: T-374, flight controls (key hints, the keyboard, ground avoidance)

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.claude/worktrees/agent-adb142f259e7543fb`, branch
`u27b-2-controls`. Read `docs/u27b/WORKER_RULES.md` and `docs/u27b/CONTRACT.md` first, then `docs/u27/t363_assist.md`,
`t364_runway.md`, `t365_weapons.md` and `docs/u23/flight_model.md`. Your note is `docs/u27b/t374_controls.md`.

The owner: "its not clear how to drop bombs or change view. key board controls feel slightly off and have a setting
for ground avoidence system."

## 1. The keys on the screen
Today the bomb is the right mouse button, the bomb sight is M, the view is V, eject is Space held, and the only
place that says so is a line of text shown for 14 s on the first two flights (`JetFlight.howto_text`).

- `JetKeyHints` (a Control on the jet's HUD layer): a small strip at a screen edge that does not cover the gunsight,
  the target marks, the assist HUD, the bomb sight or the warnings. Rows, each `[key] what`, the key from the live
  binding (`GLSettings.binding_label`, pad names on a pad): drop bomb (with bombs left), bomb sight, change view,
  missile / salvo (with the count), weapon mode, auto-land, assist level, airbrake, hold to eject, bot mode. A row
  dims when it cannot be used (no bombs, no missiles, on the ground). Rows other sections add come through
  `add_row` (the contract).
- Setting `jet_key_hints`: `always` (default), `first` (the first flights only, as today's line), `off`. A row in
  Settings beside the other flight rows (`menu_settings.gd`).
- Pressing the view key says which view it went to for 2 s ("View: cockpit"). Dropping a bomb with none left says so.
  The first time bombs are aboard and the dead are under the nose, the bomb row pulses once.
- Bring `howto_text` up to date (it predates missiles, the bomb sight, auto-land and the levels).
- Readable at 1280x720 and at 4K, in English only as the game is; no overlap with the takedown or squad HUD.

## 2. The keyboard
Find what is off by flying it with keys only (a scripted pilot that presses and releases, never a float): on each
level, take off, hold D for 2 s and let go, hold S for 1 s and let go, a full circle, a climb, a descent.
Known suspects, check each and fix what is real:
- In mouse-aim (Assisted) the keys add to the stick but the aim stays where the mouse left it, so on release the
  instructor flies the jet back to the old aim: the turn you made with A/D is undone. A key turn must be kept: while
  a key steers, the aim follows the nose; on release the jet holds its new course and levels (Easy and Assisted) or
  holds its bank (Direct).
- Keys are full deflection the instant they are pressed and zero the instant they are let go. Give them a ramp in
  and out (`jet_controls.json`: `key_ramp_in_s`, `key_ramp_out_s`, per level), exact at any frame rate.
- On Easy, do A/D make a co-ordinated turn at a steady rate and W/S a steady climb or dive with a clear limit, and
  does letting go level off without a wobble or an overshoot? Measure the overshoot.
- W/S: today S (stick back) climbs. Add the setting `jet_keys_w_climbs` (default off) for players who want W up.
- Throttle on Shift / C against the wheel: is a tap a sensible step? Is the airbrake (B) clear of the bomb?
- Q/E yaw on Assisted and Direct: do they slip the nose for aiming without rolling the jet over?

Numbers to reach (keys only, 30 / 60 / 144 Hz the same): after a 2 s key turn the heading gained is kept within
10 % three seconds after release and never swings back more than 3 degrees; release overshoot in bank under 5
degrees on Easy and Assisted; a keys-only pilot takes off, flies a circuit and lands with the auto-land on Easy in 5
seeded runs of 5.

## 3. Ground avoidance, with a setting
- `JetGcas`: looks along the jet's path (speed, dive angle, bank, the G it can pull at this speed) and works out
  the height it would lose rolling level and pulling out. When that reaches the ground ahead plus a margin it acts.
  Sample the ground cheaply (a few `flight.ground_at` points along the path, not every tick: T-373 is cutting ray
  counts; one coarse probe a tick and a fine one when close is plenty).
- Setting `jet_ground_avoid`: `level` (default: auto on Easy and Assisted, warn on Direct), `auto`, `warn`, `off`.
  **auto**: it takes the stick, rolls wings level, pulls out, adds power, hands back when climbing with clearance,
  and leaves the aim on the nose so mouse-aim does not dive again; the HUD says PULL UP, then AUTO PULL-UP while it
  flies. **warn**: PULL UP and a tone only, timed so a pilot who reacts in one second survives. **off**: nothing,
  and today's floor that lifts the aim (`instructor_floor`) is off too.
- It must not act: on the ground and in the take-off run; gear down inside the strip's approach (pointed landings)
  and while the auto-land flies; in level flight at 30 m (a strafing run); on a bombing dive that a pilot can still
  pull out of. It is a last-moment save, not a nanny.
- Tests (`test_u27b_gcas.gd`, the flight stepped by hand): dives of 20 / 45 / 70 degrees at 400 / 600 / 850 km/h
  from 150 to 500 m on each level with auto: never a crash, lowest clearance over 5 m; with warn the warning leads
  the last possible pull by at least 1 s; with off nothing happens. A rising hillside ahead in level flight
  triggers it. The auto-land smoke and a pointed landing never trigger it. Inverted and knife-edge entries recover.
  Engines out: it levels and warns but does not promise a climb.

## Tests and smokes
`test_u27b_controls.gd`, `test_u27b_gcas.gd`, `test_u27b_key_hints.gd`; keep `test_t295_flight`, `test_u23_*`,
`test_u27_assist*`, `test_u27_landing*`, the settings tests green (update a pinned number honestly);
`smoke_jet_flight`, `smoke_autoland`, `smoke_jet_weapons`. One WSL frame of the strip on the HUD at 1280x720, on
the ground and in the air, looked at; copy to the main checkout's `morning/screenshots/u27b/after/controls/`.

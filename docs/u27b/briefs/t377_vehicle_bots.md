# Brief: T-377, bot mode in the tank and the jet (the owner: "make bot mode work in tank and plane")

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.wt/u27b-bots`, branch `u27b-5-bots`. Read
`docs/u27b/WORKER_RULES.md` and `docs/u27b/CONTRACT.md` first, then `gravelight/bots/player_bot.gd` (bot mode, F6:
a local agent plays the human's own survivor; any real input takes over), `docs/u18/t261_tank.md` and
`docs/u18/` on the tank camera, `docs/u27/t363_assist.md`, `t364_runway.md`, `t365_weapons.md`, `t368_demons.md`
and `t370_soaks.md` (the scripted pilots that exist: `gravelight/tools_src/jet_test_pilot.gd`, `demon_probe.gd`,
`flight_soak.gd`). Your note is `docs/u27b/t377_vehicle_bots.md`.

## Today
Find out and write down exactly what F6 does now when the player sits in the Ho 229 and in the Sherman (expected:
the jet reads no input and flies on with nobody's hands on it; the tank ignores a `bot_driven` driver and refuses a
bot at the hull, `sherman_tank.gd` near lines 979 and 1241). That is the BEFORE.

## The design (build this)

**The rule stays the one bot mode has on foot**: it plays the human's own seat while they watch; the HUD tag shows;
any real stick, key, fire or deliberate mouse movement hands control back at once (the inputs held when it was
switched on must be let go first; in the jet the mouse is the aim, so use the on-foot threshold). Solo and the
co-op host only, as today. It goes in through `JetFlight.input_override` and `ShermanTank.input_override` and
nowhere else.

**The jet** (`JetBotPilot`, numbers in `vehicle_bots.json` `jet`): a small state machine, flown by pointing (`aim`
through the instructor, which works on every assist level):
- on the strip: runs up and takes off; never switches on in the last seconds of a landing (it waits for the
  roll-out) and never undoes a gear or flap state the level's assist owns;
- in the air, in this order: do not hit the ground (ask `JetControlsMod.gcas_of` if it is there, else keep its own
  floor); stay inside the warning ring (`JetRules.bounds_state`), well inside; fight what hunts it (the nearest
  demon ahead: the gunsight's lead marker from `JetGunnery.leads()`, cannon inside the cone, a missile on a solid
  lock; the airship's parts when the airship is up: read `TotenvogelEncounter` for what may be hit); with the sky
  clear, help the ground: a bomb or a strafing pass on the thickest pack of the dead, never within the table's
  safety radius of a player, a bot, a companion or Jakub; go home and land with the auto-land when fuel, ammunition
  or the airframe say so, or when the round's work is done;
- on the ground after the roll-out: climbs out and bot mode carries on on foot.
- It is a decent pilot, not an ace: lag and wander on its aim from the table (the "novice" and "skilled" numbers of
  `demon_probe.gd` are the range), so watching it is believable.
- Under a parachute (T-376 is building the fall): if `"aim_override" in chute`, look at the diving demon and fire;
  else do nothing. Keep this small and behind that check.

**The tank** (`TankBotDriver`, `vehicle_bots.json` `tank`): the Sherman already has a gunner that picks targets by
`ShermanRules` and stands down while a player has the guns, and an event that drives it. With bot mode on and the
player in the seat: the driver keeps the hull inside the drive zones and boxes (`ground`: `drive_zones`,
`drive_boxes`, `drive_no_go`), moves to where the dead are thickest or where the event needs the tank, does not
run over players, bots, companions or Jakub, does not block a door or a revive; the guns are laid and fired by the
same rules the gunner uses (never at or near a player, never across one), kills counted as the player's as they
are when the player fires. Hull down and on fire: it climbs out as a player would.

**Getting in.** `vehicle_bots.json`: `board_jet` and `board_tank` (both **false** by default): whether bot mode on
foot may walk to a ready jet or tank and climb in by itself. Build `board_tank` (it is the cheap one: the seat
check, a walk to the hull); build `board_jet` only if it is cheap and safe, else leave the key documented as not
built. The dev console's `botmode` command gets `board on|off`.

**Not in scope**: squad bots (`is_bot`) flying or driving; they stay on foot.

## Numbers to report
Jet, bot mode on at the strip, Easy / Assisted / Direct, 5 seeds each, 4 minutes: took off, demons killed, hit
rate, crashes (where and why), landed, time airborne. Tank: 5 seeded runs of the event with bot mode driving:
kills by gun, shots fired near a friendly (must be 0), time stuck, left the zones (must be 0). Takeover: frames from
a real input to the human's control (must be 1) in both.

## Tests and smokes
`test_u27b_vehicle_bots.gd` (the pilot's state machine on a hand-stepped flight; the safety radius; takeover; the
tank driver's zone keeping and the fire rules), `smoke_botmode_jet`, `smoke_botmode_tank` (one RESULT line each).
Keep `test_player_bot`, `smoke_botmode`, `test_sherman`, `smoke_sherman`, `test_tank_camera`, `smoke_jet_flight`,
`smoke_autoland` green.

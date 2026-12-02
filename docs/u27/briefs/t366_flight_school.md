# Brief: T-366, section 6 "Flight school" (Sonnet, effort high)

Read `docs/u27/WORKER_RULES.md` and `docs/u27/CONTRACT.md` first (binding), then `docs/work_orders/UPDATE_27.md`
(all once, section 6 closely) and the notes of the sections you teach: `docs/u27/t363_assist.md` (the levels, the
controls), `t364_runway.md` (the glide guide, the auto-land), `t365_weapons.md` (the lock, the salvo, the bomb
sight). Your note is `docs/u27/t366_flight_school.md`.

**Read the code you stand on:** `gravelight/world/jet/jet_flight.gd` (`_howto`, `howto_text`, `key`,
`input_override`), `jet_mods.gd`, `jet_assist.gd`, `jet_targets.gd`, the sections' mods (`JetWeapons`, the landing
mod), `gravelight/tools_src/jet_test_pilot.gd` (the scripted pilot your smoke flies), the hangar's chalkboard
(`docs/u23/t336_hangars.md`, `gen_map00_airfield.gd`), how a solo practice scene is started from the menu and the
dev launcher (the feel gym: `gravelight/maps/test_gym/`, `ui/dev_launcher.gd`), the pause screen, how a first-time
flag is kept in the profile (`profile_save.gd`), how VO lines are added and baked (`data/gravelight/vo/lines.json`,
`tools/voice.sh`; ElevenLabs lines: write them, bake only if the key and budget allow, else placeholder TTS and a
list for the owner).

**Build a short playable course** (a flight mod, `jet_mod` in `data/gravelight/flight_school.json`, scripts under
`gravelight/world/jet/school/`), started from the airfield's chalkboard (Use), from the menu, and offered the
first time a player sits in the jet (yes / not now; never forced):
1. **Take off** (Easy, guided).
2. **Turn and hold a height** through three rings.
3. **Guns:** three balloons or towed drogues, with the lead marker explained.
4. **Missiles:** lock and fire on a slow target, then a turning one.
5. **Bombs:** three ground targets with the impact reticle: one from level flight, one from a shallow dive, one
   moving.
6. **Land** with the glide guide, then once with the auto-land.

Rules: each step shows the control for the device in use (keyboard or pad, live, through `JetFlight.key` /
`GLSettings.binding_label`), is spoken by the tower or the squad, can be repeated or skipped, and gives a small
reward on its first completion (Scrip or XP, once per profile; data). Its targets are `jet_target`s with
`hostile: false` where they must not draw fire from bots. **No enemies during school** (no demons, no V2, no
airship, no zombies near the field), and **it never changes a match in progress for other players**: in a co-op
match the school runs only as its own solo practice scene (from the menu or the chalkboard when alone); say what
you chose and why. Fuel and ammunition are refilled between steps; a crash restarts the step, not the course.

Afterwards: a one-screen **cheat card** of the flight controls, always on the pause screen while flying (built
from the live bindings, per assist level). The old text how-to (`_howto`) is replaced by the offer and the card.
**Hints in real matches:** the first time a player carries bombs or missiles into a match, a short reminder.

**Tests:** `test_u27_school.gd` (each step's pass rule, skip and repeat, the reward once, no hostile spawns while
it runs, the cheat card's rows match the bindings, the first-time offer flag) and `smoke_flight_school`: the
scripted pilot completes the whole course headless (extend `JetTestPilot` with the small behaviours it needs:
fly through a ring, lock and fire, bomb a point, press auto-land; keep its existing circuit working).

**Not yours:** the weapons, the assist levels, the landing help themselves: if a lesson shows one of them is too
hard for the scripted "new player", write it in your note for the lead with the numbers.

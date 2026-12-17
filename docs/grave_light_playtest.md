# Grave Light playtest guide

Use Crossroads in a fresh match. The default Use key is F. The on-screen prompts follow remapped controls. The four linked guides include the detailed checks, tuning locations and exceptions.

| Where to go | What to try | What to watch |
| --- | --- | --- |
| Inn | Start with bots, then fire, reload, swap, heal and take a hit | Black until the map is ready, one voice line at a time, health and wave count on the left, ammo on the right |
| [Inn grounds](part4_playtest.md) | Mount the Krad, ride through two zombies and hit a solid obstacle | Two kill awards and a matching wave count change. Crash damage and a separate bike meter. At zero HP use the three-second tow and repair at the garage counter |
| Garage | Face the lit counter six meters east of the parked bike, hold Use, buy an upgrade and remount | Three levels each of ram damage, engine, armor and brakes. The levels last through parking and round changes |
| [Mines](part1_playtest.md) | Climb with a group nearby, shoot a cart or support and lure the group around it | Clear landing, brief damage protection and solid cover. Jump during a climb returns to the starting end |
| [Chapel and shafts](part2_playtest.md) | Get Mole Rat Rum and hold Use over a mound | The prompt explains the dig and the payout names the actual reward |
| Airfield | Open the gate, look for both landing gear assemblies, and hold the far end of the runway | Area hints and a subtle pickup rim. Enemies should pass the gate and hangar doors. Enter `zombies` in the backtick console to toggle living markers |
| [Totenvogel](part1_playtest.md#totenvogel) | Fly the jet first. From round 14, take the hut flak gun, lead the target and shoot | Confirm hits on the boss bar. Try a victory in the air, then a separate fight on the ground against the gondola and crew |
| [Characters](part3_playtest.md) | Look down while moving, crouching and climbing. Check grips and watch approaching zombies and their shadows | Body continuity, foot placement, contact timing, reactions and directional deaths. Head bob is optional in Accessibility |

## What changed visually

The [weapon guide](part2_playtest.md) names all 13 reframed families. Across [132 measured at-rest views](viewmodels.csv) the largest weapon and arm silhouette dropped from 27.19% to 17.37% of the frame. The minimum center clearance was 22.55 pixels at 640 by 360. A stock or support hand can cross the lower midline. This check measures idle coverage. It does not cover every possible combination of movement and attachments.

The [character audit](character_audit.md) and [inventory](character_models.csv) describe the supplied art. The [import guide](CHARACTER_PIPELINE.md) covers replacement assets and rig checks. More realistic close-ups and individually animated fingers require new art. No model downloads or purchases were made.

## Validation scope

* Automated airfield rounds 2 and 20 finished with zero queued and zero living enemies. The boss reached the player without teleporting. Each round emitted one completion signal.
* The runway checks found a visual gap beyond solid pavement. The [location and measurements](part1_playtest.md) distinguish that gap from the collision boundary.
* The bike and garage tests check real map collision, purchases, upgrades, normal kill credit and remaining counts. The network tests exercise the host request dispatcher and reconnect state. A separate-device session remains a useful check for latency and ownership changes.
* The [character benchmark](part3_playtest.md#render-cost) holds 24 animated enemies in view. The before and after figures describe the same controlled scene. They do not predict performance on another GPU.

## Final verification

Godot 4.7.2 ran all 385 GUT scripts. All 3,966 tests passed with 185,026 assertions. The final Krad smoke passed 85 checks, and the garage smoke passed 68, including host-side request handling and reconnect state. The weapon sweeps passed 6,666 grip poses and 432 sight configurations. The first-person body test requires a rendered window because the local character is omitted in headless mode.

GUT reported 23 warnings, 834 deprecated calls and 14,751 orphan nodes across the tests. Godot logged leaked dummy-renderer handles at shutdown. Some rendered runs also logged a light cleanup error and leaked objects on exit. These diagnostics remain open. The tests do not establish whether memory use grows during a long match.

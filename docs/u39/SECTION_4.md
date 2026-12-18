# Air crossings

The joined scene mounts FrontStrip, FrontBomber and FrontWing on top of the existing JetHub. One shared Ho 229 changes airports. Escort pilots get separate aircraft, own their controls and target independently. See [the wiki](wiki.md) for boarding. All runs here use Godot 4.7.2 headless.

| Run | Observation |
| --- | --- |
| flightFinal | 87 tests passed, 1,199 assertions in eight flight, flak, bot, transport and landing scripts. |
| stripD | Three walks of 338.6 m, 13 spawn routes, 130 fixtures, a sampled final approach, both apron routes and a locked then paid reverse gate. |
| runFighterC | Uninterrupted control inputs in both directions. East touchdown x=390, west x=-136. Both apron returns, refuelling, loss on ground, chute and playable landing passed. |
| fighterPair | Client flew the final and parked after resync while the host stayed home. Both observed the parked aircraft and refuel. |
| wingD | Human fixture flew the full outbound circuit with the regular physics clock. A separate bot launched, joined, turned home and rolled out at the mine. Exit (268, 0.05, 200). Zero losses or bounds rescues. Paid flak dealt 283.5 damage. |
| wingRegroup | Shot down a formed escort. Verified a real parachute, regroup at (268.01,0.001,200.01) after the pilot crossed, zero rescues and 357 battery damage. The dummy renderer reported an unloaded material on the demon. |
| bomberSmokeG | Paid return trip with an escort, tail and dorsal gunfire, navigation at both walk-off rows, interruption and single refund passed. Moved the second exit away from a wheel exclusion. |
| bomberOnlineA | Local ENet pair, independently boarded. 56 remote shots accepted, one ticket. Exit positions (281,0,160) and (281,0,158.85). |

The first loss drill put the surviving escort safely back on the departure apron while its leader finished the crossing. The recovery crew now waits for both aircraft, then brings the bot across if it landed on the opposite side. It never relocates a reclaimed human slot. After dismount, ground bots remain on guard until leaving the apron. Only explicit orders override that policy.

The original escort test uncovered an unnecessary dictionary sent through a boolean story flag. The signal was removed. Another run found the 70 m patrol floor precluded correct alignment with the landing slope. The revised pattern keeps terrain lookahead. The upper bound on a return still orders a parachute if the plane cannot land.

Two-peer runs produced occasional 1,440 and 1,568 byte packet warnings and shutdown object warnings. The headless crash test emitted dummy-renderer material errors. This evidence covers local ENet, one following pilot and simulated control input. A real team over the internet, three simultaneous escorts, controller feel and the rendered budget need further checks.

The [pre-war soak](soak_before.csv) ended with a squad wipe on round 10, after the radio egg. Seed 39, veteran, realistic kit, three partners. It predates the guard on disconnected quest planning and logged navigation errors. A separate protected run is for reaching later events only. CPU times are from simultaneous headless jobs and do not estimate displayed FPS.

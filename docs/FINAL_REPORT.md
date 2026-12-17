# Grave Light | Crossroads playtest build

**17 December 2026** · [Plan](MASTER_PLAN.md) · [Checklist](PROGRESS.md) · [Decisions](DECISIONS.md) · [Open issues](BLOCKED.md) · [Original captures](baseline/README.md)

The seven parts have had implementation and verification passes. Stable 60 FPS in sustained combat remains open. The reports separate changes in this branch from systems already present on master that were tested again.

![The trestles and lower workings](reports/hall_trestle.jpg)

## Changes by part

| Report | What to look for |
|---|---|
| [1 · Survival and boss rounds](reports/PART_1.md) | Cleared trapped spawn pockets, removed a false roof from navigation and tested live-count recovery, the runway boundary, ladder grace, manual flak, both boss outcomes and nearby arrivals. |
| [2 · Surface and HUD](reports/PART_2.md) | Solid cover, a second Hangar Two route, control hut rifle, new landmarks, field dressing, winter night lighting, hidden entries, dig rewards and aircraft hints. Rechecked the current HUD and 132 weapon poses. |
| [3 · The Deep](reports/PART_3.md) | Twin drifts, trestles, lower workings, flooded sump, wartime shelter, hatches, cage lift, rail shuttle, a secret route to the Dynamo, local spawns, lighting and reverb. [Survey and three proposals](DEEP_SURVEY.md) · [Built plan](deep_built.svg). |
| [4 · Combat and performance](reports/PART_4.md) | Weapon actions stop carrying across swaps. Strongest hit cue survives a burst. Smoother rail crossing, surface steps, crowd-driven music, gold wave clears and grouped purchase sounds. Capped kill history, staggered recovery, bounded bot searches and early preparation of the cast, aircraft and broken boards. |
| [5 · Set pieces](reports/PART_5.md) | Swept rocket dive with delayed pressure and sound, rebuilt Ho 229 hood and instruments, expanded Crucible cellar. Includes exterior, pilot-seat and cellar comparisons. |
| [6 · Cast](reports/PART_6.md) | [133-model inventory](character_models.csv), [replacement workflow](CHARACTER_PIPELINE.md), fitted builds, first-person uniforms, measured reload grips, distance transitions and CPU-side mesh reuse on limb impacts. |
| [7 · Rides](reports/PART_7.md) | Visible bike and horse equipment, garage preview, shared upgrades, garage recovery, trample obstruction and remote seat guards. Checked road kills through wave completion. |

The F6 bot collected all five aircraft parts, powered the field, built the Ho 229, earned five echoes, claimed Totenglocke and returned to the surface without teleporting. The earlier screenshot pass separated the mine lamp from the weapon, cleared the quest strip below the weapon slots and rebuilt the mine panel with a switch, trip lights and voltmeter. It also covered field equipment and cover, church access, the Rope Well, mining machinery, bell shrines, survey signs and breach markers. The expanded mine retains the bell quest. The approach markings, lamps, machinery, panels and both upgrade stations use local art. See [the supply and route review](audit/FLOW.md).

## Decisions to try together

- Shaft III has two wide aisles with five crossings. The cart costs 250 Scrip, takes nine seconds and cools down for twenty. You can call it back empty for free. Each of the three new surface hatches costs 750 after its area opens. The width supports a bike, but the shafts remain pedestrian access.
- The Dynamo is 16 × 12 m with 4.2 m headroom, up from 10 × 8 m with 3 m above. A single fee opens both stairs. Remove the boards from the cellar side for the third exit. The Crucible still costs 5,000 Scrip, takes five seconds and holds the offer for fifteen.
- The launch chart and inn objective remain. First solid contact sets the impact point. The blast leaves a scar, with structural damage on supported targets. It does not dig a terrain crater. [Approach](reports/impact_burst_approach.png) · [Fireball](reports/impact_burst_030.png) · [Aftermath](reports/impact_burst_500.png).
- A broken Krad needs a three-second hold at the inn garage. The free tow preserves the team's purchases and parks the repaired bike on its stand. A map with no garage retains its field repair. Brakes are the fourth upgrade.
- The visible first-person outfit yields to the gun. The complete rig casts the shadow. The local crop hides during slides, prone, riding and incapacitation. The cast remains stylized. New high-detail skin atlases, models and finger animation require licensed art. No third-party downloads.
- New map and gameplay options are in [crossroads.json](../data/gravelight/crossroads.json), including rail.enabled, rail.cart and rail.lift. Existing systems keep their shared tables for compatibility, including [rocket](../data/gravelight/v2_intercept.json), [bike](../data/gravelight/motorcycle.json), [boss](../data/gravelight/bosses/totenvogel.json), [gun feel](../data/gravelight/gunfeel.json) and [fabric](../data/gravelight/zombie_materials.json) settings. Tuning is split across these resources. Change options before starting a fresh match.

## Verification and limitations

Godot 4.7.2, Windows, RTX 5090. [Final tour](reports/part7_frames.json), Vulkan Forward+, 1280 × 720 Ultra, uncapped, fixed simulation step. Rates measure completed frames per elapsed second. The separate flight test shared the machine. The initial D3D12 [baseline](baseline/frames.json) also had different camera layers and background load. Do not interpret these as an isolated speedup.

| View | FPS | p95 ms | Worst ms |
|---|---:|---:|---:|
| Inn | 82.7 | 18.82 | 23.46 |
| Airfield | 254.2 | 5.00 | 6.19 |
| Original tunnels | 90.8 | 14.19 | 16.65 |
| Shaft III | 245.9 | 5.08 | 5.81 |
| [Runway with 24](reports/part7_horde.jpg) | 113.6 | 11.32 | 42.22 |
| [Bridge with 24](reports/part7_hub_horde.jpg) | 92.7 | 13.93 | 16.29 |

- The three-bot comparison improved from 61.3 to 66.8 FPS over 65 simulated seconds. Frames above 16.67 ms fell from 1,590 to 906. Both initial runs had a 200 ms hitch. [Preparing the first formation and broken planks](reports/first_use.md) cut the observed peak to 40 ms. This last 65-second run averaged 64.6 FPS, with 1,199 frames over 16.7 ms and a 37.8 FPS 1% low. A separate 88-kill trial fell from 120.9 to 78.9 FPS. **4.7 stays open.** The isolated [material comparison](reports/part6_materials.json) measured 180.32 and 180.33 FPS. It excludes combat.
- Rocket contact fell from 104.16 to 18.87 ms in the instrumented run. The burst averaged 94.6 FPS. The initial D3D12 cellar samples fell from about 120 to 92 FPS. Later Vulkan room samples ranged from 157 to 164 FPS.
- [Final map audit](reports/part7_routes.json) connected 102 origins to 144 destinations across 22 zones with gates open. All 3,088 sampled navigation centres were supported, unoccupied and within bounds. Of 18,066 meshes inspected, 545 require visual judgment. Live [replays](reports/walker_replay.json) cleared all 45 flagged ordinary walker approaches without rescue. Another 209 segments clipped only the larger Foreman capsule in straight sweeps. Those were not each driven with a boss. Connectivity alone cannot guarantee clearance at every point. [Collision method](audit/CROSSROADS_COLLISION.md).
- The full GUT run passed 3,976 of 3,977 tests across 386 scripts. The tuning check caught a duplicate gallery limit and hardcoded values in the weapon animation section. The fix moved viewmodel settings into the existing gun-feel table and expanded the checked range. All 373 tests in the subsequent 37-script run passed, including the failed check and two new preparation tests. This was a focused rerun. The live weapon scene, map fly-through, route audit and both airfield waves also passed on the updated code.
- The two-process loopback run passed. Both sides agreed on 12 perk locations. The guest revived, bled out, spectated, respawned in round 2 and recovered the stored Kar98k. The guest also triggered the host rocket sequence, saw a zombie climb the ladder and received up to 26 concurrent zombie replicas. The launcher checks passed, including five graphics tests.
- The end-of-part airfield run cleared rounds 2 and 20 once each, including Totenross without waiting for retreat. Tests also exercised the manual flak gun and the landed gondola. The separate long flight test extended the airborne window and completed in 544 simulated seconds with two phase timer assists.
- Godot still logs light-unpairing, object and resource cleanup warnings on exit. The previous Vulkan pipeline cache was retained locally with a .bak-20261217 suffix. The launcher's optional Safe mode limits compile workers. Normal mode keeps the original worker count. Verify a first launch on each test machine.
- Audio tests used the silent driver. Real speaker balance, controller vibration, two separate PCs and extended late-round play remain hands-on checks. The console command `zombies` toggles living markers. Repeat the map suite with `tools_src/verify_crossroads.ps1` and see each part for focused scenes.

## Two-player playtest

Use a fresh Crossroads match. Default Use is F. The on-screen key follows rebinding. Swap host and guest for the second session.

### First match

- [ ] **Both** start the game with subtitles. Look for a black transition until the inn is lit, one opening line at a time, lower-left health and lower-right ammunition. Check fire, reload, swap, refill, low health and healing.
- [ ] **Host** open the console and toggle `zombies`. **Guest** hold a corner and watch the last group. Compare kills, outstanding spawns and the clear stamp. Leave a distant survivor alive for thirty seconds to check recovery.
- [ ] **Host** lead enemies past a ladder. **Guest** jump off halfway, climb again and test exit grace. Separate hits should leave time to react. Repeat at the mine links.
- [ ] Compare both first-person outfits, the other player's shadow, the 80° and wide camera views, head bob off and on, crouch, sprint, jump, climbing and the reload of a pistol, rifle, pump and machine gun. Look down during movement.
- [ ] Buy both garage and tack upgrades. Compare hardware on both screens. Try a simultaneous purchase of the same level. Ram a single walker slowly and a pair at speed. Watch Scrip and the remaining count. Try a wall at an angle and head on.
- [ ] Break the bike. Confirm that mounting fails. Have the teammate cancel the garage hold, then finish it. Check maximum HP, preserved levels, Scrip and the stand position. Try switching mounts and reconnecting after a purchase.
- [ ] Follow the road signs to the airfield, open both sides of Hangar Two, buy the control hut rifle, run the runway end and reverse against its boundary. Hold a full wave there including Totenross on round 20.

### Underground and quest run

- [ ] Split between the mine entrances. Compare gate costs and locks. Follow signs to Shaft III, the flooded sump and bunker. Run both levels, cross the trestle and lead a horde through both aisles. Shoot at solid props. Listen to footsteps, drips, distant enemies and the change in reverb.
- [ ] Use the cage and the cart. Confirm the 250 Scrip fare, free empty return and cooldown. Try rejoining with another player on a ride.
- [ ] Get Mole Rat Rum and dig with a full magazine and reserve. Verify an actual reward and the three-round renewal. Check the wall weapon, bell quest, power station and survey.
- [ ] Use different Dynamo stairs. Turn on power, upgrade for 5,000 and cover the player waiting at the machine. Open the hidden passage from the cellar and exit via the mine.
- [ ] Follow the area hint to the landing gear and gather all five parts. Inspect the Ho 229 windscreen from the ground and sightline in the cockpit. Compare a normal team run with F6 controlling the local player.
- [ ] Fly before round 14. Use the hut flak gun, aim with lead, fire and exit. Check the boss bar, hit confirmation, descent and grounded gondola. Try the airborne victory in a separate match.
- [ ] Test one strike against a roof and another at the inn. Compare the flash, delayed boom, shake, controller vibration, warning, exposure and cover at different distances. Confirm kills, scorch and extraction.

### Longer session

- [ ] Run at your normal resolution through later rounds with bots. Record round, location, resolution, quality preset and frame rate at the inn, runway and bridge. Note whether the slow frame coincides with spawning, a first dismemberment, a pickup, flight or a strike.
- [ ] Verify music under speech, low-health pulse, headshot cues and sound falloff. Check a client reconnect after opening the gates, fitting equipment and using the shuttle. Record any disagreement between host and guest.

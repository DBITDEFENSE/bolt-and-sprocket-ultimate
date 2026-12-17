# Grave Light playtest • Part 1

## Crossroads

1. **Finish a wave.** Open the console with the backtick key and enter `zombies`. Check the living count, markers through walls and arrows for enemies off screen. Try an explosive kill on the last group. The count covers living bodies only. The round also waits for queued spawns and any boss entrance or active encounter. Enter `zombies` again to hide the overlay.
2. **Hold the airfield.** Open the gate, move through both hangars and end a wave at the far end of the runway. Try round 20 there for Totenross. Watch for backtracking at the gate and hangar doors.
3. **Check the west end.** Walk beyond the pavement toward the striped markers and back up against the boundary. Before the fix, the pavement ended at x = −400 and the barrier was at x = −466. All 1,771 floor samples and 287 boundary probes were solid. The player stopped near x = −465.65 and backed away on all five lines. Navigation stayed within 0.5 m. The snow stopped at x = −475, exposing the gap to distant flight terrain and making scenery look suspended. Check the extended snow, slope and mist from foot level.
4. **Explore the mines.** Try the chapel perk, survey page, ore cart, cache seal and all five shafts. Fire into the supports, rock faces, crates and carts. Watch a pursuer go around the cart. The audit classified 4,850 bay meshes. There were 239 with existing collision, 2,618 newly covered and 1,993 pieces of trim, surface detail or separately handled art. Thin decorative details share their backing surface. The pass also seated loose signs, rock columns and the cistern drain and opened the low obstruction in the Crawl.
5. **Climb under pressure.** Let a group approach either end of a ladder. Use Jump during a climb to return to the starting landing. The climb still takes two hands. Try again and finish the climb. You should have room to move and a brief window to fight back. The protection also covers zipline exits. Falling and self-damage still apply.

## Totenvogel

Fly the jet once. The first eligible visit is round 14. A competing special round can defer it. The hut gun is on open grass west of the control hut. You can take over from a bot. The three existing crewed guns cost 4,000 Scrip each and can be operated during the airborne fight.

Hold Use (default F), aim at the lead ring and press Fire. Look for a confirmed hit and a change in the health bar. Use or Jump leaves the gun. Paid crews resume firing. Searchlights amplify damage.

Break four turrets, four engines and five gas cells to start the fall. Try destroying the gondola before touchdown for the air victory. For the ground victory, let the ship land and shoot the gondola on the grass north of the runway, near x = −300, z = 14. Clear its crew too. Finish any regular enemies still in the wave.

## Mobile boss arrivals

Test both a low room and open ground. Mobile bosses should appear near a living human where possible, with clear footing and a short route. Cover is preferred. A visible approach is allowed when no hidden spot fits. If every candidate is blocked the game retries. Paul guards the vault approach when the squad is inside. The crane, tethered engineer, console boss and scripted aircraft entrance keep their authored positions.

## Tuning

| File under `data/gravelight` | Settings | Defaults |
| --- | --- | --- |
| `rounds.json` | `stranded.repath_s`, `stranded.recover_s` | Retry at 4 s, relocate at 8 s |
| `rounds.json` | `stranded.last_count`, `stranded.seconds` | Up to 3 enemies, 30 s without contact |
| `player.json` | `enemy_hit_grace_s`, `dismount_grace_s` | 0.4 s and 1.25 s |
| `bosses/totenvogel.json` | `max_airborne_s`, `fall.seconds` | Force descent at 240 s, allow 120 s to descend |
| `rounds.json` | `boss_spawn.min_m`, `boss_spawn.max_m`, `boss_spawn.prefer_hidden` | 5–11 m, prefer hidden |

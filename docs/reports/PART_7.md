# Crossroads | Part 7

## 7.1 Require exact road kill awards and one wave ending on the final pass

Kept the swept wheel hit in motorcycle.gd and motorcycle_rules.gd. The host checks obstruction, cooldown and height before applying damage. Normal targets die at 12 m/s. Each contact takes 9% of current speed before ordinary coasting. Protected enemies keep their encounters.

Updated smoke_motorcycle.gd to require the exact two-kill award and to finish the wave with the bike. All 16 unit tests and 87 live checks passed. A 3 m/s bump removed 18.2 of 500 HP, staggered once and slowed the rider to 2.69 m/s. One fast pass killed two 5,000 HP targets for 100 Scrip. Speed fell from 15.37 to 12.69 m/s. The return pass removed the last living zombie and changed the round state to break exactly once with zero remaining.

## 7.2 Tow disabled motorcycles from the inn garage and preserve the armored frame

Crossroads allowed free field repairs even after the garage was added. motorcycle.gd now blocks field use and mounting while disabled. krad_garage.gd routes repairs via the host interaction. The counter checks range, front side, on-foot status and match phase. At zero HP the garage prompt becomes a free tow. The motorcycle returns stationary to its own stand with all purchased armor. The garage menu closes on breakdown. Repair duration uses motorcycle.json → crash.repair_s. The regular interaction system times the hold on the player's machine.

smoke_motorcycle exercised real Use input. 94 checks passed including frame meter, solid drums, loss of 18.3 versus 29.9 HP, forced dismount, field and distance rejection, half-hold cancellation, full repair and remounting. The first build exposed an unsupported time format in the prompt. The corrected test verifies the actual key and seconds. smoke_krad_garage validated a saved wreck, a stale request, a simulated remote repair, both wallets and retained level-three upgrades. A remote player in the host process does not exercise two physical PCs.

See [the garage guide](../part4_playtest.md).

## 7.3 Verify visible Krad and horse upgrades and keep riders in a single seat

The [garage at the inn](../part4_playtest.md) uses four tracks of three levels with escalating prices. Ram lowers the lethal speed from 12 to 9 m/s. Engine raises speed and acceleration up to 30% and 45%. Armor takes the frame from 100 to 205 HP. Brakes add up to 75% stopping power. Team flags preserve purchases. The live preview shows the installed parts on a rotatable Krad. Changes in 00fa7983d and b69e2373c attach matching assemblies to the bike and horse, including moving wheels, fork, reins and neck armor.

| Station | Before | Purchased |
|---|---|---|
| Motorcycle | [Stock](garage_stock.png) | [Fully fitted](garage_fitted.png) |
| Menu | [Prices](garage_menu.png) | [12 levels](garage_complete.png) |
| Tack | [Chest](tack_station.png) · [Horse](tack_before.png) | [Shoes](tack_shoes.png) · [Saddle](tack_saddle.png) · [Barding](tack_barding.png) · [Chest](tack_complete.png) |
| Rider | [Bare](tack_rider_before.png) | [Armored](tack_rider_after.png) |

The host sees a remote saddle assignment before that player's carry state. horse.gd, motorcycle.gd and krad_garage.gd now check occupied seats together. Trample tests world and door obstruction and forwards slowdown to the rider. Previously it could hit through thin walls and lose the speed penalty on the next movement update.

smoke_krad_garage passed 103 rendered checks including both mount conflicts, prices, levels, receipts, upgrade effects, rejoin and tow. smoke_horse passed 115 checks including the new thin-wall control and an open gallop. smoke_motorcycle repeated 94 checks. smoke_horse_tack confirmed the three purchase lamps, moving skin and rider views. These checks use local simulation for remote riders.

### Round and map verification

Both smoke_field_rounds waves cleared. The [route and floor report](part7_routes.json) counts paths with all doors open. It records possible collision issues separately. [Runway](part7_horde.jpg) · [Bridge](part7_hub_horde.jpg).

[Frame log](part7_frames.json) from NVIDIA GeForce RTX 5090 at 1280×720 Ultra on vulkan. Rates are throughput at fixed simulation ticks with VSync off. The longest frame includes transient stalls.

| Station | Living | FPS | p95 ms | Max ms |
|---|---:|---:|---:|---:|
| Inn | 0 | 82.7 | 18.82 | 23.456 |
| Airfield | 0 | 254.2 | 5 | 6.188 |
| Mine | 0 | 90.8 | 14.19 | 16.645 |
| Runway horde | 24 | 113.6 | 11.32 | 42.221 |
| Shaft III | 0 | 245.9 | 5.08 | 5.808 |
| Shaft III horde | 24 | 92.7 | 13.93 | 16.294 |

### Playtest together

- Buy one level of each track and inspect the fitted hardware. Attempt a simultaneous purchase on two machines. Only one person should pay for the same level.
- Drive into a group, then a solid obstacle. Compare a glancing blow with a head-on crash. Check Scrip, frame damage and speed.
- Break down away from the inn. Leave the wreck and have the other player start, cancel and repeat the tow. Reconnect and compare health, equipment, locations and Scrip.
- Fit all three tack items, ride through a pack and check that a closed barrier prevents a trample.

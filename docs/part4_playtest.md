# The Krad on Crossroads

Look for the motorcycle on its stand in front of the inn. Hold Use to mount. Forward opens the throttle, Sprint boosts, Back brakes and then reverses. Steer left or right, including at a standstill. Hold Use again or press Jump to get off. At a marked freight landing, Use takes the hoist and Jump still dismounts.

* **Road kills.** Roll into an ordinary zombie at walking speed. Look for a stagger, small damage and a drop in speed. At 12 m/s or faster an ordinary zombie should die immediately. Bosses are protected. Try a pair side by side. Check Scrip and the number left. In the automated pass two 5,000 HP victims paid 100 Scrip total, the wave count dropped by two and speed dropped from 15.37 to 12.69 m/s.
* **Collisions.** The frame starts at 100 HP. Hit a solid wall at an angle, then head on. The component of speed directed into the wall controls the cost, with impacts below 2.5 m/s ignored. The HUD shows the frame beside player health. A hard hit on the east field drums took 29.9 HP. Listen for the clang and watch for a short camera jolt.
* **Breakdown.** At zero the bike stops, releases the rider and stays disabled. Walk back to the garage counter by the inn. Hold Use for three seconds to tow the disabled bike back to its stand and repair it for free. Mount separately. On maps without a garage the fallback repair stays on the bike. Parking, returning to the stand and changing rounds do not repair it.

The Krad is the freely driven ground vehicle. The horse, scripted Sherman and jet retain their own mechanics. Tune speeds, damage and repair time in data/gravelight/motorcycle.json.

## Garage

The lit GARAGE counter stands roughly six meters east of the parked motorcycle, facing the road at (33.4, 0, -2.4). On foot, face the tools and hold Use. Select a row to purchase its next level. Damage, leaving the counter or cancelling closes the menu. The bike can be away from its stand. Purchases affect the team's Krad for the match, including after dismounting, repairs and returns to the stand.

| Track | Level 1 | Level 2 | Level 3 | Scrip by level before discounts |
| --- | --- | --- | --- | --- |
| Ram | +25%, lethal at 11 m/s | +50%, 10 m/s | +75%, 9 m/s | 750 / 1,500 / 3,000 |
| Engine speed and acceleration | +10% and +15% | +20% and +30% | +30% and +45% | 1,000 / 2,000 / 3,500 |
| Armor | 135 HP | 170 HP | 205 HP | 750 / 1,500 / 2,500 |
| Braking power | +25% | +50% | +75% | 500 / 1,000 / 1,750 |

The host checks the buyer's distance, funds and expected level. If two players try to buy the same level, only the first pays. Armor adds capacity but a disabled bike still requires a garage repair. The shop does not pause a wave.

Automated checks live in smoke_motorcycle, smoke_ride_routes and smoke_krad_garage under gravelight/tools_src. Run the garage scene with a renderer and -- --capture for front and menu images.

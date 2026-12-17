# Crossroads | Part 7

## 7.1 Require exact road kill awards and one wave ending on the final pass

Kept the swept wheel hit in motorcycle.gd and motorcycle_rules.gd. The host checks obstruction, cooldown and height before applying damage. Normal targets die at 12 m/s. Each contact takes 9% of current speed before ordinary coasting. Protected enemies keep their encounters.

Updated smoke_motorcycle.gd to require the exact two-kill award and to finish the wave with the bike. All 16 unit tests and 87 live checks passed. A 3 m/s bump removed 18.2 of 500 HP, staggered once and slowed the rider to 2.69 m/s. One fast pass killed two 5,000 HP targets for 100 Scrip. Speed fell from 15.37 to 12.69 m/s. The return pass removed the last living zombie and changed the round state to break exactly once with zero remaining.

## 7.2 Tow disabled motorcycles from the inn garage and preserve the armored frame

Crossroads allowed free field repairs even after the garage was added. motorcycle.gd now blocks field use and mounting while disabled. krad_garage.gd routes repairs via the host interaction. The counter checks range, front side, on-foot status and match phase. At zero HP the garage prompt becomes a free tow. The motorcycle returns stationary to its own stand with all purchased armor. The garage menu closes on breakdown. Repair duration uses motorcycle.json → crash.repair_s. The regular interaction system times the hold on the player's machine.

smoke_motorcycle exercised real Use input. 94 checks passed including frame meter, solid drums, loss of 18.3 versus 29.9 HP, forced dismount, field and distance rejection, half-hold cancellation, full repair and remounting. The first build exposed an unsupported time format in the prompt. The corrected test verifies the actual key and seconds. smoke_krad_garage validated a saved wreck, a stale request, a simulated remote repair, both wallets and retained level-three upgrades. A remote player in the host process does not exercise two physical PCs.

See [the garage guide](../part4_playtest.md).

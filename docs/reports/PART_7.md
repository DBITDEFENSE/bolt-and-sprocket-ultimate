# Crossroads | Part 7

## 7.1 Require exact road kill awards and one wave ending on the final pass

Kept the swept wheel hit in motorcycle.gd and motorcycle_rules.gd. The host checks obstruction, cooldown and height before applying damage. Normal targets die at 12 m/s. Each contact takes 9% of current speed before ordinary coasting. Protected enemies keep their encounters.

Updated smoke_motorcycle.gd to require the exact two-kill award and to finish the wave with the bike. All 16 unit tests and 87 live checks passed. A 3 m/s bump removed 18.2 of 500 HP, staggered once and slowed the rider to 2.69 m/s. One fast pass killed two 5,000 HP targets for 100 Scrip. Speed fell from 15.37 to 12.69 m/s. The return pass removed the last living zombie and changed the round state to break exactly once with zero remaining.

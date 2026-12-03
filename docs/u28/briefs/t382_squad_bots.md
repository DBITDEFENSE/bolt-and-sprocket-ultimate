# Brief T-382: smarter squad bots (the owner's list, item 2)

"No more standing under a tonic machine that is on another floor, and reliable use of the workbench."

Read `docs/BOT_AI.md`, `gravelight/bots/` (the brain, the planner, the economy: `data/gravelight/ai/economy.json`),
DECISIONS for `smoke_bots_shop_m0` (about line 918: "no squad bot did 'bench'", 1 pass in 3, known since November).

1. **The machine on another floor.** Reproduce first: find where a bot decides it has arrived at a tonic machine
   (and any other shop: wall-buys, the Crucible, the Armorer's Bench, the crate). A flat distance or a navmesh
   target that ignores height lets it stand below or above the machine. Fix by rule for every shop, not only tonics:
   arrival needs the same floor (height within reach and a walkable path to the use point), and a bot that cannot
   reach gives the target up for a while and says why in its plan line. Check each map that has storeys (the Inn's
   attic and cellar, Kaltenbrunn, any other): list every shop whose use point sits over or under another walkable
   floor and show a bot reaches each from the floor below and above.
2. **The workbench, reliably.** Today the bench is the bots' last choice (`only_in_break`, `keep_scrip` 1500, value
   0.6) and the smoke that waits for it passes one run in three. Find out why a bot with the Scrip and a break does
   not go (the numbers, the walk, the use, being interrupted) and make it dependable: a bot that can afford a useful
   attachment and has a quiet moment fits it. Do not make bots rich or reckless: the round-9 Scrip and downs per
   round of a 4-bot run must stay within 10 % of before (use the soak tool the earlier updates used; 6 runs a side,
   capped rounds; say the cap).
3. `smoke_bots_shop_m0` passes 5 runs of 5 at the end, on its merits (do not loosen it).

Numbers: before and after for (1) and (2); the soak table. Tests `test_u28_bots.gd`; keep `test_bot_*`,
`smoke_bots_*`, `smoke_botmode` green. Files: `gravelight/bots/**`, `data/gravelight/ai/**`, your tests and tools.

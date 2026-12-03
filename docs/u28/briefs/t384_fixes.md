# Brief T-384: wall-buys, Jakub's breakout, the power lights (the owner's list, items 7, 8 and 10)

- **7. "The FG 42, the Mosin-Nagant, the Bren and the Sten only come out of the Requisition Crate today."** Read the
  wall-buy audit (DECISIONS, the Maps 1-2 production pass) for how prices and places were chosen. Give each of the
  four a wall-buy on the maps where it fits the place and the curve (not every gun on every map; say which and
  why), with the chalk outline, the price and ammo price by the existing rule, bots able to buy them, the minimap
  and the wiki data. No real-world maker's names in player-facing text.
- **8. "A relief patrol can shoot the zombie at his cage before he reaches it. His moment with the coal shovel
  should play every time."** Jakub is a person and a hero. Find how the breakout is staged (`[jakub] caged /
  breakout / burst / kill / waiting` in the log; `smoke_jakub`) and every way the zombie can be taken from him:
  patrols, squad bots, the player, companions, the tank, explosions, fire. Protect the moment by staging, not by
  an invulnerable zombie nobody can explain: the one that comes for the cage is his (others do not target it, shots
  at it from friends are held or pass, a player who shoots it anyway gets a clean rule you choose and write down),
  and if it is lost anyway another comes. Show it: 20 seeded breakouts with a patrol at the cage, the shovel kill
  plays 20 times.
- **10. "Lights that belong to the power can stay lit when a map loads after one where the power was on."** State
  that outlives the map: find it (a static, an autoload, a group), fix it at the root, and look for the same
  mistake in the other things the power drives (machines' glow, the doors, sounds, the minimap's marks). A test that
  loads a map with the power on, then another fresh, and reads every power light.

Tests `test_u28_wallbuys.gd`, `test_u28_jakub.gd`, `test_u28_power.gd`; `smoke_jakub`, the maps' smokes and
`smoke_bots_shop_*` stay green. Do not edit `gravelight/bots/` (T-382) or the Crucible and tonic places (T-383).

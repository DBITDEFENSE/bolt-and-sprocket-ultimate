# UPDATE 28, T-384: the power lights, Jakub's breakout, four new wall guns (the owner's list, items 10, 8 and 7)

Branch `u28-4-fixes`. Brief: `docs/u28/briefs/t384_fixes.md`. Order of work: power lights, Jakub, wall-buys.

## DECISIONS paragraph (for docs/DECISIONS.md)

**T-384, 2026-12-03, UPDATE 28 items 10, 8 and 7.** **Power lights (10):** the state that outlived the map was the
`GameState` autoload (`power_on`, the power flags). A map's children are ready before its root, so every lever lamp,
tonic machine panel, powered door lamp, the jukebox and Kranich's cabin read the last map's `power_on` in their own
`_ready` before `MapRoot._ready` reset it, and kept that look until the next power event. Measured on three hops
(Kaltenbrunn to Crossroads, Crossroads to Totenhafen, Fernflug I to II): every tonic panel lit (11/11, 6/6, 8/8),
the powered doors green, the lever's EIN lamp lit, the Kranich cabin `powered` and its 50 lamps at full power. Fix at
the root: `MapRoot._enter_tree` resets the match state (`GameState.reset_match`) before any child is ready, and
`_ready` still resets as before. The baked power lights were already dark (the switch handles them), and the minimap
reads `GameState` live, so neither needed a change. **Jakub (8):** before, a relief patrol at the cage killed his
zombie in 16 of 20 seeded breakouts (5 to 16 shots, about 4 s in). It is now staged: the zombie that comes for his
cage carries `Zombie.reserved_for` (his player). Hits from friends (squad bots, companions, relief soldiers, the
tank, traps and fire with no human owner, `by_player` 0 or a bot id) pass through it and are counted
(`held_hits`). The relief patrols leave it out of their sight list (`ReliefSquad.without_reserved`) and the inn's
survivors skip it. **The clean rule for a human: a human player's hit counts.** If a human kills it, or it is lost
any other way before his shovel, another comes through the coal window 2 s later (up to 3 times; then the old
fallback, the hinge gives to his shoulder). The reservation clears when his moment ends and when the zombie returns
to the pool. Twenty seeded breakouts with a 3 to 6 man patrol at the cage: the shovel kill plays 20/20, 1360
friends' hits held, 0 hp lost, and the patrol never had the zombie in its list. Bots still aim at it (their hits
pass): `gravelight/bots/` belongs to T-382, so the one-line filter is left for the lead. **Wall guns (7):** each of
the four crate-only guns hangs on one wall, on the map whose story and price curve fit it, not on every map. Prices
come from the bot tier curve (`ai/economy.json` `weapon_tiers`) between the wall guns on either side; ammo is half
by the existing rule. **Sten 900** (tier 3.1, between the Gewehr 43 at 900 and the MP40 at 1000) in the Crossroads
Inn's Old Cellar barrel vault (the partisans' drop gun; Map 0's only cheap automatic before the MP40 upstairs).
**Mosin-Nagant 300** (tier 1.3, between the Kar98k at 200 and the Garand at 600) on Kaltenbrunn's Rail Yard west wall
(the wagons from the eastern line; an early bolt gun in a zone with no rifle). **Bren 1800** (tier 4.4, the BAR's
tier and price) on Totenhafen's Pen Hall west wall (the British commandos' raid on the pens; a late-zone LMG).
**FG 42 1500** (tier 4.3, between the STG-44 at 1200 and the BAR at 1800) in Werk Thalbach's wind tunnel hall (a
Luftwaffe works; the paratroopers' trial rifle). Spots were picked by a probe that runs the T-227 rule on the built
scene: wall flat behind the board, nothing in the window in front, 2.4 m clear of every interactable and zombie
window, at least 8 m from the Crucible (none near T-383's places), standing room on the navmesh. Each spot is
patched into the scene and added to its generator's table, so a regeneration builds the same node. The Sten first
went on the vault's south wall and was moved to the north wall: its board ended 0.15 m from the corner of the
installers' breach passage, a wall that changes when the breach opens. **Found on the way:** `smoke_jakub` failed its
"no tonic while the machines are shut away" check (not caused by this section): `PerkLayout.scene_spot_rows`, which
`seed_where` uses to pin a deal for a smoke, read every node with a `spot_id` from the packed scene, and since T-295
Map 0's five Ho 229 part stands (`af_ho_*`) carry one. It shuffled over 23 spots while the live map deals over 18, so
the pinned seed dealt machines into the taproom and the Old Cellar. It now reads perk spot nodes only (the script
path); the same mismatch would have hit `play_ledger`, `play_marks` and `smoke_marks` on Map 0.

## What was built

| Item | Files |
|---|---|
| 10 power | `gravelight/maps/map_root.gd` (`_enter_tree` resets the match); `gravelight/tests/unit/test_u28_power.gd`; `gravelight/tools_src/smoke_u28_power_carry.gd/.tscn` |
| 8 Jakub | `gravelight/enemies/zombie.gd` (`reserved_for`, `held_hits`, `is_reserved()`, `reserved_hit_counts()`, reset in `_cq_reset`); `gravelight/world/jakub_companion.gd` (reserve, release, `lost_rule`, the replacement); `gravelight/world/relief_squad.gd` (`without_reserved`); `gravelight/world/inn_opening/inn_survivor.gd` (skip it); `data/gravelight/companion_jakub.json` (`breakout.replace_max`, `breakout.replace_delay_s`); `gravelight/tests/unit/test_u28_jakub.gd`; `gravelight/tools_src/smoke_u28_jakub_breakouts.gd/.tscn` |
| smoke_jakub's pinned deal | `gravelight/world/perk_layout.gd` (`scene_spot_rows`: perk spot nodes only, `PERK_SPOT_SCRIPT`); guard test in `test_u28_jakub.gd` |
| 7 wall guns | `data/gravelight/weapons.json` (`wall_price` of fg42, mosin_nagant, bren, sten); the four scenes (`WallBuy_<id>`, plus `BuyLight_<id>` on Maps 0 and 1 like their other buys); `gen_map00/01/02.gd`, `gen_map04a.gd` (the rows); `data/gravelight/map02.json`, `map04a.json` (`wall_buys`); `docs/gravelight/PERKS_LORE.md` + `data/gravelight/machine_lore.json` (chalk lines, the Thalbach chalk entry's gun list); `data/maps/<id>/mapdata.json` (POIs refreshed); `docs/gravelight/WEAPONS.md` (tables); `gravelight/tests/unit/test_u28_wallbuys.gd`; `gravelight/tools_src/probe_u28_wallbuy_spots.gd/.tscn` (dev probe); `gravelight/tools_src/refresh_mapdata_pois.gd` (now keeps off the owner's profile) |

## Decisions taken on the way

1. **Reset in `_enter_tree`, not a fix in each reader.** Every power reader does the right thing with the state it
   is given; the state was wrong when they read it. One reset before the children fixes all of them and any new one.
   `_ready` keeps its reset, so the order of everything after the children is unchanged.
2. **Not a test of the lights alone.** The baked power lights were already dark on a fresh map (the switch turns them
   on); the visible bug was the other readers. The smoke reads all of them: the power lights, `GameState`, the
   lever's prompt and AUS lamp, the tonic panels, the powered doors, every node with `powered`, the Kranich lamps.
3. **Jakub: staging, not invulnerability.** A friend's hit passes (no blood, no hit mark, no damage) and is counted;
   the zombie is not "immortal", it just is not theirs. A human's hit always counts, because a player who aims at a
   zombie and sees nothing happen would feel the game is broken; instead the story recovers: another comes for him.
   Player bot mode (F6) counts as human, since the person at the keyboard chose it.
4. **Who counts as human:** `by_player` is in `GameState.player_ids` and not in `GameState.bot_ids`, or it is his own
   id. Everything with `by_player` 0 (relief soldiers, the tank, traps, unowned fire, explosions from barrels) passes.
5. **The replacement cap is 3**, then the old path (the hinge gives to his shoulder), so the breakout can never hang.
6. **Wall guns: one map each.** Every map already has 7 to 10 wall guns; putting four more on each would flatten the
   maps' identities and their price ladders. Each gun went where its story already is (British drops for the
   partisans at the inn, the eastern line's wagons at Kaltenbrunn, the commandos at the pens, a Luftwaffe works).
7. **Not on Maps 4b, 4c, 4d:** Kranich (a ship) and Mondlicht have no wall for a long gun that is not already taken
   or near the Crucible, and Groom Lake is T-383's place this update. The FG 42 on 4a serves the Fernflug campaign.
8. **Prices from the tier curve,** so bots value them the same way they value the guns around them. The Sten costs
   the same as the Gewehr 43 (900): its tier sits between the Gewehr 43 and the MP40 (1000). Both 900 guns hang in the
   Old Cellar's barrel vault, the rifle on the west wall and the submachine gun on the north wall, so the cellar offers
   a choice of kind at one price.
9. **Hand-patched scenes plus generator rows** instead of regenerating the maps (a regeneration of Maps 0 to 4a would
   rebake navmesh and touch other workers' areas). The bracket lamp the generators draw over each chalk comes with the
   next regeneration; until then the Maps 0 and 1 buys have their BuyLight omni, and Maps 2 and 4a buys (whose
   generators add no light) have the chalk board's own look, like their neighbours.
10. **Lore lines patched into `machine_lore.json` by hand** as well as written in `PERKS_LORE.md`: rebuilding with
    `tools/build_perk_lore.py` drops entries that were added to the json by hand earlier (Map 0's `chalk.bar` and
    `chalk.frag`, Map 1's `perk.skyhook_sekt`) and changes a line in `perk_lore.json`. Left as is; noted below.
11. **The game's own names stay** (Sten Mk II, Mosin-Nagant M91/30, Bren Mk II, FG 42). No maker or factory names were
    added; the chalk lines use "Beutewaffe (brit.)" / "(sowj.)" like the existing American ones.

## Numbers

| What | Before | After |
|---|---|---|
| Power hop Kaltenbrunn -> Crossroads: tonic panels lit on the fresh map | 11 / 11 | 0 |
| Power hop Crossroads -> Totenhafen: tonic panels lit | 6 / 6 | 0 |
| Power hop Fernflug I -> II: tonic panels lit / Kranich cabin lamps at full power | 8 / 8, 50 / 50 | 0, 0 |
| Powered doors green, lever EIN lamp lit on a fresh map | yes (every hop) | no |
| `test_u28_power` with the fix taken out | 8 asserts fail | 2 / 2 pass |
| Jakub: shovel kill in 20 seeded breakouts with a patrol at the cage | 4 / 20 | 20 / 20 |
| Jakub: patrol shots at his zombie per breakout | 5 to 16 | 0 |
| Jakub: friends' hits held over 20 breakouts / hp lost | — | 1360 / 0 |
| Jakub: a human kills his zombie | (breakout ended without the shovel) | another comes 2 s later, shovel kill plays (12.1 s) |
| Wall guns on walls | 0 of the 4 | 4 (one map each) |

| Gun | Map, zone, wall | Price | Ammo | Tier (bots) |
|---|---|---|---|---|
| Sten Mk II | Map 0 Crossroads Inn, `OLD_CELLAR` barrel vault, north wall (18.93, -1.7, 0.19) | 900 | 450 | 3.1 |
| Mosin-Nagant M91/30 | Map 1 Kaltenbrunn, `B_RAILYARD`, west wall (40.19, 1.5, 29.07) | 300 | 150 | 1.3 |
| Bren Mk II | Map 2 Totenhafen, `D_PENHALL`, west wall (-19.81, 1.5, 42.52) | 1800 | 900 | 4.4 |
| FG 42 | Map 4a Werk Thalbach, `F_WINDKANAL`, north wall (22.25, 1.5, 117.81) | 1500 | 750 | 4.3 |

Upgraded ammo from the wall stays 4500 for all.

## Tests and smokes run

All headless on Windows (`--headless --audio-driver Dummy`), one Godot at a time, while other workers ran theirs.

| Run | Result |
|---|---|
| `test_u28_power` | 2 / 2 (8 asserts fail with the fix taken out) |
| `test_u28_jakub` | 5 / 5 |
| `test_u28_wallbuys` | 7 / 7 (prices, ammo half, tier curve, bots want them, each on its own map only, chalk + json + minimap, chalk outline and gun on the board, no maker names) |
| `test_machine_lore`, `test_mapdata`, `test_map02_data`, `test_map04a_data`, `test_weapons`, `test_map04_bots`, `test_old_cellar`, `test_map_state` | all pass |
| `test_map02_edges` | 3 / 3 after its count went from nine to ten buys (the Bren) |
| `test_perk_layout`, `test_map01_detail`, `test_map02_detail`, `test_map04_perk_spots`, `test_rocket_man` | all pass (after the `scene_spot_rows` fix) |
| `check_scripts` | 1311 scripts, 0 failed |
| `smoke_u28_power_carry` | PASS (three hops; FAIL on all three before the fix) |
| `smoke_u28_jakub_breakouts` | PASS: 20 / 20 shovel kills with a patrol, the human-kill case brings another |
| `smoke_jakub` | PASS (rerun after the `scene_spot_rows` fix; the first run failed the tonic check, cause above) |
| `smoke_map00`, `_alive`, `_cellar_bay`, `_loop` | PASS |
| `smoke_map01`, `_opening`, `_perks`, `_reactive`, `_sherman`, `_survivors`, `_systems`, `_tower`, `_world` | PASS |
| `smoke_map02`, `_art`, `_opening`, `_survivors`, `_world` | PASS |
| `smoke_map04a`, `smoke_map04a_world` | PASS |
| `smoke_bots_shop` (Kaltenbrunn) | PASS |
| `smoke_bots_shop_m0` (Crossroads) | FAIL twice, "no squad bot did 'bench'" (once under load, once alone). **Pre-existing:** the UPDATE 25 lead's run on 2026-12-01 (`.wt/u23/.smoke_logs/u25_lead`) failed the same way before any T-384 change, and no bot bought a wall gun in either of my runs, so the new Sten is not drawing them off. The bench errand is bot code (`gravelight/bots/`, T-382). |

The spot probe (`probe_u28_wallbuy_spots`) passed all four final spots (and the Sten's earlier one, moved for the
breach corner). `refresh_mapdata_pois` added one wall-buy POI per map and changed nothing else.

## Not done / limits

- **`perk_layout.gd` sits next to T-383's area** (the tonic machines). The change is in the shared reading helper
  `scene_spot_rows` only, not in any machine's place or the deal's rules; the lead should merge it with T-383 in mind.
- **Bots aim at Jakub's zombie** (their hits pass, so no harm, but they waste shots). The filter belongs in
  `gravelight/bots/bot_perception.gd` `targetable(z)` (T-382's area): add `and not z.is_reserved()`. For the lead.
- **The bracket lamp mesh over the four new chalks** comes only with a regeneration of each map (the rows are in the
  generators). Maps 0 and 1 have the BuyLight omni now.
- **`tools/build_perk_lore.py` is out of step with `machine_lore.json`** (hand-added entries the doc lacks). Not fixed
  here; running it would drop three entries.
- **The breakout's 20/20 is with a relief patrol**; squad bots and the tank are covered by the same held-hit rule and
  the unit test, not by a separate 20-run smoke.
- The four guns stay in the Requisition Crate at their old weights.
- **`smoke_bots_shop_m0` stays red** ("no squad bot did 'bench'"), as before this section (see the tests); for T-382.

## What only the owner can do

- Look at the four new chalks in a rendered run (Map 0 barrel vault, Kaltenbrunn rail yard west wall, Totenhafen pen
  hall west wall, Thalbach wind tunnel hall) and say if a spot or price should move.
- Play one Jakub breakout with friends shooting: the zombie should shrug off their shots and die to his shovel; shoot
  it yourself once to see another come.
- Load a map after one with the power on and check the tonic machines and doors start dark.

Everything above was checked headless only (unit tests, smokes, the spot probe's ray and navmesh checks). No frame of
the new chalks, of the breakout or of the power lights was rendered.

## Wiki

**Wall guns (Field Manual, Weapons).** Four guns that used to come only from the Requisition Crate now also hang on
one wall each: the Sten Mk II in the Crossroads Inn's Old Cellar (900, ammo 450), the Mosin-Nagant M91/30 in
Kaltenbrunn's Rail Yard (300, ammo 150), the Bren Mk II in Totenhafen's Pen Hall (1800, ammo 900) and the FG 42 in
Werk Thalbach's wind tunnel hall (1500, ammo 750). Upgraded ammo from the wall is 4500 as for every gun. They are
still in the crate. (Generator: read prices from `data/gravelight/weapons.json` `wall_price`, the ammo fraction from
`economy.json` `wallbuy_ammo_fraction`, places from `data/maps/<id>/mapdata.json` POIs of type `wall_buy`.)

**Jakub's breakout (Field Manual, Companions).** The zombie that breaks into Jakub's coal room is his: your squad's
bots, relief soldiers, the tank and traps cannot harm it. Your own shots can; if you take it from him, another comes
through the coal window and his shovel finishes it.

**The power (Field Manual, Maps).** Every map starts with its power off, whatever happened on the map before.

## Morning report lines

- Power lights and everything the power drives (tonic machines, doors, the lever, the Kranich cabin) now start dark on every map, whatever the map before did.
- Jakub's coal-shovel kill now plays every time: friends cannot take his zombie; if you shoot it yourself, another comes for him (20 of 20 seeded breakouts, was 4 of 20).
- New wall guns: Sten at the Inn's Old Cellar (900), Mosin-Nagant at Kaltenbrunn's Rail Yard (300), Bren at Totenhafen's Pen Hall (1800), FG 42 at Werk Thalbach's wind tunnel (1500).

Five settings to tweak first:

1. `data/gravelight/weapons.json` `weapons.sten.wall_price` (900)
2. `data/gravelight/weapons.json` `weapons.mosin_nagant.wall_price` (300)
3. `data/gravelight/weapons.json` `weapons.fg42.wall_price` (1500) / `weapons.bren.wall_price` (1800)
4. `data/gravelight/companion_jakub.json` `breakout.replace_max` (3)
5. `data/gravelight/companion_jakub.json` `breakout.replace_delay_s` (2.0)

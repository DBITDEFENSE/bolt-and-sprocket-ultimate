# Gravelight audit | 13 December 2026

## The project split

The GitHub repository is [DBITDEFENSE/gravelight](https://github.com/DBITDEFENSE/gravelight). The game boots into CLAUDE ZOMBIES. The independent Bolt & Sprocket project holds the four planets, menus, tests, maps, voices, browser reference and source tools. All 1,355 paths removed from the combined project have counterparts in the separate folder. Neither game needs the other game's scenes to launch.

The local Gravelight checkout is a linked Git worktree. Keep the earlier checkout while it owns the shared Git directory and other worktrees. Bolt & Sprocket has a separate local repository. No release or installer was published.

## Crossroads Inn walkthrough

* Look for the lit ladder on the side of the church nave. The organ gallery has a solid deck, rails and a return climb. The first human arrival wakes the Foreman once per match. When everyone leaves, he follows into the aisle. The minimap now includes the loft and ladder.
* Enter the Deep at the well or ossuary, or open the west arch. Ring the **Drowned Bell** at the chapel altar. Use the Pump Hall switch and ring the Sidings bell. Five underground kills after the first bell supply the echoes. Breaking the Cache seal also qualifies. The original switch activation counts through later power trips.
* Descend the last shaft and hold Interact at the lower bell. Each human can claim Totenglocke once per match. With a full inventory it replaces the held item. Owning the weapon already refills its current version. The ritual leaves escape routes, perks and the original story available.
* The host validates distance and quest order. The flags share progress across the squad. The automated run simulates kill events and moves players to the landings, then uses the actual interactions, travel, floor collision and inventory code.

## Presentation and reliability

* Openings in the underground slabs match the shafts. The lift and winze covers open for the climber. The baked surface entrances still use a brief transition across solid geometry. A down during a climb returns the body to a landing.
* The active floor stays visible down long passages. Junction signs, room names, water, timber, salt deposits and room reverb distinguish the levels. Surface labels no longer appear through the ceilings.
* A deliberate Nachtmahr drop samples the ground and rescue paths before choosing a drift. The regression puts a roof at the original drop point. Mid-flight rescues keep their momentum.
* The model material uses filtered grain, brushed highlights, a cool reflection in dim rooms and narrower violet and amber upgrade veins. Local axes are part of the material cache key. Cached character vertices are copied before fitting outfits.
* Other fixes cover deferred lighting and audio callbacks, unsupported fog in Compatibility, challenge timing, test navigation synchronization, hint parsing and the launcher news check.

## Crossroads follow-up

The west mine seal no longer shares a collision box with a wine rack. The lager barrels and their collider moved together to make space on the way to the dynamo. A pair of yard drifts used to extend through the ceiling over this route. The map art test now checks the baked snow vertices against five cellar ceilings. The ground map and cellar map reflect the new layout. The underground map keeps its generated floor images when perk locations change and includes the chapel machine.

Hangar 1 has a service lane behind the aircraft. The hoist and painted lane in Hangar 2 mark the engine pickup. The airfield smoke check tests the aisles, retrieves all five parts and verifies that an enemy can reach the field from the woods.

Zombie gait, flinch, idle and death animation changes share the existing skeleton. The host sends its attack choice to clients and commits to the strike direction during windup. A sidestep can now avoid a rush. Full gore reuses the particle pool for short limb effects. The other gore settings keep their existing limits.

All 3,826 tests in the full run passed across 363 scripts. The focused run passed all 198 tests. After the final ceiling and hose changes, 31 map tests passed including the new snow check. Cellar, airfield, Deep and zombie animation smoke scenes passed. The headless engine still reports resource cleanup warnings at shutdown. The [gameplay trailer](CROSSROADS_REEL.md) uses staged in-engine scenes on a virtual display in Compatibility mode. Forward+ performance and two-machine co-op remain unverified.

## Earlier split and Deep verification

Godot 4.7.2 on Windows. The last single-process run passed 3,822 of 3,824 tests. The lobby callback and tower path checks passed in focused reruns. After fixes all 363 files ran in four batches, with 753, 1,087, 1,221 and 763 passes. The four batches cover the same 3,824 tests. The headless renderer still reports resource cleanup warnings on exit.

* Script load checks passed for 1,466 Gravelight scripts and 231 Bolt & Sprocket scripts.
* Bolt & Sprocket passed 277 tests. The four planet smokes, arsenal and bosses passed.
* Gravelight smoke scenes passed for menus, the inn loop, ladders, the choir loft and the Deep. The latter checks both entrances with a bot, hatch covers, ritual order, both routes to the reward, individual claims and interrupted climbs.
* The launcher checks passed. The minimap was rebaked. Offscreen OpenGL captures in morning/screenshots/gravelight cover the loft, chapel, galleries, rail line, bottom and model materials. The captures are development views taken before the final lighting and prop adjustments.
* The final inn and church smokes were repeated after the lighting pass. Another 38 focused tests passed after the hint fix. Remaining hardware checks include Forward+ performance, the timing of the scare and a live multi-machine co-op run. The earlier intermittent post-revive snatch miss remains unconfirmed.

Run these from the project root with Godot 4.7.2 on PATH.

~~~sh
godot --headless --audio-driver Dummy --path . --script res://tools_src/check_scripts.gd
godot --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_u36_deep.tscn
godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://gravelight/tools_src/smoke_choir.tscn
node launcher/tests/check.js
~~~

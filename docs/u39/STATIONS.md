# Station Square | 18 December 2026

[24-second gameplay film](../../launcher/media/merge/T-552.mp4) | [Travel instructions](wiki.md#getting-to-kaltenbrunn) | [Authoring](../WORLD_LINKS.md#station-plots-and-mine-access) | [Decisions T-552 through T-556](../DECISIONS.md)

## Find a departure

Use the joined Inn start. Open **Out Front**, circle the building and head south for the illuminated clock tower. The station square has a parcels office, benches, luggage, a covered ticket gate and a departure board. The lane past the parcels office reconnects behind the square. Use the signs on the east side for the motorcycle or **Shaft 02**. The pause map carries both station names, footprints, rail emblems and the public mine connections.

At the Minehead the return lever previously overlapped the ore cart at the north wall. The narrow space between the cart and the freight gate fits a cantilevered shelter. The ticket is now at (214.55, 0, 150.8) in joined coordinates. Its arrival pad is (214.55, 0, 152.7). The board follows the live train, including boarding, transit, empty recall and turnaround time. Both express fares and the underground ore train rules are unchanged.

## In-game comparisons

| Location | Before | After |
|---|---|---|
| Inn Station | ![Before](../../morning/screenshots/u39/stations/before-depot.jpg) | ![After](../../morning/screenshots/u39/stations/after-depot.jpg) |
| Departure board | ![Before](../../morning/screenshots/u39/stations/before-platform.jpg) | ![After](../../morning/screenshots/u39/stations/after-platform.jpg) |
| Minehead Station | ![Before](../../morning/screenshots/u39/stations/before-minehead.jpg) | ![After](../../morning/screenshots/u39/stations/after-minehead.jpg) |
| Gate shaft | ![Before](../../morning/screenshots/u39/stations/before-shaft.jpg) | ![After](../../morning/screenshots/u39/stations/after-shaft.jpg) |
| Airfield shaft | ![Before](../../morning/screenshots/u39/stations/before-strip.jpg) | ![After](../../morning/screenshots/u39/stations/after-strip.jpg) |
| Launch shaft | ![Before](../../morning/screenshots/u39/stations/before-launch.jpg) | ![After](../../morning/screenshots/u39/stations/after-launch.jpg) |
| Well | ![Before](../../morning/screenshots/u39/stations/before-well.jpg) | ![After](../../morning/screenshots/u39/stations/after-well.jpg) |
| Salt Chapel stairs | ![Before](../../morning/screenshots/u39/stations/before-stairs.jpg) | ![After](../../morning/screenshots/u39/stations/after-stairs.jpg) |
| Salt Chapel lift | ![Before](../../morning/screenshots/u39/stations/before-lift.jpg) | ![After](../../morning/screenshots/u39/stations/after-lift.jpg) |

The shots follow the same approaches. The ticket and station camera were shifted to clear the ore cart and signpost. The smoke hides map pins for the artwork views. The first captures predate that adjustment.

[Cellar hatch](../../morning/screenshots/u39/stations/after-cellar.jpg) | [Ossuary](../../morning/screenshots/u39/stations/after-crypt.jpg)

### The way back up

The first Gate placard faced a rock wall. The two new boards face the actual approaches. These are in-game views at eye height with mine power off.

| Gate from the west | Gate from the east |
|---|---|
| ![West](../../morning/screenshots/u39/stations/after-gallery.jpg) | ![East](../../morning/screenshots/u39/stations/after-galleryeast.jpg) |
| **Airfield** | **Inn well** |
| ![Airfield](../../morning/screenshots/u39/stations/after-stripbelow.jpg) | ![Well](../../morning/screenshots/u39/stations/after-wellbelow.jpg) |

## Engineering checks

The station furniture has simple blockers. Match-local navigation cuts cover the existing, breached and valley meshes. The first pass found that the valley uses nested navigation regions. It also left thin mesh fragments at the back of the office. The audit now checks horizontal clearance at every new obstacle, all four dismounts at each end, low and high ticket sightlines and six paths through the forecourt. Gameplay and navigation use the underlying Grounds and Minehead zones as before.

Use the rendered smoke with `--fixed-fps 60 --resolution 1280x720` and `-- --shots --film` to capture the five sequences. Run `tools/trailer/station_square.py` with the project Python environment. The film uses real gameplay geometry. Its fixed capture rate is not a performance benchmark.

### Results on Godot 4.7.2

- 98 focused GUT tests passed across 22 scripts, including the quest guard, asset licences, map data and both directions of timetable status. GUT reported 53 orphan nodes and an existing numeric type warning in the armour test.
- Passed the station and approach audits, player and bot express rides, two-peer express crossing, both motorcycle runs, hatch unlocks, mine collision and zombie pursuit through the shafts. The bridge wave ended at zero with no falls or rescue warps.
- The launcher checks passed. The 24-second trailer uses five rendered takes. Its files and source credits are in the launcher tree.
- Rendered tests completed, then Godot logged renderer and object cleanup issues on exit. The baseline capture also logged teardown errors. These checks do not establish long-session performance.
- The parcels office is a sealed frontage. The clock hands are decorative. Use the ticket boards for live service information.

## Ethan and Devin

- In a normal round, find the ticket from the Inn with automatic directions turned off. Check the clock and departure sign at night.
- Approach the Minehead from the road, call an empty train and have the second player join during the countdown.
- Lead a crowd through both sides of the square, leaving the motorcycle lane free.
- Take each surface hatch down and return with the power off. Confirm the lettering remains readable while moving. Check the cellar lid as it opens.
- Play a longer split-squad run. A full four-human session and a late-round frame-time comparison still need testing.

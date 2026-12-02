# T-371: the two UPDATE 27 trailers

## DECISIONS paragraph
T-371 (UPDATE 27 section 11, trailers): two in-engine trailers cut the way UPDATE 25's was (T-359a): one tool scene,
`gravelight/tools_src/u27_trailer.gd/.tscn` (`--trailer=takedowns|jet`, `--beats=a,b`), drives the real game through
scripted beats in a single off-screen, silent `--write-movie --fixed-fps 60` run (the game's own sound in the movie, Music and VO
buses muted, subtitles off, the GOD MODE line and every Label3D hidden), printing `[trailer] BEGIN/END <beat> frame N`; `tools/u27_trailer.py
<name> [--cut] [--record]` records, encodes (CRF 16 + AAC) and cuts with ffmpeg from those lines: a 2.5 s title card (the menu wordmark
CLAUDE ZOMBIES, "FINISH HIM, THEN FLY", the trailer's line), the beats with a plain-words lower third each, a 3 s end card. Sheets
(a frame a second) next to the videos. A third trailer (the airship) is a row in `BEATS` (gd) and `TRAILERS` (py) plus `_beat_<name>` functions.
Nothing in the game changed.

## Re-running
```
python -I tools/u27_trailer.py takedowns      # about 4 min; one Godot at a time
python -I tools/u27_trailer.py jet            # about 9 min
python -I tools/u27_trailer.py jet --cut      # only re-cut the existing take (morning/screenshots/u27/trailer/takes/jet.mp4 + jet.log)
```
Output (git-ignored, copied to the main checkout's `morning/screenshots/u27/trailer/`): `u27_takedowns_trailer.mp4`,
`u27_jet_trailer.mp4` (1920x1080, 60 fps, H.264 + AAC) and `..._sheet.png` (the sheets are committed). The movie writer records at the
project's 1920x1080 whatever `--resolution` says. Do not run it with another Godot rendering.

## Takedowns (about 20 s)
Gun Feel Gym, the real key (`takedown`, the game's own pick) on the takedown dummies, first-person with the game's HUD; the held direction
picks the style as for a player.
| beat | what | move that played |
|---|---|---|
| knife | the crippled dummy (crawler), knife | knife_low |
| gun | td_open from the front, M1911 | gun_pistol |
| hands | td_back (back turned), hold sideways | hands_neck |
| wall | td_wall, the game's own "cinematic" takedown camera | world_wall |
| chain | the row of five, the key pressed whenever a body is open | knife_back, gun_pistol, hands_neck, gun_pistol, gun_pistol (5 links) |

## The easier jet (about 29 s)
Map 0 at noon, the jet's own HUD (the map's other HUD layers hidden), Easy: `JetTestPilot` in easy mode points and works the throttle
keys only; the jet is placed for each beat (the cut hides it).
| beat | what |
|---|---|
| takeoff, liftoff | take-off roll on the long runway, throttle held and the nose pointed; wheels up after 4.4 s |
| demon | a demon formed in front, shot down with the cannon (chase view) |
| missile | the lock ring closes, the missile flies, the demon bursts (chase view) |
| bomb | the bomb view (toward the yard's dead) and the drop: "BOMBS: HITS 2 KILLS" |
| rocket | the Wiederkehr rocket lifts and is shot down |
| land | the auto-land key on a long final, hands off, touchdown |

## The Totenvogel trailer (29.0 s): `python -I tools/u27_trailer.py totenvogel` (about 9 min)
Map 0, two bots, the encounter started with `TotenvogelEncounter.start_now()` and phases jumped with `jump_to_phase`; the boss bar stays, the
other HUD layers are hidden; the jet is bailed out before each witness-camera beat. Title line "THE TOTENVOGEL".
| beat | what | caption |
|---|---|---|
| arrival | field camera, long lens: the ship out of the cloud, the title card and the bar (day) | none |
| engine | phase 2 (two pods already dead), the "witness" free camera 260 m abeam by day (the capture tool's own), the jet unseen and its HUD off; an Irrlicht is fired at the third pod from 449 m and the pod dies | Engines first. |
| flak | night, camera beside the airfield flak gun (a bot works it, 43 shots), the searchlights on the ship | The ground crew helps. |
| spine | phase 3 at night, the capture tool's "spine from above" free camera: the cells lit, the hatch ring; an Irrlicht into a cell (it dies) | Then the spine. |
| fall | phase 4 at night, a camera 90 m abeam at the stern (the burning end), the game's own HUD on, the gondola finished 3 s in and the cut holds 6 s after (outcome "air") | Bring it down. |
Final cut 29.5 s. Reads badly (honest): the Irrlicht itself is small in the engine and spine frames (the pod and cell dying is not a
big burst on screen); the kill is shown by the HUD (compass, Scrip going 500 to 2300) and the burning stern with debris, but the
big kill banner is not in the cut. The grey translucent rectangle seen in the earlier takes is a searchlight's beam mesh (it is the
light cone of the field lamps, visible in the engine and spine frames as a pale shaft); it is out of the fall frame now. Rounds: every
beat was re-shot once, the engine, spine and fall a second time at the lead's request.

## What was re-shot
- Takedowns: round 1 cut the beats with the body already on the floor for most of the beat; the target now stands in view with the
  key prompt for 0.75 s before the press and the aftermath is 1.4 s.
- Jet: the first take had the bomb never hot (the pilot reached the yard in the wrong state), the rocket never hit and the re-board after a bail fail;
  fixed in headless runs (the bomb: hot reticle, view, drop 0.25 s later; the rocket: see below; the level is switched in flight with
  `JetAssist.apply`, what the cockpit key does). Demon: cockpit view hid the demon (round 1), chase view (round 2), closer slot and firing
  inside 260 m (round 3, the final take).

## What still reads badly (honest list)
- The rocket beat is shot down with the **missile** (the site's own hint says "cannon, or R for a missile") on **Assisted**, not Easy: the
  scripted cannon pass on Easy could not hold the lead through the dive (no hit in 40 s in three headless tries), the missile lock did it. The Easy
  assist is switched to Assisted for that beat and back to Easy after it (`JetAssist.apply`); the caption does not name the level.
- The bomb beat shows the bomb view as a forward-and-down view of snowy terrain with the small marker; the burst is not on screen, only the
  HUD's "HITS ... KILLS" line.
- The jet beats show the game's own hint lines ("TOO HIGH TOO FAST", "PULL UP", boundary notes) when the jet is placed or the auto-land
  scrapes the tree line on the final; the captions sit higher to stay clear of the howto line.
- The chain beat has no readable big x3 meter in a sheet frame (the meter and the +Scrip pops are small); the chain itself is 5 links.
- The demon beat still reads badly after three takes: the demon is a small marker with the lock-style ring, not a clear shape, and the jet banks hard
  while the Easy pilot turns on it. The kill itself (cannon) is in the frames but is hard to see. Not fixed within the re-shoot rounds.
- The sound is the game's own recorded mix only (no music, none from outside the repo); card sections are silent.
- A model safeguard stopped one reply of the run partway through (nothing was withheld that the work needed); the run carried on with the
  rest.

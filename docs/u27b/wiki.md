# UPDATE 27b: text for the Field Manual (the wiki of UPDATE 24)

As `docs/u27/wiki.md`: UPDATE 24 (the launcher's wiki, generated from the game data) has not run yet, so this file is the copy for its pages, gathered from each section's note (`docs/u27b/t37N_*.md`, `## Wiki`). The generator should read key names from `data/gravelight/input_defaults.json` and numbers from the section tables (`jet_controls.json`, `jet_flak.json`, `jet_bailout.json`, `vehicle_bots.json`, `jet_perf.json`), not from this text.

**Bot mode in the jet (T-379):** while bot mode flies, the jet is on Easy whatever your level; your own level comes back when you take the stick.

**Flying the Ho 229: the keys.** The strip on the right of the screen lists the keys that work right now, with the
counts. Dim rows are keys that don't work at the moment (on the ground, nothing left to drop).
- Right mouse: drop a bomb. M: the bomb sight. R: fire a missile (1 switches to the rockets).
- V: change the view (the screen says which). L: auto-land. K: change the assist level. B: airbrake. Hold Space: eject.
- Shift / C: throttle (or the wheel). A/D: turn. S/W: climb/dive (Settings can swap W and S).
- Q/E: slip the nose sideways to aim, without rolling.

When you let go of A/D, the jet levels out on the heading it reached. On Direct it holds the bank you set.

Settings > Controls:
- **Key hints while flying:** always, first flights, off.
- **Ground avoidance:**
  - by level: auto on Easy and Assisted, warn on Direct;
  - auto: the jet pulls itself out at the last moment ("AUTO PULL-UP");
  - warn: PULL UP and a tone, about 1.5 s before the last moment;
  - off: nothing at all.

**Flak at the edge.** The country beyond the map belongs to the enemy, and its anti-aircraft guns watch the sky. Fly the
Ho 229 past the edge and they open up:
- First come warning shots: tracer climbing from the far hills and dark bursts well off your wing, getting closer by the
  second. The HUD says FLAK: TURN BACK, with the compass bearing home and which way to turn.
- Keep going and the guns start aiming at you. The bursts close in, and splinters chew the wings and the controls, and
  now and then an engine. Stay out long enough and they bring you down. Bail out while you still have height.
- Turn for home and they give up within a couple of seconds. Heading home, jinking hard or flying very low all make you
  harder to hit.
- On Easy the jet turns home by itself at the edge. You will see the warning shots, but they never hit you.
- On Assisted and Direct nothing stops you: the flak is the wall. Only far out, at the foot of the mountains, does the
  jet turn home on its own.

**Bailing out.** When your jet is finished the HUD says HOLD [Space] EJECT. Hold it. You are thrown clear, the
canopy opens with a jolt, and for a few seconds there is only the wind. Then something beats its wings out in the
dark. They circle where you cannot see them. When one commits you hear it scream and see it glow, from where it
really is: turn to it and shoot. Hit it hard enough and it breaks off; let it through and it claws you, tears your
canopy (you fall faster and land hard) or grabs your face: hammer the melee key to knife it off before it bites. In
the last forty metres they leave you. No gun? The seat pack has a flare pistol with four flares. Out of health in the
air and you land downed, where your friends can reach you. Bail too low and the canopy opens late.

**Bot mode in the vehicles.** Press F6 while you sit in the Ho 229 or the Sherman and the agent flies or drives for
you; the tag at the top says what it is doing ("flying the Ho 229: patrol", "driving the Sherman: holding"). Any
key, the mouse, the wheel or a button gives you the controls back at once. In the jet it takes off, keeps off the
ground and inside the edge, fights the demons and the airship, bombs or strafes the dead where nobody of yours
stands near, and goes home and lands when fuel, ammunition or the airframe run low; once down and out it carries on
on foot. Switched on in the last seconds of your own landing, it waits until you have rolled out. In the tank it
moves to where the dead are thickest, keeps clear of your people, doors and anyone being revived, and fires both
guns by the gunner's rules: never at, near or across a friend. With `botmode board on` in the dev console it also
climbs into a waiting Sherman by itself.

### Flight performance

The jet's bomb sight now works out where a bomb would land about ten times more cheaply. That was most of the lag in
the air: it got worse the faster and higher you flew, because the bomb's fall is longer. The bomb ring on the
ground, the bomb and rocket marks on the HUD and the lead markers are now drawn where the jet is drawn, so they no
longer shake at speed, and a falling bomb moves smoothly. From the air, small props (crates, lanterns, signs) are
only drawn while they are big enough to see on screen; anything you shoot at is always drawn.

Settings to try first:

| what | file | key |
|---|---|---|
| how small a prop can be on screen before it is not drawn in flight (pixels at 720p) | `data/gravelight/jet_perf.json` | `small_props.min_px` (2.0) |
| what counts as a small prop (metres, the longest side) | `data/gravelight/jet_perf.json` | `small_props.max_m` (3.0) |
| the small-prop cut on or off | `data/gravelight/jet_perf.json` | `small_props.on` (true) |
| how many terrain-cap cells may be made in one tick | `data/gravelight/jet_perf.json` | `terrain_cap.cells_per_tick` (3) |
| how often the bomb sight casts a ray along the fall (seconds; T-365's table) | `data/gravelight/jet_weapons.json` | `bombsight.chunk_s` (0.25) |
| how often the bomb sight works out the point in full with the bomb view closed (per second; carried between) | `data/gravelight/jet_perf.json` | `bombsight.predict_hz` (10) |

The per-frame cost of this section's parts (headless):
- the bomb sight: 0.06 to 0.22 ms a tick averaged over its 10 Hz cycle (a full prediction 0.1 to 0.9 ms; was 2.6 to
  14 ms every tick); every tick with the bomb view open;
- a terrain-cap cell: 0.15 to 0.25 ms (16 samples), at most 3 a tick, each made once per map;
- the Ho 229 model's pose and instruments: 0.03 ms a frame (was 0.21 to 0.29 ms);
- the drawn-jet marks: under 5 us a frame;
- a bomb's mesh: about 1 us a frame;
- the small cut: FlightView's walk over the map when the flight camera comes on takes 34 ms on Map 0, against 19 ms
  before T-373 (one frame, as the camera cuts to the jet on the strip). Then about 2.5 ms a frame for the next 6
  frames while the 2,730 cuts are written (500 a frame), and nothing after that.

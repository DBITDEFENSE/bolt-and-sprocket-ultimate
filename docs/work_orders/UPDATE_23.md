# UPDATE 23 — "WINGS": THE Ho 229 FLIES LIKE A WARBIRD, THE WORLD STAYS PUT, THE HANGAR AND THE NIGHTS GET LIGHT

A work order for the `bolt-and-sprocket-ultimate` repo (TERMS & CONDITIONS / CLAUDE ZOMBIES, Godot 4.7.2). All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..22 still apply:
- data-driven tuning, tests, smokes, a branch per section, `master` always launches;
- the `PROGRESS.md` resume line; `docs/DECISIONS.md` for every call (continue from the highest T-number already in DECISIONS);
- licensed assets only (`SOURCE.txt` + `LICENSE.txt`, the license gate); **insignia only from `docs/ART_FACTIONS.md`** (the Ho 229 stays without real-world markings); no real-world brand names in game text;
- **the Easter egg guard test from UPDATE 11 §2 stays green.**

**This update stands alone.** If UPDATE 22 is unfinished, leave it for its own run and don't touch its branches. Finish anything else the `RESUME HERE:` line names first.

**Runs fully unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, fix what you find, and keep going. Merge each section into `master` when its tests and smokes pass. If a step needs something only I can do, finish everything else, put the exact step in `morning/NEEDS_DEVIN.md`, and keep going with a stand-in. If a usage limit cuts the session, checkpoint `PROGRESS.md` so rerunning this prompt picks up where it stopped.

**Rendered off-screen runs are approved for this update** (on my PC: `--position -4000,-4000 --audio-driver Dummy`, never kill a Godot you didn't start). This whole update is about how things *look and feel*, and T-295 shipped without anyone seeing the jet, the demons or the hangar rendered. Look at your work. In a cloud session use xvfb captures and say in the report that they're software-rendered (darker than a GPU).

## 0. DO NOT STOP
I'm away until this is finished. **Do not end your turn, summarize, or wait for me** until every section is done, merged and pushed.
- **When a section finishes:** start the next one.
- **When something fails:** fix it or route around it, and log it.
- **When an item is blocked:** stub it, note it, and move on.
- **Your only stopping point** is §10 FINISH.

## WHAT'S WRONG (my words, then what's in the code)
"The flight characteristics feel off. It should feel kinda like War Thunder. The map despawns. The hangar graphics should be better. It's way too dark at night."

What the code shows today (T-295, `gravelight/world/jet/`, `data/gravelight/jet.json`):
- **The flight model is a rate model.** `JetRules.step_air` turns the nose at fixed degrees/second (`pitch_rate` 70, `roll_rate` 150) scaled by an `authority` ramp. A bank turns the heading by itself (`bank_turn`), the wings auto-level when you let go, and a stall is just "slower than 28 m/s" plus a scripted nose drop. There's no angle of attack, no lift/drag from AoA, no energy lost in a hard turn, no G, no inertia (rates start and stop instantly), no engine spool (a Jumo-style jet should be slow to spool up), and no gear, flaps or airbrake.
- **The mouse flies the stick directly** (`mouse_pitch`, `mouse_roll`). There's no mouse-aim.
- **The play space is tiny for a jet.** Turn-home at 340 m from the centre, ceiling 260 m, cruise 70 m/s. You hit the wall in ~5 s.
- **The map "despawns".** Every culling system was tuned for a player on the ground: `ViewCells` (the first cell holding the camera wins and hides other groups), `DetailRange` cut-offs (35–90 m from cell centres, scaled by LOD), ShadowProxies' far-cut batches, the Low/Medium lamp fade (36/56 m), the sun's 2 cascades (40/55 m), `OcclusionWalls`, the Landscape's near/far rings and mist cards, `Player.camera.far = 400`. From 200 m up, some or all of that cuts the world out from under you.
- **Hangar one at night** is lit by two 2.2-energy lamps, 11 m range, no shadows (`gen_map00_airfield.gd` `LAMPS`), in a 24 × 18 m timber shed. The runway's edge lamps are **unlit glass domes**. The Ho 229 model (13.7 k tris, `tools_src/blender/world/ho229.py`) has only been seen in Blender previews.
- **Nights in general** follow `docs/ART_BIBLE.md` §3 ("Nights are darker than they were", night exterior luma 26–55). On my screen that's too dark to play.

## ORDER
1. Read `PROGRESS.md`, DECISIONS **T-295** (and T-145 ViewCells, T-223 DetailRange, T-259 day cycle, T-266 render load, T-133 brightness), `docs/u22/t295_airfield.md`, all of `gravelight/world/jet/`, `gravelight/world/airfield/`, `gravelight/enemies/nachtmahr.gd`, `data/gravelight/jet.json`, `gravelight/tools_src/gen_map00_airfield.gd`, `gravelight/world/view_cells.gd`, `gravelight/world/detail_range.gd`, `gravelight/world/shadow_proxies.gd`, `gravelight/world/landscape/landscape.gd`, `gravelight/world/day_cycle.gd` + `data/gravelight/day_cycle.json`, `docs/ART_BIBLE.md`, the tests `test_t295_flight` / `test_t295_airfield` and the smokes `smoke_jet_flight` / `smoke_airfield`.
2. In a cloud session, run `tools/cloud_setup.sh` first.
3. **Before changing anything, record a BEFORE set:** captures of the hangar (day and night), the runway at night, and the jet from the chase and cockpit views at 50 / 150 / 250 m altitude over the grounds and the airfield. Plus a flight log from `smoke_jet_flight` (speed, altitude, AoA, G over time). These are what "better" gets judged against.

---

## HOW TO RUN THIS: the agent team
You (the main session, **Fable 5.2, effort High**) are the **lead**. You own the flight feel. Write the flight design note, set the targets, fly it yourself through the scripted test pilot, and judge every capture.
- **Workers:** each gets its own worktree and branch (`u23-<sec>-<slug>`), at most ~4 at a time. Notes go in `docs/u23/t<NNN>_<slug>.md`.

| Task | Model | Effort |
|---|---|---|
| §1 Flight model (AoA, energy, spool, G, gear/flaps/airbrake) | **Fable** (you) | High |
| §2 Controls: mouse-aim instructor, direct mode, gamepad | **Fable** (you) | High |
| §3 Camera, speed feel, sound, gunnery, damage | **Opus** | High |
| §4 The world from the air (nothing despawns), flight space | **Opus** | High |
| §5 The Ho 229 model and cockpit | **Opus** | High |
| §6 The hangars and the airfield at night | **Opus** | High |
| §7 Nights you can play in (all maps) | **Opus** (you sign off the values) | High |
| §8 Dogfights, demons in co-op, landing help, everything else | **Sonnet** | High |
| Captures, tests and smoke upkeep, data tables | **Haiku** | Low |

**Review every branch yourself before merging:** run the tests and smokes, look at the captures, check the acceptance list.

---

## 1. THE FLIGHT MODEL (it should feel like a real warbird)
**The reference is War Thunder's feel (Arcade / Realistic with mouse-aim), for feel only.** Never put the name in game text, and copy nothing of its UI, art or sound. Replace `JetRules.step_air`'s rate model with a small, honest rigid-body flight model. It stays pure and unit-testable in `JetRules` (or a new `FlightModel`), with every number in `jet.json`.
- **Forces, not rates:** lift from **angle of attack** (a lift curve with a critical AoA and a soft post-stall drop), drag = parasitic + **induced** (rises with lift², so hard turns bleed speed), gear/flap/airbrake drag, thrust, gravity. Velocity is its own vector: the nose and the flight path can differ (AoA, sideslip).
- **Moments and inertia:** control surfaces give moments, the airframe has angular inertia and damping, so rolls and pulls *build* and *settle*. Roll rate depends on speed and **stiffens at high speed** (controls get heavy in a dive). Pitch authority is capped by a **G limit** (sustained ~4–5 G, instantaneous ~7 G; pick and log real-feeling values).
- **Energy is the game:** dive to build speed, zoom-climb to trade it for altitude, sustained turns bleed it, the throttle buys it back slowly. A pilot who manages energy beats one who yanks the stick.
- **Stall by AoA, not speed:** buffet and a HUD/sound warning approaching critical AoA. Past it a wing drops and the nose falls. A high-speed G-stall is possible. Recovery = unload the stick, get speed. The flying wing has no tail: give it mild directional wander (a little sideslip it settles from) and control it with the **drag rudders** (yaw input deploys split spoilers on one wing: yaw + a little drag), true to the real design.
- **The engines:** two jet engines with **spool-up lag** (several seconds idle → full, faster coming down), throttle 0–100%. Each engine is tracked separately so §3's damage can kill one and you feel the asymmetric thrust. Fuel burn by throttle as now.
- **Gear, flaps, airbrake:** gear up/down (a key; auto-retract option), with drag down and **damage if lowered or left down above a speed limit**. Flaps (up / take-off / landing) with more lift, more drag and a lower stall. An airbrake for slowing and landing. All visible on the model (§5) and audible.
- **Ground:** take-off roll with the nosewheel steering, rotation by AoA (the nose comes up when the stick asks and there's lift, not at a fixed speed), wheel brakes, ground effect near the strip (a small lift bonus, makes flares feel right), touchdown judged by sink rate, bank and speed as now but with the new numbers.
- **Scale:** the real Ho 229 cruised far faster than 70 m/s, but this world is small. Pick speeds that feel fast *in this space* (likely still well under real values) together with §4's bigger flight space. Write the reasoning down. The speed shown on the HUD may be km/h and may be scaled for feel; log that choice.
- **Assists (setting, default on):** a light stability assist (wing levelling at small bank only, no auto-turn) for keyboard/gamepad. Off = the raw model.

**Write `docs/u23/flight_model.md`:** the equations, every constant with its meaning, the target numbers (stall AoA, best sustained turn speed and rate, time to spool, zoom-climb height from cruise, max dive speed, landing speed with flaps) and the test pilot's measured numbers next to them.

**Acceptance (unit tests, `test_u23_flight_model`):** a level pull at constant throttle loses speed; a zoom climb from cruise gains altitude within ±15% of the energy prediction; stall happens at the critical AoA at any speed (a high-G stall exists); spool-up from idle takes the set time ±10%; gear left down above the limit takes damage; flaps lower the stall speed; one engine out yaws toward it; the old tests that still make sense are kept and updated, not deleted.

## 2. CONTROLS (mouse-aim is the default)
- **Mouse-aim (default for mouse + keyboard):** the mouse moves a **free aim point** in the world (a circle on screen), the camera looks where you aim, and an **instructor** (a PID-style autopilot inside the flight model's limits: G limit, stall margin, no flying into the ground below a floor) flies the plane to point its nose there. A second marker shows where the nose actually points (the gun line). W/S still set pitch trim/override, A/D roll override, Q/E rudder, Shift/C throttle as now. Free-look on a held key (the plane holds its course while you look around).
- **Direct mode** (Settings): the mouse is the stick, like today but with the new model and inertia. For people who want it raw.
- **Gamepad:** left stick pitch/roll (the instructor softens it, with assist on), triggers fire/bomb (as now), bumpers rudder, right stick free-look, throttle on a button pair or the right stick's Y in an option. Dead zones and curves in Settings.
- **Keys** for gear, flaps, airbrake and engine start join `input_defaults.json` and Settings > Controls (rebindable, shown on the HUD's first-flight hints; `howto_flights` stays).

**Acceptance:** `smoke_jet_flight` flies a full circuit in mouse-aim through `input_override` (take-off, climb to 150 m, two 180° turns, a dive and pull-out, approach, landing) without touching the ground or stalling; the instructor never exceeds the G limit or stall AoA in the log; direct mode flies the same circuit by a scripted stick.

## 3. FEEL: CAMERA, SPEED, SOUND, GUNS, DAMAGE
- **Chase camera:** looks along the aim, the plane drifts in frame as it manoeuvres, with spring lag on position and rotation. FOV widens with speed (as now, tuned), plus a light shake building with speed and in the buffet. Hard pulls squeeze the frame slightly. A short-zoom **gunsight view** on a held key, and the bomb sight works from it.
- **Cockpit view:** head moves with G (a little lag and drop), free-look, the canopy frame and instruments visible (§5). No viewmodel, as now.
- **Speed you can feel:** ground rush near the deck, wind streaks/condensation at high speed and in hard pulls (wingtip vapour), engine heat haze, motion blur only if the render settings allow, cloud layers to fly through (§4).
- **Sound:** the jet's whine follows spool, not throttle. Wind rises with speed. Buffet rumble near stall, a creak at high G, gear/flap motors and the gear thunk, the airbrake's roar, the cannon's thump with a distant echo on the ground, an overspeed rattle. Generated or CC0 (the existing `gen_audio_*.py` pattern) with licences.
- **Gunnery:** the four guns stay one stream. Add tracer rounds you can read, convergence at `converge_m`, a little shell drop, hit sparks on demons and ground dust/blood on the dead. A **lead indicator** for demons (setting, default on, like arcade). The cannon kicks the nose a touch.
- **Damage:** the airframe's 100 hp becomes parts: left/right engine (smoke → fire → out), left/right wing (roll trim, lift loss), controls (sluggish), fuel tank (a leak). Smoke trails show it. A shot-off engine changes the model (§1). The ground crew's turnaround repairs everything as now.
- **HUD (`JetHud`):** speed, altitude, throttle with each engine's spool shown, fuel, ammo/bombs, gear/flaps/airbrake state, a G and AoA readout (small), the aim circle and nose marker, the stall warning, the bounds warning as now. Readable, minimal, our own look (`docs/gravelight/UI_KIT.md`).

**Acceptance:** captures of chase/cockpit/gunsight at cruise, in a hard turn and in a dive (before vs after in the report); sounds pass the licence gate; damage states each have a unit test and show in a capture.

## 4. THE WORLD FROM THE AIR (nothing despawns), AND MORE SKY
- **Find every cause first.** Fly the BEFORE route with a census at each point: which nodes are hidden or culled and by what (ViewCells group, DetailRange cut-off, far-cut batch, lamp fade, shadow cascade, occlusion, Landscape ring, camera far). List them in the note with screenshots. Fix the causes, not the symptoms.
- **A flight render profile.** While a jet camera is current (and for the JetFollower view of co-op partners, if needed), `MapRoot` switches to it and back cleanly:
  - ViewCells: the camera counts as "in no cell" (show everything), or a dedicated sky cell that shows all groups;
  - DetailRange / far-cut batches: switch to far LODs/impostors instead of cutting (build cheap impostors or merged far batches for the buildings, the airfield, the V2 site and the forest where missing), so from the air the map is complete and still cheap;
  - shadows: sun cascades stretched for altitude (fewer, lower-res, longer), lamps keep their light at distance as emissive glow cards even when their omni light fades;
  - the Landscape: no visible edge from 260 m up, mist cards that don't sit between the jet and the ground, and the near/far rings stitched so there's no seam when seen from above;
  - fog: height fog tuned so the ground stays readable from altitude at night and by day;
  - camera far plane and every LOD/visibility range checked against the bounds' farthest corner at the ceiling.
- **Bigger flight space.** Grow the flyable disc and ceiling to suit §1's speeds (my guess: 2–3× today's, decide with the test pilot). Outside the authored play space use cheap far terrain (the Landscape's ridges, forest cards, the burning town, the church), never colliders the navmesh sees. The ground targets (the dead) stay over the play space. Bounds warn then turn home as now, with the new numbers.
- **Clouds:** a broken cloud deck you can fly over, into and through (cheap: layered cards or a shader dome at altitude, desktop and a simpler browser fallback), matching the day cycle.
- **Performance budget in flight:** measure draw calls and frame time at the heaviest views (low pass over the Inn, high over the whole map) on High and Low. Flight must not drop below the ground game's targets in `docs/PERFORMANCE.md`. If it does, cut detail in flight, never correctness.

**Acceptance:** a scripted census flight (new `smoke_flight_census`) reports **zero map groups hidden by ViewCells/DetailRange in flight** and no Landscape seam/edge in frame from any route point; AFTER captures show the full map from 50/150/250 m (and the bigger space's edge looks like distance, not an end); ground play after landing is back to the ground profile (unit test that the profile restores every setting); draw-call table in the note.

## 5. THE Ho 229 (model, cockpit, life)
Rebuild it in `tools_src/blender/world/ho229.py` (scripted, as now), outputs to `assets/ours/world/ho229`, with a budget logged (~25–35 k tris LOD0 + LOD1/LOD2 for the far view and co-op partners):
- **The real shape, read well:** the flying wing's planform, the centre section's steel tube frame skinned in panels, the plywood outer wings, the twin engine intakes in the wing root with their exhausts over the trailing edge, the bubble canopy, tricycle gear. Panel lines, rivets, plywood grain, weathering, exhaust soot, snow on the upper surfaces when parked. Materials from the library or our own textures, licence-clean. **No markings except ART_FACTIONS marks if any.**
- **Moving parts:** elevons (pitch + roll mixed), drag rudders (split, by yaw), flaps, airbrake, gear retract/extend with doors, canopy open/close (opens to climb in and out), engines' intake fans spinning with spool, nosewheel steering on the ground.
- **The cockpit:** a seat, stick, throttle quadrant, a small instrument panel (airspeed, altimeter, turn/slip, fuel, RPM ×2) that **works**, the gunsight with its reflector glass, canopy frame. This is what the cockpit view looks at.
- **Effects:** exhaust heat haze and a faint flame at full throttle, engine start smoke, damage smoke/fire per engine, wingtip vapour in hard pulls, gear dust on the strip.
- **States:** stripped on jacks (as now, per missing part), repaired and parked, flying, damaged, wreck. The `PART_NODES` contract with `Ho229Airframe` stays working.

**Acceptance:** turntable captures (day/night), each moving part animated in a capture, cockpit view capture, LODs switch without popping in the census flight, licence gate green, `test_t295_airfield` still green.

## 6. THE HANGARS AND THE AIRFIELD (better graphics, light at night)
- **Hangar one** (where the jet lives): proper night lighting. Hanging industrial shade lamps over the bay, two work lights on stands aimed at the jet (**one shadowed spot**, within `ShadowBudget`), warm practicals against the cold moonlight through the open front, light spilling out onto the apron. Volumetric light shafts and dust motes on Forward+ (plain cards on the browser build). A reflection probe so the jet's metal reads.
- **Dressing:** workbenches with tools, engine stands, a spare engine under a tarp, parts crates, drums and oil stains, a fuel cart, ladders/stands against the airframe, hoses, a chalkboard with the parts list (it ticks off as parts are fitted), wall charts (no real markings or brands), a stove. Timber trusses and walls with real materials and wear, the floor packed earth/concrete with tyre tracks. Collision and navmesh: dressing that touches walkable space goes through the generator's bake rules (log any navmesh hash change like T-295 did).
- **Hangar two:** same treatment; dark until the field generator runs, then its lamps come up with a flicker and a hum.
- **The airfield at night:** **the runway edge lamps light up** (emissive domes + a light every few lamps, amber at the ends) once the jet is flyable or the generator runs (pick and log). Add approach lights at the east end, a rotating beacon on the control hut, and windows lit. From the air on approach, the strip must be easy to find at night.
- **The parts:** each part's spot gets a small light or glint so it can be found at night without a guide.

**Acceptance:** AFTER captures of both hangars (day/night, from the door and close on the jet), the runway at night from the ground and on approach from 100 m; night luma inside hangar one within §7's new interior range; light/shadow counts within `ShadowBudget` per quality level; FPS check notes.

## 7. NIGHTS YOU CAN PLAY IN (all maps)
**This overrides `docs/ART_BIBLE.md` §3's night values.** Keep the mood (cold blue ambient, warm practicals, fog, violet and red accents) but make nights readable. You should always see the ground, the edges of a room and a zombie at 20 m.
- **New targets** (update the art bible table; tune per map in data, not by hand in scenes): raise night exterior mean luma to roughly **45–75** and unpowered interiors to roughly **50–80** (GPU-rendered; the cloud's software renders read darker, so judge by a measured offset or my PC's captures). Every play space keeps a visible source.
- **How:** a stronger, slightly cooler moon key and moon fill, an ambient floor in `day_cycle.json`'s night values, exposure per map, the fog's in-scatter, a little rim from the sky on silhouettes. Never by flattening the grade or crushing contrast.
- **Brightness setting:** keep T-133's slider (0.7–1.4) and add a **night visibility** option (Off / Low / High) that lifts only the darkest values at night, for people on dim screens. Default Low.
- **Day cycle check:** dusk and dawn transitions stay smooth (T-259 rules unchanged otherwise).

**Acceptance:** before/after luma tables per map (Map 0 grounds and airfield, Kaltenbrunn yard, Totenhafen quay, Thalbach street, the Inn's taproom, a cellar) from fixed capture cams, inside the new ranges; art bible updated; Easter egg guard green (no egg step depends on darkness; check the egg docs, and if one does, keep it working and log it).

## 8. DOGFIGHTS, CO-OP, LANDING HELP, AND ANYTHING ELSE
- **Demons that fight like fighters:** with the new flight model, retune `Nachtmahr` so dogfights are about energy and angles. They try to get on your tail, overshoot if you break hard, extend and come back head-on (as now), and use the vertical (a zoom or a dive). They respect the new bigger space. Keep the "the jet out-turns them, they out-run it" balance, measured with the test pilot.
- **Co-op partners see the demons** (today they're simulated on the pilot's machine only): mirror the demons' transforms and deaths to every peer (pilot-authoritative broadcast, like the jet's follower), and keep the host's pay caps. The partners on the ground can see and shoot demons that come low.
- **Landing help (setting, default on):** a glide-slope guide on approach (a simple ladder of markers or HUD cues toward the strip), the "PULL UP" as now, flap/gear reminders ("GEAR UP" warning below 100 m on approach). Off = no help.
- **Take-off UX:** engine start sequence (hold a key, the spool sound), the tow to the threshold as now, a "ready" cue.
- **The first flights:** `howto_flights` hints updated for mouse-aim, gear, flaps and landing.
- **Anything else you find** while flying (bugs, ugly corners, awkward controls, the parachute, bailing, the bomb sight, the turnaround): fix it and log it.

**Acceptance:** `smoke_jet_flight` extended with a dogfight (the test pilot kills a wave in mouse-aim without dying, on an easy setting), a co-op check in `smoke_coop`/`smoke_webrtc` that a peer sees the pilot's demons and their deaths, and a landing using the glide-slope guide; everything that already passes still passes.

## 9. TESTS AND SMOKES
- Unit: `test_u23_flight_model` (§1), instructor limits (§2), damage parts (§3), flight render profile switch/restore (§4), hangar lamp/runway light states (§6), night value tables in range (§7), demon replication payload (§8).
- Smokes: `smoke_jet_flight` (circuit, dogfight, landing, direct mode), new `smoke_flight_census` (§4), `smoke_airfield`, `smoke_coop`/`smoke_webrtc` with flight, every map smoke for the night pass.
- Captures: the BEFORE set re-shot as AFTER, side by side in `morning/screenshots/u23/`.
- `check_scripts`, the full GUT suite and every smoke green on `master` after each merge. **Easter egg guard test green.**

## 10. FINISH
- Every section merged to `master`, `master` launches, pushed.
- `PROGRESS.md` `RESUME HERE:` line current; DECISIONS paragraphs for every T-number.
- `docs/u23/flight_model.md` matches what shipped; `docs/ART_BIBLE.md` night values updated; `docs/u22/t295_airfield.md` and `jet.json`'s `_doc` updated.
- `morning/MORNING_REPORT.md`: short and phone-readable. How to fly it now (mouse-aim, gear/flaps keys, landing tips), before/after captures to look at, what's stubbed, the numbers to tweak in `jet.json` if it feels off.
- `morning/NEEDS_DEVIN.md`: "fly it on your PC and tell me: too floaty / too heavy / too fast / too slow", plus anything else only I can do.

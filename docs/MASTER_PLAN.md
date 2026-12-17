You're working on Grave Light, my round-based zombies game (Godot project). This is the master plan to take it from a rough prototype to something that feels like a polished commercial zombies map. Be ambitious on quality and verify everything by running the game.

HOW TO WORK: FULLY AUTONOMOUS
- Do not stop to ask me questions or wait for approval. Make the best decision yourself and keep going through every part in order until the whole plan is done.
- Save this entire prompt as docs/MASTER_PLAN.md. Create docs/PROGRESS.md (checklist of every item), docs/DECISIONS.md (every design choice you made and why, in one or two lines each), and docs/BLOCKED.md (anything you truly couldn't do and what's needed). At the start of every session, re-read all of them and continue where you left off.
- If an item is blocked (missing asset, missing tool), log it in BLOCKED.md and move to the next item. Never halt the whole plan over one item.
- Work one item at a time. Run the game after each. Commit to git after each item with a clear message so anything can be rolled back. Back up any scene or model before a major rebuild.
- Since I won't be testing as you go, build your own verification: a debug scene or script that checks zombie pathing from every spawn to sample points in every area, a collision audit that flags visible meshes with no collision, a bounds check for out-of-map spots, and a fly-through that captures screenshots of each area. Re-run these after every map change.
- Start with a baseline: frame rate in four spots (inn, airfield, tunnels, a full horde) and screenshots of every major area. Save to docs/baseline/.
- At the end of each part, write docs/reports/PART_N.md (what changed, files, root causes, before and after screenshots, frame rate, a playtest checklist) and continue straight on.

PART 1 - GAME-BREAKING BUGS

1.1 Zombies get stuck and the round won't end
- Find root causes: zombies wedged on geometry or each other, no valid path, fallen out of or spawned outside the map, and the alive count drifting out of sync (a zombie removed without its death signal firing).
- Round completion must use the real number of living zombies.
- Stuck detection: no progress toward the player for several seconds and not attacking means repath, then respawn at a valid point near the player.
- Kill plane or bounds check for anything that leaves the playable area.
- Last-zombies failsafe: when a few remain and none has reached or been hit by the player for a tunable time (start at 30 seconds), respawn them nearby.
- Debug toggle showing the alive count and each remaining zombie's location.

1.2 Zombies and bosses can't reach the airfield
- Check the navmesh there, unlinked sections at entrances, and whether boss agent size is too big for the bake or doorways. Fix so every enemy type can reach a player anywhere in the airfield.

1.3 End of the runway is bugged
- Check collision, floor holes, boundary gaps, navmesh that ends early, and visual glitches. Fix everything you find and log it.

1.4 Insta-death at ladders
- Zombies camped the top of a ladder and the player died instantly climbing up. Stop zombies crowding ladder exits.
- Each zombie needs its own attack cooldown, and the player needs a short tunable window after a hit so a group can't take full health at once.
- Brief grace period when leaving a ladder. Apply to every ladder and similar chokepoint.

1.5 Totenvogel fight: flak cannons don't work, boss never lands
- Work out the intended fight flow from the code and document it.
- Flak cannons must be usable: interact, aim, fire, damage the boss. Check prompts, input, enable states, collision layers, and damage application.
- Find why the landing state never triggers and fix it. Failsafe: force the landing phase after a tunable maximum time airborne.
- Add a boss health bar, prompts on usable cannons, and hit feedback. Killing the boss must end the boss round.

1.6 Boss spawn location
- Ground bosses spawn near the player: a threat within seconds, on valid navmesh, out of direct view if possible, never on top of the player. Distance tunable.

PART 2 - MAP FIXES AND A BETTER MAP

2.1 Full map audit and repair
- Run your collision, pathing, and bounds audits across the entire map and fix everything they find: objects you can walk through, holes, spots where the player or zombies get stuck, places you can leave the map, floating or intersecting props, flickering surfaces, texture seams, and light leaking through walls.
- Small ledges, steps, and debris must never snag the player.

2.2 Layout and flow
- Analyze the map as a round-based zombies map: loops, chokepoints, dead ends, travel time between key areas, and where a player can and can't lead a horde.
- Fix what's weak. Every major area gets at least two ways in and out. Widen chokepoints that are unfair, remove dead ends or put a reward in them, and add connections where areas feel cut off.
- Review where doors, wall weapons, perks, and other buyables sit so every area has a reason to visit and progression across the map is paced well. Move or add where needed.

2.3 Area identity and landmarks
- The inn, the airfield, the rocket launch area, the gates, and the tunnels should each look and feel distinct: their own lighting, props, color, and sound.
- Add tall or lit landmarks visible from a distance (rocket gantry, control tower, the inn's lights) so players always know where they are.

2.4 Detail and world-building
- Fill empty or flat spaces with detail that fits the setting: wreckage, sandbags, vehicles, crates, fences, signage, ground variation, foliage, decals, and damage.
- Use my existing asset packs and keep the style consistent. Every area should look like something happened there.

2.5 Map edges
- Replace invisible walls and abrupt edges with believable boundaries: fences, cliffs, wreckage, dense trees, fog. Add a proper horizon and sky.

2.6 Lighting and atmosphere
- A full lighting pass: consistent night-time mood, fog, volumetric light, color grading, and readable contrast so zombies are visible without the map looking flat.

2.7 Zombie spawns and entry points
- Spawns covering every area, entry points like windows and barricades where they fit, and no zombies appearing in the player's direct view.

2.8 Wayfinding and clarity
- Digging: work out what it does, make it worth doing, and add a prompt at dig spots plus clear result feedback.
- Quest parts (like the landing gear piece): subtle glow or outline, pickup prompt at reasonable range, and a HUD objective line naming the general area.
- Signs and visual cues pointing to major areas.

2.9 Performance
- Occlusion culling, LODs, and sensible light and shadow counts so the improved map runs at a stable 60 fps.

2.10 HUD check only
- The HUD was recently fixed. Don't redesign it. Confirm the health bar, bottom-right ammo, zombies-left counter, gun viewmodel sizes, subtitles, and loading screen all work, and fix only what's still broken.

PART 3 - TUNNELS: FULL REDESIGN

The tunnels don't feel grand enough or useful enough, and the design and layout need work. Treat this as a rebuild.

3.1 Audit
- Map the current tunnels: entrances, dead ends, widths, room sizes, what's in each space. Save a top-down diagram and a list of what's wrong to docs/.

3.2 Make them useful: every tunnel needs a job
- The tunnels become the underground network linking the major areas: the inn and Pack-a-Punch cellar, the airfield, the rocket launch area, and the gates. A real shortcut with real risk.
- No pointless dead ends. Every branch is part of a loop or ends in a reward. Loops wide enough to lead a horde around.
- Add reasons to go down there, choosing the best mix: doors bought with points, a wall weapon, a perk machine, a power switch or generator that affects the surface, quest parts, dig spots, a buyable trap, and a rideable mine cart on rails as paid fast travel with a cooldown.
- Zombies enter from inside the tunnels too: boarded shafts, collapsed walls, side passages.
- Build a hidden passage between the tunnels and the Pack-a-Punch cellar under the inn.
- Make the main tunnel wide enough to drive the vehicle through if the layout allows.

3.3 Make them grand
- Use contrast: tight low passages that open into huge spaces.
- A central hub cavern as the landmark: very high ceiling, multiple levels, rail lines, timber trestle bridges over a drop, a vertical shaft with a lift, heavy mining machinery.
- At least two more memorable spaces, chosen from things like a flooded section, a collapsed gallery with light coming down from the surface, or a wartime bunker section with concrete and blast doors. Keep it consistent with the existing story and don't contradict it.
- Long sight lines in the big spaces.

3.4 Layout rules
- Main routes at least 4 m wide, side passages at least 2.5 m.
- At least three separate connections to the surface, spread across the map.
- No dead end longer than a few seconds of running unless it holds a reward.
- Vertical variety through ramps, stairs, and ladders.
- Each branch gets its own look (lamp color, signage, support style) plus signs pointing to exits.

3.5 Process
- Design three layout concepts, score each against the goals above, pick the best, and record the reasoning in DECISIONS.md with all three diagrams saved.
- Build it as a simple blockout with collision and navmesh, and verify with your pathing audit and a full horde before any art.
- Then do the full art pass with my existing asset packs.

3.6 Atmosphere
- Strings of work lamps, pools of light and deep shadow, shafts of light from above, dust and fog, dripping water, creaking timber, distant rumbles.
- Reverb zones so gunfire and footsteps echo differently in tunnels and caverns, and zombie sounds that carry so players hear them coming.

3.7 Technical
- Complete collision on everything. Navmesh matching the final geometry, spawns inside, all entrances linked. Occlusion culling and sensible light counts. Record frame rate in the hub with a full horde.

PART 4 - WHOLE-GAME FEEL PASS

4.1 Gun feel: punchier fire sounds, muzzle flash and light, recoil and recovery per weapon, shell ejection, satisfying reloads, slight screen kick. Each weapon should feel distinct.
4.2 Hit feedback: hit markers, a distinct headshot sound and marker, impact effects per surface, blood, zombies flinching and staggering where they're hit, and a clear kill confirmation.
4.3 Movement and camera: tighter acceleration and stopping, a sprint with a slight FOV push, landing weight, footsteps per surface, smooth stairs and ledges.
4.4 Audio and music: music that builds with round intensity, round start and end stingers, low-health heartbeat, positional zombie audio, and a balanced mix.
4.5 Round flow and rewards: clear round-change moments, points popups on hits and kills, and satisfying purchase feedback at doors, wall weapons, and machines.
4.6 You may add new mechanics that clearly improve the game. Put each behind an on/off toggle in the config and log it in DECISIONS.md.
4.7 Performance: stable 60 fps with a full horde, no hitches when effects first play.

PART 5 - SET PIECES

5.1 Rocket: faster and far more devastating
- It should feel like a hypersonic missile hitting the earth, wherever it lands. Keep the existing launch sequence and targeting, including firing at the inn.
- Much higher speed with a steep final dive, a glowing streak and vapor trail. Raycast or continuous collision so it can't tunnel through geometry.
- Impact in order: a flash that lights the whole map, a fireball, a fast ground shockwave ring, debris thrown outward, then a tall lingering smoke column with embers and fires.
- Flash first, boom delayed by distance. Deep layered explosion, rolling echo, brief muffled hearing up close.
- Heavy camera shake scaled by distance, rumble, and a physics blast that throws props and ragdolls zombies.
- Crater or scorch mark left behind. Large damage radius with falloff; the player is hurt if too close, with a warning. Kills count for points and the round.
- Preload and pool the effects. Speed, radius, damage, and shake all tunable.

5.2 Ho 229 canopy, outside and inside
- Exterior: a smooth teardrop bubble blending cleanly into the center of the flying wing, a framed windscreen, visible frame with rivets and seals, no gaps or hard seams. Glass with reflections, slight tint, light scratches and grime.
- Interior: seat with harness, instrument panel with gauges, control stick, throttle, rudder pedals, gunsight, wiring, worn painted metal. From inside, the frame is visible without blocking much of the view.
- If the canopy opens, animate it with sound.
- Do the best possible with code, materials, and procedural geometry. If Blender is on this machine, script the mesh changes there and re-import, keeping the original backed up.

5.3 Pack-a-Punch area under the inn: larger and more detailed
- Two to three times the floor area with a higher ceiling, without poking through the inn or terrain. Rework the entrance and stairs.
- The machine is the centerpiece: raised platform, dramatic lighting, cables and pipes, a generator that looks like it powers it.
- Cellar detail: stone and brick, timber beams, barrels, crates, shelves, workbenches, tools, exposed wiring, old lamps.
- Flickering lights, dust, an electrical hum, occasional sparks.
- Enough open floor to fight in, connected to the tunnels by the hidden passage from 3.2.
- Update collision, navmesh, and zombie pathing. The machine must work exactly as before.

PART 6 - MORE REALISTIC CHARACTERS

6.1 Audit every zombie, boss, and player model, then make every improvement possible with what's in the project. If the models are too stylized to reach realism, log a shopping list in BLOCKED.md (model type, format, rig requirements) and set up the import and retargeting pipeline so new models drop in easily. No primitive placeholders, and don't download third-party assets, since this game is headed for Steam and licensing matters.
6.2 Zombies: PBR materials with decayed skin, wounds, dirt, and blood; several body, clothing, and skin variations with random height, build, and tint; smooth animation blending with no foot sliding; attacks that land on the visible hit; hit reactions; head tracking; ragdoll or varied deaths. Bosses get the same and must read as bigger and more dangerous.
6.3 Player: realistic proportions and materials; first-person arms matching the body's clothing; hands gripping each weapon properly, including reloads; subtle sway and head bob with an off switch.
6.4 First-person body: looking down shows chest, torso, and legs with feet on the ground. Head hidden from the camera, legs animated for idle, walk, sprint, jump, ladders, and crouch if it exists. No clipping with the camera or viewmodel. Casts a shadow. No third-person mode.
6.5 Characters cast and receive shadows, have LODs, and the realism work costs no more than about 10% frame rate with a full horde. Add a quality setting if it does.

PART 7 - VEHICLE COMBAT AND GARAGE

7.1 Running over zombies: damage scales with speed, from a stagger at low speed to a kill at high speed. Kills count for points and the round. Each hit slows the vehicle a little.
7.2 Crashes: solid collision with walls and buildings, speed loss and vehicle damage scaled by impact, impact sound and camera shake. Vehicle health on the HUD while driving; at zero it's disabled until repaired at the garage.
7.3 Garage: a location on the map to spend points on upgrades. Three levels each, rising cost: ram damage, speed and acceleration, armor, and one more of your choice. Simple menu showing level, next effect, and cost. Upgrades last the whole match.

RULES
- Never stop to ask. Decide, log it in DECISIONS.md, and continue.
- Don't rewrite systems that already work unless this plan says to rebuild them.
- Reuse the existing HUD styles, fonts, points system, and asset packs.
- Every tunable number goes in one config/resource file, noted in DECISIONS.md.
- Never mark an item done without running the game and your audits.
- Don't break what already works: re-run the audits and a quick full-round test at the end of every part.
- When the whole plan is finished, write docs/FINAL_REPORT.md: everything changed, every decision worth my review, everything blocked, and a full playtest checklist for me and my brother.

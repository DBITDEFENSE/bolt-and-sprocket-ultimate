# UPDATE 39 - "ONE FRONT": THE BELL BOSSES, THE INN AND KALTENBRUNN JOINED INTO ONE MAP, AND A WAR ZONE AROUND THEM

A work order for GPT-6 Astra in Codex.
Repo: C:\Users\Devin\PROJECTS\bolt-and-sprocket-ultimate (Claude Zombies, Godot 4.7.2; code and folders still say `gravelight`).

All standing rules still apply (CLAUDE.md, ULTIMATE_PROMPT*.md, OVERNIGHT_RUN.md and the earlier updates):
- tuning lives in data/gravelight/*.json, never hard-coded;
- tests and smokes for everything; a branch and a worktree (.wt/<branch>) per section; `master` always launches;
- the PROGRESS.md resume line; a T-number in docs/DECISIONS.md for every call (continue from the highest T-number on `master` AND on `playtest/ethan-crossroads`);
- licensed assets only (SOURCE.txt + LICENSE.txt, logged in ASSETS.md, the licence gate), and nothing that blocks a Steam release;
- no real-world Nazi insignia anywhere;
- every player-facing merge ships its 20-30 second trailer and the wiki picks up everything new;
- never kill a Godot you did not start. Off-screen rendered runs are approved.

**Two owner overrides, for this update only:**
1. **The Easter egg guard.** I am changing the bell egg on purpose (section 2). Update the guard test's expected data for that one egg. Every other egg stays untouched and green.
2. **The Sherman moves from round 30 to round 25** (section 5).

**Runs unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, and keep going. If a step needs something only I can do, finish everything else with a clearly marked stand-in and put the exact step in morning/NEEDS_DEVIN.md.

---

## 0. START HERE

**The base branch.** `playtest/ethan-crossroads` holds my brother's playtest fixes and is far ahead of `master` (165 commits on 2026-12-17). Do not lose that work.
- If it passes the unit suite and the smokes, merge it to `master` first and branch from there.
- If another agent is still committing to it, branch from it instead and say so in PROGRESS.md.
- If the playtest order already started the bell bosses, the bell gun lock, or the flak fix, build on that work. Do not duplicate it.

**Read before you change anything:**
- PROGRESS.md, docs/DECISIONS.md (T-249 the Sherman, T-411 the church and its tunnel, T-415 and T-416 the Deep)
- docs/THE_BAR.md, docs/ART_BIBLE.md, docs/CHARACTER_PIPELINE.md, docs/WEAPON_MODELS.md
- docs/HOMAGE_BOSSES.md (the shared boss framework), docs/BOSS_REWORK.md
- docs/BOT_AI.md, docs/PERFORMANCE.md, docs/ONLINE.md, docs/MINIMAP.md
- docs/u36/DEEP_LAYOUT.md
- data/gravelight/map00.json, map01.json, perks.json, perk_layout.json, sherman.json, jet*.json, vehicle_bots.json, rail_stock.json, quests/

**Then write docs/u39/PLAN.md before building anything.** It must hold:
- the measured footprint of both maps and where they sit relative to each other;
- a top-down sketch of the joined map with every door, link and travel route;
- the streaming plan and the frame budget;
- one line per boss;
- your answer to every "you decide" in this order.

---

## 1. THE MODELING PIPELINE (sections 2, 5 and 6 all use it)

This is how we make models now. You are the orchestrator, not the sculptor. Do not try to sculpt organic characters with code.

1. **Concept.** A clean, front-facing A-pose image per character (plus side and back if the tool takes multiple views). Match docs/ART_BIBLE.md and the cast as it looks in the game today, so the new models do not look like they came from another game.
2. **Image to mesh, locally on my RTX 5090.** First choice TRELLIS.2 (MIT). Second choice Hunyuan3D 2.1. Check tools/ for an existing setup first. If you must install, install to C:\Tools\ (never AppData). Do not use any service or plan whose output licence blocks a commercial Steam release.
3. **Blender cleanup, headless** (scripts kept in tools_src/blender/): retopology to budget, real UVs, baked maps, LOD1 and LOD2. Budgets come from docs/PERFORMANCE.md. A boss may spend more than a common zombie at LOD0.
4. **Rig.** Humanoids go onto the shared MZ skeleton (Mesh2Motion or Mixamo, then retarget as CHARACTER_PIPELINE section 6 says). Non-humanoids get their own rig in Blender.
5. **Animate.** Mocap clips (the MoCap Online pack, Mixamo) for anything humanoid. Authored clips for the parts mocap cannot cover. No code-keyframed walking.
6. **Into Godot** with the import presets, an asset_report entry and gallery captures before and after.

**Hard-surface models** (perk machines, tanks, rail cars) keep the scripted Blender generators, with an image-to-3D pass where it adds detail the script cannot.

**If generation cannot run on this PC,** finish the gameplay with a marked stand-in, write the exact fix in morning/NEEDS_DEVIN.md, and keep going.

---

## 2. THE BELL BOSSES

Find the bell Easter egg on the Inn map: the totem and bell steps that lead to the bell gun (the Totenglocke). The voice ids OPR_QUEST_*_BELL_* and OPR_BELL_WRONG_* will lead you to it.

**The change:**
- **Every bell the squad rings spawns a boss.** The squad must kill it before that bell counts and before the next bell can be rung.
- **One unique boss per bell.** Count the bells and design one for each. Difficulty follows the bell's position: the top bell's boss is the easiest and the lowest bell's boss is the hardest.
- **The existing wrong-bell punishment stays.**
- **The bell gun is locked to one player for the whole match** (the first to earn it). Other players see that it is claimed. Handle that player leaving or bleeding out.
- **The egg's final reward does not change.** Each boss also drops its own smaller reward.

**Make them unique and absolutely terrifying.** This is the part I care about most.
- Each boss has its own silhouette, movement, sound signature, arrival, attacks, weak point and death. No reskins of each other or of existing bosses.
- Horror first. The squad hears it before they see it. The lights, the fog and the bells react to it. Use the Fear Director and the ambush tools from UPDATE 36.
- Root them in our own story (docs/CANON.md, docs/LAZARUS.md): the people who cast, hung, rang and were buried under these bells. Original designs only, nothing lifted from another game.
- The player should feel hunted, never overpowered. But no bullet sponges: a fight lasts two to four minutes with a full squad, in stages, and scales with player count.
- Model, rig and animate every one of them through section 1.

**Also:**
- Bots know how to fight each boss and how to stay alive.
- One smoke test per boss, and a Boss Rush entry for each if that mode exists.
- New voice lines go through the usual bake and lip-sync.

---

## 3. ONE MAP: THE CROSSROADS INN AND KALTENBRUNN, JOINED

Join the first two maps into a single, larger map. Later we will join every map the same way until the whole game is one connected world, so build the joining as a system and not as a one-off.

**It is still round-based zombies. This is not a new game mode.** The dead come, the rounds climb, and the squad opens doors with Scrip. One match, one round counter, one economy, one squad.

**The layout.**
- Place the two halves using the story: the rail line and the carters' road already point from the Inn toward Kaltenbrunn.
- The open ground along the train track between them becomes playable space with its own landmarks, cover, wall buys, a training loop and chokes. It must score on docs/THE_BAR.md like any other part of the map.
- It will be a big map. That is fine, but walk every route in the plan and make sure it makes sense: no dead ends, no five-minute walks with nothing happening, and a reason to go to each half.

**Ways to get across. All of them must work in solo, with bots and online.**
1. **On foot,** along the track, through buyable doors and debris.
2. **The underground railroad.** A mine railway runs from the Deep under the Inn to Kaltenbrunn's mine levels. It needs power, the squad rides it in cars, and the dead climb on during the ride. Reuse rail_stock.json and the ore cart work.
3. **By air** (section 4).

**The rules of a joined map.**
- **Zombies spawn where the players are.** A split squad splits the horde by how many players are in each half. Nobody is left alone with a full round.
- **Streaming.** Load and unload by zone. Hold the frame budget in docs/PERFORMANCE.md at round 25 with four players split two and two, on the min-spec profile and the web build. Do not undo the late-round frame-rate fixes from the playtest branch.
- **Navigation.** Bots can plan and walk every link, ride the railway, and regroup after a split.
- **Online.** The host stays in charge. Late join, reconnect and both halves in sync. Add a two-peer smoke with one player in each half.
- **Power.** You decide whether there is one switch or one per half. Log it.
- **Each half keeps its Easter egg, bosses, wonder weapon and traps,** and all of them can still be completed. Requiem is not changed by this update.
- **The round-10 campaign exit to Kaltenbrunn** no longer makes sense as a map change. You decide what the cutscene becomes (for example, it plays the first time the squad crosses). Log it.
- **The minimap** covers the whole joined map.
- **Keep the old stand-alone Inn and Kaltenbrunn** selectable as classic maps until the joined map beats both of their scores on docs/THE_BAR.md. Then the joined map becomes the default.

**Build it for the future.** Put every connection in data (for example data/gravelight/world_links.json: link type, endpoints, cost, travel time, requirements) and write docs/WORLD_LINKS.md explaining how to join the next map. Do not join any other maps in this update.

---

## 4. GETTING THERE BY AIR

- **The bomber is the squad's transport.** The squad boards, it flies them across and lands them on the other side. During the flight players can man its guns. You set the Scrip cost and the cooldown.
- **The fighter jet is the solo option.** A player can fly it across and land it themselves, but they arrive alone.
- **Bots follow a solo pilot.** When a player flies across alone, the bots get into their own fighters, take off, form up on the player and land near them (vehicle_bots.json). Human players are never moved against their will.
- **Bots fight from the air like real pilots.** They dogfight the flying enemies, strafe the dead and drop bombs on hordes near the squad. Use the same safety judgement as the Sherman's gunner: never fire or bomb within a safe distance of a player.
- **The flak cannons work during every flight** (the playtest fix).
- **A crash, a bailout or a shot-down bot always resolves cleanly.** Nobody ends up stuck or lost in the air, and bots get back to the squad.

---

## 5. MAKE IT FEEL LIKE A WAR ZONE

**The Sherman comes at round 25 now, not 30.** Keep its shape: it helps for the following rounds and the dive bomber ends it ten rounds after it arrives. Move the voice lines, docs, tests and anything else tied to round 30. If the round-30 army exfil from the playtest order exists, keep it at 30 and make sure the two events do not collide.

**Enemy heavy tanks: a Tiger and an IS-2.**
- They are crewed by the dead and are on nobody's side. They attack the players, the bots, the Sherman and the zombies.
- They arrive at random. You set the first possible round, the odds and the cap. Never more than one at a time, and never during a boss fight, a bell boss, an exfil or a transport flight.
- The squad gets fair warning: engine noise, ground shake, a voice line. Shells are telegraphed, there is always cover, and a tank never camps a spawn or a downed player.
- They can be killed: weak rear armour, the Panzerschreck, explosives, the Sherman's 75 mm, the jet's rockets and bombs. A kill pays a reward worth the fight.
- Models through section 1 (hard-surface), with no insignia.

**The war around the map gets louder as the rounds climb:** more aircraft overhead, artillery landing closer, fires, flares and wrecks. Zombies caught in the crossfire die to it. All of it stays inside the frame budget and never hides enemies at fighting range.

---

## 6. PERKS

- **Each perk has exactly two machines on the joined map:** one on the Inn side and one on the Kaltenbrunn side. Set them in perk_layout.json and remove the extras. Buying a perk at either machine is the same perk.
- **New perk machine models through section 1.** Each machine gets its own cabinet shape, lit signage, a working animation when bought, and a dark, dead look when unpowered. They should look as good as the best models in the game.
- Run the facing test from the Fernflug pass on every machine so none face a wall.

---

## 7. PROVE IT

- The full unit suite and every smoke, plus the new ones: one per bell boss, the railway ride, the bomber transport, the solo jet with bots following, a tank spawn and kill, the two-peer split-squad smoke.
- A bot soak on the joined map to round 30, before and after: rounds reached, downs per round, Scrip per round, frame times. Log the numbers.
- Score the joined map on docs/THE_BAR.md with evidence.
- Before and after captures into morning/screenshots/u39/.
- The egg guard is green, with only the bell egg's expected data changed.

## 8. USAGE BUDGET

My usage is limited. End every section with a commit, a PROGRESS.md entry and a "RESUME HERE:" line that says exactly what is next. If you run out, I will say "continue" in a new session and you pick up cleanly. Spend the allowance on working, verified changes, not on long explanations.

**Order:** section 0, then 1, 2, 3, 4, 5, 6, 7. Merge each section to `master` when its tests and smokes pass.

## 9. FINISH

- The 20-30 second trailer: a bell boss arriving, the railway ride, the bomber landing the squad, bots in fighters, a tank fight.
- Play.bat buttons: "Bell boss gallery", "Joined map - start at the Inn", "Joined map - start at Kaltenbrunn", "Tank test", "Air travel test".
- Merge to `master` and push.
- morning/MORNING_REPORT.md, short and readable on a phone: what changed, every call you made for me, the soak numbers, what does not work yet, and what Ethan should test first.
- morning/NEEDS_DEVIN.md: anything only I can do.

## DONE WHEN

- Every bell spawns its own boss, top easiest to bottom hardest, and each one is frightening to meet.
- The Inn and Kaltenbrunn are one map I can cross on foot, by underground rail, by bomber or by fighter, in solo, with bots and online.
- Bots follow me in their own fighters and fight from the air.
- The Sherman arrives at round 25 and a Tiger or an IS-2 can roll in and attack everyone.
- Each perk has two machines and they look good.
- It still plays like round-based zombies and holds its frame rate.

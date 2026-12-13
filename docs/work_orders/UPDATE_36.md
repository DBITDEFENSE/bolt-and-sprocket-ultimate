# UPDATE 36: THE DEEP (three levels under the Crossroads Inn, Mole Rat Rum, and the fear)

The owner, 2026-12-13: **"I want a whole underground system. We already have a basic one with the cellar, but I want
2 to 3 layers beneath the first map. I want it to be detailed... maybe even add a perk called Mole Rat... certain areas
to unlock, you have to blow up the dirt with a grenade... I want more jump scares, like zombies will pop out of the roof
and try to grab you... I don't ever want the player just to feel OP all the time. I just want them to feel terrified...
the demons that are flying, they can grab you and you see their face and you gotta try to shoot them, and when you shoot
them they crash to the ground with you, or they just drop you and you panic to deploy your parachute. I want it to be
more vivid and a little more emotional."**

All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..35 apply. Every reading of the owner's words
below is a decision: log it in `docs/DECISIONS.md` under this update's T-numbers. Work unattended: never stop to ask,
pick the sensible option, log it, keep going. If a phase gets stuck, cut it into smaller pieces and ship the pieces.
Do not go silent: commit after every working step and keep the `RESUME HERE:` line in `PROGRESS.md` current.

**Rendered off-screen runs are approved** for this update (screenshots, the grab close-ups, the walkthrough clip):
`--position -4000,-4000`, `--audio-driver Dummy`. Never kill a Godot, Claude or Codex process you didn't start.

---

## 0. Before anything: you are not alone in this repo (read this first)

You are **Codex**, not Claude. The repo's rules file is `CLAUDE.md`; treat it as your `AGENTS.md`. Read, in order:
`CLAUDE.md`, `PROGRESS.md`, `docs/NOT_DONE.md`, the DECISIONS paragraphs for T-027, T-229, T-232, T-240, T-284, T-295,
T-368b, T-412, T-413, T-414 (and anything they point to), `docs/work_orders/UPDATE_30.md` for the work-order format,
`gravelight/tools_src/gen_map00*.gd`, `data/gravelight/map00*.json`, `gravelight/enemies/zombie_terror.gd`,
`gravelight/enemies/nachtmahr.gd`, `data/gravelight/jet.json` ("demons"), `data/gravelight/perks.json`,
`perk_layout.json`, `perk_lore.json`, `gravelight/weapons/grenade.gd`, `gravelight/player/cutthroat.gd` (the newest perk:
copy its pattern), `gravelight/tools_src/egg_guard.gd` and `test_u11_egg_guard.gd`.

Other agents are working in this repo at the same time (Claude sessions on `claude/*` branches such as
`claude/bot-ai`, Codex sessions on `codex/*` branches, and sometimes uncommitted work in the main checkout). Recent
work you must build on, not redo: the crypt and its gate (T-414, merged), and **"Give sprinters a vault, grab and throw"**
(commit 50f35b36: `sprinter_vault.gd`, grab code in `zombie.gd` and `player.gd`, `test_sprinter.gd`). The sprinter
already grabs and throws players: **reuse its player-side grab state for the ambushes** (§6) instead of writing a
second one, and keep `test_sprinter.gd` passing.

So:
1. Work **only** in your own worktree, **`.wt/u36-deep` on branch `u36-deep`**. The launcher already created it from
   `master` at 11d3ebc5; start at Phase 0. Never edit, stash, reset or commit in the main checkout or in another
   worktree.
2. **Do not merge into `master` and do not push `master`.** Push `u36-deep` only. At the end, merge the then-current
   `master` **into your branch**, resolve conflicts there (other sessions' work wins on anything that's theirs; your
   work wins on anything new), run the suite, push, and write the merge step for the owner in
   `morning/NEEDS_DEVIN.md`.
3. T-numbers: provisional from **T-415**. Before your final commit, check `master`'s and every live branch's DECISIONS
   for the highest T-number and renumber yours to follow it if needed.
4. If `PROGRESS.md` in your worktree already has an UPDATE 36 `RESUME HERE:` line, you are a resumed run: continue
   from it.

## 1. The name

The mode is **CLAUDE ZOMBIES**; "Gravelight" is the old name, being phased out. In this update: every new player-visible
string, data `_doc`, doc title and launcher entry says Claude Zombies, never Gravelight. Fix any player-visible
"Gravelight" you meet in the files you touch. **Do not rename folders, class names, `res://gravelight/...` paths or
save keys** (that would break every path, save and test); list the internal ones that remain in
`docs/u36/GRAVELIGHT_LEFTOVERS.md` so the owner can schedule a rename later.

## 2. How the owner's words were read

1. **"2 to 3 layers beneath the first map"** (T-415). The first map is **Map 0, the Crossroads Inn** (`map00`).
   Its existing underground (the Old Cellar under the bar hatch, the church crypt and the tunnel between them, floor at
   `CELLAR_Y` −3.2) becomes **Level −1**. Under it go **Level −2** and **Level −3**, plus a small **Level −4** (one
   deep room, the payoff). That's "2 to 3 layers" below the cellar, done properly. The Deep is in the same scene as the
   surface: one map, not a loading screen, so the horde follows you down.
2. **"detailed"** (T-416). Hand-placed rooms with a purpose and a story, built by the generator scripts
   (`gen_map00_deep.gd`, following `gen_map00_church.gd`'s style), not a procedural maze. Every room passes the map
   scorecard "THE BAR" (UPDATE 10) and gets its own props, lighting, ambience and a reason to go there.
3. **"blow up the dirt with a grenade"** (T-417). **Blast walls**: packed-earth and rubble walls that only explosives
   open. They gate shortcuts, secrets and two main routes.
4. **"a perk called like Mole Rat"** (T-418). **Mole Rat Rum**, the tunneller's perk (see §5). The name follows the
   house style (Ironhide Stout, Marathon Malt, Cutthroat Kirsch...): a drink.
5. **"zombies pop out of the roof and grab you", "more jump scares", "never feel OP", "terrified"** (T-419). An
   **Ambush** system (ceiling, wall, floor and coffin grabs with a fight-back mini-game), and a **Fear Director**
   above it that times scares from how safe the player feels. It extends T-284's `ZombieTerror`; it does not replace it.
6. **"the demons that are flying... grab you... you see their face... crash to the ground with you... or drop you and
   you panic to deploy your parachute"** (T-420). The Nachtmahr gets an **on-foot hunting form** that snatches players
   off the surface, and a **redesign**: the jet keeps its numbers (an art pass changes no timings), and both forms share
   the new model.
7. **"more vivid and a little more emotional"** (T-421). The player's own body reacts: breath, heartbeat, shaking hands,
   voice lines, squadmates who shout for you and come back for you. Fear is personal, not just loud.

## 3. The Deep: the layout (Phase 1, T-416)

Start with `docs/u36/DEEP_LAYOUT.md`: a top-down plan per level (ASCII or a generated PNG), the y of every floor, every
connection, every blast wall, spawn point, buy and scare spot. Measure the real Old Cellar, crypt and tunnel from the
generators first, and build down from the real numbers. Then build. Suggested depths (adjust to what the geometry
needs, log it): Level −1 at −3.2, Level −2 around −10, Level −3 around −19, Level −4 around −27.

The lore must agree with what exists (`archive_lazarus.json`, `dossiers.json`, `intel.json`, `machine_lore.json`,
the Lazarus origin from UPDATE 11). If nothing places a site under the Inn, the readings below stand. If something does,
the lore wins and you adapt the rooms. Log either way.

### Level −1: the Undercroft (exists; gets new exits)
Keep the Old Cellar, the crypt and its gate (T-414's fix must still hold: the gate cannot be bypassed), and the tunnel.
Add:
- **The bricked arch** in the Old Cellar's west wall: an old arch filled with rubble and a chalk warning. Blast wall.
  Shortcut down to Level −2.
- **The yard well**: the well in the yard becomes a shaft with a rope ladder to Level −2 (a slow climb, both ways; you
  are helpless on it, so it's a scare spot). Bought open with points.
- **The ossuary hole** behind the founder's tomb in the crypt: a points door (the main route down for a squad
  without grenades).

### Level −2: the Smugglers' Galleries (the main new floor)
Old smugglers' tunnels from before the Inn, timber-propped earth, brick where someone could afford it. Low ceilings,
roots, lanterns that someone else lit. Rooms (all connected; at least two loops so a squad can train zombies):
- **The Root Hall**: the crossroads oak's roots come through the ceiling. The signature **ceiling grab** room.
- **The Brine Cistern**: a flooded stone cistern, knee-deep water (slows movement, splash sounds that bring zombies,
  things under the surface). A narrow walkway along one wall.
- **The Smugglers' Chapel**: a hidden chapel the smugglers used. Holds the **Mole Rat Rum** machine. The chapel is
  safe to stand in until it isn't.
- **The Tally Room**: ledgers, crates and a wall buy (a WW2 weapon the Inn doesn't have yet, or an ammo box: decide by
  the map's economy and log it).
- **The Crawl**: a 0.9 m crawlspace you go through crouched or prone. Short, a shortcut, terrifying. Mole Rat Rum
  makes it fast.
- **The Collapse**: a tunnel that has partly fallen in. A blast wall into a secret side room (a dig-spot cache, see §5).

### Level −3: the Workings
Older and deeper: a worked-out mine or an excavation (pick by the lore) that someone in the war used and left in a
hurry. Rails, a hand-cranked lift cage, pump machinery, a cut-stone gallery, dead work lamps. Rooms:
- **The Lift Shaft**: a cage lift from Level −2 (bought, slow, loud; a scare spot: things on the shaft walls).
- **The Rail Gallery**: a long straight gallery with a mine cart, the best place to train zombies and the worst place to
  be when the lights go.
- **The Pump Hall**: big, two levels, a power switch for the Deep's lights. With the power off the Deep is dark except
  your lamp; switching it on is its own small objective (it can be turned off again by the Fear Director, §6).
- **The Survey Office**: maps of the tunnels on the wall; a note that hints at what's below.
- **Two blast walls** here, one of them the **main route** to Level −4 (so the payoff needs an explosive: see §4's rule
  that grenades are never a soft-lock).

### Level −4: the Bottom
One room, natural rock, wrong. The deepest point and the reason for the Deep: the payoff. Make it feel like the
end of the world under the Inn: the oldest thing on the map, a sound that shouldn't be there, maybe the source of the
oak's sickness. It holds something worth the trip (pick and log: a wonder weapon pickup if the design allows, a
tier IV perk upgrade spot, a big intel piece, or a boss gate for a later update). **Do not touch the map's existing
Easter egg steps or items** (§9).

### Everything every level needs
Zombie spawn points (barriers in the walls, holes in the floor, coffins), navmesh and nav links (ladders, the well,
the lift, drops), the minimap and pause map per level (a level switcher, the current level shown automatically),
the quest log, ambience (`map00_ambience.json` gets the Deep's beds: drips, creaking props, distant digging), lighting
that keeps the light budget (use `docs/ART_BIBLE.md`: desaturated war-film realism), occlusion so the surface and the
Deep don't draw each other, and a power-off state. Bots must be able to go down, fight, use the lift and the well, and
come back up (`player_bot.json`, `routes_map00.json`).

## 4. Blast walls (Phase 2, T-417)

- A blast wall is a data entry (`map00.json` "blast_walls"): its id, the opening it reveals, its health in blast
  damage, the explosives that count (frag; any other explosive the game has: rockets, the Rocket Man perk's blasts,
  mines; list them from the code, not guesses), and its look.
- **Readable**: cracks, a chalk mark, loose earth trickling, a faint draft sound behind it. Players must learn
  "cracked wall = grenade" in one look. A tooltip the first time one is seen ("Loose earth: an explosion would open it").
- **Satisfying**: a big dust burst, earth and timber that fall as physics debris (use the debris system from the zombie
  motion work if it exists on your base), lamps swing, a rumble, dirt rains from the ceiling for a few seconds.
  Sometimes something was walled in behind it (a scare, logged per wall).
- **Never a soft-lock**: grenades refill at round start as they already do (check); if a squad is out of explosives
  and a main-route wall is the only way on, a **charge crate** near it sells one demolition charge for points. Write a
  test that proves every main route can be opened with zero grenades in hand.
- **Online**: the host decides when a wall opens and tells every peer; a late joiner sees opened walls opened.
- **Bots** throw a grenade at a blast wall the squad is waiting at (and say so), and use the charge crate if they must.

## 5. Mole Rat Rum (Phase 2, T-418)

Follow `perks.json`'s schema exactly (cap, classic cap, tiers, `upgrades`, perma tier IV if the system has it),
plus `perk_layout.json`, `perk_lore.json` (who brewed it and why; it fits the smugglers), a machine model built by a
Blender script like the others, a jingle (an original one, in the house style), its icon, and the effect keys read by
the code (like Cutthroat). Proposed tiers (tune, log the final numbers):
- **I**: move fast while crouched and prone and through the Crawl; immune to the dust-blind and stagger from cave-ins
  and blast walls; **dig spots**: soft earth piles around the Deep that a Mole Rat can melee-dig for points, ammo,
  a grenade, or rarely a perk-shard / intel. Without the perk they stay shut.
- **II**: one grenade opens any blast wall; cracked walls glow faintly through the earth within 12 m; **tremor sense**:
  a short rumble and a sound when an ambusher is in the ceiling or floor within 6 m. *It warns you; it never cancels
  the grab.*
- **III**: break free of grabs faster (the fight-back needs less); a dig spot can turn up a "tunnel rat" pistol
  pickup (a WW2 revolver or the like, from the existing pool).
- **IV** (if perma tiers exist): you burrow: a short, cooldown dodge through the dirt floor that drops you a few metres
  away in the Deep only.
Mole Rat Rum is **useful down there and nearly useless on the surface**, on purpose. It must not make the player feel
safe: it trades fear for a little information.

## 6. Ambushes and the Fear Director (Phase 3, T-419)

### Ambushes (the grabs)
New zombie entry behaviours, each placed at **scare spots** marked in the generator (and allowed elsewhere in the Deep
by the director):
- **Ceiling grab**: earth or roots burst, a zombie half-out of the ceiling grabs the player by the head and shoulders.
- **Wall burst**: through a wall, a coffin niche in the ossuary, a stack of crates.
- **Floor grab**: hands out of the dirt or the cistern water take the ankles: rooted for a moment, weapon still usable.
- **The one that waits**: a corpse that is just a corpse for the first two passes and gets up on the third.

**The grab itself** (ceiling and wall): the camera is yanked toward the zombie's face (close, lit by your own lamp),
the weapon is knocked low, the screen tightens, audio drops to your breath and its noise. To break free: **shoot it in
the face** (hip fire works, ADS is locked), **or knife it**, **or mash** the interact key (the existing "struggle" input
if there is one). A squadmate can shoot it off you. Damage ticks while held; failing (about 3 s, tune it) means a big
hit and a knockdown, **not an instant down**, except on the hardest setting. After a grab: your hands shake for a few
seconds (more weapon sway), your breathing is loud, and the screen calms down slowly.

Fair rules: a grab never comes from a spot the player couldn't have seen coming if they'd looked (cracks, dripping
earth, a wrong sound: the tell is always there, just small); never two grabs on the same player inside 45 s; never
a grab while the player is reviving someone or already downed; one grab per squad at a time in solo-sized squads.

### The Fear Director
A director (`gravelight/enemies/fear_director.gd`, data `data/gravelight/fear.json`) that every peer runs for its own
player (presentation decisions) and the host runs for gameplay decisions (ambush spawns, lights). It keeps a **calm
score** per player: high health, full perks, high kills per minute, no damage taken for a while, standing with the squad,
lights on = calm. When a player is too calm for too long, the director **spends scare budget**:
- an ambush at a valid scare spot near them;
- **the lights go**: the Deep's power trips (lamps die one after another down the corridor toward the player), and
  someone has to go back to the Pump Hall;
- a **cave-in** that drops between the player and the squad (separates you for 10 to 20 s; a second way round always
  exists);
- sound: digging behind the wall, a voice that sounds like a squadmate's from the wrong direction, your name;
- a brief false calm: everything goes quiet. Silence is a scare.
It also gives **relief**: after a big scare, a quiet stretch. The curve is tension, release, tension, like a horror
film, not constant noise. It never spends budget on someone who is already struggling. It caps scares per round,
never repeats the same scare twice in a row, and logs every decision (a debug overlay on the F1 panel shows the calm
score and the budget).

**"I don't want the player to feel OP"**: the director is the main tool. Do not quietly nerf weapons or perks map-wide.
Inside the Deep only: zombies hit a little harder in the dark, lamps draw them, and long-range power (an upgraded LMG
across a big room) is limited by the Deep's tight sightlines, which is a map-design answer, not a number change.
Log every balance change you do make.

**Settings**: a **Fear** setting (Off / Normal / Nightmare; default Normal) under Gameplay, and the existing
accessibility settings (flashes, shake, motion) still win over every effect here. Off keeps the map and ambushes'
gameplay but drops the director's extras.

## 7. The Nachtmahr: redesign and the snatch (Phase 4, T-420)

### The redesign (art; shared by the jet and the new form)
The owner thinks the demon's design needs work. Rebuild `tools_src/blender/world/nachtmahr.py`'s model so it reads
from far away and is horrifying up close: an emaciated human torso, long arms ending in hooked hands, wings of stretched
skin over finger bones (a bat's build, a man's proportions), a face made for the close-up (the grab is the money
shot): a gas mask fused into the skin (STAUB was airborne: fit it to the Lazarus lore and log it), cracked eyepieces
with eyes moving behind, a jaw that unhinges past the mask. Keep the node names the jet code expects (`Body`, `WingL`,
`WingR`, `Eyes`) or update the code that reads them. LODs. Animations: flap, glide, dive, grab, carry, shot-reaction,
death spiral. **The jet's gameplay numbers in `jet.json` do not change** (art pass rule). Screenshot old vs new.

### The snatch (new, on foot)
- Where: the surface of the Crossroads Inn (the yard, the grounds, the airfield if the map has it) in data-set rounds
  and special rounds; also at the **yard well** and other open shafts: it can snatch a player climbing out of the Deep.
  Never indoors, never underground (it can't fit, and the tunnels should be safe from *that* at least).
- The approach must be fair: its screech and its shadow first, a squadmate callout, a short window to look up and
  shoot it before it lands.
- **The grab**: it hits, the player is lifted. Camera: you're held facing it, the face fills the screen, wind,
  wingbeats, the ground falling away under you if you look down. You can fire (hip only) at its face; squadmates can
  shoot it from the ground.
- **Kill it low** (under a data-set height): it crashes with you. A tumble, a hard landing (fall damage reduced,
  a stagger, dirt in the screen), its body thrashing next to you before it dies.
- **Kill it high**: it lets go. **Freefall**. A **DEPLOY** prompt and your heartbeat. Deploy in time and you drift
  down (reuse the game's parachute if one exists, e.g. from Fernflug or Skyhook Sekt; else build a simple one). Too
  late = a hard landing that **downs** you, never an instant death.
- **Don't kill it**: after a data-set time it drops you on purpose from its full height, somewhere bad (into the
  horde, onto a roof). Same freefall.
- Rate caps: one snatch at a time per squad, cooldowns, never on a player who was snatched in the last 2 rounds,
  never on the last standing player in solo without a revive available (that's cruelty, not fear).
- Online: the host simulates the demon and the carry; the carried player's own camera effects are local; the carried
  player is visible to everyone, dangling, shouting.
- Bots: shoot at a demon carrying a squadmate (and call it), revive a dropped one.

## 8. Vivid and emotional (Phase 5, T-421)

Fear lands when it's personal. Across the ambushes, the snatch and the Deep:
- **The player's body**: breath that speeds up in the dark and after a grab; a heartbeat in tight spots and on the
  rope ladder; hands that shake after a scare; a sharp intake of breath when a light dies beside you. All presentation,
  per peer, data-driven, respecting the accessibility settings.
- **Voices**: new lines for each playable character for being grabbed, freed, snatched, falling, deploying, landing,
  going into the Deep for the first time, the lights going out. Write them in `voice_scripts/` in each character's
  voice. Generate with ElevenLabs if `ELEVENLABS_API_KEY` is set; otherwise add the script to `morning/NEEDS_DEVIN.md`
  and use the existing fallback. Recorded takes from the owner's friends still override.
- **The squad**: bots and players get quick-chat lines ("It's got him!", "Shoot the ceiling!", "Where are you?"), bots
  rush to a grabbed squadmate, and a separated player hears the squad calling their name.
- **The Deep's mood**: the deeper you go, the quieter the music and the louder your own body. Level −4 has almost no
  score at all.
- **Small moments**: a dead smuggler's letter in the Tally Room, a child's drawing in the chapel, names scratched in
  the Crawl's wall. Short, in the archive's plain style, no new lore that contradicts the old.

## 9. Hard rules for this update

- The **Easter egg guard test** (`test_u11_egg_guard.gd`, `egg_guard.gd`) must pass unchanged. Do not move, rename or
  alter any egg step, item or trigger on map00. If the Deep needs a hook for a future egg, leave an unused marker.
- T-414's crypt gate cannot be bypassed: no new route reaches the crypt from below without opening the gate.
- Gameplay timings, hitboxes, navmesh and prompts outside the Deep don't change, except where this order says so
  (the snatch, the Fear setting). Log every exception.
- Licensing: CC0, our own work, or CC-BY with credit; `LICENSE.txt` + `SOURCE.txt` in every new asset folder;
  `python -I tools/assets_manifest.py --check` passes. No real brand names in game text.
- Jakub is a person and a hero: never grabbed as a joke, never a zombie.
- Secrets from environment variables only; never commit keys.
- Performance: the Deep must hold the game's frame-time target on the owner's PC (run the FPS bench before and after;
  log both).

## 10. Sections

| T | Phase | What | Branch |
|---|---|---|---|
| T-415 | 0 | setup: worktree, reading, `DEEP_LAYOUT.md`, the plan | `u36-deep` |
| T-416 | 1 | the Deep: Levels −1 to −4, nav, minimap, lights, ambience, bots | `u36-deep` |
| T-417 | 2 | blast walls (+ charge crate, online, bots) | `u36-deep` |
| T-418 | 2 | Mole Rat Rum (+ dig spots, machine, jingle, lore) | `u36-deep` |
| T-419 | 3 | ambushes + the Fear Director + the Fear setting | `u36-deep` |
| T-420 | 4 | the Nachtmahr redesign + the snatch + freefall/parachute | `u36-deep` |
| T-421 | 5 | vivid: body, voices, squad, small moments | `u36-deep` |
| T-422 | 6 | finish (below) | `u36-deep` |

One branch is fine (you are one agent); commit each phase on its own so any finished phase is usable even if a later
one stalls. If a phase can't be finished, finish the parts that work, write what's left in `docs/NOT_DONE.md`, and
move on to the next phase. Never leave the branch in a state that doesn't launch.

## 11. Tests (write them as you go, not at the end)

Unit tests (GUT): blast wall health and explosive types; the zero-grenade route proof; Mole Rat Rum's effects per tier;
dig spots shut without the perk; ambush fairness caps (45 s, no grab while reviving or downed, one at a time); the grab
break-free by face shot, knife and mash; the Fear Director's budget, caps, relief and "never on a struggling player";
the snatch's kill-low / kill-high / time-out outcomes and the deploy window; the Fear setting's Off; online sync of walls,
grabs and the carry (against the existing net mock); the egg guard; the crypt gate.
Smokes: a bot squad walkthrough that goes from the surface to Level −4 and back (both main routes); the existing map00
smokes still pass. Run the unit suite once at the end of each phase on your branch, and the full suite at the finish.

## 12. Finish (T-422)

- Off-screen screenshots: every room of every level (power on and off), a blast wall before/after, a ceiling grab
  close-up, the Nachtmahr old vs new, the snatch from the victim's view and from the ground. Put them in
  `docs/u36/shots/`.
- A 20 to 30 s clip of the Deep if a rendered clip can be made (follow UPDATE 24's trailer tool if it exists; else say so).
- A **Fear check** in `docs/u36/FEAR_CHECK.md`: 12 short scripted runs, each with what the player sees and whether it
  scared (be honest: a scare that doesn't land gets reworked or cut).
- `docs/DECISIONS.md` T-415..T-422 (renumbered if needed); `PROGRESS.md` with a `RESUME HERE:` line;
  the launcher's news entry with pictures; `morning/MORNING_REPORT.md` (short, phone-readable: what's new, how to try
  it, what's not done); `morning/NEEDS_DEVIN.md` (the merge step to master, any voice lines to record, anything only
  he can do); `docs/u36/GRAVELIGHT_LEFTOVERS.md`.
- Merge the current `master` into `u36-deep`, resolve, run the suite once more, push `u36-deep`.
  **Do not merge into master.**

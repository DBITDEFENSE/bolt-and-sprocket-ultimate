# UPDATE 27 — "FINISH HIM, THEN FLY": COMBO TAKEDOWNS, AN EASIER JET WITH MISSILES, V2 INTERCEPTS, AND AN AIRSHIP BOSS

A work order for the `bolt-and-sprocket-ultimate` repo (TERMS & CONDITIONS / CLAUDE ZOMBIES, Godot 4.7.2). All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..26 still apply:
- data-driven tuning, tests, smokes, a branch per section, `master` always launches;
- the `PROGRESS.md` resume line; `docs/DECISIONS.md` for every call (continue from the highest T-number already there);
- licensed assets only (`SOURCE.txt` + `LICENSE.txt`, the licence gate); no real-world brand names in player-facing text; no real insignia;
- **the Easter egg guard test stays green**;
- every player-facing merge ships its 20–30 second trailer (the UPDATE 24 rule), and the wiki picks up everything new;
- the respect rules from UPDATE 11 §8.

**This update stands alone.** If an earlier update is unfinished, leave it for its own run and don't touch its branches.

**Runs fully unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, fix what you find, and keep going. Merge each section into `master` when its tests and smokes pass. If a step needs something only I can do, finish everything else, put the exact step in `morning/NEEDS_DEVIN.md`, and keep going with a stand-in. If a usage limit cuts the session, checkpoint `PROGRESS.md` so rerunning this prompt picks up where it stopped.

**Rendered off-screen runs are approved** for captures, feel clips and trailers (off-screen windows on my PC, `xvfb-run` in the cloud). Never kill a Godot you didn't start.

## 0. DO NOT STOP
I'm away until this is finished. **Do not end your turn, summarize, or wait for me** until every section is done, merged and pushed. Your only stopping point is §11 FINISH.

## THE GOAL
**Part A, on the ground:** takedowns that look great and chain together easily.
**Part B, in the air:** the Ho 229 gets easier to fly and land, gains missiles, teaches bombing and missiles properly, can shoot down V2 rockets for a perk, has demons you can actually hit, and gets an aerial boss.

## ORDER
1. Read `PROGRESS.md` and the last morning report.
2. **For Part A,** read UPDATE 25's work: `docs/u25/`, DECISIONS T-350..T-359, `data/gravelight/feel/*.json` (especially `melee.json`), the shove, the body shield and the knife lunge in `weapon_holder.gd` and `player.gd`, the off-hand IK, the zombie ragdoll, stagger and gore code (`zombie_ragdoll.gd`, `zombie_gore.gd`, `zombie_contact_lock.gd`), and the grab helper in `homage_boss.gd`.
3. **For Part B,** read UPDATE 23's work: `docs/u23/` (especially `flight_model.md`), DECISIONS T-330..T-338, `data/gravelight/jet.json`, `gravelight/world/jet/*` (`flight_model`, `jet_instructor`, `jet_flight` and its `_howto`, `jet_gunnery`, `jet_hud`, `jet_camera`, `jet_rules`), `gravelight/world/airfield/*`, the flying demons (`nachtmahr.gd`), the V2 site on Map 0, and `smoke_jet_flight`.
4. In a cloud session, run `tools/cloud_setup.sh` first.

---

## HOW TO RUN THIS: the agent team
You (the main session, **Fable 5.2, effort High**) are the **lead**: you own the takedown design, the flight-feel targets, every review and merge.

| Task | Model | Effort |
|---|---|---|
| §1 Takedown system, the combo chain, cameras | **Opus** | High |
| §2 Takedown animations (first-person arms and zombie reactions), sound, gore | **Opus** | High |
| §3 Easier flight: the assist levels, the instructor, pad and mouse | **Opus** | High |
| §4 The longer runway and landing help | **Sonnet** | High |
| §5 Missiles, lock-on, the bomb sight | **Opus** | High |
| §6 Flight school (the tutorial) | **Sonnet** | High |
| §7 V2 intercepts and the perk | **Sonnet** | High |
| §8 Demons you can hit | **Sonnet** | Medium |
| §9 The airship boss | **Fable** designs, **Opus** builds | High |
| Bots, online sync, wiki entries, captures, trailers, test upkeep | **Sonnet** / **Haiku** | Medium / Low |

Branches `u27-<sec>-<slug>`, at most ~4 workers at a time. **Review every branch yourself:** run the tests and smokes, watch every takedown and a full flight in captures, check the acceptance list.

---

# PART A: TAKEDOWNS

## 1. THE TAKEDOWN SYSTEM
**What a takedown is:** a short, brutal finishing move on a zombie, triggered with one button when the zombie is vulnerable. It kills it outright and leaves you ready for the next one.

### 1.1 When you can do one
A zombie is **open** (a clear prompt and a highlight on it) when it is any of these:
- **staggered** (from a shove, a slide or dive hit, a headshot that didn't kill, an explosion, a wonder-weapon effect);
- **crippled** (a crawler, or a leg shot off);
- **unaware** (hit from behind);
- **held** as a body shield (UPDATE 25).

Press the takedown key within ~2.5 m and facing it. Reuse the knife lunge's magnetism so you snap to the right spot. Pick a default bind that's free on keyboard and controller; holding melee is the fallback.

### 1.2 Easy to combo (the main requirement)
- **The chain window:** after any takedown, for ~1.2 s, the nearest zombie within ~4 m becomes open automatically. Press the key again and you flow straight into the next takedown with no return to idle. Each link is a different move.
- **Cancel into anything:** the last third of every takedown can be cancelled into a shove, a slide, a shot, a reload or another takedown. **You're never locked in an animation while something hits you from behind.**
- **Protected, but not free:**
  - during a takedown you take greatly reduced damage from the front and can't be grabbed;
  - zombies behind you still hit;
  - after a chain ends there's a short cooldown, so it can't run forever in a corner.
- **The combo meter:** a small counter on the HUD (x2, x3, …) with a rising sound. **The chain pays:** bonus Scrip per link, and at x3, x5 and x8 a reward. For example, x3 gives a small heal, x5 an instant reload of your held gun, and x8 a shockwave that staggers everything near you, which sets up more takedowns.
- **Directional choice, optional:** holding a direction picks the style (forward: knife; back: throw; left or right: use the wall or the floor). With no direction, the game picks the best one for the spot. A new player gets cool results by pressing one button.

### 1.3 The moves
Build at least **16**, spread across these kinds, so chains don't repeat:
- **Knife:** from the front, from behind, a low one on a crawler, and a two-hit on a tall zombie.
- **Gun:** a muzzle shove and point-blank shot (pistol, SMG, rifle and shotgun each get one); a rifle-butt strike; a bayonet thrust where the weapon has one.
- **Bare hands:** a neck break, a throw over the hip, a knee and elbow.
- **The world** (when one is in reach):
  - into a wall;
  - over a railing or ledge (they ragdoll off it);
  - onto a table or bar;
  - into a fire, the Crane Drop zone or live cables;
  - through a window barricade.

  Tag the usable props and edges in data per map; **no navmesh or collision changes**.
- **From the body shield:** finish the held zombie, then throw it into the others.
- **Perk and weapon flavour:** a few moves change with what you own, such as a wonder weapon's own finisher, or a faster flourish with a movement perk. Hooks only; don't change any perk's existing effect.

### 1.4 Who it works on
- **Ordinary zombies:** every move works.
- **Special types:** each gets a data flag: full takedown, a special longer one (for example, cracking a Glasshide's glass), or immune.
- **Bosses:** no instant kills. Instead, a boss that's staggered in a weak phase can take a **boss takedown**: a big scripted hit that removes a chunk of health. Add one for each existing boss where it fits its framework. If a boss doesn't suit one, skip it and log why.
- **Never:** companions, named characters, civilians, Jakub.

## 2. HOW THEY LOOK, SOUND AND FEEL
- **Camera:** first person stays the default: your arms and the off-hand do the work (the UPDATE 25 arms and IK). Add a setting, "Takedown camera: first person / cinematic", where cinematic pulls out to a quick third-person angle for the big ones. It's never forced in online play if it would hide danger.
- **Speed:** short. 0.6–1.1 s each, with a hit-stop on the impact frame and a small slow-motion beat on the **last** link of a chain only.
- **Animation:**
  - **Where it comes from:** use any mocap packs in the repo first; then procedural and IK-driven poses on the existing rigs; then the phone-mocap pipeline from UPDATE 12 (list the moves I should film in `NEEDS_DEVIN.md`).
  - **What it must do:** the zombie's reaction must line up with the player's hands at every FOV and in the viewmodel pass.
- **Sound and effects:** a distinct sound per kind, blood and gore that follow the Gore setting, controller rumble, and a short squad bark now and then ("Nice." and so on), written for each character.
- **Readable:** the "open" highlight and prompt are clear but small, colour-blind safe, and can be turned off.
- **Bots:** bots use takedowns when it's safe, and chain at most two (data-driven).
- **Online:** the host decides who's open, the kill and the rewards; every peer sees the move; two players can't take down the same zombie.
- **Settings:** takedowns on in Story, off in Classic Rules, with their own toggle.
- **Balance:** takedowns mustn't replace shooting. Soak before and after on Crossroads Inn and Kaltenbrunn (rounds reached, downs per round, Scrip per round), and tune the chain rewards and cooldown so the curve stays close. Log the numbers.
- **Tests and smokes:**
  - every move plays and kills;
  - the chain window and every cancel;
  - the reduced-damage rule and the rear-hit rule;
  - the combo rewards;
  - the special-type flags;
  - the boss takedowns;
  - a two-peer online smoke;
  - framerate checks at 30, 60 and 144 fps.
- **The gym:** add takedown dummies to the checker test map (open, crippled, back turned, near a ledge, near a wall) and the tuning panel (F1) gets a Takedowns tab.

---

# PART B: THE JET

## 3. EASIER TO CONTROL
The flight model from UPDATE 23 is a real one. Keep it, and put more help on top of it.
- **Three assist levels,** a setting and a key in the cockpit:
  1. **Easy (the new default):** point where you want to go and the jet flies there. It:
     - holds itself level when you let go;
     - can't stall or spin;
     - won't fly into the ground or past the map's edge;
     - manages the throttle to a speed band;
     - retracts the gear and sets the flaps by itself;
     - turns gently around when you reach the boundary.
  2. **Assisted** (today's instructor mode).
  3. **Direct** (today's direct mode), for people who want the real thing.
- **Aim help on Easy and Assisted:** a clear aim reticle for where the jet is going and a separate one for where the guns will hit, with a soft pull toward a target near the reticle.
- **Engine start:** one key on Easy, with no spool-up wait beyond a short sound.
- **Controller:** review every axis and curve; Easy must be flyable with one stick.
- **Calmer camera on Easy:** less shake and squeeze, a steadier horizon, and a "look at target" key.
- **Damage is kinder on Easy:** no overstress damage, and fuel lasts longer.
- **Tests:** `smoke_jet_flight` passes on all three levels; a bot-style "random stick" test on Easy never crashes in 5 minutes.

## 4. A LONGER RUNWAY AND EASIER LANDING
- **Lengthen the runway to at least three times its current length** (the strip is short today; read the real figure from the airfield generator and `jet.json`), and widen it a little.
  - **Extend the airfield to fit:** move or re-seat whatever is in the way (trees, fences, the firebreak), keep the hangars and the apron, re-bake the navmesh, the minimap and the far LODs, and check the perimeter and the zombies' paths still work.
  - **Add grass overrun at both ends** that slows you instead of wrecking you.
  - **Make both directions landable,** with lights and markings for each.
- **Landing help:**
  - **On Easy:** an **auto-land** key when you're lined up within a generous cone. The jet flies the approach and touches down, and you can take over at any time.
  - **On Assisted:** a glide-path guide: a line of boxes or a ladder on the HUD, "too high / too low / too fast" callouts, and auto gear and flaps.
  - **Forgiving limits:** widen the touchdown limits in `jet.json` (speed, sink, roll) on Easy and Assisted. A bad landing bounces and costs health before it ever destroys the jet.
  - **Finding the field:** a clearer approach lane of lights from far out, and a marker on the HUD and minimap pointing home.
- **Tests:** an auto-land smoke from five different positions, and a scripted clumsy landing that survives on Easy.

## 5. MISSILES, LOCK-ON AND A BOMB SIGHT
The jet has a cannon and bombs today. Add missiles and make all three easy to use.
- **Air-to-air missiles:** period-flavoured, like the experimental guided rockets of 1945. Give them an in-world name, with no real brand or designation in player-facing text.
  - **Lock-on:** hold the target near the reticle and a ring closes around it with a rising tone. When it's solid, fire. The missile tracks, with a visible smoke trail.
  - **Range of skill:** on Easy the lock is fast and wide, and the missile turns hard. On Direct it's slower and narrower.
  - **Limits:** a small load (for example 4), reloaded by landing, plus a lock range.
  - **Targets:** demons, the airship boss's parts, V2 rockets (hard), and ground targets get a simple dumb-fire.
- **Unguided rocket salvo** (a second option on the same key or a toggle): fast, many, no lock, good against big things.
- **Target cycling:** a key for next and nearest target, and a diamond on the HUD on every hostile with its distance.
- **The bomb sight:**
  - **The reticle:** a falling-bomb impact reticle on the ground that shows where a bomb dropped **now** will land, turning a different colour when a target is inside the blast.
  - **On Easy:** a "drop now" cue.
  - **A view key:** a look-down bomb view.
  - **Feedback:** a clear hit-or-miss cue and a kill count after each stick.
- **Co-op:** a second player's kills on the ground from your bombs credit properly. **Friendly fire rules for bombs and missiles follow the existing settings.**
- **Tests:**
  - lock acquire and break;
  - the missile tracks and hits a demon;
  - the dumb-fire;
  - reload on landing;
  - the impact reticle's accuracy (predicted against the real impact within a small error at three speeds and heights);
  - an online smoke.

## 6. FLIGHT SCHOOL (a real tutorial)
Replace the text how-to with a short playable course, started from the airfield's chalkboard or the menu, and offered the first time you sit in the jet:
1. **Take off** (Easy mode, guided).
2. **Turn and hold a height** through three rings.
3. **Guns:** shoot three balloons or target drogues with the lead indicator explained.
4. **Missiles:** lock and fire on a slow target, then a turning one.
5. **Bombs:** hit three ground targets using the impact reticle: one from level flight, one from a shallow dive, one moving.
6. **Land,** with the glide guide, then once with auto-land.

**Rules:**
- **Each step** shows the control for the device in use, is spoken by the squad or the tower (ElevenLabs lines), can be repeated or skipped, and gives a small reward on first completion.
- **Safety:** no enemies during school, and it never changes a match in progress for other players.
- **Afterwards:** a one-screen **cheat card** of the flight controls is always available on the pause screen while flying.
- **Hints in real matches:** the first time you carry bombs or missiles into a match, a short reminder appears.
- **Tests:** a smoke that completes the whole course with a scripted pilot.

## 7. SHOOT DOWN THE V2s, EARN A PERK
- **The V2 site on Map 0 launches rockets** on a schedule, every few rounds once the airfield is open. Each launch comes with a siren and a clear callout. Use the game's fictional name and emblem for them.
- **A rocket climbs slowly at first.** That's the window: a pilot who destroys it in the air (cannon, missiles or rockets) **earns a perk**.
  - **The reward:** a free random perk you don't own. If you own them all or are at the cap, you get one tier up on a perk you have. It follows the perk cap and tier rules and is decided on the host.
  - **Who gets it:** the pilot who landed the killing hit. Anyone else who damaged it gets a Scrip assist.
  - **Limits so it can't be farmed:** one perk per launch, and the launches get further apart and faster-climbing as the match goes on. All of it is data-driven.
- **If nobody stops it:** it falls somewhere on the map's edge as a STAUB strike. That puts a dust cloud over one zone for the next round, with a clear warning, and is never an instant kill.
- **From the ground:** players on foot can damage it on the pad before launch with explosives for a smaller reward (Scrip, not a perk), so non-pilots have a part.
- **Presentation:** the launch seen from the inn, the smoke column, the interception explosion, a line from the squad, a medal and an Archive entry for the first one.
- **Tests:**
  - the launch schedule;
  - an interception with each weapon;
  - the perk award rules at and below the cap;
  - the miss consequence;
  - an online smoke.

## 8. DEMONS YOU CAN ACTUALLY HIT
The flying demons are too hard to shoot. Fix that without making them harmless.
- **Bigger and steadier targets:** a larger hit volume, less jinking, and a longer straight "attack run" where they're easy to shoot. They telegraph before they turn.
- **Easier to see:** a glow or trail that reads at range in day and night, the HUD diamond, an off-screen arrow, and a "behind you" warning.
- **Gun help:** the lead indicator shows on every demon in range, and Easy and Assisted get a soft aim pull.
- **Missiles lock on them** quickly, and one missile kills an ordinary demon.
- **Flow:** they come in clearer waves with a breather between, and fewer at once on Easy.
- **Tuning:** put before and after values in the report (hit rate for a scripted pilot, time to kill). Target: a new player on Easy downs a demon in under 15 s on average.
- **Co-op:** every player sees the same demons in the same places (UPDATE 23 §8's open item). Finish it here if it's still open.

## 9. THE AERIAL BOSS: THE AIRSHIP "TOTENVOGEL"
**Story:** a huge black airship that carried STAUB toward the front on 20 December and never landed. Its crew are still at their stations. It's the demons' nest.
*(UPDATE 26 has a separate dogfight boss, the ace DER NACHTJÄGER. This one is different: a capital ship. If UPDATE 26 has run, don't change the ace.)*
- **When:** a special round at the airfield once the jet is flying (a round number in data, about every 12 rounds after the first), or from a challenge at the muster. Sirens, searchlights, and the shadow crossing the map.
- **The fight:** it's too big to shoot down with guns alone. Take it apart.
  1. **The escort:** demons pour from its hangars; its flak guns track you. Destroy the **flak turrets** (cannon, missiles lock onto them).
  2. **The engines:** four engine pods. Missiles and rockets work best, and each one you kill slows it and opens a gap in its fire.
  3. **The spine:** with the engines gone, the top armour opens. **Bomb it from above** (the bomb sight's big moment), or fly the length of it strafing the gas cells.
  4. **The fall:** it burns and comes down slowly toward the airfield. Finish the gondola before it hits, or it lands on the field and its crew attack on foot as a hard ground wave.
- **For players on the ground:** the airfield's flak gun and searchlights matter. Its dropped crew and demons land around them, and a player can board the gondola by parachute at phase 3 for a short on-foot fight inside (optional and risky, with a big reward, and a good place for a boss takedown).
- **Rules:**
  - it runs on the shared boss framework (health by player count, `bots_alone`, title card, boss bar, a fail-safe);
  - every attack has a clear tell;
  - it's beatable on Easy, and beatable by one pilot with bots.
- **Reward:** a jet upgrade for the rest of the match (more missiles or a faster reload), a guaranteed perk tier for every player, an Archive entry (the airship's log), a medal and a calling card.
- **Performance:** it's a big model. Build LODs, and keep the fight inside the frame budget on min-spec and web.
- **Tests:**
  - a full fight smoke with a scripted pilot and with bots;
  - each phase reached;
  - the ground-wave outcome;
  - the boarding path;
  - an online smoke.

---

## 10. TESTS, SMOKES AND THE SOAK (both parts)
- Everything listed in each section.
- **The soaks:** the takedown balance soak (§2) and a flight soak (a scripted Easy pilot flies ten sorties: take off, kill demons, bomb, intercept a V2, land) with crash and success rates before and after.
- **Performance** on the min-spec profile and the web build: takedown effects, missiles and trails, the airship.
- **The egg guard test, the full unit suite and every smoke at FINISH.**

## 11. FINISH
- **Trailers** (the UPDATE 24 rule): one for takedowns and chains; one for the easier jet, the missiles and the V2 intercept; one for the airship.
- **The wiki:** takedowns (every move and how to chain), the flight controls and the three assist levels, missiles and bombs, V2 intercepts, the airship.
- **`Play.bat` buttons:**
  - "Takedown gym"
  - "Flight school"
  - "Jet — Easy mode, airborne"
  - "Auto-land test"
  - "V2 launch (intercept it)"
  - "Airship boss"
- **Merge to `master` and push.**
- **`morning/MORNING_REPORT.md`, short and phone-readable:**
  - how to do a takedown and a chain, in three lines;
  - how to fly on Easy, fire a missile, drop a bomb and land, in six lines;
  - the before and after numbers (demon hit rate, landing success, the takedown soak);
  - the five settings to tweak first for each part;
  - anything not working.
- **`morning/NEEDS_DEVIN.md`:** any takedown moves worth filming with the phone-mocap pipeline, and anything else that needs me.
- **Tell me the one line to paste into Claude Code on my PC to pull it.**

## DONE WHEN
- I can press one button on a staggered zombie, then keep pressing it and chain three or more different takedowns without getting stuck.
- I can take off, shoot a demon, lock a missile, drop a bomb on target and land on my first try on Easy.
- Shooting down a V2 gives me a perk.
- The airship can be brought down by one pilot with bots.

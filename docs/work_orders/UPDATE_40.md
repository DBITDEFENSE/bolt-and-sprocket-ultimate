# UPDATE 40 - "SERVICE RECORD": CALL OF DUTY-STYLE PROGRESSION, ATTACHMENTS, LOADOUTS AND STATS, PLUS A LONGER EASTER EGG ON THE FIRST MAP

A work order for GPT-6 Astra in Codex, run in its own new session.
Repo: C:\Users\Devin\PROJECTS\bolt-and-sprocket-ultimate (Claude Zombies, Godot 4.7.2; code and folders still say `gravelight`).

All standing rules still apply (CLAUDE.md, ULTIMATE_PROMPT*.md, OVERNIGHT_RUN.md and the earlier updates):
- tuning lives in data/gravelight/*.json, never hard-coded;
- tests and smokes for everything; a branch and a worktree (.wt/<branch>) per section; `master` always launches;
- the PROGRESS.md resume line; a T-number in docs/DECISIONS.md for every call (continue from the highest T-number on any branch);
- licensed assets only (SOURCE.txt + LICENSE.txt, ASSETS.md, the licence gate), nothing that blocks a Steam release, no real-world Nazi insignia;
- every player-facing merge ships its 20-30 second trailer and the wiki picks up everything new;
- never kill a Godot you did not start. Off-screen rendered runs are approved.

**One owner override, for this update only:** I am making the first map's Easter egg longer on purpose (Part B). Update the egg guard test's expected data for that one egg. Every other egg stays untouched and green.

**Runs unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, and keep going. If a step needs something only I can do, finish everything else with a clearly marked stand-in and put the exact step in morning/NEEDS_DEVIN.md.

There are two parts. Part A is the big one. Part B is separate and smaller.

---

## 0. START HERE

**UPDATE 39 may still be running in another session** (branches u39-*). Do not touch its branches or its worktrees.
- If UPDATE 39 has merged to `master`, branch from `master`.
- If it has not, branch from wherever its latest merged work is, stay out of the files it is changing (the bell egg, the joined map, perk_layout.json, the vehicles' flight code), and leave Part B and section A7 for last so they land after it.

**A lot of this already exists. Audit before you build, extend what is there, and rebuild nothing.** Read:
- gravelight/progression/ (store, wallet, armory, catalog, cosmetics, challenge board, medals, custom cards, deployment, progress_math)
- gravelight/net/ (friends, lobby, signaling, identity, squad_social) and supabase/ (lobbies, friends)
- data/gravelight/weapons.json, weapon_locker.json, store.json, challenges.json, medals.json, friends.json, perks.json, jet_weapons.json, sherman.json, vehicle_bots.json
- docs/STORE.md, docs/ONLINE.md, docs/WEAPON_MODELS.md, docs/THE_BAR.md, docs/PERFORMANCE.md, docs/CANON.md
- the Pack-a-Punch tier effects and the shooting-range sandbox from the playtest order, if they have landed

**Then write docs/u40/PLAN.md before building.** It must hold:
- what already exists for each section below, and exactly what you will add;
- every unlock, level curve and cap in one table;
- the save and sync design;
- your new ideas for section A8;
- your answer to every "you decide" in this order.

---

# PART A - THE SERVICE RECORD

**The goal.** Between matches the game should feel like a real Call of Duty multiplayer front end: I level up, my guns level up, I unlock and fit attachments, I build loadouts, I see my stats and my friends, and I always have something to chase next. The matches themselves stay round-based co-op zombies. This update does not add player-versus-player modes.

**Three rules that override everything else in Part A:**
1. **Never overpowered.** The player should still feel hunted. Progression buys options, sidegrades and a better start. It never makes round 30 easy. Every starting bonus is capped and tunable, and a brand-new player in a squad with a max-level player still matters.
2. **Earned by playing only.** No real money, no paid currency, no loot boxes, no timers designed to bring people back. Everything is unlocked with XP, challenges and the Coupons that already exist.
3. **Classic Rules still works.** The existing Classic Rules toggle turns off every gameplay bonus from Part A for a match. Stats and XP are still recorded.

## A1. PLAYER LEVEL AND WHAT YOU BRING IN

- Extend the existing rank and XP. You decide the level cap and the curve. Add prestige only if it gives the player something real to do.
- **Levels unlock what you can bring into a match.** A loadout has slots, and slots open as you level:
  - a starting weapon (from a limited, low-power list);
  - a starting perk at its lowest tier (one slot, late unlock);
  - a starting consumable (section A4);
  - a piece of equipment.
- Starting kit is for the first few rounds. It must be irrelevant to balance by round 10.
- Several saved loadouts, named by the player, picked in the lobby. Bots get loadouts too.

## A2. WEAPON LEVELS AND ATTACHMENTS

- **Every weapon has its own level,** earned by using that weapon: kills, headshots, boss damage, rounds survived with it.
- **Weapon levels unlock attachments.** Period-correct for the 1940s first: optics and scopes, iron-sight variants, muzzle devices, barrels, stocks, grips, slings, bipods, bayonets, magazines and drums, ammunition types. Then a small set of experimental Nachtglas attachments from our own story that add an effect and not just a number.
- **Every attachment is a trade-off.** Each one costs something (handling, recoil, reserve ammo, movement). No attachment is the obvious best.
- **Model every attachment** through the modeling pipeline in UPDATE 39 section 1 (hard-surface: scripted Blender generators, with an image-to-3D pass where it adds detail). Each one shows on the gun in first person and third person, on the wall buy, and in the menus.
- **A gunsmith screen** in the menu: the gun on a bench that I can rotate, with slots, stat bars that move as I swap parts, and a preview of the sights. It must feel good to use with a mouse and with a controller.
- **How loadout guns meet the match economy.** You decide and log it, but the round-based game stays intact: wall buys, the crate and the Crucible still matter. A sensible default is that a gun bought in a match arrives with my saved build for that gun.
- Attachments work with the Crucible and with the Pack-a-Punch tier effects.
- Run ads_check on every weapon with every sight at three FOVs. No misaligned sights.
- Camo and wear cosmetics tied to weapon mastery challenges.

## A3. PERK UPGRADES

- From the menu I can upgrade each perk along a short track, bought with what I earn by playing.
- Upgrades add a behaviour or a visible effect, not just a bigger number. Every upgraded perk gets its own look and sound when it triggers.
- The in-match perk tiers that already exist stay the main source of power. Menu upgrades shape how a perk behaves. Keep the two systems easy to tell apart.
- The "start with one perk" slot from A1 uses the lowest tier.

## A4. CONSUMABLES (OUR OWN TAKE ON THE GUM IDEA)

- A set of single-use items the player equips before a match and triggers during it.
- **Original name, look and fiction.** Root it in our world and in the 1940s (docs/CANON.md). Do not copy another game's names, art or exact effects. You name it.
- Around 20 to start, in tiers of rarity: small tactical helpers, squad-wide plays, and a few silly ones.
- Earned by playing: round milestones, challenges, boss kills, Easter egg steps, the Store with Coupons.
- A limited pack per match, with cooldowns, so nobody can chain them.
- None of them skips an Easter egg step or trivialises a boss.

## A5. STATS, PROFILE AND MATCH HISTORY

Track everything, in detail, per player:
- time played: total, per map, per character, per mode;
- kills: total, by weapon, by enemy type, by boss, headshots, melee, explosive, vehicle;
- accuracy, damage dealt and taken, downs, revives, deaths;
- highest round per map, solo and in a squad; rounds played; matches played;
- Scrip earned and spent, doors opened, perks bought, crate pulls, Crucible uses;
- Easter egg steps and completions, with best times;
- vehicles: time in each, kills from each, flights, landings, crashes;
- consumables used, challenges and medals earned.

Then:
- **A profile screen** with a service record, favourite weapon, best runs and a calling card built from the existing custom cards.
- **Match history:** the last 50 matches with a full after-action report for each.
- **A richer end-of-match screen** than the one today.
- **Leaderboards** per map: friends and global, solo and squad.
- The launcher shows hours played and a short summary.
- Stats are recorded by the host or the server, not trusted from a client. Add basic sanity limits so impossible numbers are rejected.

## A6. FRIENDS AND PLAYING TOGETHER

Extend the friends and lobby systems that already exist on Supabase.
- Friends list with online status, what map and round a friend is on, invite, join, and recent players.
- Parties that stay together between matches.
- Compare my stats with a friend's.
- **Privacy and safety, because younger players use this:** a display name only, no real names, no email or location shown to anyone, a block and a mute, and an option to appear offline. Write the Supabase migrations and the row-level security for all of it. Never put a secret key in the client.
- Leave a clean seam for Steam friends and Steam stats later. Do not add the Steam SDK in this update.
- **Saving and syncing:** progress saves locally and syncs to the cloud when signed in. Playing offline never loses progress. Version the save and migrate old saves.

## A7. VEHICLE LOADOUTS

Vehicles level up and take loadouts the way guns do.
- **The fighter jet:** choose guns, rockets, bombs, drop tanks, flares and armour, with real trade-offs between speed, payload and survivability.
- **The Sherman:** shell types, extra armour, a crew perk.
- **The bomber** and anything else a player can crew, where it makes sense.
- Vehicle XP comes from flying, fighting and bringing the vehicle home.
- Bots pick sensible vehicle loadouts.
- Model the visible parts (pylons, bombs, tanks, skirts) through the same pipeline.

## A8. INNOVATE

I want things in here that Call of Duty and games like it have not done. Add at least five of your own ideas to the plan, build the best three, and log why you picked them. Each one must fit rules 1 to 3 at the top of Part A. Some starting points, to beat and not just to copy:
- **A gun with a history.** Each weapon keeps its own service record: where it has been, what it has killed, the bosses it has faced. It earns tally marks and engravings from real deeds, and I can name it.
- **Fallen tags.** Where my best run ended, a dog tag is left on that spot. My friends can find it in their own matches, with my name, my round and a small reward. Playing alone still feels connected to friends.
- **Squad kits.** Loadouts that are designed to fit together. Two players who bring matching halves get an effect neither has alone.
- **A field workshop.** A bench on the map where I can refit attachments in the middle of a match for Scrip, and rare parts that can only be found in the world.
- **Crew roles.** Vehicles reward a crew that sticks to jobs: pilot, gunner, bombardier, loader.
- **Rivalries.** The game notices which friend is just ahead of me on a stat and gives me a private challenge to pass them.

## A9. THE MENUS

- One front end that ties it together: Play, Loadouts, Gunsmith, Perks, Consumables, Vehicles, Challenges, Service Record, Friends, Store.
- Fast, readable and good with a controller. Follow the existing UI style.
- Every new unlock is announced once, clearly, and is easy to find afterwards.

---

# PART B - A LONGER EASTER EGG ON THE FIRST MAP

The main Easter egg on the first map (the Crossroads Inn side; see data/gravelight/quests/) is too short. Make it longer and a bit harder. This is separate from the bell egg that UPDATE 39 changed. Do not touch that one.

- **Add steps. Aim for roughly twice as many as today.** Mix the kinds: find, carry, defend, solve, shoot, time, ride.
- **Send the squad around the whole map,** including the church, its crypt, the Deep and the grounds.
- **At least one step needs an item taken from a boss in the church.** The boss has to be fought to get it.
- **Some steps should be silly on purpose.** This game has a sense of humour. Keep it in the voice of our characters.
- **Harder means more to do and more to work out, not more unfair.** Every step is hinted in the world (audio, props, a line from the radio), and nothing needs a wiki to find. A failed step can be retried without restarting the match.
- **It works solo and scales with the squad.** A solo player can finish it.
- **Bots can still help and can still finish it.** Teach the bot planner the new steps and keep the bot egg-completion soak passing.
- The final reward stays as it is. You may add a small reward part-way through.
- New voice lines go through the usual bake and lip-sync.
- Update the quest data, the wiki and the egg guard's expected data for this egg only.

---

## 10. PROVE IT

- The full unit suite and every smoke, plus new ones for: levelling a weapon and unlocking an attachment, fitting an attachment and seeing it in a match, a loadout applied at spawn, a perk upgrade triggering, a consumable used, stats written and read back, a save migrated from the old version, a two-peer smoke where both players' progress is recorded, friends invite and join, a vehicle loadout applied, and every new Easter egg step.
- A balance soak with bots on the first map, new player against max-level player: rounds reached, downs per round, Scrip per round. If max level is clearly easier past round 10, pull the bonuses down and log before and after.
- Performance inside the frame budget in docs/PERFORMANCE.md, on the min-spec profile and the web build.
- A security pass on the Supabase side: row-level security on every new table, no secrets in the client, and one player cannot write another player's stats.

## 11. USAGE BUDGET

My usage is limited. End every section with a commit, a PROGRESS.md entry and a "RESUME HERE:" line that says exactly what is next. If you run out, I will say "continue" in a new session and you pick up cleanly. Spend the allowance on working, verified changes, not on long explanations.

**Order:** section 0, then A5 (stats first, because everything else reads them), A1, A2, A3, A4, A6, A9, A8, A7, then Part B, then section 10. Merge each section to `master` when its tests and smokes pass.

## 12. FINISH

- The 20-30 second trailer: the gunsmith, a level-up, a consumable, a jet loadout, the service record, one new Easter egg step.
- Play.bat buttons: "Gunsmith", "Service record", "Max-level test profile", "New-player test profile", "First map Easter egg - step select".
- Merge to `master` and push.
- morning/MORNING_REPORT.md, short and readable on a phone: what changed, every call you made for me, the three new ideas you built and why, the balance numbers, what does not work yet, and what to test first.
- morning/NEEDS_DEVIN.md: anything only I can do (Supabase migrations to apply, keys, purchases).

## DONE WHEN

- I level up, my guns level up, and I can fit modeled attachments in a gunsmith and see them in a match.
- I can build loadouts, start a match with what I have unlocked, upgrade perks from the menu and use consumables.
- Every stat listed in A5 is tracked and shown, with match history, leaderboards and a friends list that works.
- The jet and the Sherman take loadouts.
- At least three new ideas of yours are in and working.
- The first map's Easter egg is about twice as long, needs an item from a church boss, and can still be finished solo and by bots.
- A max-level player is not overpowered, and nothing can be bought with real money.

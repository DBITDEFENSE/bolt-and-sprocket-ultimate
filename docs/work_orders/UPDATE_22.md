# UPDATE 22 — "THE SQUAD": MULTIPLAYER PROGRESSION, PLAYER CARDS, OUTFITS AND A REAL CO-OP SOCIAL LAYER

A work order for the `bolt-and-sprocket-ultimate` repo (TERMS & CONDITIONS / CLAUDE ZOMBIES, Godot 4.7.2). All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..21 still apply:
- data-driven tuning, tests, smokes, a branch per section, `master` always launches;
- the `PROGRESS.md` resume line; `docs/DECISIONS.md` for every call (this update's T-numbers start at **T-297**);
- licensed assets only (`SOURCE.txt` + `LICENSE.txt`, the license gate); no real-world brand names in game text;
- the respect rules from UPDATE 11 §8 (Jakub is a person and a hero; the Cousins are never sexualized), and they apply to outfits too;
- the T-267 plain-names rule: the player reads the word every shooter uses (Loadout, Prestige, Calling Card, Emblem, Outfit, Scoreboard). In-world names can be subtitles, never the only label;
- **the Easter egg guard test from UPDATE 11 §2 stays green.**

**Runs fully unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it in DECISIONS, fix what you find, and keep going. Merge each section into `master` when its tests and smokes pass. If a step needs something only I can do (art approval, recording a voice line, a Supabase dashboard click), finish everything else, put the exact step in `morning/NEEDS_DEVIN.md`, and keep going with a stand-in so nothing waits on me. If a usage limit cuts the session, checkpoint `PROGRESS.md` so rerunning this prompt picks up where it stopped.

## 0. DO NOT STOP
I'm away until this is finished. **Do not end your turn, summarize, or wait for me** until every section is done, merged and pushed.
- **When a section finishes:** start the next one.
- **When something fails:** fix it or route around it, and log it.
- **When an item is blocked:** stub it, note it, and move on.
- **Your only stopping point** is §12 FINISH.

## THE GOAL (read this twice)
Right now the game *has* progression, but it's a solo thing nobody else sees. Rank 1–60, 10 Commendations (prestige), calling cards, emblems, cap styles, menu themes, weapon camos, challenges, dossiers and the Loadout (sidearm + Field Habits) all live in `user://gravelight_profile.json`, and in co-op **none of it reaches the other players**. `Net.roster` carries name, survivor, ready, kits. No rank, no card, no camo. `RemoteBody` draws a teammate's gun without *their* camo.

I want the feel of a modern round-based zombies co-op game: you load into a lobby and see your squad's player cards and their survivors standing there in their outfits. In the match you see their camos and their medals popping. At the end everyone's XP bars fill on one shared screen, and there's always something you're grinding toward together.

**Original, not copied.** The inspiration is the genre, not a specific game. Every name, icon, layout, sound and asset is ours. Never copy names, art, UI layouts or audio from any commercial game. Where the genre has a common word (prestige, calling card, emblem, camo, scoreboard), use it. Where a famous game has a *branded* name for a system, invent our own WWII-flavoured one.

**Cosmetic power only.** Nothing in this update makes a player stronger in a match beyond what the existing Loadout system already allows. No real money, no loot boxes, no paid anything, ever. Everything is earned by playing.

## ORDER
1. Read `PROGRESS.md`. If its `RESUME HERE:` line names unfinished work, finish that first.
2. Read: `docs/gravelight/PROGRESSION.md`, `data/gravelight/progression.json`, `gravelight/autoload/profile_save.gd`, `data/gravelight/muster.json` + `gravelight/player/muster.gd`, `docs/ONLINE.md`, `gravelight/autoload/net.gd` (roster, `_rpc_kits` / `send_kits` / `sanitize_kits`, rejoin, `return_to_lobby`), `gravelight/ui/menu_lobby.gd`, `gravelight/ui/coop_hud.gd` (the Scoreboard), `gravelight/ui/game_over.gd`, `gravelight/player/remote_body.gd`, `gravelight/weapons/weapon_models.gd`, `gravelight/ui/menu_model_view.gd`, `docs/CHARACTER_PIPELINE.md` §3 (kits), `docs/ART_FACTIONS.md`, `docs/gravelight/UI_KIT.md`, and DECISIONS T-079, T-138, T-267.
3. In a cloud session, run `tools/cloud_setup.sh` first.

---

## HOW TO RUN THIS: the agent team
You (the main session, **Fable 5.2, effort High**; Opus 5.5 if the Fable limit is hit) are the **lead**.
- **Your job:** write the design doc (§1), own the profile schema and the net payload contract, review every branch against its acceptance list, and merge.
- **Workers:** each gets its own worktree and branch (`u22-<sec>-<slug>`), at most ~4 at a time. Per-section notes go in `docs/u22/t<NNN>_<slug>.md` like the u21 notes.

| Task | Model | Effort |
|---|---|---|
| §1 Design doc, names, profile v4 schema, the identity payload contract | **Fable** | High |
| §2 Player Card (data, renderer, editor, everywhere it shows) | **Opus** | High |
| §3 Progression path (XP, medals, Veteran levels, Deployment track, weapon/survivor/map mastery) | **Opus** | High |
| §4 Challenges rebuilt for squads (daily/weekly, squad orders, Sealed Orders) | **Sonnet** | High |
| §5 Outfits, camos on teammates, charms, kill stamps | **Opus** | High |
| §6 Lobby overhaul (3D squad lineup, host settings, play again) | **Opus** | High |
| §7 In-match squad features (medals feed, Scoreboard, intro lineup, gestures, chalk marks, quick chat) | **Sonnet** | High |
| §8 After-Action Report (the shared end screen) | **Sonnet** | Medium |
| §9 Profile v4, export/import, net sync and trust | **Opus** | High |
| §10 Optional online records (flag off by default) | **Sonnet** | Medium |
| Data tables, icons/cards from our own generators, test and smoke upkeep | **Haiku** | Low |

**Review every branch yourself before merging:** run the tests and smokes, look at the captures, check the acceptance list. "The worker says it's done" is not done.

---

## 1. THE DESIGN DOC (lead, first, before any worker starts)
Write `docs/gravelight/MULTIPLAYER_PROGRESSION.md`:
- **What exists** (one line each, with file pointers): rank, Commendations, unlocks, camos, challenges, dossiers, Loadout, Intel Archive, bank, stats, Scoreboard, spectate, `return_to_lobby`.
- **What this update adds**, section by section, and **what it does not change** (match rules, timings, hitboxes, navmesh, prompts, the economy, the Easter eggs).
- **The names table:** plain name → in-world subtitle → code identifier. Examples to start from (change them if you find better): Player Card; Prestige (subtitle "Commendation"); Veteran Level (past max prestige); Deployment (the free reward track); Sealed Orders (hidden challenges); Squad Orders (shared challenges); Outfits; Charms; Kill Stamps; Chalk Marks (sprays, from the chalk lore); Gestures; Quick Chat; After-Action Report.
- **The profile v4 schema** (§9) and **the identity payload** (§9): every field, its size cap, who sanitizes it.
- **The progression map:** one diagram (Mermaid in the doc) showing every XP source, every track, and what each track pays out.

**Acceptance:** the doc exists, every later section links to it, DECISIONS has the T-297 paragraph.

## 2. THE PLAYER CARD (the centrepiece)
Your identity, seen by everyone, everywhere.
- **What's on it:** calling card background (static or animated, the existing set plus new ones), emblem, display name, an optional 2–4 character **squad tag** (`[DBIT]`), rank + prestige badge (or Veteran level), a **title** line ("Night Shift", "Last Orders", ...), favourite survivor's portrait, and **three showcase slots** the player picks (a stat, a map medal, a mastery camo, an egg badge).
- **One renderer:** `PlayerCard` builds the card in a SubViewport once and caches it as a texture. Small (lobby row), medium (Scoreboard, toasts) and large (editor, After-Action Report) layouts all come from the same data. Never a live viewport per player per frame.
- **Where it shows:** lobby slot rows; the lobby browser (the host's card); the match-start squad lineup (§7); the Scoreboard; the "X revived you" / "X went down" toasts (mini card); the spectate overlay (whose view you're watching); the After-Action Report; the exfil cutscene's end card.
- **Card editor** (main menu → Customize → Player Card): live preview, pick background / emblem / title / showcase / tag, locked items shown greyed out with how to unlock them. **Save as PNG** (1920×1080 and a 1080×1920 vertical version for phones, written to `user://cards/`).
- **Bots** get cards from a small data-driven bot set so a slot never looks empty.
- **New content:** at least 30 new calling cards (10 animated) and 15 emblems from our own generators/art, themed on our maps, survivors, wonder weapons and eggs. Titles: at least 40, earned from challenges, eggs, mastery and exfils.

**Acceptance:** two peers in `smoke_webrtc` each see the other's card data in the roster; the card renders identically in all three sizes; PNG export works; locked items show their unlock rule.

## 3. THE PROGRESSION PATH (built for squads)
Keep everything that exists. Rank 1–60 and 10 Prestiges stay. Extend it so there's always a next goal.
- **Veteran Levels:** after Prestige 10, rank keeps counting (Veteran 1 → 1000). A milestone reward every 25 levels (card, emblem, title), and the badge changes look at 100/250/500/1000.
- **Prestige rewards:** each Prestige grants one **Requisition Token** that permanently unlocks one Loadout item (sidearm or Field Habit) of your choice, so it survives the reset (Muster unlocks already survive; this lets you pull one *ahead* of rank).
- **Squad XP:** +5% XP per other *human* in the squad (cap +15%), +10% more for finishing a match with the same squad you started with. Bots don't count. All in `progression.json`.
- **Medals** (in-match, small XP, pop on the HUD and go in the feed): clutch revive (revived with < 3 s bleed-out left), revive under fire, last one standing (survive a round alone), carry (most kills in a round), trade (kill what downed a teammate within 5 s), door crew (squad opens a door within 10 s of it being affordable), headshot streaks, round milestones. Data-driven `medals.json` (id, name, icon, rule, xp, cooldown). The host detects them and broadcasts; clients only display.
- **Weapon progression:** per-weapon **weapon level** (XP from kills with that weapon) feeding the existing camo thresholds, plus per-weapon **challenge camos** (headshots, crawler kills, upgraded kills, kills during a set piece) and a mastery chain: Gold on a weapon → class mastery camo when every weapon in its class is Gold → the existing global **Nachtglas** meta camo. New camo names are our own. Camo looks go through `WeaponModels` / the weapon shader only; no model changes.
- **Survivor mastery:** dossier levels (exist) now also unlock that survivor's **outfits** (§5) and a mastery title + card at max level.
- **Map mastery:** per map, track best round, exfil done, main egg done, set pieces seen. Each one gives a **map medal** for the showcase and a map card. Exfil counts (it's the campaign's spine).
- **Deployment track:** a free 50-tier reward track (cosmetics, tokens, titles) filled by match XP. A Deployment is defined in data (`deployments.json`: id, name, start/end date, tiers), uses the local clock, and the next one starts when the last ends. Missed tiers stay claimable until the end date. Ship **Deployment 1: "The Road North"** themed on the campaign chain.
- **Rank-up and unlock moments:** a short stinger and banner when you rank up in a match (doesn't block input or the HUD), and the full list on the After-Action Report.

**Acceptance:** unit tests for XP math (squad bonus caps, bots excluded, practice/Easter Egg Mode still earns nothing), Veteran levels, token unlock persistence across a Prestige, Deployment tier claiming and date rollover, mastery chain resolution.

## 4. CHALLENGES REBUILT FOR SQUADS
The 14-challenge pool becomes a real system (`challenges` in progression.json grows, or its own `challenges.json`).
- **Daily** (3) and **Weekly** (5) challenges, rotated deterministically from the local date (seeded, so the same day gives the same set on every PC).
- **Squad Orders:** challenges that progress for everyone in the match together ("As a squad, repair 60 boards on Kaltenbrunn", "Exfil from the Carters' Road with all four alive"). The host counts and broadcasts progress; every peer credits it to its own profile at match end.
- **Sealed Orders:** hidden challenges, shown only as a sealed envelope until earned (weird feats, egg side-routes, set-piece stunts). Each pays a unique card or title. At least 20.
- **Career challenges** per survivor, per map and per wonder weapon, paying cards, emblems, titles and charms.
- **Challenges screen:** tabs Daily / Weekly / Squad / Career / Sealed, progress bars, reward previews, time left.

**Acceptance:** rotation is deterministic in a unit test; a Squad Order progresses on both peers in `smoke_webrtc`; Sealed Orders never leak their text before completion.

## 5. OUTFITS AND THE LOOK OF YOUR SQUAD (skins)
- **Survivor outfits:** each of Dutch, Peg, Deacon and Wren gets at least **5 outfits** beyond their default (e.g. winter, night raid, dress uniform, battle-worn, mastery). Two ways to make one, data-driven in `outfits.json`:
  - **colourways** of an existing kit (part-key look tables: colour, roughness, wear). Cheap, many;
  - **new kits** via `make_kits.py` (append-only `kit_order`, `tools/build_characters.sh`) for the hero outfits.
  Silhouette rules from `remote_body.gd` stay readable (Dutch's netted helmet, Peg's beret, Deacon's coveralls, Wren's smock still read at a distance, even in a new outfit). Insignia only from `docs/ART_FACTIONS.md`.
- **First-person match:** the per-character arms' sleeves and gloves follow the equipped outfit.
- **Teammates see it:** `RemoteBody` wears the owner's outfit and holds the gun with the **owner's camo**, not the local player's (today `WeaponModels.build` is fed `ProfileSave.camo_for`, which is always the local profile).
- **Charms:** small trinkets hanging off a gun (dog tag, rabbit's foot, bottle cap, chalk stub, ...) on a bone/marker, per weapon, synced.
- **Kill Stamps:** the existing `stamp_ink` grows into a kill tally stamped on the stock, ink colour per unlock.
- **Customize screen** (main menu → Customize): Outfits / Camos / Charms / Kill Stamps / Player Card / Gestures / Chalk Marks, everything previewed in 3D on `menu_model_view.gd`, rotatable.
- Outfits respect UPDATE 11 §8 and Classic Rules doesn't touch cosmetics.

**Acceptance:** `test_outfits_data` validates every outfit against `kit_order` and part keys; in `smoke_webrtc` peer B's `RemoteBody` for peer A uses A's outfit id and A's camo id; asset licence gate green; a capture per outfit (optional in cloud: xvfb).

## 6. THE LOBBY, OVERHAULED
- **3D squad lineup:** the lobby shows the squad standing in the menu scene, each player's survivor in their outfit holding their Loadout sidearm with its camo, their card floating above. Join/leave/ready animate. Ready = a small pose change + a tick on the card.
- **Host settings panel:** map or campaign, bots fill slots, Classic Rules, Easter Egg Mode, starting round (if allowed by the map data), public/private, **lobby tags** (Casual / High Round / Egg Hunt / Campaign Run) shown in Browse Lobbies and usable as Quick Match filters.
- **Map vote (optional per lobby):** host can turn on a 3-map vote; ties go to the host's pick.
- **Kick** (host), with a 30 s rejoin block for the kicked token.
- **Play Again:** at the After-Action Report, a vote ("Play again / Back to lobby / Leave"). Majority of humans restarts the same setup with the same squad and the same lobby code. `return_to_lobby` stays for "Back to lobby".
- **Recent squadmates:** a local list (name, card snapshot, survivor, last map, date) from every online match. Browse Lobbies highlights a public lobby hosted by a recent squadmate's display name (best-effort; display names aren't accounts, say so in the UI tooltip).
- **Share code:** one button copies the 6-letter code with a short invite line.
- Lobby rows update live with Loadout/outfit changes (reuse the `send_kits` path).

**Acceptance:** `smoke_lobby` covers tags, vote, kick + rejoin block, play-again keeping the code; `smoke_webrtc` covers a full play-again cycle.

## 7. IN-MATCH SQUAD FEATURES
- **Match-start lineup:** a 3–4 s squad intro (cards + survivors), skippable, never longer than the existing map opening, and it never delays the first round's timers.
- **Medals feed:** a small feed (top left/right per `UI_KIT.md`) showing medals and teamwork events with mini cards. Settings toggle.
- **Scoreboard upgrade** (it exists in `coop_hud.gd`): add the cards, kills, headshots, downs, revives, medals, Scrip and ping; host marker; your row highlighted.
- **Spectate overlay** (spectate exists): shows whose view you're on with their card; cycle teammates.
- **Gestures:** a 4-slot wheel (salute, thumbs up, point, wave + unlockables), seen on `RemoteBody`, a short cooldown, can't be used while downed/climbing/zip-lining. Animations from the mocap pipeline or procedural poses.
- **Chalk Marks:** our version of sprays. Press a key to chalk an unlocked mark on the wall you're looking at (decal, one per player at a time, fades after 2 rounds). It ties into the existing chalk lore. Never on Easter egg surfaces (check the egg's own chalk) and never covering a prompt.
- **Quick Chat:** a wheel of preset lines only (no free text: there's no moderation), spoken by your survivor in their voice, with a subtitle and the mini card. Lines are TTS placeholders (Kokoro) until I record real ones with my friends. **List every line in `morning/NEEDS_DEVIN.md` as a recording script** (per survivor, filenames ready).
- **Pings** (`mark_ping` exists): show the pinger's mini card on the marker.

**Acceptance:** gestures/chalk/quick chat replicate host → all in `smoke_webrtc`; chalk never spawns on an egg-tagged surface (unit test against egg data); Easter egg guard test green; FPS bench shows no regression from the feed/lineup (optional in cloud).

## 8. THE AFTER-ACTION REPORT (the shared end screen)
Replace the solo game-over summary in co-op with a squad screen (solo gets the same screen with one column):
- each player's card, survivor, kills/headshots/downs/revives/Scrip, medals earned;
- **everyone's XP bar fills at the same time**, rank-ups and unlocks shown per player (each peer sends its own `last_summary` to the host, which shares them; the screen trusts each peer's numbers, same as rank today);
- **squad awards**: MVP, Medic (revives), Sharpshooter (headshots), Quartermaster (doors/boards), Survivor (fewest downs);
- Squad Order and Deployment progress for this match;
- the Play Again vote (§6).

**Acceptance:** `smoke_webrtc` reaches the report on both peers with both summaries; solo game-over still works and `ProfileSave.finish_match()` still commits on quit-to-menu.

## 9. PROFILE v4, SYNC AND TRUST
- **Profile v4** (`ProfileSave.CURRENT_VERSION = 4`), one migration step `_migrate_to_4`, append-only: card (background, emblem, title, tag, showcase), outfits per survivor, charms and kill stamps per weapon, gestures, chalk marks, quick-chat set, medals, veteran level, tokens, deployment progress, map mastery, weapon levels, challenge rotation state, recent squadmates. Every v3 profile migrates with nothing lost (unit test with a real v3 fixture).
- **Backup:** keep the last 3 good saves (`gravelight_profile.json.bak1..3`); a corrupt save loads the newest good backup and logs it.
- **Export / Import profile** (Settings → Profile): one file, so I can move my progress between my PCs. Import validates and migrates; never overwrites without a confirm dialog.
- **The identity payload:** one `identity` blob per player = card + equipped outfit per survivor + camo/charm/stamp per weapon + gestures + chalk + quick-chat set. Ids only. The only free text is name + squad tag, length-capped, charset-limited, filtered against a data-driven word list. Hard size cap (e.g. 4 KB).
- **The path:** sent with the hello and on change in the lobby, exactly like kits (`_rpc_kits` / `send_kits`). The host runs `PlayerIdentity.sanitize()` (unknown ids → default, oversize → rejected) and shares it in the roster. A **rejoin** keeps it. Desktop and browser builds behave the same.
- **Trust model (write it in `docs/ONLINE.md`):** cosmetics and rank are trusted from each peer's own profile (a tampered game could show items it didn't earn; fine among friends, and it can't affect gameplay). Anything with gameplay effect keeps going through the existing host checks.

**Acceptance:** migration test, backup/restore test, export→import round-trip test, sanitize tests (unknown ids, oversize, bad text), rejoin keeps identity in `smoke_webrtc`.

## 10. OPTIONAL: ONLINE RECORDS (flag `records.enabled` in online.json, **off by default**)
Only if §1–§9 are merged and green.
- A Supabase table for opt-in high-round records per map/squad size: `supabase/migrations/0002_records.sql`, RLS like the lobbies (anon can insert and read, never update or delete; rate limits per IP; size limits).
- The game submits at match end only if the player opted in, labelled **"unverified"** in the UI (there's no server to check it).
- A Records screen: top 50 per map and squad size, your best, friends (recent squadmates by name).
- Never the service-role key in the game or the repo. Applying the migration goes in NEEDS_DEVIN with the exact steps.

**Acceptance:** works against the mock backend in a smoke; with the flag off, nothing calls Supabase for records.

## 11. TESTS AND SMOKES
- Unit (GUT): profile v3→v4 migration, backups, export/import, identity sanitize, XP math + squad bonus + bots excluded + practice mode earns nothing, Veteran levels, tokens across Prestige, Deployment tiers/dates, challenge rotation determinism, Sealed Orders hidden, medals rules (each one from a scripted event list), outfit data vs `kit_order`, camo mastery chain, chalk vs egg surfaces.
- Smokes: extend `smoke_webrtc` (identity exchange, outfits + camos on `RemoteBody`, medal broadcast, Squad Order progress, gestures/chalk/quick chat, After-Action Report on both peers, play again, rejoin keeps identity); extend `smoke_lobby` (tags, vote, kick, play again); new `smoke_customize` (every Customize tab opens, equips and saves headless); new `smoke_card` (renders all three sizes, PNG export; render parts optional under xvfb).
- Everything that already passes still passes. **Easter egg guard test green.**

## 12. FINISH
- Every section merged to `master`, `master` launches, pushed.
- `PROGRESS.md` `RESUME HERE:` line current.
- `docs/DECISIONS.md`: a paragraph per T-number used.
- `docs/gravelight/PROGRESSION.md` and `docs/ONLINE.md` updated; `MULTIPLAYER_PROGRESSION.md` matches what shipped.
- `morning/MORNING_REPORT.md`: short and phone-readable. What I can try first (start a co-op lobby with a bot, open Customize, finish a match and watch the After-Action Report), what's stubbed, what's next.
- `morning/NEEDS_DEVIN.md`: the quick-chat recording script, any art I should approve, the Supabase step if §10 shipped, anything else only I can do.

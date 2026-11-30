# UPDATE 24 — "THE WAR ROOM": A TRAILER FOR EVERY MERGE, A FIELD MANUAL WIKI IN THE LAUNCHER, AND PLAYERS VOTE ON WHAT'S NEXT

A work order for the `bolt-and-sprocket-ultimate` repo: the **launcher** (`launcher/`, Electron, CLAUDE ZOMBIES Launcher 1.2.0), the **trailer pipeline** (`tools/trailer/`, `gravelight/tools_src/clip_trailer.*`), a generated **wiki**, and a small Supabase backend. All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..23 still apply:
- tests, a branch per section, `master` always launches (and the launcher always starts);
- the `PROGRESS.md` resume line; `docs/DECISIONS.md` for every call (continue from the highest T-number already there);
- **secrets: the Supabase service-role key is never in the launcher, the game or the repo.** Only the public anon key ships (like `data/gravelight/online.json`);
- licensed assets only; no real-world brand names in player-facing text; **homage bosses appear by their in-world names only, never a real person's name** (`data/gravelight/bosses/likeness.json`, HomageBoss's in-world mode);
- the respect rules from UPDATE 11 §8.

**This update stands alone.** If UPDATE 22 or 23 is unfinished, leave it for its own run and don't touch its branches.

**Runs fully unattended. Never pause, never ask me questions, never wait for approval.** Make every call yourself, log it, fix what you find, and keep going. Merge each section into `master` when its tests pass. If a step needs something only I can do (a Supabase dashboard click, building the Windows installer, a render on my PC), finish everything else, put the exact step in `morning/NEEDS_DEVIN.md`, and keep going with a stand-in. If a usage limit cuts the session, checkpoint `PROGRESS.md` so rerunning this prompt picks up where it stopped.

**Rendered off-screen runs are approved for this update** (the trailers and the wiki's pictures need them): on my PC under WSL Xvfb as `tools/trailer/record.sh` does, or off-screen windows (`--position -4000,-4000 --audio-driver Dummy`); never kill a Godot you didn't start. In a cloud session use `xvfb-run` (software rendering: slower and darker; say so in the report).

## 0. DO NOT STOP
I'm away until this is finished. **Do not end your turn, summarize, or wait for me** until every section is done, merged and pushed. Your only stopping point is §12 FINISH.

## THE GOAL
1. **Every merge gets a trailer.** Each player-facing merge to `master` (and to the Preview branch) ships a **20–30 second gameplay video** that shows and explains what was added, and the launcher plays it. This becomes a permanent rule for every future session, not just this one.
2. **The launcher becomes a war room.** Lots of real information, like a big tank game's wiki. Every weapon, perk, map, enemy, boss, vehicle and system, with stats, pictures, where to find it, comparisons and lore, generated from the game's own data so it's always right for the version you're on. Plus a live home screen: your service record, open lobbies, what's new.
3. **Players vote** on what I build next, in the launcher.

## ORDER
1. Read `PROGRESS.md`, `launcher/README.md` (all of it: feed.json, Upcoming, trailers, versions), `launcher/main.js`, `preload.js`, `renderer/*` (note the CSP: `connect-src 'none'`), `src/manager.js`, `launcher/tests/*`, `docs/trailers/t285_trailers.md` and everything in `tools/trailer/`, `gravelight/tools_src/clip_trailer.gd` + `trailer_shots.json`, `docs/ONLINE.md`, `supabase/*`, `.github/workflows/supabase-keepalive.yml`, DECISIONS T-138, T-285, T-289, T-296.
2. For the wiki, survey the data: `data/gravelight/*.json` (weapons, perks, perk_layout, perk_lore, machine_lore, enemies, bosses/*, quests/*, powerups, traps, companions, muster, progression, citations, dossiers, intel, rounds, economy, bank, jet, sherman, horse, campaign, map00..map04d, tips, input_defaults), `docs/gravelight/*.md` (WEAPONS, PERKS_LORE, ENEMIES, MAPS, EASTER_EGGS, CHARACTERS, LORE, ECONOMY, PROGRESSION, OBJECTIVES), the minimaps, `docs/captures/`.
3. In a cloud session, run `tools/cloud_setup.sh --no-tests` first, then `npm ci` in `launcher/`.

---

## HOW TO RUN THIS: the agent team
You (the main session, **Fable 5.2, effort High**) are the **lead**: you own the wiki's structure, the launcher's look, the trailer rule, and every review and merge.

| Task | Model | Effort |
|---|---|---|
| §1 Merge-trailer pipeline + the permanent rule + backfill | **Opus** | High |
| §2 Wiki generator (data → `wiki.json`, pictures) | **Opus** | High |
| §3 Launcher wiki screens | **Opus** | High |
| §4 Launcher home: service record, live lobbies, what's new | **Sonnet** | High |
| §5–§8 The vote: feed poll, backend, IPC, owner tool | **Sonnet** | High |
| Captures for the wiki (weapon renders, enemy turntables, map shots), card images, test upkeep | **Haiku** | Low |

Branches `u24-<sec>-<slug>`, at most ~4 workers at a time. **Review every branch yourself:** run the tests, watch every trailer start to finish, click through the wiki, check the acceptance list.

---

## 1. A TRAILER FOR EVERY MERGE (and the rule that keeps it going)
**What counts:** every merge that changes something a player can see, hear or do (a feature, map, weapon, enemy, boss, mode, vehicle, visible fix, art pass). Internal-only merges (tests, tools, refactors, docs) get "no trailer: internal" in their DECISIONS paragraph.

**The video:**
- **20–30 s**, real gameplay recorded in-engine with `clip_trailer` (no generated or AI-re-rendered footage: it's a gameplay video, it must show the real game).
- **Structure:** a 2 s title card ("NEW: The Ho 229") → 3–5 shots of the new thing in action, each with **one plain caption saying what it is or how to use it** ("Find five parts round the airfield", "Fix the jet in hangar one", "Strafe the dead, bomb the horde") → a 2 s end card (channel, date, the T-number small).
- **Readable on mute** (the launcher's carousel plays muted): the captions carry the explanation. Optional voice-over by the Operator (the game's radio voice) via the TTS placeholder (`tools/cloud_setup.sh --tts`, Kokoro; ElevenLabs only if `ELEVENLABS_API_KEY` is set), mixed under the game's own sound and score (`trailer_audio.py`). Caption style from `cards.py` (the OFL fonts already in the repo).
- **HUD:** keep the real HUD where it explains something (a prompt, a counter), never debug lines; otherwise hide it as T-285 does.
- **Outputs:** `launcher/media/merge/<T-number>.mp4`: 1280×720 H.264 High + AAC, **≤ 15 MB**, `+faststart`; a poster `launcher/assets/news/merge_<T-number>.jpg` (960×540); a **vertical 1080×1920 cut** `build/trailers/merge/<T-number>_vertical.mp4` (not in git; for my TikTok/Shorts).
- **In the launcher:** a `feed.json` news item `"type": "video"`, tag `UPDATE`, the title, 2–4 bullets of what was added in `body`, `channels` set to where it merged (Preview items move to Stable when the branch is merged into master).

**The pipeline:** `tools/trailer/merge_trailer.py <T-number>`:
1. reads `docs/trailers/merge/<T-number>.json` (written by the session that did the merge: title, captions, shot list in `trailer_shots.json` form: map, cameras, ops, CaptureDo verbs, duration);
2. records with `record.sh` (make it run on plain Linux under `xvfb-run` as well as WSL; Low preset as T-285 measured: ~0.3 s a frame at 720p);
3. cuts with `edit.py` / `cards.py`, sound with `trailer_audio.py`, encodes, writes the poster, adds or updates the feed item, and checks the size and length.
A shot that can't be staged (needs a specific round, egg state or set piece) uses the dev hooks that exist (`campaign begin`, `act <n>`, CaptureDo); add a hook when one is missing, never a fake.

**When it can't render** (no xvfb, out of time): the merge still goes in, its trailer goes into `docs/trailers/merge/QUEUE.md` with the one command to run, and `morning/NEEDS_DEVIN.md` gets the same line. The next session that can render drains the queue first.

**Make it permanent:** add to `CLAUDE.md` → "Rules that always apply": *every player-facing merge ships a 20–30 s gameplay trailer (`tools/trailer/merge_trailer.py`, `docs/trailers/MERGE_TRAILERS.md`); if it can't render, queue it.* Write `docs/trailers/MERGE_TRAILERS.md` (how to write the shot JSON, caption rules, size limits, the queue).

**Backfill:** make trailers for the **last 8 player-facing merges** on `master` (`git log --first-parent`; e.g. the Ho 229 / airfield / jetpack zombies, movement perks and zip lines, the V2 rocket site, Kaltenbrunn's Sherman, the scarier zombies, the watchtower, grenade throws, the horse; pick from the real log).

**Storage check:** measure the Git LFS size these add. If videos would push the account past its LFS storage or bandwidth plan, keep only the newest 12 merge trailers in LFS (older ones drop off the feed) and put the numbers and options in NEEDS_DEVIN.

**Acceptance:** `merge_trailer.py` produces a valid 20–30 s file ≤ 15 MB from a shot JSON in a test run; the launcher's `tests/check.js` checks every merge video (length 20–30 s via ffprobe, size, poster exists, feed item valid); the 8 backfill trailers are in the feed; the CLAUDE.md rule is there; **you watched every one.**

## 2. THE FIELD MANUAL: A WIKI GENERATED FROM THE GAME
**Generated, never hand-copied**, so it can't go stale. `tools/wiki/build_wiki.py` (run from the repo root) reads the game's data and docs and writes `launcher/wiki/wiki.json` + `launcher/wiki/img/`. The launcher reads it from the installed channel's branch (`origin/<branch>:launcher/wiki/...`, like `feed.json`), so Preview players see Preview's wiki. A check (in `tests/check.js` and a GUT/CI test) **fails when the data changed but `wiki.json` wasn't rebuilt.**

**What's in it** (every page: an infobox, the text, pictures, "where to find it", tips, links, and "Added/changed in T-NNN" with that merge's trailer):
- **Weapons** (all 31): class, damage, fire rate, magazine/reserve, reload, range, mobility, its **upgraded version** (the Crucible) stats side by side, wall-buy spots and prices per map, camo thresholds, a 3D-render picture. **Compare** up to 3 weapons with stat bars (the big-tank-game feel).
- **Wonder weapons:** what they do, and how to get them (spoiler-gated).
- **Perks / tonics:** cost, effect, upgrades, where the machines are (fixed and random spots per map), the machine's lore plate.
- **Loadout:** sidearms and Field Habits with unlock rules; Prestige and rank rewards (the rank-curve table, every unlock by rank, camo thresholds, challenges, achievements/citations).
- **Maps:** the minimap, zones and doors with costs, wall-buys, perk spots, traps, set pieces, the **exfil** (where, which round, what it leads to), the bank, companions, bosses, how the map unlocks, the campaign chain.
- **Enemies and bosses:** health and how it scales per round, speed tiers, behaviours (the Duesenlaeufer's hop rules, the Nachtmahr), weaknesses, Scrip value, when they appear; bosses with their phases (spoiler-gated where the fight is a surprise).
- **Vehicles and moves:** the Ho 229 (`jet.json`: speeds, fuel, guns, bombs, landing limits), the Sherman, the horse, zip lines, ladders.
- **Survivors and people:** bios and traits from the dossiers, voice credits.
- **Power-ups, traps, rounds and economy** (Scrip per kill, door costs, the bank's interest).
- **Easter eggs:** a guide per egg built from `quests/*.json` + `EASTER_EGGS.md`, **every step hidden behind its own spoiler reveal**.
- **Lore and Intel Archive:** the intel entries and the timeline (spoiler-gated past the parts a new player has seen).
- **Controls** (keyboard and gamepad, from `input_defaults.json`), and **Troubleshooting** (the launcher's own fixes from its README).

**Pictures** (rendered by the capture tools, off-screen): a turntable still for every weapon and its upgraded look, every enemy and boss, every perk machine; map overview shots and the minimaps; 960×540 JPEG, compressed. Keep the total under ~80 MB and check `.gitattributes` for where JPEGs go.

**Acceptance:** `build_wiki.py` runs clean and is deterministic (same data → same file); every weapon/perk/enemy/map in the data has a page (a test counts them); no spoiler text outside a spoiler block (test); no real names of homage likenesses (test against `likeness.json`); pictures exist for every page that names one.

## 3. THE LAUNCHER: FIELD MANUAL SCREENS
A **Field Manual** tab in the launcher's style (`renderer/styles.css`), built for browsing:
- a left category tree, **instant search** across every page (names, aliases, stats), breadcrumbs, back/forward;
- **entity pages** with an infobox, stat bars, tabs (Overview / Stats / Where to find / Lore / Tips), picture gallery, cross-links;
- **Compare** drawer (weapons, perks, enemies) with stat bars and the better value highlighted;
- **Spoilers:** a global "Show spoilers" setting (off by default) and per-block reveal; Easter egg steps reveal one at a time;
- **"New" badges** on pages added or changed since your last launch, and a "What changed in this update" page;
- each page's **"Watch: added in T-NNN"** plays that merge trailer;
- works **offline** from the installed game's copy; fits 1280×720 and up.

**Acceptance:** `tests/shots.js` screenshots the tree, search results, a weapon page, a compare of 3 weapons, a map page, an Easter egg page with spoilers hidden, and the same page revealed (`morning/screenshots/u24/`); search finds any page by name in under 100 ms on the full data.

## 4. THE LAUNCHER: A LIVE HOME SCREEN
Next to the news carousel:
- **Your service record:** rank and Prestige, kills, headshots, best round per map, exfils, achievements x/y, camo progress. Read-only from the game's local profile (`gravelight_profile.json` in Godot's user folder for this project; find the real path and handle "no profile yet"). Never write to it.
- **Open lobbies now:** the public lobby list from Supabase (RLS already allows listing public lobbies with the anon key): map, players, host name. A **Join** button starts the game straight into that lobby (add a small game-side launch argument, e.g. `-- --join=<code>`, handled by the lobby screen; unit test it).
- **Lobby service status:** a dot that says whether the lobby service answers (after the T-296 outage, this tells players at a glance).
- **What's new:** a strip of the newest merge trailers (§1).
- **Tip of the day** from `data/gravelight/tips.json`.

**Acceptance:** home screenshots with and without a profile, with lobbies (mock) and with the service down; the `--join` argument test passes.

## 5. THE VOTE: THE POLL IN feed.json
Add a `poll` block to `launcher/feed.json` (read from the channel's branch like the rest of the feed):
```json
"poll": {
  "id": "poll-2026-12",
  "title": "What should we build next?",
  "note": "Pick up to 3. You can change your picks until the vote closes.",
  "opens": "2026-12-01",
  "closes": "2026-12-15",
  "picks": 3,
  "results": "live",
  "channels": ["stable", "preview"],
  "items": [{ "id": "...", "area": "...", "title": "...", "summary": "...", "image": "repo:launcher/assets/news/....jpg" }]
}
```
- `results`: `live`, `after_vote` or `after_close`. Validate it in `renderer/feed.js` like `upcoming` (string limits, ≤ 16 items, unique ids, dates parse, `picks` 1..items). A broken poll block hides the poll and logs why; it never breaks the rest of the feed. `tests/check.js` validates it. Older launchers ignore it (document it like `images` / `upcoming`).
- **The vote screen** (in the Upcoming tab, or a Vote tab beside it; decide and log): header with title, note, "closes in N days", "2 picks left"; a card per item (picture, area tag, title, summary, a pick toggle, results bar with % and count when shown); Submit / Update my picks; a thanks state; **closed** shows ranked results with the winner and the poll's note; **offline** shows your cached picks and a Retry, never a blank tab; a badge on the tab while a poll is open and you haven't voted; a news item with `"action": "vote"` opens it from the carousel.

## 6. THE BACKEND (Supabase, the same project as the lobbies)
New migration `supabase/migrations/<next free number>_votes.sql` (check the folder: UPDATE 22 may have taken 0002):
- **`polls`** (id, item ids, opens, closes, picks, closed): the server's copy, written only by the owner tool (§8), so nobody can vote for an item or poll that doesn't exist or isn't open.
- **`poll_votes`** (poll id, voter hash, item ids[], updated_at), unique per (poll, voter).
- **No direct table access for anon** (RLS on, no anon policies). Two `security definer` functions only: `cast_votes(poll_id, voter_id, item_ids[])` (poll open, items valid, ≤ picks, no duplicates; stores `digest(voter_id || poll_id, 'sha256')`, never the raw id; **upserts**, so changing picks replaces them) and `poll_tally(poll_id)` (per item count + total voters).
- **Abuse limits** like the lobbies: a per-IP rate limit on `cast_votes` (e.g. 20/min), at most a household-sized number of distinct voters per IP per poll (e.g. 4; log it). IPs only as salted hashes in a short-TTL table, swept.
- **The honest trust model** (in `docs/ONLINE.md` and the poll's footer): one vote set per launcher install, anonymous; someone determined could vote twice by reinstalling; the game is invite-only, so it's an honour system.
- `supabase/README.md`: how to apply it. If the session can't apply it to the live project, put the exact steps in NEEDS_DEVIN and build against the mock (§10).

## 7. THE LAUNCHER: MAIN PROCESS, IPC, SECURITY
- The renderer keeps `connect-src 'none'`. **All network and file reads stay in the main process:** `src/poll.js` (`poll:get`, `poll:vote`), `src/lobbies.js` (`lobbies:list`, `service:status`), `src/profile.js` (`profile:read`, fixed path, read-only), `src/wiki.js` (reads `wiki.json` + pictures from the game folder through the existing `game:` protocol). Exposed through `contextBridge` in `preload.js` with argument validation; timeouts, one retry, clear error states.
- **Voter id:** a random UUIDv4 made on first use in `userData/voter.json`, sent only to `cast_votes`; my picks cached locally so the tab works offline.
- Supabase URL + anon key in `launcher/config.json` (public), overridable from `feed.json`; `backend: "mock"` for tests.
- Videos keep the existing rules (`repo:launcher/media/...`, poster until installed).

## 8. THE OWNER TOOLS (for me)
- `launcher/tools/poll.js` (Node; reads `SUPABASE_SERVICE_ROLE_KEY` and `SUPABASE_URL` from environment variables only): `publish` (syncs `polls` from `feed.json`), `close <poll-id>`, `results <poll-id>` (prints ranked results, writes `docs/votes/<poll-id>.md`).
- `tools/wiki/build_wiki.py` (rebuild the wiki) and `tools/trailer/merge_trailer.py <T>` (one merge's trailer), each with `--help`.
- README sections **"Running a vote"**, **"Rebuilding the Field Manual"**, **"Making a merge trailer"**: five lines each.

## 9. THE FIRST POLL: seed it with these 10
Write the player-facing `summary` for each in plain words (two sentences, no promises, no dates). Make a 960×540 card for each with `tools/news_images.py` from our own captures (or a clean text card). Add a hero news item announcing the vote. Keep the existing `upcoming` list as it is (those are already planned).

| id | area | title | what it means (for you, to write the summary from) |
|---|---|---|---|
| `v-host-migration` | ONLINE | Matches survive the host leaving | Host migration (today the match ends for everyone) plus an optional relay so strict networks can connect. |
| `v-drop-in` | ONLINE | Drop in mid-match | Friends join a match already running (today only a 60 s rejoin), arriving at the next round with a starter kit. |
| `v-voice` | ONLINE | Voice chat | Push-to-talk and proximity voice over the same peer-to-peer connection, per-player mute and volume. |
| `v-morgenrot` | MAPS | Map 3: Morgenrot | Build the designed-but-never-built finale (`docs/MAP3_MORGENROT.md`); the campaign skips from Map 2 to Map 4 today. |
| `v-scarier` | ZOMBIES | Scarier zombies | The T-284 proposals: screams call others, a first-sight lunge, faster amber-eyed zombies in the dark, window grabs. |
| `v-custom` | MODES | Custom matches | Host-set rules: starting round, zombie speed and health, perks or the crate off, one-weapon runs. |
| `v-versus` | MODES | Squad versus squad | Two squads on one map, racing rounds and sabotaging each other without shooting each other directly. |
| `v-cloud-save` | PROFILE | Cloud saves | Your rank, unlocks and stats follow you to any PC. |
| `v-boot-camp` | NEW PLAYERS | Boot camp | A short guided first match: doors, boards, perks, the Crucible, reviving, the first steps of an Easter egg. |
| `v-bolt-sprocket` | GAMES | Bring back Bolt & Sprocket | Resume the paused platformer half of the game (M3 paused 2026-10-20). |

## 10. TESTS
- `tests/check.js`: the poll validates; every merge video is 20–30 s, ≤ 15 MB, has a poster and a valid feed item; `wiki.json` is fresh against the data; card images are 960×540; **no service-role key or `service_role` string anywhere** in `launcher/` or the repo (grep gate).
- Node unit tests (the launcher's pattern): `feed.js` poll parsing (good, broken, closed, channel-filtered), `poll.js`, `lobbies.js`, `profile.js` (missing, old version, corrupt), the wiki search and compare, all against **mock backends** (`tests/fixtures`, `backend: "mock"`) that enforce the same rules as the SQL.
- Python tests for `build_wiki.py` (deterministic, page counts, spoiler and likeness gates) and `merge_trailer.py` (length/size checks on a tiny test render).
- GUT: the game's `--join=<code>` argument.
- `tests/shots.js`: every new screen and state into `morning/screenshots/u24/`.
- `tests/live.js` (only with env vars set): a throwaway poll in the live project, cast, change, tally, removed.
- SQL: a script that tries every rule (closed poll, unknown item, too many picks, duplicates, rate limit) against a local Postgres or `supabase start` if available, else documented.

## 11. FIT AND FINISH
- The launcher stays fast: home screen up in under 2 s on a normal PC with the feed and wiki cached; the wiki loads lazily (pages and pictures on demand).
- Everything fits 1280×720, reads at 100–150% Windows scaling, and has keyboard focus states.
- Launcher version **2.0.0** in `package.json` (a big step: wiki, home, votes, merge trailers).

## 12. FINISH
- Every section merged to `master`, pushed; `npm run check` passes; the game's GUT suite and smokes still green.
- Build the Windows installer and portable (`npm run dist`). If the session can't build Windows binaries, put the exact command in NEEDS_DEVIN.
- `PROGRESS.md` `RESUME HERE:` line current; DECISIONS paragraphs for every call (voter identity, the per-IP cap, where the vote tab lives, the LFS numbers, the trailer rule).
- `CLAUDE.md` has the merge-trailer rule; `launcher/README.md`, `docs/ONLINE.md`, `docs/trailers/MERGE_TRAILERS.md` written/updated.
- `morning/MORNING_REPORT.md`: short, phone-readable: what players see now, the backfill trailers to watch, how I start/close a poll and read the results, how to rebuild the wiki.
- `morning/NEEDS_DEVIN.md`: apply the migration (exact steps), run `poll.js publish` with my service-role key on my PC, build and post launcher 2.0.0, any queued trailers to render, the LFS numbers if they matter.

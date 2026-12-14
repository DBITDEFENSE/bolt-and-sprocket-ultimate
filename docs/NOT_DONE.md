# What's not finished (as of 2026-12-11, master after T-413)

One list of everything open, checked against PROGRESS, DECISIONS, NEEDS_DEVIN, the work orders, the code and git.
Items finished later were dropped. Sources in [brackets]. Most important first in each group.
Update this file when an item closes (or delete the line).

## A. Unfinished features and work-order sections
1. **The Fine Print (story mode) is not built.** Only its script and its baked voice (2,867 takes) exist; the hub door says "soon" [ROADMAP M7; data/hub.json]
2. **Helvetia Works (Ch.5, the finale) is not built**, nor its unlocks (Bolt and Vendelin playable, the Fernet perk, the Anomalous Inventory crate pool) [ROADMAP M8; GDD]
3. **Morgenrot (Map 3, M8.5) is not built:** map, Launch Clock, both eggs, three endings, new enemies, Die Lange Nacht. Only a placeholder boss file [ULTIMATE_PROMPT v2; bosses/map03.json]
4. **Bolt & Sprocket is stalled** (no change to `bs/` since 2026-10-26): M3 unfinished (~10 loose ends); M4 not built (Glacius, Grand Galleria, Core Foundry, the ending, 3 bosses, 11 enemies) [ROADMAP M3/M4]
5. Other B&S pieces missing: music system, cutscene gallery, the 17 ad vignettes, the M6 side modes (Zonga, Colosseum, Prix, Loop Riot, Range, Photo Mode). Partly there: star map, Omega Forge (not placed), NG+ and trophies (hooks only) [GDD; ROADMAP M6]
6. **M9 front-end hub is not built** (placeholder look, the Archive door "soon", no cross-rewards or shared save) [GDD; hub.json]
7. **UPDATE 24 "War Room" never ran:** launcher wiki, merge-trailer tool, live launcher home, player vote, launcher 2.0 [UPDATE_24]
8. **UPDATE 31 cutscene remake barely started:** 19 of ~109 shots generated (intro only), none cut or placed; the egg cutscene `m0_glasmacher_calling` is not wired [.smoke_logs/u31; map00_radio.json]
9. **Flight school (T-366) is not built**: frozen at a safeguard stop. Its uncommitted work is saved on branch `wip/u27-6-school` [T-366]
10. **The fix for landings that end long (T-370) is not built**, nor the airship's performance row. Work saved on `wip/u27-10-soaks` [T-370]
11. **UPDATE 23 section 8 partly done:** demons that dogfight properly, the glide-slope / GEAR UP guide, the engine-start sequence. Work saved on `wip/u23-8-dogfight` [T-338]
12. UPDATE 28 item 6: Groom Lake's trucks and bomber and the ships off Totenhafen not rebuilt [T-387]
13. Homage boss cuts still standing: Cousins (ceiling crawl, Window Spider, arm sever, Kinderhammer drop, ice-cellar room, chalk collectibles, rhyme stems); PAUL (bugle sting, tin cup); Slender (coat cloth, high-tier dropouts, Watch Room window) [HOMAGE_BOSSES]
14. **Co-op clients see every homage boss and the Koloss as a generic zombie** (no title card, no health bars) [T-409; homage_boss.gd:19]
15. Zombie overhaul items 2-6: toes sink ~10 cm on stairs, sprint loses foot contact on rubble, unused clips never reviewed, recording gaps, no artist-made soldier, no Stage 4 evidence [ZOMBIE_HANDOFF]
16. Bot mode in vehicles: never drops bombs, the tank dies every time on round 30, `board_jet` not built, the jet flies on Easy only [T-377]
17. Menus: Play Again vote not restyled; Settings, Solo, Loadout, Customize, Collection, Stats, Challenges only got the shared pieces [T-400]
18. Store: no weapon for sale (needs a model); real money not started [T-399; docs/STORE.md]
19. Your Moments: showing your picture to others and selling cards not built [T-405]
20. UPDATE 22: online records skipped; hero outfits with new geometry not built; bots wear default outfits [t302]
21. UPDATE 25: no bayonet model, no hand-shape arm meshes; teammates don't see your shield arm or hear the Garand ping; bots never dive or take a shield
22. Airship: no takedown on the Kapitan, no challenge hook, procedural model. The V2 was never shot down in testing (0 of 10) [docs/u27/t367, t369]
23. UPDATE 29: Easy airship fight 22 % shorter (target 25 %); T-392 section 3 not done [docs/u29/t392_flight.md]
24. Kaltenbrunn leftovers: no props upstairs in the Administration, chapel walls, the drift's timbers violet before the power, the locomotive's dark side [docs/u29/t393]
25. Map rebuilds: bot stuck spots (Inn stable tonic spot and well, east gate dip, wreck slab, Thalbach ammo box under a ramp); bracket lamps over the new chalk outlines; Groom Lake's extra tonic place
26. A bot's ammo errand has no distance cap [bot_economy.gd:954]
27. UPDATE 10: THE_BAR targets missed (Totenhafen 69, Fernflug acts 59-61, bar 77), blind review never done; send-back rows 15/19/21/25 exist only as saved WIP (`wip/u10-9-sendback-m4`); bots reached Act III from Act II 0 of 3 times [THE_BAR; T-171]
28. **Five guns are still grey-box models:** Luger P08, M1919, PTRS-41, Panzerschreck, M2 flamethrower
29. No first-person arms for Bolt or Vendelin; the squad mocap was never filmed (stand-in animation) [T-089; UPDATE 12]
30. Bots never finished the Fernflug egg without dev skips [T-181]
31. Unclear: bots alone reaching round 20-25 (only roughly met); bots never ride the Kaltenbrunn lift [QA_REPORT_U07; T-056]
32. UPDATE 36 (the Deep, branch u36-deep): other players don't see your snatch canopy (the body falls and lands through the position sync); the bots' fire at the Nachtmahr draws tracers on the host only; the ambusher has no dedicated "half out of the ceiling" clip (the sprinter's grab); "lamps draw them" is left to hearing [T-419, T-420]
33. UPDATE 36 voices are Kokoro placeholders: ELEVENLABS_API_KEY was not set (the script is in NEEDS_DEVIN) [T-421]
34. UPDATE 36 §1: three launcher trailers still end on a GRAVELIGHT card (the teaser, the gameplay trailer, the anime trailer); re-cutting them was outside the order. The full list of where the old name is left: docs/u36/GRAVELIGHT_LEFTOVERS.md [T-422]
35. UPDATE 36 FPS: with the Deep built, Map 0's surface ran about 1.1 ms a frame slower (70.2 vs 76.3 FPS mean, one 90 s bench each); not profiled, may be partly run-to-run noise; repeat the before/after pair (`GPU_BENCH_OK=1 tools/gpu_bench.sh <tag> --ab=no_deep`) or profile TheDeep's per-frame work on the surface [T-422]

## B. Known bugs still open
1. **T-380: crash getting into the Ho 229** (heap corruption), cause not found; four boardings since without a crash [T-380]
2. **The Store crash**, same exit code, cause not found [T-401]
3. **Rounds can stall:** a last zombie pacing outside the Inn stable's window, or a crawler outside the taproom's north wall, held a round 30+ minutes [T-358]
4. About a quarter of bot soak runs stall at the 150-minute cap
5. `smoke_totenvogel` fails: on Assisted the scripted pilot loses 5-7 jets a fight [T-395]
6. The Koloss's head and arms clip lintels in tight doorways; it usually spawns in the Taproom [T-409]
7. Map 0's cold load freezes 3.5 s (target under 2 s) [T-162]
8. Kaltenbrunn's Foreman may clip the Crucible's lowest girder [T-383/T-393]
9. Almost no blood on the pistol at the hip; one stretch of the Inn's south ground isn't treated as snow [T-386]
10. The scripted soak player earns 13-18 % more Scrip since UPDATE 25, cause unknown [docs/u25/soak_after.md]
11. `particles is null` errors from on-foot effects [t392_flight.md]
12. A full squad feed covers the jet's key strip for 6 s
13. Zombies hop over a ladder's head instead of stepping up
14. On a pad, with Start and Campaign greyed out, focus can land on "Close the game" [T-404]
15. A player joining during a cutscene skips it; Act II's hangings don't swing on online clients [T-194; T-147]
16. Unclear: a zombie's fall speed has no limit off a floor; explosions cost 9-35 ms in a pack
17. Two unit tests fail on master (found 2026-12-11, the rest of the 4,022 pass): `test_npc_life` "warm hands meet under the chin" (idle_k 0.12, hands 0.41 m apart: the warm idle never blends in within 4 s) and `test_progression` "challenge progress and completion" (challenge XP 2100, expected 1500)
18. `test_movement_perf` "a dressed body merged ahead is the body merged on the spot" fails on u36-deep (living false), with no change to ZombieBody since 11d3ebc5; likely the same timing flake; still red in the T-422 full suite on the merged code (4,094/4,096: this one alone fails too; its neighbour "a body asked for before its merge is in" erred only in the full run). UPDATE 36 touched neither zombie_body.gd nor the test nor any data it reads [T-418/T-419, T-422 suite]
19. UPDATE 36 snatch: in one Fear-check probe run it dived and left without taking anyone, twice, right after a down and revive in the run before; the clean rerun took the player both times. Not reproduced; the probe (gravelight/tools_src/fear_check.gd) now logs each catch condition at the dive [T-422]
20. The planned drop now checks the ground and walking path, with a roof regression in test_snatch.gd. Still pending is a live co-op rescue on the north lawn. See GRAVELIGHT_AUDIT.md.

## C. Waiting on you
1. **The GitHub repo is PUBLIC with the purchased mocap pack in it.** Make it private, or purge the pack from history
2. Flight school, the long-landing fix, UPDATE 23 section 8: restart them from their `wip/*` branches, or delete the branches
3. **Apply `supabase/migrations/0005_friends_limits.sql` to the live lobby, or not** [T-404]
4. OK to run the game rendered on your card? (crash repro, `gpu_bench.sh`, the 24/48-zombie FPS bench)
5. Put your save back from `owner_last_own_save.json`? [T-389]
6. Store crash: what you clicked, and one session in the launcher's Safe mode
7. After-match films: automatic (Higgsfield key, 16-31 credits a match) or on demand? [T-402]
8. Rocket Man on other maps? Others may see your moment picture? Card prices 500/300 right? [T-405/T-406]
9. The lobby service keeps pausing: paid Supabase plan? [T-395]
10. Higgsfield commercial-use terms unconfirmed in the cutscene LICENSE.txt files
11. Fourth Day shot 12 (cap stars the AI added): keep or delete?
12. The C-47 wreck's RAF markings and the "U.S." crate: keep or remove? [T-387]
13. Likeness Sheet: Paul's and your own surname and quirk, the Cousins' names, the scans [likeness.json]
14. Voice: bake 86 missing lines (Kaltenbrunn and Totenhafen survivors and openings, 12 rocket lines), 15 takedown barks, 23 airship lines; record the 64 quick-chat lines; decide 6 lines with no words and a launch-siren line [audio_manifest.json]
15. Mocap: 22 takedown moves to film; squad mocap (one month of an app)
16. Store: a weapon model; colours too loud?; Coupon prices; real-money paperwork
17. Web build: Vercel login, site password, deploy (never deployed)
18. Look and setting calls: a sun bearing per map; the day on Kranich, Groom Lake and Mondlicht; the arms locker's price rule and lockers on other maps; bot mode at your level or Easy; `board_tank` on?; runway 09's bounds west?; perk machines out of the vault?; a faster fall?
19. Keep or revert the bots' bench money rules [T-388]
20. Close T-380 if it stays quiet; install launcher 1.2.0 by hand; check whether a Godot process stays after quitting Play.bat
21. Optional: a fourth homage boss for Groom Lake (who?); more for Requisition Tokens; pad buttons for gestures / chat / gunsight; a TURN account; migration 0003 (lobby tags) applied or not
22. Delete the empty folder `C:\c`
23. **Performance (see docs/perf/t413_cleanup.md):** play a release export instead of the editor binary the launcher starts today (debug checks run in every match); LightRange / OcclusionWalls on High and Ultra; Ultra's 4 cube-shadowed lamps; FlickerLight's rate for far lamps
24. **Disk / repo cleanup choices (2026-12-11 audit):**
    - `build/`: ~2.9 GB of old exports (Nov 8 / Nov 24) and the 1.0.0 launcher exes
    - `docs/captures/` 724 MB of tracked debug captures (27 exact t276/t279 duplicates = 38 MB)
    - `gravelight/audio/vo_tts/` 102 MB of TTS backups (each has a recorded twin)
    - 39 placeholder WAVs shadowed by real bank files (6.9 MB); 16 unused textures/HDRs/font (17 MB)
    - T-417: four Map 1 speakers have no voice and no cast entry (Gorny GOR, Kania KAN, Mrozek MRO, PIE: 9 one-off lines, silent; `tests/voice` fails on them on master too); six wordless cue lines ([screams], [hums], [giggles]: REI_HEART_END, LSL_REC_DRUMMER_01, CSN_HUM/WHISPER/DARK_01, HAM_CATCH_01) are refused by ElevenLabs as empty text; the Polish and German phrases in the new lines were never checked by a native speaker
    - `voice_scripts/` PDFs are stale (lines.json changed after 2026-11-08); root `ASSETS.md` is stale
    - `menu_backdrop.gd`, the three `ui/bs/*.tscn` wrappers, `legacy_zombie_*.gd` + `shots_zombie_anim` look unused

## D. Built, never seen on a real screen / real hardware / real co-op
1. **No FPS figure was ever taken on your card, a min-spec PC or a browser** (60 FPS unproven)
2. Everything from T-407 to T-413: church and tunnel, Cutthroat Kirsch, the Bowie and knife swings, the Koloss, the Krad's feel, green/purple eyes, gore craters, this cleanup's reload change
3. Flight: Ho 229 feel, cockpit, the lag fix, key feel, ground avoidance, flak at the edge, the parachute fall, the rearm pass, the airship on Assisted, one full Easy sortie by hand
4. Heavy feel never played by hand; prone-on-hold-crouch and x8 takedown chains unplayed; 23 smokes only ran under Classic
5. Moments capture (HUD blink, cost) and Your Moments cards never ran on your card [T-402/T-405]
6. UPDATE 28-29: flak guns, four new wall guns, Jakub's breakout, the Crucible approach, blood pass 2, Kaltenbrunn after the power, locomotive and boxcar
7. Menus, friends and Store look (U30); Player Card, outfits, lobby line-up, After-Action Report (U22)
8. November features: day cycle, tank, horse tack and gallop shooting, locker, tower ladders, rocket site, flamethrower, jetpack zombies, nights per map, photoreal cutscenes
9. Never on two real PCs: Friends (request, join, invite), the pay fixes in live co-op, co-op flight, flak tracers, airship boarding, a teammate's takedown, Sherman / Krad / Kirsch / Bowie in co-op, a late join with a body shield, a browser peer against a desktop host
10. Never with a real pad (U30/U32 menus); the web build never opened in a browser
11. Nobody has listened to the ElevenLabs takes (about 7,700 after T-417) or the room acoustics [T-260, T-205]; T-417's room conversations, calm-moment banter and the bots' loose company never ran in a real match
12. Unproven: whether the daily Supabase keep-alive stops the pauses; what the bench rule costs in bot survival
13. UPDATE 36: the Deep never played by hand: the ambushes, the Fear Director's pacing, the snatch and the freefall, the body sounds, the new Nachtmahr in flight; co-op only in headless tests. The Fear check (docs/u36/FEAR_CHECK.md) is twelve scripted real-time runs: timelines and pictures, not a player's fright [T-415..T-422]

## E. Placeholders and stand-ins in shipped content
1. Voice: quick-chat lines are Kokoro TTS; 86 lines have no take; takedown, rocket and airship lines are text only; 16 boss sound ids are stand-ins
2. Songs and perk jingles are placeholder audio [menu_credits.gd:17]
3. Five grey-box guns (A28); the Kielholer diver and harpoon launcher are primitive models; the airship is procedural
4. Takedowns and squad scenes use stand-in animation; the bayonet hook has no model; reaches use the open-hand and fist meshes
5. Bolt and Vendelin borrow Dutch's arms [T-089]
6. The jet canopy is plain grey cloth; other players see flak as plain blasts
7. The Store's weapon shelf says "coming soon"; other players see a stock "Field Photo" for your card [T-405]
8. Likeness Sheet defaults stand in for 8 fields; the hub's look is a placeholder; `bosses/map03.json` is a placeholder

## F. Housekeeping
1. Unmerged `claude/bot-ai`: one unverified WIP commit (36d062d0, 2026-11-15, bot movement + its test lab). Test it or delete it
2. Unmerged `u29-4-flak`: only the airship smoke's pilot change and a note (did NOT fix the smoke). Delete it or keep the note
3. Saved WIP branches from the 2026-12-11 cleanup (local only, not pushed): `wip/u27-6-school`, `wip/u27-10-soaks`, `wip/u23-8-dogfight`, `wip/u10-9-sendback-m4`, `wip/tank-view`, `wip/npc-bot-gallery`, `wip/u25-baseline-raw`, `wip/zombie-overhaul-probes`
4. ROADMAP.md and GDD.md last edited 2026-11-01 (HB2/HB3, Ballast/Kielholer and Mondlicht are out of date)
5. UPDATE 31 docs live only in git-ignored `.smoke_logs/u31`; UPDATE 31-33 have no files in `docs/work_orders`
6. `.gitattributes` still has UPDATE 07's LFS override lines (52-56); the Supabase migration history records only 0004

# UPDATE 40 polish bar: sound and feedback (audio mix, voice lines that never overlap, unlock / level-up / medal / stat feedback that stays out of a fight)

Read-only audit on branch `u40-00`, 2026-12-17. Paths are relative to the checkout root. "nv" = not verified.
Adds to `menus_ui.md` 2.4, `challenges_medals_cards.md` 2.9, `progression_levels.md`, `perks.md` 2.3; their findings
(no "seen" store, no banner queue, four unlock lines in the report, seven silent perk procs) are not repeated.

## 1. Files read (path, lines)

| File | Lines | Read |
|---|---|---|
| docs/work_orders/UPDATE_40.md / docs/AUDIO_MIX.md / default_bus_layout.tres | 196 / 204 / 54 | whole |
| gravelight/autoload/audio_director.gd / vo_manager.gd | 1009 / 1963 | whole |
| gravelight/autoload/immersion_mix.gd / event_bus.gd | 127 / 147 | whole |
| gravelight/autoload/profile_save.gd | 2317 | 2095-2316, plus 726-736, 762-772, 1588-1598, 1786-1800 and grep |
| data/gravelight/vo/rules.json / ui.json / docs/gravelight/UI_KIT.md | 922 / 143 / 123 | whole |
| data/gravelight/audio.json / vo/lines.json | 8289 lines / 5,950 ids | by script (top-level blocks, every `ui_*`, Jingles, stinger key; speakers, categories, fields), not line by line |
| gravelight/ui/rank_up_banner.gd / squad_feed.gd / subtitles.gd / combat_feedback.gd | 84 / 166 / 248 / 96 | whole |
| gravelight/ui/menu_motion.gd / gravelight/world/citations.gd | 256 / 111 | whole |
| gravelight/ui/hud.gd | 1060 | 600-784 and grep (banner, toast, sounds, layers) |
| gravelight/ui/after_action.gd / game_over.gd / coop_hud.gd (CardToast) / menu_kit.gd | 773 / 256 / - / - | 722-773 / 196-256 / 611-651 / 280-296, 336-348; grep of every sound call |
| gravelight/world/perk_machine.gd / autoload/perk_manager.gd / world/armorers_bench.gd | - | 200-232, 582-593 / 950-986 / 300-320 |
| world speakers: extra_person.gd, bank_branch.gd, trapped_pilot.gd, inn_opening/inn_survivors.gd, inn_opening/inn_opening.gd, enemies/homage/cousins_round.gd | - | the `_say*` / `_voice_line` functions only |
| tests: test_vo.gd (55-75, 84-120, 166-200, 269-287), test_audio_bank.gd (36-118), test_cinema_vo_hold.gd (14-36), test_progression_u22.gd (462-495), test_u27b_key_hints.gd (262-300); function lists of test_audio_mix, test_immersion_mix, test_immersion_feedback, test_impact_feedback, test_t417_voices_bots | - | as given |
| tools: gravelight/tools_src/u25_sound_levels.py (1-60), vo_loudness.py (1-30), amb_loudness.py (grep), smoke_vo.gd (1-40), smoke_score_pressure.gd (1-45), tools/run_smokes.sh (1-25) | - | headers |
| docs/gravelight/VO_SCRIPT.md / docs/JINGLES.md / docs/THE_BAR.md | 3220 / 1324 / 1087 | 1-80 / 1-30 + grep / grep only |

Not read: world/vo_room_acoustics.gd, ui/cinema/cinema_reel.gd, world/horror_layer.gd, world/match_moments.gd and
net/squad_social.gd (grep only), the UPDATE 39 boss, tank and travel scripts. Nothing was run (no tool, Godot or test).

## 2. The standard that exists today (rules, numbers, helpers, the best existing examples to match: precise, with path:line)

### 2.1 Buses and what sits on them

| Bus | Effects | Volume setting | Who plays there |
|---|---|---|---|
| Master | hard limiter, ceiling -0.5 dB (default_bus_layout.tres:3-5, 15-16) | `vol_master` | everything |
| Music | none | `vol_music` 0.8 (settings.gd:89) | stingers `_music`, loop `_music_loop`, score `_score` (audio_director.gd:91-94) |
| SFX | compressor: threshold -8 dB, ratio 3, attack 2 ms, release 180 ms (default_bus_layout.tres:7-12, 29) | `vol_sfx` | both pools: 48 3D + 24 2D players (audio_director.gd:81-90; audio.json `pool_3d`, `pool_2d`). **Every `ui_*` key is here** |
| VO / VODry | room EQ + reverb on VO, none on VODry (vo_manager.gd:138-140, 1010-1013) | `vol_vo` for both (audio_director.gd:17) | every queued voice line |
| Jingles | none | `vol_jingles` 0.8 | 9 keys: 8 `jingle_<perk>` + `perk_tier4_sting` (audio.json) |
| Ambience | none | `vol_ambience` | beds, horror bed |
| MuffledCreatures / WorldReflections | low-pass 1250 Hz at -8 dB / reverb; both send to SFX (audio_director.gd:386-397; immersion_mix.gd:67-83) | - | made at run time |

There is **no UI bus**. The comment at audio_director.gd:983-986 ("they play on the UI and VO buses") is wrong: a UI
sound takes the SFX compressor, the vacuum low-pass and -12 dB (audio_director.gd:987-1009) and the downed low-pass at
1750 Hz (immersion_mix.gd:110-127).

### 2.2 The mix rules that are written down (docs/AUDIO_MIX.md)

| Rule | Number | Where |
|---|---|---|
| Reference | a footstep: -33.0 LUFS (loudest 400 ms, BS.1770 momentary, key volume included); VO mean -17.3 LUFS integrated | AUDIO_MIX.md:13-20 |
| Beds | every bed, alone and over the map bed, at least 8 dB under a footstep; VO at least 6 dB over every bed | AUDIO_MIX.md:17-19 |
| One-shots | "events, not beds": outside the bed rule | AUDIO_MIX.md:21, 177-178 |
| New one-shots get a target against a footstep | U25 table, e.g. `dive_thud` +3 dB "the one sound louder than a step", `cloth_aim_in` -14 dB; `max_voices` 1 to 3 | AUDIO_MIX.md:186-200 |
| Voice budget | U25's local keys are "12 of the 24-voice 2D pool at the very most" | AUDIO_MIX.md:202-204 |
| Jingles | left bright on purpose | AUDIO_MIX.md:178 |

**AUDIO_MIX.md has no row for UI sounds, stingers, progress feedback, or voice against gunfire.** "Audio mix against
docs/AUDIO_MIX.md" is therefore undefined for most of what UPDATE 40 adds until the lead writes those rows (7.1).

### 2.3 Ducking and priority, as coded

| Mechanism | Numbers | Where |
|---|---|---|
| Story line ducks Music -6 dB, Jingles -9 dB, bed + score -5 dB (0.25 s in, 1.2 s out) | rules.json:695-697 | vo_manager.gd:1121-1135; audio_director.gd:702-709 |
| Stinger ducks bed + score -7 dB (0.3 s in, 1.5 s out) | audio.json `music.duck_db` | audio_director.gd:689-697 |
| One stinger player: a new stinger cuts the one playing | - | audio_director.gd:546-557 |
| The round stamp lands on the stinger's downbeat (2.4 s) | audio.json `music.stinger_downbeat` | hud.gd:650-655 |
| Per-key voice cap `max_voices` (default 6); a full pool evicts the lowest score | score 96 for `ui_*`, `player_*`, `hit*`, `kill*`, VO / Jingles keys; 84 threats; 73 gun reports; 52 default; 46 zombies and steps; 32 ambience; minus up to 28 by distance | audio_director.gd:287-327; immersion_mix.gd:37-53 |
| An entry may set its own `"priority"` | - | immersion_mix.gd:39-40 |
| Gunfire and SFX are **not** ducked by any voice line | - | vo_manager.gd:1121-1135 touches Music, Jingles and the AudioDirector's bed only |

### 2.4 The voice queue (gravelight/autoload/vo_manager.gd)

- **Four channels, one line each:** `story`, `player`, `squad`, `companion` (:17-24, :146-147). A new line in a channel
  stops that channel's audio first (:953-954). Channels are independent players (:148-184), so **two channels can
  speak at once**.
- **Which channel:** `companion_speakers` (JAK AMM PET JET), then `player_speakers` (DUT PEG DEA WRN JAK BNT TAG RTN),
  **every other speaker is `story`** (:655-660; rules.json:24-33, 907-912). `story_speakers` (rules.json:3-23) is not
  read by `_group_for`; tests read it (test_vo_speech.gd:91). The categories in `squad_second_channel` (TEAM_DOWN,
  REVIVE) move to `squad` (:806-807; rules.json:870-873).
- **Priority** 0 AMBIENT, 1 CHATTER, 2 EVENT, 3 ANNOUNCE, 4 CRITICAL (:15): the speaker's default
  (rules.json:34-62; a speaker not listed gets 1, :665), raised by the longest `category_priority` prefix
  (rules.json:63-100; never above 1 for squad speakers, :678-679), or set by `player_category_priority` for the squad
  (rules.json:709-869, about 160 categories at tier 2).
- **Interrupt** (:844-853): CRITICAL cuts anything lower; ANNOUNCE cuts 0-1; EVENT cuts 0-1 in squad channels and only
  0 in `story`. A cut ANNOUNCE-or-higher line is put back at the head of the queue (:834-835).
- **Queue:** FIFO per channel; expiry by priority 4 s / 4 s / 4 s / 20 s / never (rules.json:557-563; :856-862).
  Squad lines at tier 2 or more are sticky (never expire) unless listed in `player_nonsticky` (:820; rules.json:706-708).
- **Limiters:** squad chatter (tier <= 1) is refused within `player_chatter_gap` 5.0 s (rules.json:564) and while a
  story line plays (:809-814); a story line starting cuts the chatter playing (:964-966, 1113-1117); tier 0 once per
  `ambient_gap` 45 s (:815-816); per-category `[cooldown, chance]` (rules.json:101-546, squad overrides :612-658);
  squad anti-echo (rules.json:880-906; :318-342); a shuffle bag per speaker and category (:719-744).
- **Waiting instead of talking over:** `_later` holds a squad reaction up to 10 s while the story channel is busy
  (:1286-1290); `_later_when_free` waits for a free squad channel (:1238, 1244-1255); `say_story_beat` waits for the
  story channel up to `patience` (:370-380, 1282-1285; pinned by test_vo.gd:269-287 "nobody talks over Fasbender");
  banter waits and gives up after 20 s (:1668-1677).
- **Cutscenes:** `cinema_hold > 0` refuses every line but the reel's own (:44-48, 801-802; test_cinema_vo_hold.gd).
- **Co-op:** `play()` relays to every client (:276-279); `play_local`, `play_category`, `say_as` are this peer only.
- **Subtitles:** one caption at a time with a FIFO behind it (subtitles.gd:21-23, 122-155); speaker names and colours
  are constants (subtitles.gd:4-17): an unlisted speaker shows its raw code in grey (:166-167).

### 2.5 Feedback helpers that exist, and the best examples

| Purpose | Call | Where | Notes |
|---|---|---|---|
| UI one-shot | `AudioDirector.play_2d(sound_name: String, volume_db := 0.0, pitch_jitter := 0.04)` | audio_director.gd:489 | a missing key is silent (audio_director.gd:343-345, 490-492) |
| Is the key there | `AudioDirector.has_sound(sound_name)` | audio_director.gd:136 | |
| Rank banner | `RankUpBanner.show_on(root: Node, title_text: String, line_text: String) -> RankUpBanner` | rank_up_banner.gd:22-32 | plays `ui_rank_up` at -2 dB itself; hold 2.6 s + fade 0.5 s (:10-11); every Control ignores the mouse (:40-57) |
| HUD slip above the Scrip | `GLBus.bonus_awarded.emit(player: int, kind: StringName, amount: int, label: String)` | event_bus.gd:41; hud.gd:725-745 | 22 px, 420 wide, 2.2 s, no sound; relayed host to clients (net_match.gd:52) |
| Squad feed row | `SquadFeed.add(pid, title, detail, color, kind := KIND_EVENT)` | squad_feed.gd:60-72 | 5 rows, 6 s, fade 0.6 s (squad_social.json `feed`); event kinds must be in `feed.events` (:55-56) |
| Medal | host: `Net.send_medal(pid, id)` (net.gd:833) -> `ProfileSave.receive_medal(pid, medal_id)` (profile_save.gd:2168-2173) -> signal `medal_awarded(pid, medal_id)` (:51) | | feed row on every peer; the owner is credited |
| Rank crossed | signal `ProfileSave.rank_up_live(level: int, veteran: bool)` | profile_save.gd:53, 2149, 2154 | no listener outside ProfileSave |
| HUD banner | `Hud.show_banner(text: String, hold := 3.0)` | hud.gd:606-611 | 34 px at `banner_y` 140 |
| Menu focus / press | `MenuMotion.feedback(b, accent, tick)`; `MenuMotion.pulse(c, amount)`; `MenuKit.quiet(msec)` | menu_motion.gd:170, 250; menu_kit.gd:287 | tick `ui_tick` -9 dB on focus (:210-211), silent for programmatic focus |
| Squad voice | `GLVO.say_as(pid, category, chance_override := -1.0)`; `GLVO.say_story_beat(pid, category, seconds := 0.0, exclude_pid := -1, patience := 90.0)` | vo_manager.gd:359, 370 | |
| Operator voice | `GLVO.play_category(speaker, category, chance_override := -1.0, pid := -1)`; `GLVO.play_local(line_id, pid := -1)`; `GLVO.variant(line_id)` | vo_manager.gd:292, 283, 262 | |

UI sound keys in the bank (all bus SFX, audio.json): `ui_tick` -12 dB x3 voices, `ui_whoosh` -13 x1, `ui_click` -8 x2,
`ui_confirm` -8 x2, `ui_back` -8 x2, `ui_stamp` -7 x2, `ui_challenge` -5 x1, `ui_rank_up` -4 x1; `scrip_tick` -4 x3.
There is no key for a medal, a weapon level, an unlock or a stat milestone.

**Examples worth matching:**
1. Hit confirmation: one cue per burst, the strongest wins, gated by `hit_sounds` (hud.gd:748-770;
   combat_feedback.gd:24-42; test_immersion_feedback.gd:35-96).
2. Scrip receipts: one reused label per sign, gains merged inside 165 ms, the tick's gain in data (hud.gd:689-720;
   ui.json:3 `receipts.gain_db` -15).
3. The round stamp on the stinger's downbeat (hud.gd:650-655).
4. The down sequence: scripted order, a second channel on purpose (vo_manager.gd:1555-1570; test_vo.gd:166-190).
5. Perk tier lines: once per player and once per tier per match (perk_manager.gd:965-983).
6. The bench line: category and chances from data, 100% the first time then 45% (armorers_bench.gd:313-317).
   `GUNSMITH` (5 takes each for DUT PEG DEA WRN JAK) and `GUNSMITH_REFUSE` already exist in lines.json.

## 3. How it is enforced today (tests, smokes, tools, checklists) and what is NOT enforced

| Enforced | By |
|---|---|
| Every bank file exists and imports; known bus and attenuation; pitch range; `max_voices` > 0 | test_audio_bank.gd:26-52 |
| `music` and `events` keys exist; a hum per perk, a grab per power-up; voice cap per key | test_audio_bank.gd:65-115 |
| Bed trims never boost and are applied | test_audio_mix.gd:14-34 (data only) |
| Bed loudness rule | `amb_loudness.py` exit code (AUDIO_MIX.md:20); not part of the unit suite |
| Pool priority; UI and dry voice stay off the reflections bus; downed and scream filters coexist | test_immersion_mix.gd:23-112 |
| Queue: cooldown, bag, tier-4 cut, ANNOUNCE queues, story suppresses chatter, the down sequence, story beats wait | test_vo.gd:38-75, 166-200, 269-287 |
| Every line id is baked or listed in `missing` with a reason | test_vo.gd:90-118 |
| Cutscene hold | test_cinema_vo_hold.gd:21-45 |
| Rank signal once per rank; the banner is non-modal and reused | test_progression_u22.gd:465-491 |
| Feed respects the setting; a chat line always shows | test_squad_social.gd:295-312 |
| A HUD strip clear of the squad feed (rect test) | test_u27b_key_hints.gd:271-300 |
| Score pressure and both ducks by simulated time | smoke_score_pressure.gd |
| VO categories fire in a real match; 2D and 3D streams start | smoke_vo.gd:1-21 |

**Not enforced anywhere:**
1. Loudness of any UI, feedback, stinger or jingle key (no target, no tool row). `ui_rank_up` against a footstep: nv.
2. That a sound key named in code exists: a typo is silent, and no test scans `play_2d("...")` literals.
3. That two channels do not speak at once; that a world speaker (section 6, B8) is quiet under a story line.
4. That a banner, toast or feed row does not cover another HUD piece (one rect test only, for the jet strip).
5. Any in-fight rule for banners or sounds: no combat predicate exists for UI (repo grep for `in_combat`, `is_calm`).
6. That every progress event has a sound and a visual (medals and citations have no sound, B2, B3).
7. That a new speaker has a subtitle name and colour, a priority and a channel.
8. Sequencing of the end-of-match cues against the game-over stinger and the Operator's GAME_OVER line.
9. Controller, long names, alignment of any toast: rendered only.

## 4. What UPDATE 40's new work must do to meet it from the first commit (a concrete checklist a builder can follow, per kind of deliverable)

### 4.0 One announcer, built first (new code; the name is the lead's call)

No single API exists: five call shapes (2.5), no queue, no combat rule, no "seen" store. Build one choke point in
UPDATE 40's own files and route every event below through it. It should:
- take `(kind, title, line, icon, deep_link)` and look the presentation up in a **data table** (new JSON): tier, sound
  key, hold seconds, feed colour, whether a voice line may follow;
- hold a FIFO, show one item at a time, merge items of one kind that arrive together ("3 attachments unlocked");
- apply the in-fight rule (4.1), and hand what was not shown to the After-Action Report and the menu's "new" marks
  (the unseen list `menus_ui.md` and `challenges_medals_cards.md` already propose);
- be the only caller of `RankUpBanner.show_on` and of the new sound keys, so levels stay in one table.

### 4.1 The in-fight rule (new; nothing like it is coded today)

| Tier | Events | In a fight | Presentation |
|---|---|---|---|
| A, glance | a medal, a stat milestone, a consumable earned, weapon XP ticks | shown at once | a squad feed row or a HUD slip; one short `ui_*` sound, `max_voices` 1, at or under the level chosen in 7.1; never a banner, never a voice line |
| B, moment | player rank, Veteran Level, weapon level, attachment or loadout slot unlocked, perk upgrade available | **queued until calm** | the banner, one at a time, then the next after a gap |
| C, record | everything | never in the match | After-Action Report and the menu "new" marks, each once |

"Calm" from signals that already exist: `RoundManager.state == RoundManager.State.BREAK` and `break_left` > 1.5 s
(the test banter uses, vo_manager.gd:1705-1706), or `RoundManager.alive == 0` (the score's crowd input,
audio_director.gd:672); the local player not downed; at least `slip_after_down_s` (10 s, rules.json:611) since
`GLBus.player_downed`; no boss bar up (boss_hud.gd, layer 11); `GLVO.cinema_hold == 0`; `GameState.phase == PLAYING`.
A queued item that finds no calm moment by the end of the match goes to tier C only. Put the numbers in data.

### 4.2 Per deliverable

**A new sound key**
- [ ] A row in `data/gravelight/audio.json` `sounds`; file under `gravelight/audio/sfx/ui/` (our own synthesis, as
      `gen_sfx.gd` and the `gen_audio_*.py` scripts do); never a literal path in code.
- [ ] Name starts with `ui_` (score 96, immersion_mix.gd:41-43) or the row sets `"priority"`; otherwise it scores 52
      and is the first voice evicted when the 24-player 2D pool is full.
- [ ] `"bus": "SFX"`, `"max_voices": 1`, `"pitch": [1.0, 1.0]` for anything tonal (the existing rows do).
- [ ] The dB offset lives in the bank row or the announcer's table, not at the call site (B5).
- [ ] One sound per kind of event: rank, weapon level, unlock, medal, challenge, milestone, purchase are different
      sounds; do not reuse `ui_rank_up` again (B5).
- [ ] A target against the footstep reference written into docs/AUDIO_MIX.md, set with a levels script (5.2).
- [ ] Never `play_stinger` for progress: one player, it cuts the round stinger the stamp is timed to (2.3).

**A level-up, unlock or perk-upgrade moment in a match**
- [ ] Through the announcer, tier B. Title and line from data; names through the same name helpers the menus use.
- [ ] Sizes from `ui.json` `scale` keys (add `hud_rank_title`-style keys; the banner's 54 and 24 are literals,
      rank_up_banner.gd:50, 55); hold and fade in data.
- [ ] Layer under the pause page (30) and the report (40); today's banner is 60 (B1).
- [ ] A fixed HUD zone that no other piece uses; add the rect to a layout test (5.3). The band at 16% height, centre,
      is already used by `CardToast` (coop_hud.gd:647), the HUD banner (ui.json:92) and the Deep's toast (inn_deep.gd:91).
- [ ] Long names: ellipsis or wrap inside the zone; test with a 40-character weapon and attachment name.
- [ ] Nothing takes focus, pauses or eats input (pattern: test_progression_u22.gd:479-491).

**A medal, a stat milestone, a consumable earned**
- [ ] Tier A. A medal keeps the host path (`Net.send_medal`); add the sound in one listener of `medal_awarded`, for
      the local player's own medal only (a teammate's medal stays silent), and make it work with the feed off (B2).
- [ ] New feed kinds go into `squad_social.json` `feed.events` and the Settings label (menu_settings.gd:201).
- [ ] At most one feedback sound per 0.5 s: a grenade that earns three medals plays one cue (hud.gd:748-766 is the model).

**A purchase or claim in a menu (perk upgrade bought, Deployment tier, Store, token)**
- [ ] One sound per press, and only when something changed (B5, B7); the visual is `MenuKit.notice` or a `MenuMotion.pulse` on the changed
      value; the new item gets its "new" mark; nothing here plays a voice line over the menu music unless 7.5 says so.
- [ ] Reduce motion still gets the sound and a static highlight (B6).

**The richer end-of-match screen**
- [ ] One sequencer for the cues: start after the game-over stinger's tail and never under the Operator's GAME_OVER
      line (vo_manager.gd:1456-1460; map_root.gd:607); count-up ticks capped in rate; one cue per kind per column;
      the local column's cues only.
- [ ] With `reduce_motion` the values are set at once **and the cues still play** (today they are skipped, B6).

**A new voice line**
- [ ] A row in `data/gravelight/vo/lines.json` (`speaker`, `category`, `text`); id `{SPK}_{CAT}_{NN}`; baked, or listed
      in `audio_manifest.json` `missing` with a reason (test_vo.gd:90-118); bake and lip-sync as `tests_tooling_perf.md` says.
- [ ] Rules in `data/gravelight/vo/rules.json`: a `category_cooldown` `[seconds, chance]`; a `category_priority` prefix
      if it is not chatter; `player_category_priority` 2 only for a line that must be heard.
- [ ] Enter the queue by one of: `GLVO.say_as(pid, category)` (squad flavour: may be dropped by the 5 s chatter gap or
      a story line, which is right for a level-up remark); `GLVO.say_story_beat(pid, category, delay)` (a line that
      must be heard and must not talk over the radio or the Operator); `GLVO.play_category(&"OPR", category)` (the
      Operator: queues behind his current line and is **dropped after 4 s in the queue**, 2.4); `GLVO.play(line_id)`
      only for a story line every co-op peer must hear.
- [ ] A personal progress event (my weapon levelled) speaks on the owner's peer only: `say_as` / `play_local`, never `play`.
- [ ] Never build an `AudioStreamPlayer` for speech and never emit `GLBus.vo_line_started` by hand (B8).
- [ ] Once per match per kind (perk_manager.gd:977-983 is the pattern); never on a tier A event; never from a menu
      click unless 7.5 allows it.
- [ ] A new speaker also needs: `speaker_default_priority`; a channel (unlisted = `story`); `subtitles.gd` NAMES and
      COLORS; `data/voice/cast.json`; `data/voice/fx.json` if it has a channel of its own (VODry).
- [ ] A perk upgrade's trigger sound is an SFX key at the player (`play_3d`) through the presenter `perks.md` proposes;
      reuse `PERK_PROC` lines, add no new bark per upgrade.

**Consumables**
- [ ] Use: a `play_3d` at the user (squadmates hear it) plus a tier A row; the Operator's remark, if any, is one
      category with a chance and a cooldown, not a line per item (`canon_tone.md` option c).

## 5. How to verify it headless (commands, existing tools to extend, new checks worth adding as tests)

### 5.1 Existing, run as they are (`. tools/env.sh` first)
```
"$GODOT" --headless --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gselect=test_audio_bank
   (same form: test_audio_mix, test_immersion_mix, test_immersion_feedback, test_vo, test_vo_rooms,
    test_cinema_vo_hold, test_progression_u22, test_squad_social, test_ui_theme)
tools/run_smokes.sh .smoke_logs/u40 smoke_vo
tools/run_smokes.sh .smoke_logs/u40 smoke_score_pressure
tools/voice.sh test
```

### 5.2 Loudness (needs numpy, scipy, ffmpeg; measures files, plays nothing)
```
python gravelight/tools_src/amb_loudness.py all            # exit code = beds over the rule
python gravelight/tools_src/u25_sound_levels.py            # exit 1 when a listed key is over 1 dB off its target
python gravelight/tools_src/vo_loudness.py --only=DUT,OPR  # per-speaker loudness of baked lines
```
Extend: a `u40_sound_levels.py` on the `u25_sound_levels.py` pattern (`TARGETS` = key -> dB against a footstep,
`--apply` writes `volume_db`), covering the existing `ui_*` keys and every new one; paste its table into AUDIO_MIX.md.

### 5.3 New unit tests worth adding
1. **Key guard:** scan UPDATE 40's scripts for `play_2d("` / `play_3d("` literals and the announcer's table; each key
   is in the bank and `AudioDirector.has_sound(key)` is true.
2. **Announcer queue:** three items in one frame show one at a time in order; same-kind items merge; nothing is lost;
   each id is marked seen once and survives save and load.
3. **In-fight rule:** with `RoundManager.state = ROUND` and `alive > 0` a tier B item stays queued and plays no sound;
   set `BREAK` and it shows; a tier A item shows at once; a down inside the window holds tier B.
4. **Every kind has both:** for each row of the announcer's table, the sound key exists and a visual is named.
5. **Sound rate cap:** ten tier A events in one frame start one stream (`AudioDirector._voice_list("<key>|2d")`).
6. **Layout and layer:** the banner's rect on the 1920x1080 canvas does not intersect `CardToast`, the boss bars, a
   five-row squad feed, the subtitle strip or the crosshair box (pattern: test_u27b_key_hints.gd:271-300); layer < 30.
7. **Voice entry:** each new category has a cooldown rule; `say_as` under a story line returns false for a chatter
   category; `say_story_beat` waits (copy test_vo.gd:269-287); the Operator's new category queues and expires.
8. **No private speech:** UPDATE 40's files hold no `AudioStreamPlayer` on a VO bus and no `vo_line_started.emit`;
   every speaker it adds has a subtitle name, a priority and a cast row.
9. **Reduce motion and cutscenes:** the report's cues still fire with `reduce_motion`; with `GLVO.cinema_hold = 1`
   the announcer shows and plays nothing.

### 5.4 Smokes to extend
- The order's "levelling a weapon and unlocking an attachment" smoke: read the announcer's shown list and assert
  nothing tier B showed while `RoundManager.alive > 0`. `smoke_vo`: add the new categories to its report.

## 6. Hazards and what needs a rendered run or the owner's eyes or ears

### 6.1 Existing feedback that breaks the bar today (do not copy)

| # | What | Evidence |
|---|---|---|
| B1 | **Rank banner:** fires on the kill that crosses the threshold, mid-fight (profile_save.gd:1539, 2126-2128), or with round XP at round start, on the stinger and the stamp (profile_save.gd:1582-1597); its only gate is phase PLAYING (:2158-2161); no queue, the second call replaces the text (rank_up_banner.gd:25-30); a rank and a Veteran Level in one call show only the second and start `ui_rank_up` twice (profile_save.gd:2150, 2155); layer 60 is over the pause page (30), the report (40) and cutscene captions (31) (rank_up_banner.gd:9); it does not read `cinema_hold`; same spot as `CardToast` (coop_hud.gd:647) | as cited |
| B2 | **Medal:** a feed row and no sound (squad_feed.gd:95-99; no audio call in the file); with the feed off there is nothing at all until the report (:55-56, 61-62) | as cited |
| B3 | **Citation:** a slip and no sound (citations.gd:85; hud.gd:725-745) | as cited |
| B4 | **HUD slips:** five slots, the sixth draws on the first (`slot % 5`, hud.gd:739); a 420 px label with no clip or ellipsis set (hud.gd:736-738): long names nv | as cited |
| B5 | **One sound for six events** at four hard-coded levels: banner -2 (rank_up_banner.gd:31), report 0 (after_action.gd:755), old game-over 0 (game_over.gd:238), Store -6 twice (menu_store.gd:614, 1100), token -4 (menu_muster.gd:297), Deployment claim -4 (menu_stats.gd:151) | as cited |
| B6 | **The report:** one `ui_rank_up` for the whole screen if any column ranked up; nothing for challenges, medals, weapon levels or unlocks; **no cue at all with reduce motion** (after_action.gd:746-756). `ui_challenge` is only played by `GameOverScreen` (game_over.gd:241), which map_root.gd:610 no longer creates | as cited |
| B7 | **Deployment claim:** one `ui_rank_up` for any number of rewards, fired on the same press as the button's own sound argument `ui_confirm` (menu_stats.gd:113, 149-151; what `MenuKit.button` does with that argument: nv) | as cited |
| B8 | **Speech outside the queue:** five world speakers build their own `AudioStreamPlayer3D` per line and emit the caption by hand (extra_person.gd:772-798; bank_branch.gd:302-340; trapped_pilot.gd:376-402; inn_survivors.gd:376-403; inn_opening.gd:717-746): own cooldown only, no priority, no duck, no check of the story channel or `cinema_hold`. The Cousins use `GLVO.play_external` (cousins_round.gd:686; vo_manager.gd:511-531): one extra player, no queue. Caption-only emitters: bot_planner.gd:192, homage_encounter.gd:429, totenvogel_encounter.gd:247, quest_pickup.gd:109 | as cited |
| B9 | **"Never talk over each other" is not what the code does.** Tier-2 squad categories start at once under a story line (only tier <= 1 is refused, vo_manager.gd:809-814), although rules.json:710 says they "queue behind a story line"; the `squad` and `companion` channels overlap by design (test_vo.gd:166-173) | as cited |
| B10 | **Captions lag:** one caption at a time, FIFO (subtitles.gd:143-155), so a second channel's caption shows after its audio | as cited |
| B11 | **Sung jingle under speech:** the buyer's `PERK_<TOKEN>` line is 100% (vo_manager.gd:1495-1497; rules.json:174-177) while the cabinet's jingle plays (perk_machine.gd:588-593); Jingles duck only under story lines. Whether the files carry vocals: docs/JINGLES.md:204 says so, files not listened to | as cited |
| B12 | **Silent drop that reports success:** `play_category` returns true and starts the cooldown for a line that is only queued (vo_manager.gd:309-313, 838-841) and may expire unheard after 4 s | as cited |
| B13 | A volume slider moved during a story line resets the Music and Jingles duck until the next line (`apply_volumes`, audio_director.gd:124-130, against vo_manager.gd:1126-1133; called from settings.gd:316). Read from code, not run | as cited |

### 6.2 Hazards for UPDATE 40
1. **Round edges are the pile-up.** Round end: the stinger, the Operator's ROUND_END, the squad's ROUND_END at +3 s,
   banter, round pay slips. Round start: the stinger, the stamp slam, ROUND_START, and round XP, which is paid in
   `_on_round_started` (profile_save.gd:1582-1597). A tier B item released by "BREAK" must wait for the stinger's tail
   and the story channel, or it lands on top of all of it.
2. **A voice line per unlock turns into noise fast** with 20 consumables, per-weapon levels and attachments. Budget:
   at most one progress voice line per round break; the rest is sound and picture.
3. **UI sounds ride the SFX compressor:** in sustained gunfire a quiet cue is pushed down with everything else; a loud
   one pumps the guns. Ears only.
4. **Downed or in vacuum,** a progress sound is low-passed (2.1). Either hold tier A sounds while downed or accept it.
5. **Co-op:** ProfileSave is per peer, so my level-up exists only on my machine; a squadmate hears nothing unless a
   feed row is sent. `bonus_awarded` is relayed host to clients (net_match.gd:52); whether a client's own emit shows
   only locally: nv.
6. **Every new bank key is warmed at boot** (audio_director.gd:779-785) and every new line adds an audio file and a
   lip-sync file to the web download.
7. **UPDATE 39 files:** `rank_up_banner.gd`, `squad_feed.gd`, `hud.gd`, `vo_manager.gd`, `rules.json` and `audio.json`
   are shared; check `u39_playtest_overlap.md` before editing and prefer new files plus additive JSON rows. UPDATE 39's
   own voice calls (`front_armour.gd:209`, `front_stream.gd:110` use `play_local`; whether every peer runs them: nv).

### 6.3 Needs a rendered run, or the owner's eyes or ears
- Loudness of each new cue in a round-20 fight, in a break, in the menu over `music_menu`, and at match end.
- That no two voices are heard at once in a five-minute bot match (headless tests see queue state, not the world speakers).
- The banner zone against one and two boss bars, the weapon bar, the jet and tank HUDs; at 1280x720, 21:9, Largest subtitles.
- Long names and controller focus on every toast and on the report.
- Whether the report's count-up sounds feel like a reward or like a slot machine (rule 2 of Part A).

## 7. Open questions for the lead

| # | Question | Options | Recommended |
|---|---|---|---|
| 7.1 | Targets for feedback sounds in AUDIO_MIX.md (none exist) | (a) measure today's `ui_*` keys first and keep them as the anchors; (b) set new targets by ear | (a), then one table: tier A cue under a footstep, tier B cue a few dB over, nothing over the round stinger; numbers after the measurement |
| 7.2 | A UI bus | (a) keep UI on SFX; (b) add a `UI` bus outside the compressor and the downed / vacuum filters | (b) only if the owner hears pumping; it touches default_bus_layout.tres, `BUSES`, `VOLUME_KEYS` and test_audio_bank |
| 7.3 | Fix B1 in place or leave the UPDATE 39 session's files alone | (a) the announcer wraps `RankUpBanner` and ProfileSave calls the announcer; (b) leave rank as it is and only route new events | (a) after UPDATE 39 merges; (b) until then, with a NOT_DONE line |
| 7.4 | A setting for progress notifications | (a) none; (b) "Progress notices: all / calm only / report only" | (b), default "calm only": it is the in-fight rule made visible |
| 7.5 | Voice in the menus (gunsmith, perk upgrade bought) | (a) none; (b) one Operator or maker line per purchase kind, long cooldown | (a) for this update: no line is written or baked for it, and menu music is not ducked by squad lines |
| 7.6 | Should tier-2 squad lines stop talking over story lines (B9) | (a) leave; (b) make all but DOWN / TEAM_DOWN / REVIVE / REVIVED wait as `say_story_beat` does | (b) is the owner's sentence taken literally, but it changes ~160 categories in UPDATE 39's live file: log it for the polish pass, do not do it mid-update |
| 7.7 | World speakers (B8) | (a) leave; (b) give them a check of `GLVO.current_line(&"story")` before speaking; (c) move them into a fifth queue channel | (b) in the polish pass: small and testable |
| 7.8 | The local player's own medal | (a) same row as a teammate's; (b) a sound and a brighter row | (b) |
| 7.9 | Does the old `GameOverScreen` still ship anywhere | - | nv: only `campaign_end.gd:6` mentions it; if dead, `ui_challenge` is free to become the challenge cue |

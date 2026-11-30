# T-304: in-match squad features (UPDATE 22 section 7)

Branch `u22-07-in-match`. Contract: `docs/gravelight/MULTIPLAYER_PROGRESSION.md` (sections 5 and 6). Decision: DECISIONS T-304.
Numbers: `data/gravelight/squad_social.json`. Everything here is cosmetic: no round, price, hitbox, prompt or Easter egg changes.

## What shipped

**SquadSocial** (`gravelight/net/squad_social.gd`), one node per match under the MapRoot (made in `map_root.gd`, every mode):
- *Asking*: gestures, chalk marks and quick chat go from the local player (`request_gesture` / `request_chalk` /
  `request_quick_chat`) to the host (`NetMatch.request_call` -> `net_by_*`; the host passes who asked). Offline and on the
  host the same `net_by_*` runs in place. The host checks the sender's own wheel (their identity's `gestures` / `quick_chat`
  lists, never the ask's word for it), the cooldown (gesture 2.5 s, chalk 1.5 s, chat 3 s, a little slack) and the sender's
  state (not downed / bled out / spectating / carried: a ladder, a zip line, a horse, the Sherman, the jet / mantling; a downed
  player may still call for help with quick chat). It then relays the result (`NetMatch.world_call` -> `_net_*`) to everyone.
- *Showing*: a gesture plays on the sender's `RemoteBody` (`play_gesture`), a chalk Decal appears, a quick-chat line is
  spoken by the sender's survivor and shown with their mini card.
- *Numbers for the Scoreboard*: kills, headshots, downs, revives, medals counted on every peer from the relayed `GLBus`
  events and `ProfileSave.medal_awarded` (no extra traffic). Ping: the host measures each client's round trip (a tiny
  reliable `_rpc_rtt_ping` / `_rpc_rtt_pong` every 2 s) and shares it as `rt` in the state broadcast.

**Gestures**: hold `gesture_wheel` (Y) for the 4-slot wheel from `profile.gestures`, mouse or right stick, release to send
(`gravelight/ui/squad_wheel.gd`, `SquadWheel`, the same pointer maths as the squad command wheel). Eight gestures in
`cosmetics/gestures.json`: Salute, Thumbs Up, Point, Wave (free) and Tip the Cap (rank 6), Come Here (rank 12), Slow Clap
(rank 24), Hold Your Fire (Prestige 1). Poses are procedural (`RemoteBody.gesture_hand`): a one-hand pose lowers the gun
into the left hand (like a drink or a knock), a clap slings it. Working poses (revive, repair, drink) and a down win.

**Chalk Marks**: `chalk_mark` (J) chalks the equipped mark (`profile.chalk`, art in `cosmetics/chalk.json`, drawn by
`ChalkMark.build_image` into a 128 px white-on-clear texture: our own strokes, no image files) as a `Decal` on the wall you
look at. One per player; it dims after one round and goes after two (`squad_social.json` `chalk.fade_rounds`). Seven
marks: Here Before You (free), This Way (3), Five-Bar Gate (8), Marked Safe (14), Home Fire (22), Crow's Foot (Prestige 1),
Lamp Still Lit (Prestige 3). The host looks for itself: it ray-casts from the sender's head to the claimed point (tolerance
1.2 m), uses its own hit and normal, and re-runs the rules.
- **Never on an Easter egg surface, never over a prompt** (`gravelight/net/chalk_rules.gd`, `ChalkRules`). The egg rule reads
  the frozen quest files (`data/gravelight/quests/*.json`) instead of a list kept beside them: every `group`, every target
  `class`, every `where {property: "value"}` they name is an egg part; so is `MapState.is_quest_node`. A surface is refused
  when what the ray hit or one of its parents (6 up) is an egg part, or the point is within 1.5 m of an egg part or any lore
  document (`IntelPickup`: the hidden chalk drawings are theirs). A prompt is any `Interactable`'s use box grown by 0.7 m. The
  player is told only "You can't chalk here." (the egg is never hinted at). `test_chalk_rules` reads the quest files a second
  way and requires every group, class and property pair to be refused.

**Quick Chat**: hold `quick_chat` (U) for the 8-slot wheel from `profile.quick_chat`; preset lines only
(`cosmetics/quick_chat.json`, 16 lines: 8 free defaults and 8 unlockables). The line is spoken by the sender's survivor
(`GLVO.play_local(qc_<line>_<survivor>)`, 64 lines in `lines.json`, category `QC`, tier 2 so the chatter gap doesn't drop it)
and shown in the feed with the mini card. **The voices are Kokoro placeholders** (`gen_vo.py --engine=neural`, run headless
here, 64 files in `gravelight/audio/vo/{dut,peg,dea,wrn}/`); the recording script for the owner is at the end.

**Customize** (menu): Gestures, Chalk Marks and Quick Chat are live (`menu_squad_editor.gd`, `MenuSquadEditor`): a picker per
slot, locked rows greyed with their rule in words; a locked or unknown id is never written (`apply_slot` / `apply_one`);
leaving the screen sends the new identity to the squad.

**Controller**: every pad button already has a job, so the three actions have no default pad button; a pad player binds them
in Settings > Controls (the wheels pick with the right stick). Logged in DECISIONS.

**Medals feed** (`gravelight/ui/squad_feed.gd`, `SquadFeed`): up to 5 rows at the HUD corner opposite the minimap (top right
unless the minimap is there), each a cached small card with a title and the player's name: medals, revives, downs, doors,
gestures (6 s) and quick-chat lines (3.2 s, always shown). Settings > Gameplay > Squad feed off hides the events. Rows are
made once (text and the cached card texture); the layer draws only while a row is alive.

**Scoreboard** (`coop_hud.gd`): the medium card, then SCRIP, KILLS, HEADS, DOWNS, REVIVES, MEDALS, PING and the tonics; a
gold HOST chip on the host's card; your row highlighted; `fit_name` for long names. Plain solo (no session) has the
Scoreboard now too (one row): `CoopHud` is added in `map_root.gd` when there is no squad session.

**Spectate overlay**: the watched teammate's medium card under "watching NAME" (the `_spec_card` T-301 made was never filled;
it is now), `[fire]` next and `[aim]` previous (`NetMatch._update_spectate`).

**Match-start lineup** (`gravelight/ui/squad_intro.gd`, `SquadIntro`; section 6 owns `SquadLineup`, the lobby stage): 3.5 s (`lineup.seconds`, clamped to
`opening_cap_s` = the 3.5 s intro banner and always inside `RoundManager.INTRO_SECONDS`), the squad's medium cards in a column
with each survivor's name, staggered fade in, any key / mouse / pad button skips (the first 0.3 s ignored). A CanvasLayer
overlay and nothing else: no pause, no input block, no call into `RoundManager`, so the first round's timers run exactly as
before (`test_intro_never_delays_the_rounds_timers` ticks `RoundManager` beside it). Only with two or more players (bots
count) and `squad_intro` on.

**Pings** (`core/map/world_marks.gd`): the pinger's mini card (a cached texture on a billboard `Sprite3D`) above the mark's
label when there are two or more players.

## How to test
- `-gselect=test_squad_social`, `-gselect=test_chalk_rules`; smoke `tools/run_smokes.sh .smoke_logs/u22-07 webrtc` (the client
  gestures, chalks and speaks; the host checks it received and relayed; the host does the same back).
- In a game: start a co-op lobby with a bot, hold Y / U, press J at a wall; hold Ctrl for the Scoreboard.

## Verified (headless, on the branch after merging master 5110a800)
- check_scripts: 1115 scripts, 0 failed. Full GUT: 291 scripts, 3005 tests, 3005 passing (`test_squad_social` 34 tests,
  `test_chalk_rules` 8 tests, the U11 egg guard and the rest unchanged).
- Smokes: `smoke_webrtc` PASS (the new `social_*` checks: a client's gesture, chalk and quick chat reach the host and come back
  relayed to both; the host's own reach the client; the client's body plays the gesture on the host; ping measured and shared;
  the host's headshots counted on the client; the Scoreboard row has a ping and the host marker), `smoke_coop` PASS,
  `smoke_coop_perks` PASS, `smoke_companion_perks` PASS, `smoke_lobby` PASS, `smoke_card` PASS.
- `smoke_marks` FAILS "an empty spot: collect, go" (the pause map's radial on an empty spot offers "collect"). It fails the same
  with SquadSocial and the solo Scoreboard switched off in `map_root.gd`, and nothing else in this branch runs in a
  one-player match, so it is not from this branch (not re-run on a clean master worktree).
- `tools/voice.sh test` (pytest): the two failures (`test_every_line_has_a_voice_or_a_reason`, `test_cast_has_every_slot`) are
  Kaltenbrunn's survivors (GOR / KAN / MRO) having no cast slot; the quick-chat ids pass the spoken-id ambiguity checks.
- Not run: any rendered window, the FPS bench (the feed and the intro draw cached textures only while rows are alive).

## Stubbed / not done
- No default controller bindings (see above).
- The voices are TTS placeholders until recorded; a line whose file is missing is a timed silence and a subtitle.
- Not seen on a GPU: the wheels, feed, lineup and Scoreboard layout at 1080p, the decals, the gesture poses (no rendered runs).
- Bots don't gesture or chalk.

## Quick chat recording script (for morning/NEEDS_DEVIN.md)
Say each line in character, brisk, one or two seconds. The text is the subtitle. Filenames are the game's own ids; the
placeholders are already in place, so a recorded take replaces them line by line (`tools/voice.sh import`).

### Dutch (DUT)

Files go in `gravelight/audio/vo/dut/`.

| # | Filename | Say it |
|---|---|---|
| 1 | `qc_on_me_dutch.ogg` | On me! |
| 2 | `qc_need_help_dutch.ogg` | I need help here! |
| 3 | `qc_thanks_dutch.ogg` | Thanks. |
| 4 | `qc_reviving_dutch.ogg` | Hold on, I'm coming for you. |
| 5 | `qc_low_ammo_dutch.ogg` | Running low on ammo. |
| 6 | `qc_open_door_dutch.ogg` | Let's open this door. |
| 7 | `qc_power_dutch.ogg` | Somebody get the power on. |
| 8 | `qc_follow_dutch.ogg` | Follow me. |
| 9 | `qc_cover_me_dutch.ogg` | Cover me! |
| 10 | `qc_nice_shot_dutch.ogg` | Nice shot! |
| 11 | `qc_watch_out_dutch.ogg` | Watch out! |
| 12 | `qc_fall_back_dutch.ogg` | Fall back! |
| 13 | `qc_hold_here_dutch.ogg` | Hold this spot. |
| 14 | `qc_good_work_dutch.ogg` | Good work, everyone. |
| 15 | `qc_sorry_dutch.ogg` | Sorry, that was me. |
| 16 | `qc_one_more_dutch.ogg` | One more round. |

### Peg (PEG)

Files go in `gravelight/audio/vo/peg/`.

| # | Filename | Say it |
|---|---|---|
| 1 | `qc_on_me_peg.ogg` | On me! |
| 2 | `qc_need_help_peg.ogg` | I need help here! |
| 3 | `qc_thanks_peg.ogg` | Thanks. |
| 4 | `qc_reviving_peg.ogg` | Hold on, I'm coming for you. |
| 5 | `qc_low_ammo_peg.ogg` | Running low on ammo. |
| 6 | `qc_open_door_peg.ogg` | Let's open this door. |
| 7 | `qc_power_peg.ogg` | Somebody get the power on. |
| 8 | `qc_follow_peg.ogg` | Follow me. |
| 9 | `qc_cover_me_peg.ogg` | Cover me! |
| 10 | `qc_nice_shot_peg.ogg` | Nice shot! |
| 11 | `qc_watch_out_peg.ogg` | Watch out! |
| 12 | `qc_fall_back_peg.ogg` | Fall back! |
| 13 | `qc_hold_here_peg.ogg` | Hold this spot. |
| 14 | `qc_good_work_peg.ogg` | Good work, everyone. |
| 15 | `qc_sorry_peg.ogg` | Sorry, that was me. |
| 16 | `qc_one_more_peg.ogg` | One more round. |

### Deacon (DEA)

Files go in `gravelight/audio/vo/dea/`.

| # | Filename | Say it |
|---|---|---|
| 1 | `qc_on_me_deacon.ogg` | On me! |
| 2 | `qc_need_help_deacon.ogg` | I need help here! |
| 3 | `qc_thanks_deacon.ogg` | Thanks. |
| 4 | `qc_reviving_deacon.ogg` | Hold on, I'm coming for you. |
| 5 | `qc_low_ammo_deacon.ogg` | Running low on ammo. |
| 6 | `qc_open_door_deacon.ogg` | Let's open this door. |
| 7 | `qc_power_deacon.ogg` | Somebody get the power on. |
| 8 | `qc_follow_deacon.ogg` | Follow me. |
| 9 | `qc_cover_me_deacon.ogg` | Cover me! |
| 10 | `qc_nice_shot_deacon.ogg` | Nice shot! |
| 11 | `qc_watch_out_deacon.ogg` | Watch out! |
| 12 | `qc_fall_back_deacon.ogg` | Fall back! |
| 13 | `qc_hold_here_deacon.ogg` | Hold this spot. |
| 14 | `qc_good_work_deacon.ogg` | Good work, everyone. |
| 15 | `qc_sorry_deacon.ogg` | Sorry, that was me. |
| 16 | `qc_one_more_deacon.ogg` | One more round. |

### Wren (WRN)

Files go in `gravelight/audio/vo/wrn/`.

| # | Filename | Say it |
|---|---|---|
| 1 | `qc_on_me_wren.ogg` | On me! |
| 2 | `qc_need_help_wren.ogg` | I need help here! |
| 3 | `qc_thanks_wren.ogg` | Thanks. |
| 4 | `qc_reviving_wren.ogg` | Hold on, I'm coming for you. |
| 5 | `qc_low_ammo_wren.ogg` | Running low on ammo. |
| 6 | `qc_open_door_wren.ogg` | Let's open this door. |
| 7 | `qc_power_wren.ogg` | Somebody get the power on. |
| 8 | `qc_follow_wren.ogg` | Follow me. |
| 9 | `qc_cover_me_wren.ogg` | Cover me! |
| 10 | `qc_nice_shot_wren.ogg` | Nice shot! |
| 11 | `qc_watch_out_wren.ogg` | Watch out! |
| 12 | `qc_fall_back_wren.ogg` | Fall back! |
| 13 | `qc_hold_here_wren.ogg` | Hold this spot. |
| 14 | `qc_good_work_wren.ogg` | Good work, everyone. |
| 15 | `qc_sorry_wren.ogg` | Sorry, that was me. |
| 16 | `qc_one_more_wren.ogg` | One more round. |

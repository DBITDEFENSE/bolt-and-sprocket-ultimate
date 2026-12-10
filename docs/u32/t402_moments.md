# T-402: the match's best moments (UPDATE 32 section 1)

The owner: "USE HIGGS FEILD TO MAKE REALISTIC AFTER ACTION VIDEOS FROM THE SCREENSHOTS OF THE MOST EPIC MOMENTS. A
LITTLE 15 SECOND VIDEO USING A RANDOM MODEL." This section is the game side only: noticing, scoring, capturing,
saving, and showing the saved moments on the After-Action Report. No network code; nothing leaves the PC.

## DECISIONS (T-402)

**T-402: the match's best moments.** A new node, `MatchMoments` (`gravelight/world/match_moments.gd`, data
`data/gravelight/moments.json`), is attached by `MapRoot` on every peer (one line, beside the other `attach` calls;
not an autoload, the match root owns it). It listens to signals the game already had and added none: `GLBus.enemy_killed`
(multi-kills of the local player; boss and special kills by anyone), `GLBus.takedown_impact`, `GLBus.player_damaged` /
`player_downed` (close calls), `GLBus.round_started` (a new personal best), `GLBus.game_over`,
`ProfileSave.medal_awarded` (the medal judge already decides the clutch revive, last one standing and the rocket
intercept, so the clutch kinds reuse its verdicts instead of judging again), and the airship's own
`TotenvogelShip.came_down`, hooked from a 0.5 s timer because the ship is rebuilt per visit. Each candidate gets a
kind and a score; the best `max_stills` (6) of the match are kept, at least `spacing_s` (8) apart; a better moment
inside the spacing replaces the older one if `min_readback_s` (3) has passed since the last readback, else it is
dropped. A still is one `get_viewport().get_texture().get_image()` in `RenderingServer.frame_post_draw`, after every
visible CanvasLayer except the post stack (`LookPost`), `BlastScreen`, `DreadFx`, `AfterAction` and the Settings
overlays was hidden (visible off and moved off-screen, for layers that reset their own visible) for that one frame;
they come back right after the read and again from a 0.5 s failsafe timer. The tools' shot scripts hide the HUD the
same way (`clip_trailer.gd _hud`), which is where the keep list comes from. Scaling to 1280 wide and the JPEG
(quality 0.9) run on the `WorkerThreadPool`. No `_process`: the timer settles pending moments and reaps tasks. A
headless run, a `_qa_` profile (ProfileSave.path not the real one) and tests write under `user://_qa_moments/` and
never read a frame (the record keeps `"file": ""`); only a windowed run on the real profile writes
`user://moments/`. Calls the brief left open: (1) **two moments are pending kinds**: a multi-kill takes its still
when the streak reaches `min_kills` and keeps growing until `gap_s` passes with no kill (one readback, the frame is
mid-action, the line and score are final at the end); a close call takes its still at the low-health moment and is
kept only if the player is still up `confirm_s` later, otherwise its file is deleted. (2) **The streak rule** is a
chain of the local player's kills each within `gap_s` (1.6 s) of the last, rather than "N inside a fixed window":
it reads the same for 4 kills and grows naturally to 20. (3) **Boss kills by a teammate or a bot count** (a squad
moment, x0.75), since each player keeps their own view of the squad's big moments; Jakub's gets its own respectful
line ("Jakub, standing with the squad, brought down ..."). (4) **The airship** scores 100 shot out of the sky and 70
forced down (the ground wave). (5) **A rocket kind** was added (the medal `medal_v2_down` exists, Map 0's rocket
intercept is one of its biggest moments). (6) **A revive "with little time left"** is the existing Clutch Revive
medal (bleed-out under 3 s) awarded to this player as the reviver; being revived yourself is not a kind (the bleed-out
clock is the host's, and ProfileSave erases it before any other listener sees the revive). (7) **Last player standing**
is the existing Last One Standing medal (co-op or bots, 2+ players), not a new rule. (8) **Boss names in lines** come
from the data's own table with in-world or plain names only; the homage bosses (tributes to real people) are "the
mine's great boss" / "the harbour's tall boss" / "one of the Cousins", never a real name. (9) **The film prompt names
weapons by class** ("a submachine gun"), never the in-game name: several are real makers' names (Walther, Luger,
Browning, Webley, Thompson, Springfield) that the outside service may reject; the in-game lines keep the game's own
weapon names as every other screen does. (10) **Nothing is written for a match without a kept moment** (no empty
folders). (11) **The match ends any way** (game over, quitting to the menu, an exfil to the next act): the record is
written on game over or when the node leaves the tree. (12) **Folder names** are `YYYYMMDD_HHMMSS_<map id>` (local
time, sorts by date); pruning keeps the newest `keep_matches` (20), deletes only folders with that name pattern directly
under a moments root and only when they hold no sub-folder, and never runs on a path that is not `user://...moments...`.
(13) **The Settings switch** "Save my best moments" (`save_moments`, on) sits in Settings > Gameplay > Squad, beside the
squad feed and intro, with a plain help line; off means no node is attached and nothing is written. (14) The strip sits
under the awards / orders / deployment lines and above the closing line, in a `MenuKit.card`, with a `heading`,
thumbnails 192 px wide (each with its line as the tooltip) and a `quiet_button` "Open folder" (not in a headless run).
With no still the strip is not built at all.

## Kinds and thresholds (data/gravelight/moments.json `kinds`, `bosses`)

| Kind | When | Score |
|---|---|---|
| multikill | the local player's kills chained, each within `gap_s` 1.6 s of the last, at least `min_kills` 4 | `base` 40 + `per_extra_kill` 10 per kill past 4 (counted to `max_kills` 20) + `fast_bonus` 25 x (1 - mean gap / 1.6 s) |
| takedown | `takedown_impact` by the local player | `base` 45, + `boss_bonus` 30 on a boss |
| boss_kill | a kill of a `bosses` row (Foreman, Cousins, PAUL's encounter, the Slender's, Kielholer, Totenross, Fuhrmann, the Map 4 bosses) | the row's score (75..95) + `local_bonus` 10 by you; x `squad_mult` 0.75 by anyone else |
| special_kill | a `bosses` row with `special` (Screamer 45, Shield Cell 40) | as boss_kill |
| airship_down | `TotenvogelShip.came_down` | `air` 100 / `landed` 70 |
| rocket_down | medal `medal_v2_down` to you | 85 |
| clutch | medal `medal_last_standing` (70) or `medal_clutch_revive` (65) to you | as listed |
| close_call | your health at or under `low_frac` 0.2 after a hit, still up `confirm_s` 10 s later | `base` 45 + `low_bonus` 20 x how far under 0.2 |
| personal_best | the first round past your best on this map (not in practice) | 55 |

Globals: `enabled` true, `max_stills` 6, `spacing_s` 8, `min_readback_s` 3, `min_score` 20, `keep_matches` 20,
`max_width` 1280, `jpg_quality` 0.9, `hide_hud` true, `thumb_width` 192.

## Files

- New: `gravelight/world/match_moments.gd` (MatchMoments), `data/gravelight/moments.json`,
  `gravelight/tests/unit/test_u32_moments.gd`, this note.
- Changed (small, additive): `gravelight/maps/map_root.gd` (one attach line), `gravelight/ui/after_action.gd`
  (one call in `show_stats` and `_build_moments`), `gravelight/autoload/settings.gd` (one default, `save_moments`),
  `gravelight/ui/menu_settings.gd` (one switch row and its help line in the Squad section).
- Written by the game, per match: `user://moments/<match id>/NN_<kind>.jpg` (NN is the capture order), `match.json`
  (`match_id`, `map_id`, `map_name`, `setting`, `date`, `round`, `seconds`, `squad` (the survivors' names), `moments`:
  `file`, `kind`, `round`, `seconds`, `score`, `line`; `film`: `seconds` 15, `start_frame`, `kind`, `line`, `prompt`)
  and `film_prompt.txt`. On the owner's PC `user://` is `%APPDATA%\Godot\app_userdata\TERMS & CONDITIONS\`.

## What was run (headless only, on the final code)

- Script check: 1365 scripts, 0 failed.
- `-gselect=test_u32`: 15 tests, 108 asserts, all pass (scoring, keep-the-best, the cap, spacing and the readback
  floor, the streak, the close call, the personal best, boss / squad / airship / medal / takedown kinds, the prompt's
  rules for every kind x every map x every weapon class (60..120 words, no banned word, no unfilled field), the
  pruning in a temp folder (and refusing a non-moments path), the headless record without an image, nothing kept =
  nothing written, the setting off = no node, the after-action screen's node count unchanged without stills and the
  strip with one real JPEG (tooltip, no Open folder headless)).
- `-gselect=test_after_action`: 11 / 11 pass. `-gselect=test_menu_rework`: 26 / 26 pass.
- Smoke `smoke_takedown` (gym, real takedowns; run before the last small change, the round suffix): PASS, 0 script errors; it wrote a record with one `takedown` moment
  (`user://_qa_moments/..._test_gym/`, no still: headless). Smoke `smoke_totenvogel -- --quick` (real Map 0, the
  airship's phases): PASS, 0 script errors; it wrote one `airship_down` moment, "The airship came down in flames at
  the Crossroads Inn, round 14", and a 115-word prompt. Both prove the signals reach the tracker in a real match. No
  new smoke: those two already script the events cheaply, and a still cannot be proven headless anyway.

## Not done, not proven

- **The real capture has never run**: no rendered run was allowed. Unproven: that the HUD-less frame really has no
  HUD (a layer this code did not foresee could stay, or the post stack could be hidden by mistake), that the one
  hidden frame is not seen as a blink, the readback's cost on the owner's card (one full-window `get_image`, about
  8 MB at 1440p, plus a tree walk for the CanvasLayers), the JPEGs' look, and the strip's look on the report.
- **What the owner should look at**: play one match of Map 0 to round 5 or so with a few bursts of kills and a
  takedown, die, and (1) watch for a one-frame HUD blink at each moment; (2) look at the Best moments strip (up to six
  stills under the awards, hover one for its line, press Open folder); (3) open the folder: the stills should show the
  game without the HUD, the colour grade and grain in, `match.json` and `film_prompt.txt` beside them. If the blink
  shows, set `hide_hud` to false in `moments.json` (the stills then keep the HUD, nothing blinks). If a still is black
  or the game hitches, set `enabled` to false and tell the next session.
- The heap-corruption crash with the renderer on its own thread is open: this adds one plain readback per moment (no
  SubViewport, no texture update, nothing freed while drawn), but a readback under `--render-thread separate` was not
  tried.
- Being revived with little time left (as the one revived) is not a kind (see the decision above).
- Multi-kills of a jet's guns or the flak emplacements count only when those kills are reported as the local player's
  `enemy_killed` (the airship itself is its own kind); not checked.

## For the lead: making the film from a match folder

1. Take a folder under `user://moments/` (newest name = newest match). `match.json` `film.start_frame` names the best
   still (the highest score with a picture); `film_prompt.txt` is the prompt (60..120 words, built from the map's real
   setting, the moment, a frightening suspense mood, the camera and the light; no banned words, no names, no brands,
   no markings).
2. Image-to-video, 15 seconds, the still as the first frame, the prompt as the prompt, any model (the owner: "a random
   model"). If a model caps below 15 s, take its longest and note it.
3. The other stills and their lines in `match.json` can be used for a longer cut (start frames in capture order).

## Wiki

**Best moments.** During a match the game saves a picture of each of its best moments: a burst of kills, a takedown,
a boss or the airship brought down, a last stand, a close call, a new personal best. Up to six per match, without the
HUD, on your own PC only (`user://moments/`, Open folder on the report). The After-Action Report shows them in a small
strip; hover a picture for what happened. Each match folder also holds a short film prompt for making a 15-second
clip from the best picture with an outside video tool. Settings > Gameplay > Squad > Save my best moments turns it off.
The newest 20 matches are kept.

## Morning report lines

- The game now saves pictures of your best moments in a match (big kill bursts, takedowns, bosses, the airship) and
  shows them at the end.
- Each match folder has a ready prompt to turn the best picture into a 15-second film.
- Not seen on screen yet: play one match and check the pictures have no HUD and nothing blinks.

## Five settings to tweak first (data/gravelight/moments.json)

1. `hide_hud` (true): false if the one-frame HUD hide is visible.
2. `max_stills` (6) and `spacing_s` (8): more or fewer pictures, closer or further apart.
3. `kinds.multikill.min_kills` (4) and `gap_s` (1.6): what counts as a burst.
4. `kinds.close_call.low_frac` (0.2) and `confirm_s` (10): how close a close call must be.
5. `min_score` (20): raise it to keep only the biggest moments.

## The film recipe (proved 2026-12-09, through the Higgsfield connector, on credits)

Two steps, because a video model given a game screenshot as its first frame keeps the game's look:

1. **Restyle the still** with the default image model (`gpt_image_2_6`, the still as `image_references`, 16:9, 0.75 credits): "Turn this video game screenshot into a photorealistic live-action film still, keeping the exact same composition, camera angle and layout: <the place and what is in the frame, in plain words>. <light>, 35mm film grain. Remove every on-screen label and all text. No markings, no logos, no captions."
2. **The film** from the restyled picture as `start_image`, 15 s, 16:9, the model drawn at random from those that take a start frame and run 15 s (`seedance_2_5`, `seedance_2_5_flash`, `seedance_2_0`, `magi_2`, `cinematic_studio_3_0`, `cinematic_studio_video_4_0`, `flux_3_video`, `grok_video_v15`, `grok_video_v15_lite`, `minimax_h3`, `minimax_h3_max`), with `film_prompt.txt` as the prompt. Quote first (`estimate_video_cost`): 15 credits for `grok_video_v15_lite` at 720p, 30 for `minimax_h3` (2K only).

What the two proofs showed (start frame: the flak gun at night on the Crossroads Inn, `launcher/assets/news/u29_flak_night.jpg`): without step 1 (`minimax_h3`) the film starts on the screenshot and stays in the game's look, low-poly trees and all, with a fine burning airship at the end; with step 1 (`grok_video_v15_lite`) it is a live-action shot from the first frame. The capture itself was proved separately under WSL (a takedown in the test gym: 1280x720, no HUD in it); no film has been made from a still the game saved in a real match yet, because no rendered match has been played since T-402.

# UPDATE 40 audit notes

Section 0 of `docs/work_orders/UPDATE_40.md` says to audit before building. These notes are that audit. They are
read-only findings: nothing in them was run in Godot unless a note says so. `docs/u40/PLAN.md` is written from them.

## How to read them

1. Start with `_critic.md`. It checks every clause of the order against the notes, and lists what the notes got
   wrong, where they disagree and what they left out.
2. Then the note for the area you are working on.
3. Then the `gap_` note for that area, if there is one. Where a gap note and a first-round note disagree, the gap
   note is the later reading.

## What they were read against

- The first-round notes and the three `polish_` notes were read at `cfb03e510`, the tip of UPDATE 39's branch at the
  time. UPDATE 39 merged to master while they were being written, so every remark in them about the base, about
  "stay out of UPDATE 39's files" and about the next free T-number is out of date.
- `_critic.md` and the `gap_` notes were read after that merge. The gap notes use line numbers from master
  `769181ead`. That commit differs from `cfb03e510` in 18 files, so line numbers in `net.gd` and `bot_perception.gd`
  moved.

## First round, by area

| Note | Area |
|---|---|
| `profile_save.md` | The player profile, its versions, migrations and backups |
| `progression_levels.md` | Rank, XP, prestige, Veteran Levels, weapon levels, the Loadout, Classic Rules |
| `challenges_medals_cards.md` | Challenges, medals, citations, calling cards, cosmetics, the Player Card |
| `store_coupons.md` | The Store, Coupons, the wallet and the match economy numbers |
| `weapons_core.md` | Weapon data, the stat pipeline, the Crucible, wall buys, the crate, the range sandbox |
| `weapon_models_ads.md` | Weapon models, viewmodels, sight checks, the Blender generators |
| `perks.md` | Perk data, tiers, the manager, trigger effects, machines |
| `stats_after_action.md` | What is counted today, the after-action report, the scoreboard, playtime |
| `online_friends_supabase.md` | Friends, lobbies, identity, presence and the Supabase side |
| `menus_ui.md` | The front end: menus, controller, announcements, both launchers |
| `vehicles.md` | The jet, the Sherman, the bomber and fighters, tanks, vehicle bots |
| `quests_egg.md` | The first map's main Easter egg, the quest engine, the egg guard, the church bosses |
| `bots.md` | Bot kits, shopping, the egg planner, vehicle bots, the soak harness |
| `tests_tooling_perf.md` | Tests, smokes, the performance budget, the web build, trailers, the wiki |
| `canon_tone.md` | Canon, tone and naming material |
| `u39_playtest_overlap.md` | What UPDATE 39 and the playtest order added, and where UPDATE 40 meets them |

## The polish bar

The owner pasted section 2 of UPDATE 41 during section 0 (T-519). These three notes turn it into checks.

| Note | Area |
|---|---|
| `polish_audio_feedback.md` | Audio mix, voice lines that never overlap, unlock and level-up feedback |
| `polish_models_gallery.md` | Model scale, materials, LODs, clipping and the gallery record |
| `polish_menus_text.md` | Menu layout, wording, empty states, controller navigation, player-visible text |

## Second round, the gaps the critic named

| Note | Question it answers |
|---|---|
| `gap_consumable_runtime.md` | How a consumable and a chosen piece of equipment run inside a match |
| `gap_host_ledger_exit_paths.md` | What the host records for each player, and what is saved on each way out of a match |
| `gap_history_save_volume.md` | How big the match history and the grown profile get, and where the history lives |
| `gap_unlock_attachment_table.md` | Every existing unlock, curve and cap, and every attachment option with its numbers (not written yet when this index was committed) |
| `gap_boss_registry.md` | One list of boss ids, and who a hit and a kill on a boss belong to |
| `gap_web_save_and_budget.md` | The web build's save and download cost, and a frame budget the first map can pass |
| `gap_the_bar_a8_seams.md` | What the scorecard in docs/THE_BAR.md asks of the egg and of new features, the size of Part B, and what the ideas in A8 can stand on |

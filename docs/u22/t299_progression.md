# T-299: UPDATE 22 section 3, the progression path (branch `u22-03-progression`)

The contract is `docs/gravelight/MULTIPLAYER_PROGRESSION.md` (sections 4, 4b, 6 and 7); the decision is
`docs/DECISIONS.md` T-299.

## What shipped

| Item | Where | Data |
|---|---|---|
| Veteran Levels | `ProfileSave._apply_xp` / `split_veteran`, `veteran_level()`, `veteran_progress()`, `veteran_badge()`; `ProgressMath.veteran_*` | `progression.json` `veteran` (xp_per_level 20,000, max 1000, milestone every 25, badges at 1/100/250/500/1000 with `art` for the card renderer); 41 milestone rows in `cosmetics/cards.json` (`card_vet_*`, `emblem_vet_*`, `title_vet_*`, unlock `{veteran: N}`) |
| Requisition Tokens | `do_prestige()` grants `tokens.per_prestige`; `ProfileSave.spend_token(id)`, `tokens_available()`; `Muster.token_unlocked()` inside `pistol_unlocked` / `habit_unlocked`; Loadout "Use Requisition Token" with a Yes / No confirm (`menu_muster.gd`) | `progression.json` `tokens`; Deployment tiers 19 and 40 also pay a token |
| Squad Bonus | `ProgressMath.squad_humans` / `squad_bonus` / `with_bonus`, applied in `finish_match` | `progression.json` `squad_xp` (5% per other human, cap 15%, +10% same squad) |
| Medals | `gravelight/progression/medal_judge.gd` (`MedalJudge`, pure); live wiring in `ProfileSave` (`_u22_*` handlers, host / solo only); `Net.send_medal` + `Net._rpc_medal`; `ProfileSave.medal_awarded(pid, id)` signal; `ProfileSave.receive_medal` / `award_medal`; `NetMatch.coop_revive` notes the bleed-out clock | `data/gravelight/medals.json` (13 medals, 8 rule types) |
| Weapon Levels | `ProfileSave.weapon_xp()`, `weapon_level()`; kills fill `cur_match.weapon_xp`, committed at the end; Stats page shows "Level N" beside each weapon's kills and camo | `progression.json` `weapon_levels` |
| Challenge camos | `weapon_challenges` counters (headshots, crawler kills, upgraded kills, set-piece kills); `camo_unlocked_on(w, id)`, `camos_earned(w)`; Zombie sets `ProfileSave.last_kill_crawler` before announcing a kill | `cosmetics/camos.json` kind `challenge` (Range Card, Low Crawl, Forge Scale, Blackout) |
| Mastery chain | `camo_for()`: Nachtglas > class mastery camo > kill tier; `class_mastered(cls)`; `ProgressMath.chain_camo` | `cosmetics/camos.json` kind `class_mastery`, one per weapons.json class (11) |
| Camo looks | `WeaponModels.camo_look(id)` used by the greybox material and `WeaponShader` (no model changes) | the rows' `look` {tint, metal} |
| Survivor mastery | rule `{mastery: <survivor>}`; `ProfileSave.outfit_unlocked(id)` over the same evaluator (rule `dossier` reads the row's survivor) | `title_mastery_*`, `card_mastery_*` in `cards.json` |
| Map mastery | `note_map_exfil` (ExfilPoint, every peer), `note_set_piece` (GameState flags, special rounds), `note_main_egg` (quest completed), best round; `map_medal_earned(id)` | `progression.json` `map_mastery`; showcase rows `mapmedal_<map>_<round/exfil/egg/setpieces>` and `card_map_<map>` in `cards.json` |
| Deployment | `gravelight/progression/deployment.gd` (`Deployment`, pure on a date); `ProfileSave.deployment_row/tier/claim/claim_all`; Stats page "Claim N rewards" | `data/gravelight/deployments.json`: Deployment 1 "The Road North", 2026-11-01..2027-02-28, 50 tiers in seven legs (Crossroads to Mondlicht), 6,000 XP a tier |
| Rank-up moment | `ProfileSave._check_live_rank` -> `rank_up_live(level, veteran)` signal + `RankUpBanner` (non-modal CanvasLayer, `ui_rank_up` sound) | |
| Unlock evaluator | `ProfileSave.cosmetic_unlocked(kind, id)` over `CosmeticUnlocks` (pure) | every cosmetic row's `unlock` dict |
| After-Action list | `last_summary` gains base_xp, squad_bonus_pct, squad_bonus_xp, same_squad, squad_others, veteran_before/after, medals, weapon_levels, camos, map_medals, cosmetics, tokens, deployment; `unlocks` lists them in words (diff of `cosmetic_snapshot()` from the match start) | |

Set-piece flags raised only for map mastery (no gameplay reads them): `seen_sherman` (ShermanEvent.begin_arrival),
`seen_air_raid` (ShermanEvent.begin_stuka), `seen_decompression` (Decompression.start).

## Stubbed / limits

- Crawler kills count where the zombie dies locally (the host, solo); a co-op client's relayed kill carries no
  crawler flag, so a client's Low Crawl counter only moves for kills it is credited on the host's side. Logged.
- Door Crew goes to the buyer (the door is one person's purchase), not the whole squad.
- No Deployment screen of its own: the Stats page shows the track and claims; section 4's Challenges screen or
  section 8's After-Action Report can show more (the API is `ProfileSave.deployment_*`, `Deployment.*`).
- The medals feed (section 7) and the After-Action Report (section 8) only need to listen to
  `ProfileSave.medal_awarded` and read `last_summary`; nothing here draws a medal on the HUD.
- Card art for the new rows (`art` keys) is for the section 2 renderer.

## How to test

- Unit: `-gselect=test_medal_judge` (11), `-gselect=test_deployment` (5), `-gselect=test_progression_u22` (27);
  the old ones still pass: test_progression, test_muster, test_player_identity, test_profile_v4, test_menu_rework.
- Smoke: `tools/run_smokes.sh .smoke_logs/x smoke_webrtc` (the host's medal reaches the client and is credited there).
- By hand: Stats page (Veteran, tokens, Deployment claim, medals, map mastery, weapon levels); Loadout with a token
  (`ProfileSave.profile.tokens.available = 1` from the dev console) shows "Use Requisition Token" on a locked row.

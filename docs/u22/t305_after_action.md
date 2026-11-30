# T-305: the After-Action Report (UPDATE 22 section 8)

Branch `u22-08-after-action`. Class `AfterAction` (`gravelight/ui/after_action.gd`), data `data/gravelight/after_action.json`.

## What shipped
- `MapRoot.show_game_over` now builds an `AfterAction` instead of a `GameOverScreen` (same `show_stats(stats, map_name, seconds)`
  and the same `restart_requested` / `menu_requested` signals, plus `leave_requested` for section 6). Solo gets one column.
  `GameOverScreen` stays in the tree, unused.
- One column per human: Player Card (`PlayerCard.for_pid`, large for 1-2 players, medium for 3+), survivor, kills / headshots /
  downs / revives / Scrip, medals earned, XP bar. Every bar reads the same fill time `t` (`AfterAction.fill_at`), so they fill
  together, and rank-ups wrap the bar. Bots have no column; one line sums their kills and revives.
- Summaries: `Net.send_summary(ProfileSave.last_summary)` (trimmed with `AfterAction.trim_summary`) -> `_rpc_summary` (client to
  host: only humans of the roster, in a match, size cap `summary_max_bytes`) -> host stores in `Net.summaries[pid]`, emits
  `Net.summaries_changed` and shares the set with `_rpc_summaries` (clients trim it again with `trim_set`). Cleared at every
  match start and on the way to the lobby. A column with no summary says "waiting..." for `wait_s` (6 s), then "(no XP report
  from this player)" and shows its stats alone. The local column always reads the local profile.
- Trimming: numbers clamped, lists capped, strings cleaned and cut; medals and Squad Orders are kept by id only and their names
  come from our own data (a Sealed Order never leaks, an unknown id is dropped).
- Awards (`after_action.json`): MVP (weighted score), Medic, Sharpshooter, Quartermaster (doors + boards), Survivor (fewest
  downs). Ties are shared, humans only, none for a solo run (`awards_min_players`).
- Squad Order progress and the Deployment tier line come from the local summary.
- Hook in `GameState`: per-player `doors` and `boards` counts joined `PLAYER_STAT_KEYS` (the ledger columns are unchanged).
- Play Again: online, if `play_again_panel.gd` (section 6, T-303) exists the screen adds that `PlayAgainPanel` (duck-typed:
  signal `chose`, `first_button()`); before it lands the old buttons show. Section 6's `MapRoot` lines
  (`go.leave_requested.connect(...)`, `Net.play_again_open()`) work unchanged against `AfterAction`.

## Merge note for section 6
`map_root.gd`: take both: my `AfterAction.new()` line plus section 6's `leave_requested` connect and `play_again_open`.
`game_over.gd` edits from section 6 are then dead code for the online path (kept, harmless).

## How to test
`-gselect=test_after_action` (11 tests); `tools/run_smokes.sh .smoke_logs/x smoke_webrtc` (CHECK lines
`after_action_report_host_both_summaries` and `after_action_report_client_both_summaries`).

## Not done
No rendered capture of the screen (headless only). The report does not show the Requisition Token count.

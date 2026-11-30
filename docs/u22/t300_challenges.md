# T-300: challenges rebuilt for squads (UPDATE 22 section 4)

Branch `u22-04-challenges`. Design: `docs/gravelight/MULTIPLAYER_PROGRESSION.md` sections 4 and 6.

## What shipped

- **`data/gravelight/challenges.json`**: `daily` (20 rows, 3 a day), `weekly` (18 rows, 5 a week), `squad` (13 Squad Orders),
  `career` (27: per survivor x4 kills + rounds, per map x7, per wonder weapon x5, 7 lifetime), `sealed` (26 Sealed Orders).
  `rotation` holds the counts and the all-done bonuses (daily +800 XP; weekly +3000 XP and the card "Standing Orders").
  A row: `id, name, desc, event, target, scope (total | match), xp, filter?, maps?, reward?{kind,id,name}, hint?, group?`.
- **`ChallengeBoard`** (`gravelight/progression/challenge_board.gd`): pure and static. `daily_ids(YYYY-MM-DD)`,
  `weekly_ids(ISO year-week)`: the pool sorted by a platform-independent 32-bit hash of `salt|key|id`, at most one row per
  `group` (so a day is never three kill counters). Dates are our own math (`days_from_civil`, `iso_week`): weeks run
  Monday to Sunday, week 1 holds the first Thursday. `matches()` (the one filter set, also used by the old
  `ProfileSave.challenge_matches`), `advance()`, `credit_squad()`, `public_view()`.
- **Progress** (`ProfileSave`): `_challenge_event` still drives the 14 older per-map challenges (untouched, ids still in
  `challenges_done`) and now also `_board_event` for daily / weekly / career / sealed. New events: `round_survived`,
  `revive`, `revived`, `egg_step`, `egg_done`, `intel`, `perk` (with the tonic count), `build`, `great_toll`, `exfil`.
  New match flags for filters: `downed`, `purchased`, `jumped`. Rewards: XP into the match, the cosmetic id into
  `profile.unlocked`, a "challenge complete" line (a Sealed Order reads "Sealed Order opened: <name>").
  `ProfileSave.clock_override` pins "today" for tests.
- **Cosmetics**: every reward has a row in `data/gravelight/cosmetics/challenge_rewards.json` (a new file so the §2 and §5
  branches don't collide; `Cosmetics.FILES` lists it) with `unlock: {challenge|sealed: id}`. Sealed rewards carry
  `sealed: true`: **any list that shows locked cosmetics must show "???" for those until they are unlocked.**
- **Squad Orders**: the authority (host, or a solo player) counts every human's events (`_squad_event`; bots excluded
  by `squad_rules.count_bots`); the totals ride the host's state broadcast (`"sq"` in `NetMatch._send_state`, ids and
  numbers only) and the final totals ride `_rpc_game_over` (`stats["squad_orders"]`). At the match end every peer
  credits them to its own `challenge_board.squad` (`_credit_squad_orders`, from `finish_match`): scope `match` keeps the
  best single match, `total` adds up. `ExfilPoint._depart` calls `ProfileSave.note_exfil(all_alive)`.
- **Sealed Orders**: `ChallengeBoard.public_view()` is the only path to a screen: an unopened order is "Sealed Order" plus
  its `hint` and the reward's kind ("Pays a title"). Their progress is local only, never on the network. The match summary
  lists a sealed row only once it is opened.
- **Challenges screen** (`menu_challenges.gd`): tabs Daily / Weekly / Squad / Career / Sealed / Rewards (Q / E, LB / RB),
  progress bars, "Pays: N XP, Title: X", time left to the rotation. The three-a-map older list is in the Career tab. The
  equip-cosmetics list is the Rewards tab (titles equip into `profile.card.title`). Text-only reward preview: `PlayerCard`
  is not on master yet.
- **After-Action data** (`ProfileSave.last_summary`): `challenge_progress: [{id, name, before, after, target, done, tab}]` and
  `squad_orders: [{id, name, before, after, target, done, total}]`.

## Stubbed / limits

- Reward previews are text (the card art waits for §2's `PlayerCard`).
- No live "squad order complete" toast during a match: totals are shared (`ProfileSave.squad_rows_now()` returns them for
  the §7 HUD), completion is credited at the match end.
- Sealed `s_toll` (great toll) and the other per-player events that the host does not relay count only on the peer that
  fires them.

## How to test

`-gselect=test_challenge_board` (26: rotation determinism, Monday rollover, data integrity, progress, Squad Orders on host
and client, Sealed leak test over every tab and the summary and the network text); old tests `test_progression`,
`test_menu_rework`. Smoke: `tools/run_smokes.sh .smoke_logs/u22-04 smoke_webrtc` (the host emits a board repair for each human;
the client must see the host's squad total and credit it to its own profile).

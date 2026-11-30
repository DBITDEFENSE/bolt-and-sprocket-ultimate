# T-303: the lobby, overhauled (UPDATE 22 §6)

Branch `u22-06-lobby`. Contract: `docs/gravelight/MULTIPLAYER_PROGRESSION.md` §6b. Data: `data/gravelight/lobby.json`.

## What shipped
1. **3D squad lineup** (`gravelight/ui/squad_lineup.gd`, `SquadLineup`): the Co-op room page's side panel. Each
   player's survivor (PersonRig) stands in a fixed place by player number, holding their Loadout pistol
   (`WeaponModels.build` with the camo from `Net.identity(pid).weapons`), their card floating above (a 2D overlay
   projected from the head's 3D position). Join = step up (scale + rise), leave = step down, Ready = the pistol comes
   up to a two-handed carry and a drawn tick pops onto the card (cheap tweens, instant with Reduce motion). The stage
   is its own World3D like `MenuModelView` (three lights, no shadows), drawn only while the page shows it. The card is
   `PlayerCard`'s small card (§2, `SquadLineup.card_texture()`; a plain name / rank / tag card only if no texture
   could be made). Outfits: `outfit_of()` reads the identity's outfit; §5 sets
   `SquadLineup.dresser` to dress the rig (until then everyone wears their default kit).
2. **Host settings panel** (room page, host, online): map, bots fill slots, public/private, **Classic Rules** and
   **Easter Egg Mode** for everyone in the match (`Net.apply_lobby_rules()` at the match start, each player's own
   settings back in the lobby), a **starting round** row that shows only for maps listed in `lobby.json`
   `start_rounds` (none is: hidden), the **map vote**, the **lobby tags** (Casual / High Round / Egg Hunt / Campaign
   Run). Clients see a one-line summary. Tags show in Find a Game; Co-op home has **Quick Match looks for** (any or
   one tag); a Quick Match that finds none makes a public lobby with that tag. Create Lobby has the tag checks too.
   - Lobby row: the tags go in the host's `players` entry always (every table version stores it as sent) and in the
     new `tags` column only when the backend reports it. `SupabaseLobbyBackend.probe_tags()` asks once (a one-row
     `select=tags`; a 4xx = no column, a network error = ask again with the next Browse refresh); until then creates
     and the Browse select leave `tags` out, so the live 0001 table keeps working. `supabase/migrations/0003_lobby_tags.sql`
     adds the column (jsonb, check constraint: array, <= 4, known ids), grants, `lobby_public_json` and
     `lobby_update` with `tags`; idempotent. **Not applied** (NEEDS_DEVIN). The mock table supports the column fully
     (`tags_column = false` makes it act like the 0001 table for tests).
3. **Map vote**: host toggle; three maps (the host's pick first, then unlocked maps drawn per lobby code); every human
   taps one (`Net.map_vote`); the leading map shows; Start plays `Net.vote_result()`; ties go to the host's pick.
4. **Kick**: host-only, lobby-only, never the host or a bot (`Net.kick` / `Lobbies.kick`, a Kick button on each
   human's row). The kicked client is told (`_rpc_kicked`, "The host removed you from the lobby."), then its
   connection closes; its session token is refused for 30 s (`kick_block_s`) by `_rpc_hello`; the client also
   remembers the code and refuses a join by code itself. The session token is now one per process
   (`Lobbies.client_token()`), so joining again at once can't dodge the block.
5. **Play Again**: online, the game-over screen shows `PlayAgainPanel` (Play again / Back to lobby / Leave, the
   tally, the seconds left on the host). The host opens the vote at game over (`Net.play_again_open`), counts it
   (`LobbyRules.play_again_result`: a strict majority of the humans who stay; all voted without one: the host's vote;
   45 s without one: Back to lobby), and restarts the last setup (`Net.play_again_restart`: same map or campaign,
   same roster and bots, same `Net.lobby`, same code) or calls `return_to_lobby`. API for §8:
   `Net.play_again_vote(choice)`, `Net.play_again_changed(tally)`, `Net.play_again_tally()`; `Lobbies.play_again_vote`
   also leaves on "leave".
6. **Recent squadmates**: `Lobbies.record_recent_squad()` at every online game over (and when leaving mid-match):
   the other humans into `profile.recent_squad` (name, tag, card {bg, emblem, title}, survivor, map, date), newest
   first, one per name + tag, 20 max. Find a Game puts "Played with you before" on a public lobby whose host name
   matches, with the tooltip "Names aren't accounts: it may be someone else."
7. **Share code**: "Copy invite" in the room copies "Join my squad in GRAVELIGHT: open Co-op > Join with a Code and
   type KXMRTA" (`DisplayServer.clipboard_set` where the platform has a clipboard; `Lobbies.last_invite`).
8. **Live rows**: the room page and the lineup rebuild on every `roster_changed` (kits and identity changes included);
   the lineup diffs: only a changed survivor / outfit / pistol / camo rebuilds a model, a changed card redraws.

## Play Again API (for §8, the After-Action Report)
The whole surface §8 needs; the host side runs itself.
- `Net.play_again_vote(choice: String)`: this player's ballot, `"again"` / `"lobby"` / `"leave"` (`LobbyRules.CHOICES`;
  labels in `LobbyRules.CHOICE_LABELS`). Ignored when no vote is open. Use `Lobbies.play_again_vote(choice)` from UI:
  the same, and on `"leave"` it also takes this player out (`Lobbies.leave()` 0.3 s later, after the ballot went out);
  the screen then goes to the main menu itself (see `MapRoot._leave_after_vote`).
- `signal Net.play_again_changed(tally: Dictionary)`: every peer, whenever the vote opens, a ballot arrives or it
  closes. `tally` = `{open: bool, again: int, lobby: int, leave: int, voted: int, humans: int, result: "" | "again" |
  "lobby", votes: {pid: choice}, mine: String, seconds_left: float (host; -1 on clients)}`.
  `Net.play_again_tally()` returns the same at any time (read it once when the screen opens).
- Host only, already wired: `MapRoot.show_game_over` calls `Net.play_again_open()` online; the host's Net counts
  (`LobbyRules.play_again_result`) and on a result calls `Net.play_again_restart()` (same setup, squad, lobby code)
  or `Net.return_to_lobby()`. §8 doesn't call these; if the report replaces the game-over screen, keep calling
  `Net.play_again_open()` on the host when the match ends.
- `PlayAgainPanel` (`gravelight/ui/play_again_panel.gd`): the ready-made VBox (3 buttons + tally line, signal
  `chose(choice)`); `GameOverScreen` adds it online. §8 can add the same node to its screen and drop the game-over one.

## Stubbed / limits
- The starting round: the setting, its data key and its hiding work, but no map lists starting rounds, and nothing
  applies one to `RoundManager` yet (that would change round timings; out of scope for an art/lobby section).
- Outfits on the lineup wait for §5's `SquadLineup.dresser`.
- The recent-squad record misses a match that ends by the host leaving or the connection dying (Net has cleared the
  roster by then); game over and leaving yourself are covered.
- Kick blocks the token, not the person: restarting the game makes a new token (fine among friends).
- No rendered capture of the lineup was taken (headless only; the poses and the pistol's angle are unseen).

## How to test
- `-gselect=test_lobby_t303` (24 tests: tags data vs SQL, clean / row tags, the mock column and its fallback, the
  Supabase backend before and after 0003, Quick Match's tag filter, settings cleaning, vote choices and winner, the
  Play Again rule, panel text, kick block and clock, client kick memory and token, recent squad, invite line, the
  lineup's slots / ready ticks / rebuilds / cards).
- `tools/run_smokes.sh .smoke_logs/<dir> smoke_lobby`: 14 T-303 CHECK lines (tags on create, tags update reaches the
  row, settings apply and restore, 3-map vote, majority, tie to host, kick + rejoin block, vote result before start,
  Start plays the vote's map, the vote opens at game over, again restarts with the same code, back to lobby with the
  same code and the row open, the lineup shows the squad, Quick Match tag filter).
- `tools/run_smokes.sh .smoke_logs/<dir> smoke_webrtc`: a kick over the wire in the lobby (kick, refused token,
  welcome after the block) and a full Play Again cycle after the rejoin (both peers vote, same code, same squad,
  recent squad on both), CHECK lines in its log.
- By hand: Co-op > Host a Game (tick a tag) > in the room: the squad stands on the right; Copy invite; host settings;
  a second instance joins (it steps in), Ready (pistol up, tick); Kick; finish a match: the vote.

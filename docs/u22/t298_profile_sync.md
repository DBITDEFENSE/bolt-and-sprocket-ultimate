# T-298: profile backups, export / import, identity sync and trust (UPDATE 22 §9)

Branch `u22-09-sync`, built on the T-297 core (profile v4, `PlayerIdentity`, the `Net` identity path).

## What shipped
- **Rolling backups** (`ProfileSave.save_profile` / `load_profile`): every save copies the current main file to
  `gravelight_profile.json.bak1` (`.bak1` -> `.bak2` -> `.bak3`, the oldest goes), but only when the main file parses,
  so a damaged file never pushes a good backup out. A main file that exists but doesn't parse is kept as `.corrupt` and
  the newest backup that parses loads; `ProfileSave.load_note` holds the sentence Settings > Profile shows, and a
  `push_warning` logs it. A *missing* main file is still a fresh profile (deleting it resets, as before).
- **Export / Import** (Settings > a new **Profile** tab, plain names): *Export profile* writes
  `user://exports/gravelight_profile_<date>_<time>.json` (`{"gravelight_profile_export": 1, "exported": ..., "profile":
  {...}}`) and shows the full path. *Import*: a path field plus *Use the newest export* (one click), *Check this file*
  validates (`ProfileSave.read_import`: under 2 MB, a JSON object, an export or a plain profile file, a whole version
  number <= `CURRENT_VERSION`, looks like a profile, every known key of the right JSON type), migrates and shows a
  summary (rank, prestige, matches, kills, export date) with *Replace my profile with this one* / *Cancel* (an in-game
  confirm; the focus starts on Cancel). Confirming saves the current profile, keeps it as
  `gravelight_profile.json.pre_import` (and it is `.bak1` afterwards), then writes the imported one. Import works only
  from the main menu (a running match would lose what it earned). Online in a lobby the new identity is sent at once.
- **Identity sync, end to end** (`smoke_webrtc`): both peers set a distinct identity before connecting (squad tag,
  calling card, title, the last outfit that exists for their survivor, a camo on the M1911; the client also an untidy
  tag, an unknown outfit for Peg and an unknown weapon). Checked, each as a `CHECK <name>: PASS` line:
  host: `identity_client_sanitized_on_host`, `identity_send_update_reached_host`, `identity_host_send_updates_own_row`,
  `identity_kept_while_away`, `identity_kept_after_rejoin`, `identity_rejoin_reads_through_net`,
  `identity_rejoin_name_clean`; client: `identity_client_sees_host`, `identity_client_echo_sanitized`,
  `identity_client_echo_sanitized_ids`, `identity_host_update_reached_client`, `identity_client_after_rejoin_own`,
  `identity_client_after_rejoin_host`.
- **Hardening**: `_rejoin_peer` runs the name through `PlayerIdentity.clean_name` itself; `Net.identity()` caches every
  identity it has to build (bot cards, the default; the local one offline already was) and clears the cache on
  `roster_changed`, every profile save and `send_identity()` (a bot's card used to re-read two JSON files and
  re-sanitize on every call); when a dropped player's grace runs out and a bot keeps the slot, the slot shows a bot
  card; the host runs `PlayerIdentity.sanitize_peer()` on peers' blobs (a human can't set the `bot` flag); a non-string
  tag is no tag (it used to read `NULL` for null).
- **Browser build**: confirmed, no code change needed. `host_online` / `join_online` (desktop WebRTC and the web export)
  hand Net a `WebRTCMultiplayerPeer`; `multiplayer.connected_to_server` fires `_on_connected`, which sends the hello,
  the kits and the identity exactly as over ENet.
- **Trust model**: `docs/ONLINE.md` "What your squad sees, and what's trusted".

## Stubbed / limits
- `outfits.json` has no rows yet (§5 adds them), so the smoke's "outfit that exists" is each survivor's last outfit
  in `Cosmetics.outfits_for()`, which today is `"default"`; it picks up a real outfit automatically once §5 lands. The
  smoke still proves an unknown outfit is cleaned to the default.
- Tests that point `ProfileSave.path` at a temp file and delete it afterwards now leave its `.bak1..3` next to it in
  `user://` (a few small files per run; harmless).

## How to test
- `-gselect=test_profile_backup` (18: rotation, corrupt main -> bak1, corrupt bak1 -> bak2 -> bak3, all corrupt, a
  corrupt main never rotates in, export -> import round trip, .pre_import, v3 import migrates, bad files refused,
  newest export, the Settings > Profile confirm flow, refused mid-match, load note, export path, `Net.identity()` cache).
- `-gselect=test_player_identity` (15, 5 new: bad tag text, unknown keys / wrong shapes, oversize text, idempotent,
  no bot flag from a human); `-gselect=test_profile_v4` (migration, unchanged).
- `tools/run_smokes.sh .smoke_logs/<dir> smoke_webrtc` (the CHECK lines are in its log).

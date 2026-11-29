# T-297: UPDATE 22 core (lead)

What shipped on `u22-01-design` before any worker started (the contract they build against):
- `docs/gravelight/MULTIPLAYER_PROGRESSION.md`: the design (names, profile v4, identity payload, event rules, progression map).
- `docs/work_orders/UPDATE_22.md`: the work order.
- Profile v4: `ProfileSave.v4_defaults()`, `_migrate_to_4`, fixture `gravelight/tests/fixtures/profile_v3.json`.
- `Cosmetics` (`gravelight/progression/cosmetics.gd`) over `data/gravelight/cosmetics/*.json` (cards, camos, outfits, charms, stamps, chalk, gestures, quick_chat, bot_cards, name_filter).
- `PlayerIdentity` (`gravelight/net/player_identity.gd`): build_local, default_identity, bot_identity, sanitize, clean_tag, clean_name.
- `Net`: `_rpc_identity`, `send_identity()`, `identity(pid)`, `invalidate_identity()`; host and bot identities in the roster.
- Also T-297: `Net.label_name(pid)` (usernames on the HUD) and the companion-name fix.

How to test: `-gselect=test_profile_v4`, `-gselect=test_player_identity`, `-gselect=test_squad_panel`; smokes `smoke_webrtc`, `smoke_lobby`.

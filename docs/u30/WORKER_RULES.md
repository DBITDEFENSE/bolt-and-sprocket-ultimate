# UPDATE 30: rules for every worker

The order is `docs/work_orders/UPDATE_30.md` on branch `u30-lead` (short: read it). **Everything in
`docs/u29/WORKER_RULES.md` applies (and the three files it names); read it first.** Where it says `u29-lead` read
`u30-lead`; notes go in `docs/u30/t39N_<slug>.md`; tests are `test_u30_<topic>.gd`; captures go to the main checkout's
`morning/screenshots/u30/<section>/`. The owner is not answering questions: make every call yourself, write it in your
note with its reason, keep going.

## Added for this update
- **Three sections build on the same menus.** T-397 owns the look and the existing screens; T-398 and T-399 each add
  a page and a service. To keep the merges clean:
  - T-398 and T-399 **do not edit** `gravelight/ui/main_menu.gd`, `menu_lobby.gd`, `menu_kit.gd`, `menu_screen.gd`,
    `menu_motion.gd`, `menu_dread.gd`, `gravelight_theme.tres`, `ui/main_menu.gd`, `ui/ui_kit.gd`. They build their
    page as a `MenuScreen` (read `menu_screen.gd` and one existing page, e.g. `menu_stats.gd`) from `MenuKit`'s
    existing pieces, plus any small self-contained `Control` the lead can drop into another screen (friends: a strip
    for the lobby room and the main menu; store: the wallet's balance). **The lead wires the links** at merge. Each of
    them opens its own page directly in its smoke and its shots tool.
  - T-397 **does not rename or remove** a `MenuKit` / `MenuScreen` function or change its arguments (two other
    workers are calling them); it may add, and may change what they draw.
- **The profile** (`gravelight/autoload/profile_save.gd`, `CURRENT_VERSION` 4): T-398 takes version **5**
  (`_migrate_to_5`), T-399 takes version **6** (`_migrate_to_6`); each migration only adds its own keys with defaults
  and must be correct whether or not the other has run. The lead joins the two at merge (friends first). Probes and
  tests never touch the owner's real save (ProfileSave keeps headless runs off it since T-389; a windowed or WSL run
  needs a `_qa_` profile: read `docs/u28` on that).
- **The identity** (`gravelight/net/player_identity.gd`): only T-398 adds a field; it goes through `sanitize` with a
  clamp like every other.
- **The lobby service (Supabase).** Only the public anon key is in the repo. Never put a service-role key or a
  database password anywhere. **No worker changes the live project**: write the migration file, test against the
  mock backend. No worker calls the live service in a test either (the existing tests use the mocks).
- **Text a player reads**: plain words first (T-267), no real-world brand names, no real currency signs or prices.
- **Renders**: menus are judged from frames. WSL + Xvfb only, one render at a time under the lock
  `.smoke_logs/wsl_render.lock` in the main checkout, `wsl free -m` first. Software rendering is darker and has no
  volumetric fog: say what a frame cannot show. `gravelight/tools_src/shots_menus.gd` and `tools/wsl_capture.sh` are
  the starting point.
- **Stopped and frozen work** as in UPDATE 29's rules (the jet's start files, flight school, the long landing,
  UPDATE 23 section 8). UPDATE 29's own branches (`u29-*`) are still being merged: do not touch them.

## Who owns what
| Section | Owns | Must not edit |
|---|---|---|
| T-397 menus | `gravelight/ui/main_menu.gd`, `menu_lobby.gd`, `menu_kit.gd`, `menu_screen.gd`, `menu_motion.gd`, `menu_dread.gd`, `menu_scene.gd`, `squad_lineup.gd`, the theme, `ui/main_menu.gd`, `ui/ui_kit.gd`, `shots_menus.gd`; other existing `menu_*.gd` pages only for the look | `gravelight/net/`, `profile_save.gd`, `player_identity.gd`, `supabase/`, the data of cosmetics and progression |
| T-398 friends | new `gravelight/net/friends_*.gd` and its mock, `supabase/migrations/0004_friends.sql`, `data/gravelight/friends.json`, new `gravelight/ui/menu_friends.gd` and its widgets, profile v5, one identity field, small additive hooks in `net.gd` / `lobby_service.gd` (named in the hand-back), `docs/ONLINE.md` | the files T-397 owns; the store's files |
| T-399 store | new `data/gravelight/store.json`, `gravelight/progression/store_*.gd`, new `gravelight/ui/menu_store.gd` and its widgets, profile v6, the unlock evaluator's new rule, new entries in `data/gravelight/cosmetics/*.json` (additive), `docs/STORE.md` | the files T-397 owns; `gravelight/net/`; weapon stats |

# T-398: friends (worktree `.wt/fps-shadows`, branch `u30-2-friends`)

The owner: **"create a social aspect with friends online etc"**. Read `docs/u30/WORKER_RULES.md`, then
`docs/ONLINE.md` (all of it: what the lobby service does, the security model, what is trusted),
`docs/gravelight/MULTIPLAYER_PROGRESSION.md` sections 4 to 6b, `supabase/README.md`, `supabase/migrations/*.sql`,
`gravelight/net/lobby_service.gd` and its mocks, `gravelight/net/player_identity.gd`, `data/gravelight/lobby.json`
(`recent_squad`).

## What a player gets
- **A friend code** of their own (short, readable aloud, no look-alike letters), shown with a Copy button.
- **Add a friend** by typing a code, or with one press from **Recent Squadmates** (today that list holds a name and a
  card, not a way to reach the player: the identity gains the friend code so it can).
- **Requests need a yes.** Incoming and outgoing requests listed; accept, decline, cancel. Remove a friend. **Block**
  a player (no more requests or invites from them; they are not told).
- **Who is online and what they are doing**: offline / in the menus / in a lobby (map, 2 of 4, joinable or not) / in
  a match (map, round). Online first, then by name. Each row is the friend's Player Card (the small size of
  `PlayerCard`), from what the service last heard.
- **Join** a friend who is in a joinable lobby (one press: it uses the lobby's code through the existing join path)
  and **Invite** a friend to the lobby you are in; an invite shows as a toast in the friend's menus with Join /
  Dismiss and lapses with the lobby. Nothing pops up over a match in play: it waits in the list.
- **Appear offline** and **Friends can join me without asking** (default on for a private lobby's friends) in
  Settings or on the page itself; **online features off** means no call is made at all.
- The page works when the service cannot be reached: the list as last known, a plain line saying why, a retry.

## Decisions already made (the lead's; change one only with a reason in your note)
- **No accounts, no email, no password.** A profile gets a **player id + secret** on its first online use, as a lobby's
  host gets a host token: the secret stays in the profile (never in an export, never in the identity, never in a log),
  the service stores only its hash, and every write is a function that checks it. A player who loses the profile
  loses the friends list: say so on the page ("your friends are tied to this profile; export it to move PCs" — and
  make export / import carry what is needed to keep them, deciding and documenting how the secret travels safely).
- **No typed text anywhere new.** The only free text others see stays the display name and the squad tag, already
  filtered; run the name filter **on display** for every name that arrives from the service.
- **Friendship is stored on the service and needs both sides**, so knowing a code does not show you someone's
  presence. Presence, requests and invites come back from one heartbeat call (interval in data: about 20 s in the
  menus and lobby, slower in a match; none while the game is paused in the background longer than a minute). No
  Realtime channel is needed for this; do not add one.
- **Abuse limits in the database**, as the lobbies have: requests per player per minute and per day, a cap on friends
  (100), on pending requests, on invites per minute; rows of players not heard from for 90 days are swept. Row Level
  Security on, no direct table access with the anon key: functions only. Think like an attacker with the public key
  and the repo (it is public): what can they read, write, enumerate, flood? Codes must not be guessable in bulk
  (length and rate limit against enumeration). Write the answer in `docs/ONLINE.md`.
- **Free tier**: the service is a free project that pauses when unused (`.github/workflows/supabase-keepalive.yml`).
  Count the calls a busy evening makes (say 50 players) and keep them small; say the number in your note.

## What to build
- `supabase/migrations/0004_friends.sql` (safe to run twice; the README gains its section and **the SQL that removes
  it again**). Do not apply it: the lead does.
- `gravelight/net/friends_service.gd` (the client; same shape and error handling as `LobbyService`) and a mock backend
  beside the existing mocks that implements the same rules (limits, consent, block, expiry) so tests mean something.
- A small autoload or a part of `Net` that owns the heartbeat and the signals (`friends_changed`, `invite_received`,
  ...), with the hooks into lobby create / join / leave / match start / round change to set "what I am doing".
  Keep edits to `net.gd` and `lobby_service.gd` small and additive, and list them.
- Profile v5: the id, the secret, the settings, a cache of the friends list for offline display. Identity: the friend
  code only (clamped to its alphabet and length in `sanitize`).
- `data/gravelight/friends.json`: every number above, with a `_doc`.
- `gravelight/ui/menu_friends.gd`: the Friends page (a `MenuScreen`): Friends / Requests / Recent / Add, your code,
  the settings. Plus two self-contained controls for the lead to place: `FriendsStrip` (a compact "3 friends online"
  with the first few cards; pressing it opens the page) and `InviteToast`. Built from `MenuKit`'s existing pieces;
  T-397 is restyling those at the same time, so do not copy their styling into your files.
- In the lobby room an **Invite friends** list is needed; you may not edit `menu_lobby.gd`: build it as a control with
  one entry point and tell the lead the one line that places it.

## Tests and proof
`test_u30_friends.gd` (codes: alphabet, length, no collisions in 100,000; the full request / accept / decline / block
/ remove flow between two and three mock players; presence follows lobby and match state; an invite lapses with its
lobby; limits refuse and say why; the secret never appears in the identity, the export or a log line; appear offline;
online off makes no call; the sanitizer; profile 4 to 5 and back-compat). A smoke `smoke_friends` that runs two game
instances' worth of clients against the mock through the real page: add, accept, see online, invite, join.
The page and the two controls rendered under WSL at 1920x1080 and 1280x720 with 0, 3 and 40 friends (lock; frames to
`morning/screenshots/u30/friends/`). The SQL itself cannot run here: read it twice as the attacker, and list for the
lead the checks to run after applying (each function called with a wrong secret, a direct table read with the anon
key, the limits).

## Hand back
Note `docs/u30/t398_friends.md` (DECISIONS paragraph first; the attacker's table; the call count; the lines for the
lead to wire; the checks after applying; not done). `docs/ONLINE.md` gains "Friends" and what others can see about
you. Hand back short.

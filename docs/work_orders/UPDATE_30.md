# UPDATE 30: THE FRONT DOOR (menus, friends, the store's groundwork)

The owner, 2026-12-09, while UPDATE 29 was still finishing: **"resume everything, also make the multiplayer menus and
main menus look better, i feel like they can use some work, create a social aspect with friends online etc, lay
ground work for a store where players can buy skins new weapons"**.

"Resume everything" is UPDATE 29 (its two follow-ups were cut off with the session and are running again; it merges to
master on its own as planned). The rest is this update. All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md
and Updates 02..29 apply. Written by the lead from the owner's sentence; every reading of it is a decision and is in
`docs/DECISIONS.md` T-396.

## How the sentence was read
1. **"make the multiplayer menus and main menus look better"** (T-397). The two main menus are the Terms & Conditions
   hub (`ui/main_menu.gd`) and the CLAUDE ZOMBIES menu (`gravelight/ui/main_menu.gd`); the multiplayer menus are the
   Co-op screens and the lobby room (`gravelight/ui/menu_lobby.gd`, the squad lineup). A looking pass: render every
   screen first, judge, fix worst first, render again. The menu's dread (T-243) and its plain words (T-267) stay.
2. **"create a social aspect with friends online etc"** (T-398). A friends list that works across sessions: your
   friend code, add by code or from your recent squadmates, requests that need a yes, who is online and what they are
   doing, join a friend's lobby, invite a friend to yours. The game has no accounts and keeps none: a profile gets a
   code and a secret, as a lobby's host gets a host token. **No typed chat** (nothing to moderate; quick chat stays
   preset lines). It needs new tables on the lobby service (Supabase): the migration is written and tested against the
   mock; applying it to the live project is the lead's step at the end.
3. **"lay ground work for a store where players can buy skins new weapons"** (T-399). Groundwork, not a shop that
   takes money: a catalogue in data, a wallet, what a player owns in the profile, the Store screen, the buy flow with
   a currency **earned by playing**, and one interface where a real-money backend would plug in. **No real money in
   this update and no price in a real currency anywhere**: the game has no accounts and believes the local profile, so
   a paid purchase could be neither proven nor protected; what real money needs (accounts, a server that owns the
   entitlements, a payment provider or a platform's store, refunds, tax, age ratings) goes in `docs/STORE.md` and
   `morning/NEEDS_DEVIN.md` for the owner. Nothing a player has already earned moves behind the store. **Weapons:** a
   bought weapon must not make its buyer stronger than the squad: the pipe is an entitlement that puts a weapon into
   the match's pool for everyone when the host owns it.

## Sections (T-numbers are provisional until merge)
| T | Section | Branch | Worktree |
|---|---|---|---|
| T-396 | lead: order, briefs, wiring the three together, review, merge | `u30-lead` | `.wt/u23` (after UPDATE 29 is merged) |
| T-397 | the menus' looking pass | `u30-1-menus` | `.wt/parkour` |
| T-398 | friends | `u30-2-friends` | `.wt/fps-shadows` |
| T-399 | the store's groundwork | `u30-3-store` | `.wt/u22-05-outfits` |
| T-400 | finish: DECISIONS, news, report, suite once, merge | `u30-lead` | |

Rules for workers: `docs/u30/WORKER_RULES.md`. Briefs: `docs/u30/briefs/`.

## Finish (T-400)
DECISIONS T-396..T-400; `docs/ONLINE.md` (friends, what others can see), `docs/STORE.md`,
`docs/gravelight/MULTIPLAYER_PROGRESSION.md`; the launcher's news entry with pictures of the new menus (a trailer only
if a rendered clip can be made under WSL; else say so); `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md`;
the unit suite once on the final lead branch, the menu and online smokes once; merge to master, push.

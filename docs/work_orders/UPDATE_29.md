# UPDATE 29: the review's fixes, better flying, Kaltenbrunn, flak guns to buy

The owner, 2026-12-08, in the chat after a `/code-review` of the UPDATE 28 merge (the whole message):

> fix all and make flying better and improve second map, add anti aircraft gguns to buy that will shoot down blimp
> in first map. bots can buy these

All rules from ULTIMATE_PROMPT.md, v2, v3, OVERNIGHT_RUN.md and Updates 02..28 still apply. Unattended: nobody
answers questions; every call is made, written down with its reason, and the work goes on.

## How the lead read it

- **"fix all"**: the twelve findings of the review (ten listed, two cut by its cap). They were found by reading and
  were not verified: each is confirmed first, then fixed or answered. Plus one script error that the owner's own game
  log shows at every start. Section 1, T-391.
- **"make flying better"**: no detail given. The owner's game log of 2026-12-08
  (`.smoke_logs/u29/owner_game_2026-12-08.log` in the main checkout) shows four boardings of the Ho 229 without the
  T-380 crash, an airship fight of 718 s that ended in the air (round 14), and one that ended with the ship landed
  and the game closed (round 26). So "better" is read as: the errors flight raises in that log gone, and a sortie
  against the airship that wastes less of the pilot's time. Not included: flight school, the long-landing fix and
  UPDATE 23's section 8 (stopped work the owner has not decided on) and the jet's start files (T-380 is open).
  Section 2, T-392.
- **"improve second map"**: Kaltenbrunn (`map01_kaltenbrunn`; Map 0, the Inn at the crossroads, is the first). No
  detail given: an audit by rendered frames first, then the weakest places and the known open items. Section 3,
  T-393.
- **"anti aircraft guns to buy that will shoot down blimp in first map, bots can buy these"**: flak emplacements on
  Map 0 that a player or a squad bot buys with Scrip and that then fire on the Totenvogel by themselves. Enough of
  them bring it down with no pilot in the air. Section 4, T-394.

## Sections
1. **T-391 the review's fixes** (`docs/u29/briefs/t391_review_fixes.md`).
2. **T-392 flying** (`docs/u29/briefs/t392_flight.md`).
3. **T-393 Kaltenbrunn** (`docs/u29/briefs/t393_kaltenbrunn.md`).
4. **T-394 the flak line** (`docs/u29/briefs/t394_flak_line.md`).
5. **T-395 finish** (the lead): merges, the unit suite once, the touched areas' smokes, the launcher's news entry and
   Upcoming list, DECISIONS, `morning/MORNING_REPORT.md`, `morning/NEEDS_DEVIN.md`, PROGRESS, master, push.

T-390 is the lead's setup. Rules for every worker: `docs/u29/WORKER_RULES.md`.

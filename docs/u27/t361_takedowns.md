# T-361: UPDATE 27 section 1, takedowns, the chain and the cameras

(The DECISIONS paragraph and the wiki follow when the work is done.)

## Milestone 1

Commit `4b8c1959` (branch `u27-1-takedowns`): one move and the chain work end to end.

- The key (`takedown`, 4) on a staggered body plays a move: the claim (`State.TAKEDOWN`), the lunge to the snap
  distance, the protection, the kill at the impact as a melee kill, and its pay.
- The key again in the move's last third goes straight into the next link on the nearest legal body within 4 m:
  x2, the +20 link bonus, the window, then the cooldown.
- `test_u27_takedown` passes 11/11: the open reasons, held-melee fallback, flags, respect, a boss takedown on the
  Totenross, the claim and pool reuse.

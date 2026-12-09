# T-391: the review's fixes (UPDATE 29, "fix all")

Branch `u29-1-fixes`, worktree `.wt/day-cycle`, base `253583d5` (u29-lead). Thirteen findings from a `/code-review`
of the UPDATE 28 merge, found by reading, plus one script error from the owner's game log. Each was confirmed first
(a test that fails on the base, or a probe), then fixed at its cause, then the test shown passing. Every run was
headless on the owner's PC.

## Milestone 1 (the four bot items: 1, 2, 3, 5)

Commit **`2f3386d4`**. It also holds items 10, 11 and 12. The flak line (T-394) can build on it: the lines it touches
in `gravelight/bots/` are final in that commit and no later commit of this branch changes a file under
`gravelight/bots/` or `data/gravelight/ai/economy.json`.

What a new shop kind must do to follow the rule (the same three calls the economy's list makes):
- offer the shop only when `brain.shop_skipped(node)` is false and `brain.shop_stand(node)` is not `Vector3.INF`;
- pass that spot on as the errand's `"stand"`;
- the shop's collision body should be the shop node or a child of it (`BotBrain.sight_hit_ok` counts a sight ray
  stopped by the shop's own body as arriving; anything else only within `shop_reach.sight_slack_m`, 0.25 m).

## DECISIONS paragraph (for the lead)

PENDING

## The table

PENDING

## Numbers

PENDING

## Not done, and what could not be checked

PENDING

## What only the owner can do

PENDING

## Wiki

PENDING

## Morning report lines

PENDING

## Five settings to tweak first

PENDING
